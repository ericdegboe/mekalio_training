require "test_helper"
require_relative "../support/pupil_voice_helpers"

class MekaV2PrimaryTest < ActionDispatch::IntegrationTest
  include PupilVoiceHelpers

  test "the primary import is complete, idempotent and provides signed visual and PDF previews" do
    user = User.create!(name: "Relecture primaire", email: "primary@example.test", password: "local-primary-test")
    importer = MekaV2::Importer.new
    importer.run!
    totals = MekaV2::PrimaryCatalogue.verify!
    assert_equal [549, 549, 3294, 549], totals.values_at(:units, :lessons, :exercises, :receipts)
    assert_operator totals.fetch(:cross_grade_prerequisites), :>, 0
    assert_equal 239, totals.fetch(:bridges)
    assert_equal 18, totals.fetch(:matrix).size
    assert_pupil_listening_catalogue
    receipts = ImportBatch.order(:id).pluck(:id, :updated_at)
    importer.run!
    assert_equal receipts, ImportBatch.order(:id).pluck(:id, :updated_at)

    post login_path, params: { email: user.email, password: "local-primary-test" }
    %w[M-CP2-N01 M-CE1-C01 M-CE2-C01 M-CM1-C01 M-CM2-C01 CT-CP2-A01 CT-CE1-A01 CT-CE2-A01 CT-CM1-A01 CT-CM2-A01].each do |code|
      unit = CurriculumUnit.find_by!(code: code)
      exercise = unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).first
      get admin_record_path("exercises", exercise)
      assert_response :success
      assert_select ".resolved-task iframe[sandbox='allow-scripts']", 1
      assert_select ".private-answer:not([open])"
      assert_select ".review-grid .source-panel img", 1

      get admin_sealed_reader_path(unit)
      assert_response :success
      assert_includes response.headers.fetch("Content-Security-Policy"), "sandbox allow-scripts"
      assert_includes response.body, "meka-reader-size"
      signed = MekaV2::Sources.json(MekaV2::Sources.units(unit.subject, unit.grade_level.code).join(unit.code, "review.json"))
      assert signed.fetch("tasks").any? { |task| task.fetch("exercise_id") == exercise.code }
    end

    %w[R-CP2-F04 R-CE1-C01 R-CE2-C01 R-CM1-C01 R-CM2-D01].each do |code|
      unit = CurriculumUnit.find_by!(code: code)
      lesson = unit.lessons.sole
      exercise = unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).first
      get admin_record_path("units", unit)
      assert_response :success
      assert_select ".source-panel img", 1
      source = MekaV2::ReviewSources.index.pages(unit, lessons: [lesson], exercise: exercise).first
      assert MekaV2::ReviewSources.index.authorized_document(*source.values_at(:sha, :page))
      if (path = MekaV2::SealedReader.reading_svg(exercise))
        get admin_sealed_drawing_path(exercise)
        assert_response :success
        assert_equal "image/svg+xml", response.media_type
        assert_equal MekaV2::Sources.sha(path), Digest::SHA256.hexdigest(response.body)
      end
    end

    hold = CurriculumUnit.find_by!(code: "R-CP2-F04")
    assert_equal "hold", hold.channel_policy.dig("human_observation", "if_unchecked")
    assert_equal false, hold.channel_policy.fetch("screen_success_counts_towards_oral_mastery")
    get admin_record_path("units", hold)
    assert_select ".badge", "Hold strict"
    assert_select ".badge", "Préparation orale"
    assert_select ".badge", "☆ Facultatif"
    get admin_record_path("exercises", hold.exercises.first)
    assert_select ".resolved-task img.hold-face"
    assert_select ".resolved-task .task-field", count: 0
    get admin_sealed_unit_drawing_path(hold, "hold")
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
    assert_includes response.body.b, "Aucune suite à lire".b
  end

  private

  def assert_pupil_listening_catalogue
    voice = MekaV2::Pupil::Voice
    programme = MekaV2::Pupil::Programme
    exercises = Exercise.where(role: "LEARNING")
    readings = exercises.where(curriculum_unit_id: CurriculumUnit.where(code: TEXT_UNITS + PHONEME_UNITS))
      .includes(curriculum_unit: :grade_level).to_a
    assert_equal 144, readings.size
    strict = with_local_text_tts(false) do
      assert_equal readings.map(&:id).sort, exercises.where(voice.blocked_sql).order(:id).ids
      assert readings.all? { |exercise| voice.clips(exercise).empty? }
      programme.units.pluck(:code)
    end
    assert_equal 524, strict.size
    assert_empty strict & (TEXT_UNITS + PHONEME_UNITS)

    with_local_text_tts(true) do
      local = programme.units.pluck(:code)
      assert_equal 536, local.size
      assert_equal (strict + TEXT_UNITS).sort, local.sort
      assert_empty local & (PHONEME_UNITS + %w[R-CP2-F04])
      phonemes, texts = readings.partition { |e| PHONEME_UNITS.include?(e.curriculum_unit.code) }
      assert_equal 72, phonemes.size
      assert_equal phonemes.map(&:id).sort, exercises.where(voice.blocked_sql).order(:id).ids
      assert phonemes.all? { |exercise| voice.clips(exercise).empty? }
      assert_equal 299, texts.sum { |exercise| voice.clips(exercise).size }
      texts.each { |exercise| assert_public_listening_text(exercise) }
    end
    with_local_text_tts(false) { assert_equal strict.sort, programme.units.order(:code).pluck(:code) }
  end

  def assert_public_listening_text(exercise)
    task = MekaV2::Pupil::Task.new(exercise)
    refute task.audio_blocked?, exercise.code
    exercise.payload.fetch("steps").each do |step|
      assert_equal step.fetch("prompt"), task.visible_text(step.fetch("prompt")), exercise.code
      Array(step.dig("data", "parameters")).each do |param|
        next unless param.fetch("id").start_with?("instruction_script")

        assert_equal param.fetch("value"), task.visible_text(param.fetch("value")), exercise.code
      end
    end
    task.fields.each do |field|
      assert_equal field["label"], task.visible_text(field["label"]), exercise.code
      options = field.fetch("options")
      # These two recordings name verse numbers. Only their ranks are
      # visible, and selecting a rank must still submit the original choice.
      ranks = case exercise.code
      when "R-CE2-C07-E03" then ["Vers 1 et 3", "Vers 2 et 4", "Vers 3 et 4", "Vers 1 et 2"]
      when "R-CE2-C07-E04" then ["Vers 3 et 4", "Vers 2 et 3", "Vers 1 et 4", "Vers 1 et 2"]
      end
      if ranks
        assert_equal ["Choix 1", "Choix 2", "Choix 3", "Choix 4"], options
        options.each_with_index do |choice, index|
          assert_equal choice, task.decode(field["id"] => index.to_s).fetch(field["id"])
        end
      end
      assert_equal ranks || options, options.each_index.map { |index| task.option_label(field, index) }, exercise.code
    end
    study = Pupil::Study.new(curriculum_unit: exercise.curriculum_unit, exercise: exercise)
    context = MekaV2::Pupil::TurnContext.new(study, task, theme: "light").call(
      answer: nil, result: {}, repere: nil, mode: :guide, threshold: 3)
    assert_includes context[:outils_disponibles], "Écouter"
    demo = MekaV2::Tutor.new.call(exercise: exercise, field: task.fields.first["id"],
      mode: :demonstration, numero_erreur: 3)
    assert_not_empty demo, exercise.code
    assert_equal demo, demo.map { |step| task.visible_text(step) }, exercise.code
    task.clips.each do |spec|
      refute_includes context[:visible_context], MekaV2::Pupil::Voice.transcript(spec), exercise.code
    end
  end
end
