require "test_helper"
require "tempfile"
require_relative "../../support/pupil_voice_helpers"

class ComplexityImportTest < ActiveSupport::TestCase
  include PupilVoiceHelpers

  Import = MekaV2::ComplexityImport
  Rating = ExerciseComplexityRating

  test "a modified source or incomplete catalogue cannot import any ratings" do
    Tempfile.create do |file|
      file.binmode.write(Import::SOURCE.binread + " ")
      file.flush
      assert_raises(Import::Conflict) { Import.new(file.path) }
    end
    assert_raises(Import::Conflict) { Import.new.run!(apply: true) }
    assert_empty Rating.all
  end

  test "RC7 is revision bound, idempotent and independent of student permissions" do
    User.create!(name: "Test S", email: "test-s@example.test", password: "Test-Catalogue-S-2026")
    MekaV2::Importer.new.run!
    service = Import.new
    snapshot = -> { Exercise.order(:id).pluck(:id, :status, :training_allowed, :publication_allowed, :updated_at) }
    before = snapshot.call
    with_local_text_tts(true) do
      assert_equal 0, service.run![:stored]
      assert_equal 3222, service.run!(apply: true)[:inserted]
      ids = Rating.order(:id).pluck(:id, :updated_at)
      assert_equal 0, service.run!(apply: true)[:inserted]
      assert_equal ids, Rating.order(:id).pluck(:id, :updated_at)
      assert_equal before, snapshot.call
      assert_equal Import::COUNTS.except(nil), Rating.current.group(:s_level).count
      assert_equal Exercise.where(MekaV2::Pupil::Voice.blocked_sql).order(:id).ids,
        Exercise.where.not(id: Rating.select(:exercise_id)).order(:id).ids
      assert_equal 3, Rating.where(decision: "human_arbitration").count
      assert_equal 13, Rating.where(decision: "analogy_review").count

      blocked = Exercise.where(MekaV2::Pupil::Voice.blocked_sql).order(:id).ids
      assert_equal 72, blocked.size
      assert_equal 3222, service.run!(include_ipa: true)[:stored]
      audio = Exercise.find_by!(code: "R-CI-D05-E01")
      specs = audio.speech_specs.deep_dup
      specs.find { |s| s["stimulus_id"] }.fetch("stimulus_spec")["ipa"] = "/m/"
      original = audio.speech_specs
      audio.update_columns(speech_specs: specs)
      assert_raises(Import::Conflict) { service.run!(apply: true, include_ipa: true) }
      assert_equal 3222, Rating.count
      audio.update_columns(speech_specs: original)

      assert_equal 72, service.run!(apply: true, include_ipa: true)[:inserted]
      assert_equal 0, service.run!(apply: true, include_ipa: true)[:inserted]
      assert_equal 3294, service.run![:stored]
      theoretical = Rating.current.where(decision: Import::IPA_DECISION)
      assert_equal blocked, theoretical.order(:exercise_id).pluck(:exercise_id)
      assert_equal({ "S1" => 37, "S2" => 35 }, theoretical.group(:s_level).count)
      assert_equal [Import::IPA_SHA256], theoretical.distinct.pluck(:source_sha256)
      assert_equal blocked, Exercise.where(MekaV2::Pupil::Voice.blocked_sql).order(:id).ids
      assert_equal ids, Rating.where(source_sha256: Import::SHA256).order(:id).pluck(:id, :updated_at)
      assert_equal before, snapshot.call

      item = Exercise.find_by!(code: "M-CE1-C01-TROIS1")
      rating = Rating.current.find_by!(exercise: item)
      assert_equal "S1", rating.s_level
      assert_equal "A01", rating.references_used.fetch("review_id")
      item.update_columns(version_number: item.version_number + 1)
      refute Rating.current.exists?(rating.id)
      assert Rating.exists?(rating.id)
      assert_raises(Import::Conflict) { service.run!(apply: true) }
    end
  end
end
