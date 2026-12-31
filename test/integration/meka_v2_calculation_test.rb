require "test_helper"
require_relative "../support/meka_v2_review_scope"

class MekaV2CalculationTest < ActiveSupport::TestCase
  include MekaV2ReviewScope
  SOURCES = MekaV2::Sources
  LOT = "2C-CI-2"

  setup do
    @admin = User.create!(name: "Relecture", email: "calcul@example.test", password: "local-test-password")
  end

  test "the scoped release requires the exact subject and grade and no implicit import" do
    [{}, { subject: "READ", grade: "CI" }, { subject: "MATH", grade: "CP2" }, { subject: "MATH" }].each do |args|
      assert_raises(ArgumentError) { MekaV2::Importer.new(**args, lot: "V2-1").run! }
    end
    assert_equal 0, ImportBatch.count
    assert_equal 0, Exercise.count
    assert_equal 0, Lesson.count
    assert_equal 0, CurriculumTree.count
  end

  test "the six CI drafts keep identifiers and original receipts, including on repeat import after editing" do
    import_calculation
    ids = identities
    original = ImportBatch.order(:id).map(&:attributes)
    protected_rows = fingerprints(CurriculumUnit, UnitRelation, LineageGroup, VariableBank, LexicalEntry)
    assert_no_difference("ImportBatch.count") { import_calculation }
    assert_equal original, ImportBatch.order(:id).limit(6).map(&:attributes)
    assert_equal ids, identities
    assert_equal protected_rows, fingerprints(CurriculumUnit, UnitRelation, LineageGroup, VariableBank, LexicalEntry)
    assert_equal [6, 18, 36], [Lesson, ErrorFamily, Exercise].map(&:count)
    CALCULATION_CODES.each do |code|
      unit = CurriculumUnit.find_by!(code:)
      version = MekaV2::CatalogueEditions.for_unit(code).any? ? 2 : 1
      assert_equal version, unit.lessons.sole.version_number, code
      assert_equal [version], unit.exercises.distinct.pluck(:version_number), code
    end
    assert_equal [4], ErrorFamily.all.map { |e| e.strategy.dig("demonstration", "after_errors") }.uniq
    assert_equal CALCULATION_CODES.to_h { |code| [code, SOURCES.stamp("MATH", code)] },
      ImportBatch.all.to_h { |batch| [batch.bundle_name.split("/").last, batch.manifest_sha256] }
    assert_equal 176, Exercise.all.sum { |e| e.probes.size }
    group = Exercise.includes(:lesson, :curriculum_unit).order(:code).to_a
    MekaV2::Resolver.call(group)
    assert_empty group.select(&:changed?).map(&:code)
    group.each do |ex|
      assert_equal ["draft", false, false], [ex.status, ex.training_allowed, ex.publication_allowed]
      assert_equal 3, ex.speech_specs.size
      assert ex.speech_specs.all? { |s| !s.fetch("media_available") && !s.fetch("transcript_visible") }
      assert_equal ex.template_payload["family"], MekaV2::VisualMaterial.board(ex)["family"]
    end
    ex = Exercise.find_by!(code: "M-CI-C07-ORDRE1")
    MekaV2::Editor.apply!(ex, { "reference_inputs" => { "first" => 3, "second" => 6, "item" => "orange" } })
    assert_includes ex.reload.payload.dig("steps", 0, "scene"), "3 oranges à gauche et 6 oranges à droite"
    assert_equal 2, ex.version_number
    saved = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
    import_calculation
    assert_equal saved, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
    assert_equal ids, identities
  end

  test "only the current release is valid even when a previous receipt had identical counts" do
    assert Rails.env.test?
    import_calculation
    receipts = ImportBatch.order(:id).to_a
    last_stamp = SOURCES.stamp("MATH", receipts.last.bundle_name.split("/").last)
    assert_equal last_stamp, receipts.last.manifest_sha256
    assert_equal 6, receipts.size
    receipts.last.update!(manifest_sha256: "f" * 64)
    snapshot = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    assert_raises(RuntimeError) { import_calculation }
    assert_equal snapshot, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    receipts.last.update!(manifest_sha256: last_stamp)
    receipts.last.update!(autonomy_sha256: "0" * 64)
    snapshot = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    assert_match(/Empreinte/, assert_raises(RuntimeError) { import_calculation }.message)
    assert_equal snapshot, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
  end

  test "an invalid seed blocks replay without replacing any draft" do
    import_calculation
    last = Exercise.find_by!(code: "M-CI-C07-ORDRE2")
    last.update!(template_defaults: last.template_defaults.merge("reference_seed" => -1))
    before = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    error = assert_raises(RuntimeError) { import_calculation }
    assert_includes error.message, last.code
    assert_equal before, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
  end

  test "a missing receipt, foreign witness or local variable bank blocks the refresh" do
    import_calculation
    batch = ImportBatch.order(:id).last
    checks = [
      [batch, { status: "failed" }, /Reçu/],
      [batch, { manifest_sha256: "f" * 64 }, /Reçu/],
      [batch, { v2_batch_sha256: "a" * 64 }, /Empreinte/],
      [VariableBank.first, { defaults: { "local" => "edited" } }, /Banques locales/]
    ]
    checks.each do |record, change, message|
      ApplicationRecord.transaction(requires_new: true) do
        record.reload.update!(change)
        before = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
        assert_match message, assert_raises(RuntimeError) { import_calculation }.message
        assert_equal before, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
        raise ActiveRecord::Rollback
      end
    end
  end

  test "the editor enforces the six finite domains including the ten crossing and the order switch" do
    import_calculation
    { "C02-VOIR1" => { "taken" => 6 }, "C03-FIN1" => { "first" => 0 },
      "C04-AVANT1" => { "known" => 8 }, "C05-DIX1" => { "start" => 6, "move" => 3 },
      "C06-MOITIE1" => { "count" => 5 }, "C07-ORDRE1" => { "second" => 2 } }.each do |code, changes|
      ex = Exercise.find_by!(code: "M-CI-#{code}")
      saved = ex.attributes
      assert_raises(ArgumentError) { MekaV2::Editor.apply!(ex, { "reference_inputs" => changes }) }
      assert_equal saved, ex.reload.attributes
    end
  end

  private

  def identities
    [Exercise, Lesson, ErrorFamily, LineageGroup].map { |model| model.order(:id).pluck(:id, :code) }
  end

  def fingerprints(*models)
    models.to_h { |model| [model.table_name, model.order(:id).map { |row| Digest::SHA256.hexdigest(row.attributes.to_json) }] }
  end

end unless MekaV2ReviewScope::MATCHING
