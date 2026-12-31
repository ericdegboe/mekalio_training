# frozen_string_literal: true

module MekaV2
  # No writes on preview. A write replays every check against the locked snapshot
  # and requires the exact preview fingerprint. No approval or SFT release here.
  class ReviewConsolidation
    def preview
      ApplicationRecord.while_preventing_writes { run }
    end

    def apply!(actor:, expected_sha256:)
      ApplicationRecord.transaction(requires_new: true) do
        CatalogueReview.lock_admin!(actor)
        run(actor: actor, expected_sha256: expected_sha256)
      end
    end

    private

    def run(actor: nil, expected_sha256: nil)
      db = ApplicationRecord.connection
      raise "Base hors périmètre" unless Rails.env.local? && db.current_database == "meka_v2_#{Rails.env}"
      @proofs = ReviewEvidence.new
      @checks = {}
      @probes = 0
      scope = Exercise.preload(:curriculum_unit, :lesson, :lineage_group).order(:code)
      scope = scope.lock if actor
      records = scope.to_a
      raise ReviewEvidence::Invalid, "Périmètre incomplet" unless records.map(&:code) == @proofs.entries.keys.sort
      PrimaryCatalogue.verify!(evidence: @proofs)
      @imports = ImportBatch.all.index_by { |batch| batch.bundle_name.split("/").last }
      changes = []
      pending = []
      stale = []
      digest = Digest::SHA256.new
      records.each do |exercise|
        entry = @proofs.entries.fetch(exercise.code)
        digest << Meka::Exercise.digest([exercise.code, exercise.version_number, exercise.status,
          CatalogueReview.fingerprint(exercise), exercise.review_levels, exercise.training_allowed,
          exercise.publication_allowed, entry.receipt])
        unless entry.matches?(exercise.curriculum_unit.code, exercise.provenance["revision"], exercise.revision, exercise.version_number)
          stale << exercise.code
          next
        end
        verify_technical!(exercise)
        @proofs.verify_answers!(exercise)
        pending << exercise.code unless entry.passed?
        next if exercise.status != "draft" || exercise.review_levels["receipt"]
        changes << [exercise, entry]
      end
      before = CatalogueReview::LABELS.keys.index_with(0).merge(records.map(&:status).tally)
      reviewed = changes.count { |_, entry| entry.passed? }
      if actor
        raise ArgumentError, "Aperçu périmé ou non confirmé" unless digest.hexdigest == expected_sha256
        time = Time.current.iso8601
        changes.each { |exercise, entry| record!(exercise, entry, actor, time) }
        PrimaryCatalogue.verify!(evidence: @proofs)
      end
      { applied: actor.present?, sha256: digest.hexdigest, before: before, receipts: changes.size,
        new_reviews: reviewed, needs_review: pending, stale: stale, probes: @probes,
        projected: before.merge("reviewed" => before.fetch("reviewed", 0) + reviewed,
          "draft" => before.fetch("draft", 0) - reviewed),
        excluded_units: TrainingPolicy.exclusions.size, excluded_from_training: records.count { |e| TrainingPolicy.exclusions.include?(e.curriculum_unit.code) },
        training_allowed: records.count(&:training_allowed?), publication_allowed: records.count(&:publication_allowed?) }
    end

    def verify_technical!(exercise)
      unit = exercise.curriculum_unit
      checked = @checks[unit.code] ||= begin
        dir = Sources.units(unit.subject, unit.code.split("-")[1]).join(unit.code)
        batch = @imports.fetch(unit.code)
        # A frozen phonemic unit keeps its original files. Only an indexed,
        # manifest-verified technical supplement can describe its newer digest.
        root = Sources.catalogue(unit.subject, unit.code.split("-")[1])
        extra = "compatibility/technical_d/#{unit.code}.json"
        if unit.subject == "READ" && CatalogueEditions.for_unit(unit.code).any? && Sources.members(root).key?(extra)
          checks = Sources.json(root.join(extra))
        else
          checks = Sources.json(dir.join("validation.json"))
        end
        pedagogy = Sources.json(dir.join("pedagogy.json"))
        sha = Sources.sha(dir.join("v2_batch.json"))
        unless batch.pedagogy_sha256 == Sources.sha(dir.join("pedagogy.json")) &&
            batch.autonomy_sha256 == Sources.sha(dir.join("autonomy.json")) &&
            batch.template_batch_sha256 == Sources.sha(dir.join("templates.json")) &&
            sha == batch.v2_batch_sha256 && sha == checks.fetch("v2_batch_sha256") &&
            checks.fetch("bundle_sha256") == Meka::Exercise.digest("bundle" => pedagogy, "v2_batch_sha256" => sha) &&
            checks.fetch("levels").values_at("structure", "ruby_v2") == %w[passed passed]
          raise ReviewEvidence::Invalid, "Reçu technique incompatible · #{unit.code}"
        end
        checks.fetch("exercises")
      end
      ref = checked.fetch(exercise.code)
      probes = exercise.probes
      unless ref.fetch("revision") == exercise.provenance.fetch("revision") &&
          ref.fetch("statuses") == probes.map { |p| p["source_expected"] || p.fetch("expected") } &&
          probes.any? { |p| p["expected"] == "juste" } &&
          probes.all? { |p| Grading.grade(exercise.payload, p.fetch("fields"))[:status] == p.fetch("expected") }
        raise ReviewEvidence::Invalid, "Sondes incompatibles · #{exercise.code}"
      end
      @probes += probes.size
    end

    def record!(exercise, entry, actor, time)
      receipt = entry.receipt.merge("recorded_at" => time, "recorded_by_id" => actor.id,
        "content_sha256" => CatalogueReview.fingerprint(exercise))
      exercise.review_levels = entry.levels.merge("receipt" => receipt)
      exercise.status = entry.passed? ? "reviewed" : "draft"
      exercise.save_catalogue_review!(entry)
    end
  end
end
