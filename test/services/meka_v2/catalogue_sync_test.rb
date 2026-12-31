# frozen_string_literal: true

require "test_helper"
require_relative "../../support/reviewed_catalogue"

class CatalogueSyncTest < ActiveSupport::TestCase
  include ReviewedCatalogue

  Sync = MekaV2::CatalogueSync
  Review = MekaV2::CatalogueReview
  Journal = MekaV2::CatalogueEditions

  setup do
    @admin = User.create!(name: "Test isolé", email: "synchro@example.test", password: "Controle-Prive-2026")
    @service = Sync.new
  end

  test "no creation on an empty database or acceptance of an invalid journal" do
    assert_raises(Sync::Conflict) { @service.preview }
    assert_equal [0, 0, 0], [Lesson.count, Exercise.count, ImportBatch.count]
    cache = Journal.instance_variable_get(:@index)
    begin
      Journal.instance_variable_set(:@index, nil)
      stub_const(Journal, :PIN, "0" * 64) { assert_raises(MekaV2::Sources::Unavailable) { Journal.index } }
    ensure
      Journal.instance_variable_set(:@index, cache)
    end
  end

  if Journal::PIN
    test "a real previous seal, a retained decision and an obsolete one with traceable rollback" do
      with_reviewed_catalogue do
        import_unit("MATH", "M-CM1-G08")
        import_unit("READ", "R-CM1-T07")
        proof = MekaV2::ReviewEvidence.new
        %w[M-CM1-G08-OBS1 R-CM1-T07-E01].each { |code| approve(Exercise.find_by!(code:), proof) }
      end
      retained = Exercise.find_by!(code: "M-CM1-G08-OBS1")
      changed = Exercise.find_by!(code: "R-CM1-T07-E01")
      previous = changed.review_levels.deep_dup
      previous_decision = retained.review_levels.deep_dup
      ids = identities
      before = snapshot
      plan = @service.preview
      assert_equal before, snapshot
      assert_equal 2, plan[:updated]
      assert_equal 6, plan[:units]["R-CM1-T07"].first[:revisions].size
      assert_equal 6, plan[:units]["M-CM1-G08"].first[:retained].size
      token = plan[:sha256]
      reviewer = User.create!(name: "Lecteur", email: "hors-role@example.test", password: "controle-lecture", role: :reviewer)
      assert_raises(ArgumentError) { @service.apply!(actor: reviewer, expected_sha256: token) }
      assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: "0" * 64) }
      assert_equal before, snapshot
      touched = false
      observer = lambda do |*event|
        if event.last[:sql].include?('UPDATE "import_batches"')
          touched = true
          raise Sync::Conflict, "Arrêt volontaire après écriture dans la transaction"
        end
      end
      ActiveSupport::Notifications.subscribed(observer, "sql.active_record") do
        assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: token) }
      end
      assert touched
      assert_equal before, snapshot
      assert_equal plan.merge(applied: true), @service.apply!(actor: @admin, expected_sha256: token)
      assert_equal ids, identities
      assert_equal "approved", retained.reload.status
      assert_equal previous_decision, retained.review_levels
      assert_equal "draft", changed.reload.status
      assert_equal Exercise.column_defaults.fetch("review_levels"), changed.review_levels
      assert_equal [2], Exercise.distinct.pluck(:version_number)
      assert_equal [2], Lesson.distinct.pluck(:version_number)
      assert_equal 0, Exercise.where("training_allowed OR publication_allowed").count
      trace = ImportBatch.find_by!(subject: "READ").counts.fetch("reconciliation").sole
      old = trace.fetch("exercises").fetch(changed.code)
      assert_equal previous, old["previous_review"]
      assert_equal previous.dig("receipt", "rails_revision"), old["rails_before"]
      assert_equal previous.dig("receipt", "source_revision"), old["source_before"]
      assert_equal previous.dig("receipt", "sha256"), old["previous_sha256"]
      assert_equal changed.revision, old["rails_after"]
      assert_not_equal old["rails_before"], old["rails_after"]
      assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: token) }
      after = snapshot
      again = @service.preview
      assert_equal 0, @service.apply!(actor: @admin, expected_sha256: again[:sha256])[:updated]
      assert_equal after, snapshot
      import_unit("MATH", "M-CM1-G08")
      assert_equal ids, identities
      assert_equal previous_decision, retained.reload.review_levels
    end

    test "a local change and a new decision invalidate the preview without overwriting any work" do
      with_reviewed_catalogue { import_unit("MATH", "M-CM1-P02") }
      token = @service.preview.fetch(:sha256)
      with_reviewed_catalogue { approve(Exercise.first, MekaV2::ReviewEvidence.new) }
      assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: token) }
      current = @service.preview
      assert_not_equal token, current.fetch(:sha256)
      item = Exercise.last
      item.update!(tags: item.tags + ["relecture-locale"])
      before = snapshot
      assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: current[:sha256]) }
      assert_equal before, snapshot
    end

    test "a different retry makes the decision stale even with the very same reference" do
      key = "M-CM1-P02-VIRGULE2"
      neighbor = "M-CM1-P02-MESURE2"
      with_reviewed_catalogue do
        import_unit("MATH", "M-CM1-P02")
        proof = MekaV2::ReviewEvidence.new
        [key, neighbor].each { |code| approve(Exercise.find_by!(code:), proof) }
      end
      baseline = Exercise.find_by!(code: key)
      stable = Exercise.find_by!(code: neighbor)
      kept = stable.review_levels.deep_dup
      original = baseline.attributes.slice("id", "revision", "payload")
      plan = @service.preview
      step = plan.fetch(:units).fetch("M-CM1-P02").sole
      assert_equal [key], step.fetch(:variants_only)
      assert_includes step[:retained], neighbor
      @service.apply!(actor: @admin, expected_sha256: plan[:sha256])
      assert_equal original, baseline.reload.attributes.slice(*original.keys)
      assert_equal "draft", baseline.status
      assert_equal kept, stable.reload.review_levels
      trace = ImportBatch.sole.counts.fetch("reconciliation").sole.fetch("exercises")
      assert_equal trace[key]["rails_before"], trace[key]["rails_after"]
      assert_not_equal trace[key]["variants_before"], trace[key]["variants_after"]
      assert_equal trace[neighbor]["variants_before"], trace[neighbor]["variants_after"]
      old = MekaV2::ReviewEvidence.new.previous_entries.fetch(key)
      refute old.matches?(baseline.curriculum_unit.code, baseline.provenance["revision"],
        baseline.revision, baseline.version_number)
      assert_equal 0, @service.preview[:updated]
    end

    test "a technical stamp alone is not a changed exercise and seeded retry content is" do
      dir = Journal.for_unit("M-CM1-P02").first.folder
      data = MekaV2::Sources.json(dir.join("variants.json"))
      hashes = Journal.variant_fingerprints(data)
      entries = data["models"] || data.fetch("variants")
      key = entries.first["reference_id"]
      retry_row = entries.first["versions"].first
      retry_row["model_sha256"] = "0" * 64
      stamp = Journal.variant_fingerprints(data)
      assert_equal hashes[key][:content], stamp[key][:content]
      assert_not_equal hashes[key][:full], stamp[key][:full]
      retry_row["proof"] = "Modification du corrigé de la variante de test"
      assert_not_equal hashes[key][:content], Journal.variant_fingerprints(data)[key][:content]
      entries.last["reference_id"] = key
      assert_raises(MekaV2::Sources::Unavailable) { Journal.variant_fingerprints(data) }
    end

    test "sixty active test authorizations preserve MESURE2 and require a separate action only for impacted references" do
      assert Rails.env.test?
      assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
      policy = MekaV2::TrainingPolicy
      signed = policy.proposal.fetch("exercises")
      Dir.mktmpdir do |dir|
        stub_const(policy, :MANIFEST, Pathname(dir).join("test-release.json")) do
          digest = stub_const(policy, :MANIFEST_SHA256, nil) do
            with_reviewed_catalogue do
              MekaV2::Importer.new.run!
              review = MekaV2::ReviewConsolidation.new
              review.apply!(actor: @admin, expected_sha256: review.preview[:sha256])
              MekaV2::SftRelease.new.prepare!(actor: @admin, selection_sha256: policy::PROPOSAL_SHA256,
                reason: "Témoin isolé pour contrôler la reprise", authorization: "Simulation réservée au test local")
            end
          end
          stub_const(policy, :MANIFEST_SHA256, digest) do
            with_reviewed_catalogue do
              MekaV2::SftRelease.new.activate!(actor: @admin, manifest_sha256: digest)
            end
            active = -> { Exercise.where(training_allowed: true).pluck(:code, :revision).to_h }
            assert_equal 60, signed.size
            assert_equal signed, active.call
            retained = Exercise.find_by!(code: "M-CM1-P02-MESURE2")
            stamp = retained.review_levels.deep_dup
            initial = @service.preview
            affected = initial.fetch(:sft_to_suspend)
            expected = []
            if Journal.index.key?("CT-CE1-A02")
              expected += %w[CE1-CT-OPINIONA CM1-CT-FILTERA CM2-CT-HEADLINEB CP2-CT-BREAK M-CM1-C10-UNITE1 M-CM1-G03-ARC2]
            end
            expected += %w[R-CE1-D03-E02 R-CE2-L05-E04] if Journal.index.key?("R-CE1-D03")
            expected += %w[
              CE1-CT-GROUPA CE2-CT-FACTORA CI-CT-CLOUD CP2-CT-CLUB
              M-CE1-G03-FAMILLE1 M-CE1-M06-JOURS1 M-CE1-P05-TICKETS1 M-CE2-M05-SECONDES1
              M-CI-C06-DOUBLE1 M-CI-P01-PICK2 M-CI-P03-BASKET1 M-CM1-N07-ZERO1
              M-CM2-C08-CONTROLER1 M-CM2-N06-ECART2 M-CM2-P04-REMISE1 M-CP2-C02-SOMME1
              M-CP2-C06-EGAUX1 R-CE1-C07-E02 R-CI-C05-E04 R-CI-D06-E01
              R-CI-D10-E01 R-CM1-C02-E04 R-CM1-L06-E04 R-CM2-C05-E03
            ] if Journal.index.key?("M-CI-G02")
            assert_equal expected.sort, affected
            assert_includes initial[:units]["M-CM1-P02"].sole.fetch(:retained), retained.code
            assert_raises(Sync::Conflict) { @service.suspend!(actor: @admin, expected_sha256: initial[:sha256]) }
            if affected.any?
              assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: initial[:sha256]) }
              assert_equal signed, active.call
              token = initial.fetch(:suspension_sha256)
              assert_equal affected, @service.suspend!(actor: @admin, expected_sha256: token)[:suspended]
              assert_raises(Sync::Conflict) { @service.suspend!(actor: @admin, expected_sha256: token) }
              assert_raises(Sync::Conflict) { @service.apply!(actor: @admin, expected_sha256: initial[:sha256]) }
              assert_equal affected.size, Exercise.where(code: affected, status: "approved", training_allowed: false).count
            else
              assert_nil initial[:suspension_sha256]
            end
            plan = @service.preview
            assert_empty plan[:sft_to_suspend]
            @service.apply!(actor: @admin, expected_sha256: plan[:sha256])
            assert_equal signed.except(*affected), active.call
            assert_equal stamp, retained.reload.review_levels
            assert_equal affected.size, Exercise.where(code: affected, status: "draft", training_allowed: false).count
            assert_equal 0, Exercise.where(publication_allowed: true).count
            assert_equal 0, @service.preview[:updated]
          end
        end
      end
    end

    if Journal.index.key?("M-CI-N09")
      test "the list, current exercise and retry use identical catalogue positions even with historical ids" do
        with_reviewed_catalogue do
          %w[M-CI-G03 M-CI-N09 M-CI-C04].each do |code|
            MekaV2::Importer.new(subject: "MATH", grade: "CI", lot: code).run!
          end
        end
        units = CurriculumUnit.where(code: %w[M-CI-G03 M-CI-N09 M-CI-C04]).order(:code).to_a
        assert_equal 3, units.size
        prior = units.to_h { |unit| [unit.id, Exercise.where(curriculum_unit_id: unit.id).order(:id).ids] }
        @service.apply!(actor: @admin, expected_sha256: @service.preview.fetch(:sha256))
        presenter = MekaV2::Pupil::Progress
        selected = units.to_h do |unit|
          expected = Journal.for_unit(unit.code).sole.sequence["after"] || Exercise.where(curriculum_unit_id: unit.id).order(:id).pluck(:code)
          refs = Exercise.where(curriculum_unit_id: unit.id).pluck(:code, :id).to_h
          ids = expected.map { |key| refs.fetch(key) }
          assert_equal prior[unit.id].sort, ids.sort
          refute_equal prior[unit.id], ids unless unit.code == "M-CI-C04"
          assert_equal ids, MekaV2::Pupil::Programme.exercises(unit).ids
          [unit.id, ids]
        end
        [false, true].each do |retrying|
          studies = units.to_h do |unit|
            ids = selected.fetch(unit.id)
            study = Struct.new(:exercise_id, :completed_ids, :analogue_for_ids).new(
              retrying ? ids.last : ids[1], [ids.first], retrying ? [ids[1]] : [])
            study.define_singleton_method(:analogue?) { retrying }
            [unit.id, study]
          end
          presenter.for_units(units, studies).each do |item|
            single = presenter.for_unit(item.unit, item.study)
            assert_equal 2, item.position
            assert_equal [:done, :current, :remaining, :remaining, :remaining, :remaining], item.segments
            assert_equal single.segments, item.segments
          end
        end
      end
    end

    test "a clean import of the new edition cannot silently recycle obsolete reviews or unlock SFT" do
      MekaV2::Importer.new.run!
      plan = MekaV2::ReviewConsolidation.new.preview
      evidence = MekaV2::ReviewEvidence.new
      changed = Exercise.order(:code).filter_map do |item|
        signed = evidence.previous_entries.fetch(item.code)
        item.code unless signed.matches?(item.curriculum_unit.code, item.provenance["revision"], item.revision, item.version_number)
      end
      assert_equal 1558, changed.size
      assert_equal changed, evidence.entries.values.select { |e| e.digest == MekaV2::ReviewEvidence::RC7_SHA }.map(&:code).sort
      assert_empty plan.fetch(:stale)
      pending = %w[R-CI-P06-E06 R-CI-P07-E06 R-CI-P08-E05 R-CI-P08-E06 R-CI-P09-E04 R-CI-P09-E05 R-CI-P10-E06]
      assert_equal pending, plan.fetch(:needs_review)
      assert_equal 3294 - pending.size, plan[:new_reviews]
      example = Exercise.find_by!(code: "M-CE1-C01-POSER1")
      assert_equal "pending", evidence.entries.fetch(example.code).levels.fetch("pedagogy_and_language")
      assert_equal 4, evidence.entries.fetch(example.code).blind_ids.uniq.size
      example.lesson.content_sha256 = "f" * 64
      assert_raises(MekaV2::ReviewEvidence::Invalid) { evidence.verify_answers!(example) }
      signed = MekaV2::TrainingPolicy.proposal.fetch("exercises")
      impacted = changed & signed.keys
      assert_equal 32, impacted.size
      assert_empty impacted & pending
      if Journal.index.key?("CT-CE1-A02")
        assert_empty %w[CE1-CT-OPINIONA CM1-CT-FILTERA CM2-CT-HEADLINEB CP2-CT-BREAK
          M-CM1-C10-UNITE1 M-CM1-G03-ARC2] - impacted
      end
      adapter = MekaV2::Pupil::ContractAdapter
      Exercise.where(code: impacted).each do |item|
        assert_not_equal signed.fetch(item.code), item.revision
        refute MekaV2::TrainingPolicy.authorized?(item)
        assert_equal "bloque", adapter.call(adapter.request_for(item)).fetch("etat")
      end
      assert_equal 0, @service.preview[:updated]
      assert_raises(MekaV2::ReviewEvidence::Invalid) { MekaV2::SftRelease.new.preview }
      assert_equal 0, Exercise.where("training_allowed OR publication_allowed").count
    end
  end

  private

  def import_unit(subject, code)
    MekaV2::Importer.new(subject:, grade: "CM1", lot: code).run!
  end

  def approve(item, proof)
    entry = proof.entries.fetch(item.code)
    proof.verify_answers!(item)
    receipt = entry.receipt.merge("recorded_at" => Time.current.iso8601, "recorded_by_id" => @admin.id,
      "content_sha256" => Review.fingerprint(item))
    item.review_levels = entry.levels.merge("receipt" => receipt)
    item.status = "reviewed"
    item.save_catalogue_review!(entry)
    Review.decide!(item, status: "approved", actor: @admin, revision: item.revision,
      reason: "Décision simulée en test isolé", evidence: proof)
  end

  def identities
    [CurriculumUnit, Lesson, Exercise, ErrorFamily, ImportBatch, LineageGroup].map { |model| model.order(:id).pluck(:id) }
  end

  def snapshot
    [CurriculumUnit, Lesson, Exercise, ErrorFamily, ImportBatch, LineageGroup].map do |model|
      Digest::SHA256.hexdigest(model.order(:id).map(&:attributes).to_json)
    end
  end
end
