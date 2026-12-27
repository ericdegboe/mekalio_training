require "test_helper"

class MekaV2PrimaryTest < ActionDispatch::IntegrationTest
  test "the primary import is complete, idempotent and provides signed visual and PDF previews" do
    user = User.create!(name: "Relecture primaire", email: "primary@example.test", password: "local-primary-test")
    importer = MekaV2::Importer.new
    importer.run!
    totals = MekaV2::PrimaryCatalogue.verify!
    assert_equal [549, 549, 3294, 549], totals.values_at(:units, :lessons, :exercises, :receipts)
    assert_operator totals.fetch(:cross_grade_prerequisites), :>, 0
    assert_equal 239, totals.fetch(:bridges)
    assert_equal 18, totals.fetch(:matrix).size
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
end
