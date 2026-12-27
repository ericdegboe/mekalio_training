require "test_helper"
require_relative "../support/meka_v2_review_scope"

class MekaV2MatchingTest < ActiveSupport::TestCase
  include MekaV2ReviewScope
  SOURCES = MekaV2::Sources
  LOTS = %w[2C-CI-1a 2C-CI-1a 2C-CI-3 2C-CI-3].freeze

  setup do
    @admin = User.create!(name: "Relecture", email: "matching@example.test", password: "local-test-password")
  end

  test "the scoped release requires the exact subject and grade and no implicit import" do
    [{}, { subject: "READ", grade: "CI" }, { subject: "MATH", grade: "CP2" }, { subject: "MATH" }].each do |args|
      assert_raises(ArgumentError) { MekaV2::Importer.new(**args, lot: "V2-2").run! }
    end
    assert_equal 0, ImportBatch.count
    assert_equal 0, Exercise.count
    assert_equal 0, Lesson.count
    assert_equal 0, CurriculumTree.count
  end

  test "the four CI drafts keep identifiers and original receipts, including on repeat import after editing" do
    import_matching
    ids = identities
    original = ImportBatch.order(:id).map(&:attributes)
    protected_rows = fingerprints(CurriculumUnit, UnitRelation, LineageGroup, VariableBank, LexicalEntry)
    assert_no_difference("ImportBatch.count") { import_matching }
    assert_equal original, ImportBatch.order(:id).limit(4).map(&:attributes)
    assert_equal ids, identities
    assert_equal protected_rows, fingerprints(CurriculumUnit, UnitRelation, LineageGroup, VariableBank, LexicalEntry)
    assert_equal [4, 12, 24], [Lesson, ErrorFamily, Exercise].map(&:count)
    assert_equal [1], Lesson.distinct.pluck(:version_number)
    assert_equal [1], Exercise.distinct.pluck(:version_number)
    assert_equal [4], ErrorFamily.all.map { |e| e.strategy.dig("demonstration", "after_errors") }.uniq
    assert_equal [SOURCES.stamp("MATH", "M-CI-C01")], ImportBatch.order(:id).pluck(:manifest_sha256).uniq
    assert_equal 116, Exercise.all.sum { |e| e.probes.size }
    group = Exercise.includes(:lesson, :curriculum_unit).order(:code).to_a
    MekaV2::Resolver.call(group)
    assert_empty group.select(&:changed?).map(&:code)
    group.each do |ex|
      assert_equal ["draft", false, false], [ex.status, ex.training_allowed, ex.publication_allowed]
      assert_equal 3, ex.speech_specs.size
      assert ex.speech_specs.all? { |s| !s.fetch("media_available") && !s.fetch("transcript_visible") }
      assert_equal ex.template_payload["family"], MekaV2::VisualMaterial.board(ex)["family"]
    end
    ex = Exercise.find_by!(code: "M-CI-N05-FILETS")
    MekaV2::Editor.apply!(ex, { "reference_inputs" => { "left" => 4, "right" => 2, "item" => "mango" } })
    assert_includes ex.reload.payload.dig("steps", 0, "scene"), "À gauche, 4 mangues. À droite, 2 mangues."
    assert_equal 2, ex.version_number
    saved = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
    import_matching
    assert_equal saved, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
    assert_equal ids, identities
  end

  test "an altered receipt on replay cannot be substituted for the current release" do
    import_matching
    receipts = ImportBatch.where(manifest_sha256: SOURCES.stamp("MATH", "M-CI-C01")).order(:id).to_a
    assert_equal 4, receipts.size
    receipts.last.update!(autonomy_sha256: "0" * 64)
    snapshot = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    assert_match(/Empreinte/, assert_raises(RuntimeError) { import_matching }.message)
    assert_equal snapshot, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
  end

  test "an invalid seed blocks replay without replacing any draft" do
    import_matching
    last = Exercise.find_by!(code: "M-CI-P05-EQUALIZE2")
    last.update!(template_defaults: last.template_defaults.merge("reference_seed" => -1))
    before = fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
    error = assert_raises(RuntimeError) { import_matching }
    assert_includes error.message, last.code
    assert_equal before, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily, LineageGroup)
  end

  test "a missing receipt, foreign witness or local variable bank blocks the refresh" do
    import_matching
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
        assert_match message, assert_raises(RuntimeError) { import_matching }.message
        assert_equal before, fingerprints(Exercise, Lesson, ImportBatch, ErrorFamily)
        raise ActiveRecord::Rollback
      end
    end
  end

  test "an invalid pattern, amount or direction never changes the exercise" do
    import_matching
    { "N01-DUOS" => { "dots" => [[1, 0], [1, 0]] }, "N05-ECHELLE" => { "cards" => [1, 1, 2, 3] },
      "N05-MARCHE" => { "cards" => [1, 2, 3] }, "N05-FILETS" => { "right" => 11 },
      "N05-BANDE" => { "middle" => 10 }, "P01-FIND1" => { "before" => 2 },
      "P01-PICK1" => { "a" => 0 }, "P05-LONGER1" => { "top" => -1 } }.each do |code, changes|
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

end unless MekaV2ReviewScope::CALCULATION
