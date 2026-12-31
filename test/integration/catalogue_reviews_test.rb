require "test_helper"
require_relative "../support/reviewed_catalogue"
require "tmpdir"

class CatalogueReviewsTest < ActionDispatch::IntegrationTest
  include ReviewedCatalogue

  def admin
    @admin ||= User.create!(name: "Validation", email: "catalogue@example.test", password: "catalogue-local-test")
  end

  test "sealed proofs cover each reference and trace the corrected cards and unchanged neighbors" do
    evidence = MekaV2::ReviewEvidence.new.previous_entries
    assert_equal 3294, evidence.size
    cases = JSON.parse(MekaV2::Sources.ce2_reader("blind_review_ce2.json")).fetch("cases")
    assert_equal 336, cases.size
    assert_equal 336, cases.pluck("code").uniq.size
    assert_equal ["CE2"], cases.pluck("grade").uniq
    refs = MekaV2::Sources.units("CT", "CE2").glob("CT-CE2-*/review.json").flat_map do |path|
      MekaV2::Sources.json(path).fetch("tasks").pluck("blind_id")
    end
    assert_equal 84, refs.uniq.size
    assert_empty refs - cases.pluck("code")
    assert_equal({ "correction" => 9, "unchanged" => 34, "duration_fix" => 2, "batch_refresh" => 4,
      "fati" => 1, "lot_ce1" => 5, "cahier" => 6, "bateau" => 6, "raisonnement" => 6 },
      evidence.values.filter_map { |e| e.reconciliation&.fetch("kind") }.tally)
    assert evidence.values.all?(&:passed?)
    corrected = evidence.fetch("CE2-CT-AFTERD").receipt
    assert_equal ["cross_check", "Astra"], corrected.values_at("mode", "reviewer")
    assert_equal "Gemini", corrected.dig("reconciliation", "author_self_check")
    assert_equal 4, corrected.fetch("blind_ids").size
    assert_raises(MekaV2::ReviewEvidence::Invalid) { evidence.fetch("CE2-CT-AFTERD").with(mode: "self_check").receipt }
    assert_nil evidence.fetch("R-CE1-C01-E01").receipt["variants_sha256"]
    assert_match MekaV2::ReviewEvidence::SHA, evidence.fetch("R-CM2-C07-E06").receipt["variants_sha256"]
    assert_equal({ "reference" => 3102, "blind" => 151, "arbitration" => 2, "cross_check" => 39 }, evidence.values.map(&:mode).tally)
    assert_equal 3870, evidence.values.flat_map(&:blind_ids).uniq.size
    assert_equal 65, evidence.values.filter_map { |e| e.origin&.fetch("file") }.uniq.size
    assert_equal 55, MekaV2::TrainingPolicy.exclusions.size
    assert_includes MekaV2::TrainingPolicy.exclusions, "R-CP2-F04"
    assert_includes MekaV2::TrainingPolicy.exclusions, "CT-CE2-L03"
    assert_equal "pending", evidence.fetch("R-CE1-C01-E01").levels["pedagogy_and_language"]
    assert_equal "needs_review", evidence.fetch("R-CM2-C07-E06").reconciliation.fetch("previous_verdict")
    assert_equal "passed", evidence.fetch("R-CI-L02-E05").verdict
    Dir.mktmpdir do |dir|
      history = Pathname(dir)
      history.join("gemini_references_v1.json").write("{}")
      assert_raises(MekaV2::ReviewEvidence::Invalid) { MekaV2::ReviewEvidence.new(history: history) }
      pack = history.join("gemini_168_v1")
      FileUtils.cp_r(Rails.root.parent.join("docs/validation_catalogue/gemini_168_v1"), pack)
      pack.join("phase1_blind.json").write("{}")
      assert_raises(MekaV2::ReviewEvidence::Invalid) { MekaV2::ReviewEvidence.new(packs: history) }
    end
  end

  test "CE2-5.2 binds the six revisions and rejects wrong units even with correct numeric fields" do
    dir = MekaV2::CatalogueEditions.for_unit("M-CE2-M05").first.folder
    documents = %w[v2_batch variants review blind].map { |name| MekaV2::Sources.json(dir.join("#{name}.json")) }
    with_reviewed_catalogue { check_duration_receipts(*documents) }
  end

  def check_duration_receipts(batch, variants, review, blind)
    proofs = MekaV2::ReviewEvidence.new
    items = proofs.entries.values.select { |e| e.unit == "M-CE2-M05" }
    assert_equal 6, items.size
    assert_equal 24, items.flat_map(&:blind_ids).uniq.size
    assert_equal 56, items.sum { |e| e.answers.values.sum(&:size) }
    items.each do |entry|
      assert_equal ["CE2-5.2", "Astra"], entry.receipt.values_at("lot", "reviewer")
      assert entry.matches?(entry.unit, entry.source, entry.revision, 2)
      refute entry.matches?(entry.unit, entry.source, entry.revision, 3)
      refute entry.matches?(entry.unit, entry.reconciliation["source_before"], entry.reconciliation["rails_before"], 1)
    end
    records = MekaV2::Document.compile(batch)
    { "ECART1" => ["12 min", "12 h"], "SECONDES1" => ["2 min 22 s", "2 h 22 min"] }.each do |suffix, (actual, wrong)|
      entry = proofs.entries.fetch("M-CE2-M05-#{suffix}")
      payload = records.fetch(entry.code)
      assert_equal "La durée est de #{actual}.", payload.dig("correction", "answer")
      proofs.verify_cards!(entry, payload, variants, review, blind)
      payload["correction"]["answer"] = "La durée est de #{wrong}."
      assert_raises(MekaV2::ReviewEvidence::Invalid) { proofs.verify_cards!(entry, payload, variants, review, blind) }
    end
  end

  test "preview, atomic consolidation, idempotent reimport and invalidation on a real edit" do
    with_reviewed_catalogue { check_signed_catalogue }
  end

  private

  def check_signed_catalogue
    admin
    importer = MekaV2::Importer.new
    importer.run!
    before = snapshot
    post login_path, params: { email: admin.email, password: "catalogue-local-test" }
    get admin_catalogue_validations_path
    assert_response :success
    assert_select ".review-counts [data-status=draft] strong", "3 294"
    assert_select ".review-total strong", text: "3 294"
    assert_select ".review-issues article", 0
    assert_select "#reserves", /Aucune réserve/
    assert_select ".review-columns details", /Contre-vérification après correction · 39/
    assert_select ".review-columns p", /sonde mémoire réserve 108 exercices.*écarte 2 autres/
    assert_select ".review-columns p", /60 \/ 60 révisions/
    assert_select ".catalogue-validations form", 0
    assert_equal before, snapshot
    get admin_record_path("exercises", Exercise.find_by!(code: "R-CP2-F04-E01"))
    assert_select ".review-proof", /Entraînement exclu/
    get admin_record_path("exercises", Exercise.find_by!(code: "R-CI-D03-E04"))
    assert_select ".review-proof", /exclu · unité réservée à la sonde mémoire/
    get admin_record_path("exercises", Exercise.find_by!(code: "M-CE1-M02-ROUTE1"))
    assert_select ".review-proof", /exclu pour reprise de six mots/
    get admin_record_path("exercises", Exercise.find_by!(code: "M-CI-C03-COTES1"))
    assert_select ".review-proof", /révision sélectionnée/
    assert_select ".review-proof", /Entraînement non autorisé/
    service = MekaV2::ReviewConsolidation.new
    plan = service.preview
    assert_equal before, snapshot
    assert_equal false, plan[:applied]
    originals = Exercise.preload(:curriculum_unit, :lesson).where(code: %w[
      R-CI-D09-E01 R-CI-D10-E03 R-CI-T04-E02 R-CI-F03-E05 R-CI-C05-E01
    ]).to_a
    assert_equal 5, originals.size
    MekaV2::Resolver.call(originals)
    assert originals.none?(&:changed?)
    assert_equal 37_996, plan[:probes]
    assert_equal 330, plan[:excluded_from_training]
    assert_equal 3294, plan[:receipts]
    assert_equal 55, plan[:excluded_units]
    assert_equal 3294, plan[:new_reviews]
    assert_equal({ "draft" => 0, "reviewed" => 3294, "approved" => 0, "archived" => 0 }, plan[:projected])
    assert_empty plan[:stale]
    assert_empty plan[:needs_review]
    reader = User.create!(name: "Lecteur", email: "lecture@example.test", password: "catalogue-local-test", role: "reviewer")
    assert_raises(ArgumentError) { service.apply!(actor: reader, expected_sha256: plan[:sha256]) }
    assert_raises(ArgumentError) { service.apply!(actor: admin, expected_sha256: "0" * 64) }
    assert_equal before, snapshot

    result = service.apply!(actor: admin, expected_sha256: plan.fetch(:sha256))
    assert result[:applied]
    assert_equal plan[:projected].reject { |_, n| n.zero? }, Exercise.group(:status).count
    assert_equal plan[:needs_review], Exercise.where(status: "draft").order(:code).pluck(:code)
    assert_equal 0, Exercise.where("training_allowed OR publication_allowed").count
    get admin_catalogue_validations_path
    assert_response :success
    assert_select ".review-counts [data-status=reviewed] strong", "3 294"
    assert_select ".review-counts [data-status=draft] strong", "0"
    assert_select ".review-total strong", text: "0", count: 2
    get admin_catalogue_path(kind: "exercises", status: "draft")
    assert_response :success
    assert_select "td[data-label='Statut']", 0
    get admin_catalogue_path(kind: "exercises", status: "reviewed")
    assert_response :success
    assert_select "h1 small", "3 294"
    assert_select "td[data-label='Statut']", text: "Relu", count: 40
    get admin_catalogue_path(kind: "exercises", status: "non-reconnu")
    assert_response :not_found
    assert_equal ["draft"], Lesson.distinct.pluck(:status)
    assert_equal ["draft"], CurriculumUnit.distinct.pluck(:status)
    duration = Exercise.find_by!(code: "M-CE2-M05-SECONDES1")
    assert_equal [2, 2, "CE2-5.2"], [duration.version_number, duration.lesson.version_number, duration.provenance["lot"]]
    get admin_record_path("exercises", duration, validation: 1)
    assert_response :success
    assert_select "#validation", /Les unités du corrigé ont été rectifiées/
    assert_equal 3294, Exercise.where("review_levels->>'structure' = 'passed' AND review_levels->>'ruby_v2' = 'passed'").count
    held = Exercise.find_by!(code: "R-CM2-C07-E06")
    get admin_record_path("exercises", held, validation: 1)
    assert_response :success
    assert_select "#validation[open]", /Justificatif enregistré/
    assert_select "#validation", /Astra a contrôlé séparément/
    assert_equal "passed", held.review_levels["gemini_independent"]
    assert_equal "Gemini", held.review_levels.dig("receipt", "reconciliation", "author_self_check")
    assert_equal "Astra", held.review_levels.dig("receipt", "reviewer")
    assert_equal MekaV2::Sources.sha(MekaV2::Sources.units("READ", "CM2").join("R-CM2-C07/variants.json")),
      held.review_levels.dig("receipt", "variants_sha256")
    held.status = "approved"
    refute held.save(context: :catalogue_review)
    held.reload
    # Only the variant changed on this reference. Its Rails revision stayed stable.
    assert_equal held.revision, held.review_levels.dig("receipt", "reconciliation", "rails_before")
    changed = Exercise.find_by!(code: "CE2-CT-AFTERD")
    previous = changed.review_levels.dig("receipt", "reconciliation", "rails_before")
    refute_equal previous, changed.revision
    assert_raises(ArgumentError) { decide(changed, "approved", revision: previous) }

    consolidated = snapshot
    importer.run!
    assert_equal consolidated, snapshot
    assert_equal 0, service.preview[:receipts]
    assert_equal consolidated, snapshot
    example = Exercise.find_by!(code: "M-CI-C01-TAS1")
    assert_raises(ArgumentError) { decide(example, "approved", actor: reader) }
    assert_raises(ArgumentError) { decide(example, "approved", revision: "x") }
    assert_raises(ArgumentError) { decide(example, "approved", reason: "") }
    decide(example, "approved")
    assert_equal "approved", example.reload.status
    get admin_catalogue_overview_path
    assert_response :success
    assert_select ".governance", /3 293 relus · 1 approuvé/
    get admin_record_path("exercises", example)
    assert_response :success
    assert_select ".resolved-task .badge", text: "Approuvé"
    assert_select "#validation", /Relecture locale de la révision/
    refute example.training_allowed?
    refute example.publication_allowed?
    refute example.update(training_allowed: true)
    example.reload
    MekaV2::Editor.apply!(example, { "reference_inputs" => { "first" => 1 } })
    assert_equal ["draft", false, false, 2], example.reload.values_at(:status, :training_allowed, :publication_allowed, :version_number)
    refute example.review_levels.key?("receipt")
    refute example.review_levels.key?("approved")
    assert_equal "pending", example.review_levels["structure"]
    get admin_record_path("exercises", example)
    assert_select "#validation", /Aucune preuve ne correspond/
    assert_equal [example.code], service.preview[:stale]

    archived = Exercise.find_by!(code: "R-CI-L01-E05")
    decide(archived, "archived")
    assert_raises(ArgumentError) { MekaV2::Editor.apply!(archived, { "reference_seed" => 1 }) }
    assert_raises(ArgumentError) { decide(archived, "approved") }
    assert_equal "archived", archived.reload.status
    refute_includes MekaV2::Pupil::Programme.exercises(archived.curriculum_unit), archived
    get admin_record_path("exercises", archived)
    assert_select "#edition", 0
    assert_equal 3294, MekaV2::PrimaryCatalogue.verify![:exercises]
    original = archived.review_levels.deep_dup
    corrupt = original.deep_dup
    corrupt["receipt"].delete("recorded_at")
    archived.update_column(:review_levels, corrupt)
    get admin_record_path("exercises", archived, validation: 1)
    assert_response :success
    assert_select "#validation", /Les preuves n’ont pas pu être vérifiées/
    assert_select "#validation", { text: /Justificatif enregistré/, count: 0 }
    assert_raises(MekaV2::ReviewEvidence::Invalid) { service.preview }
    archived.update_column(:review_levels, original)
    archived.update_column(:status, "approved")
    assert_raises(MekaV2::ReviewEvidence::Invalid) { MekaV2::PrimaryCatalogue.verify! }
  end

  def snapshot
    Exercise.order(:id).pluck(:code, :version_number, :revision, :status, :training_allowed, :publication_allowed, :review_levels, :updated_at)
  end

  def decide(exercise, status, actor: admin, revision: exercise.revision, reason: "Relecture locale de la révision")
    MekaV2::CatalogueReview.decide!(exercise, actor: actor, revision: revision, status: status, reason: reason)
  end
end
