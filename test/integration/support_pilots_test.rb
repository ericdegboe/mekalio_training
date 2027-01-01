# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"

class SupportPilotsTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples

  test "only an isolated replay may select a signed panel" do
    exercise = pilot_exercise("P44")
    study = Pupil::Study.new(curriculum_unit: exercise.curriculum_unit, exercise: exercise)
    task = MekaV2::Pupil::Task.new(exercise, study: study)
    assert_nil MekaV2::Pupil::AdaptiveSupport.for(task, study)

    replay = MekaV2::Pupil::Workshop.support_for(task, study)
    assert_instance_of MekaV2::Pupil::Workshop::Support, replay
    assert_equal :triangle, replay.kind
    exercise.revision = "0" * 64
    assert_nil MekaV2::Pupil::Workshop.support_for(task, study)
  end

  test "P18 workshop retains two checkbox values through the signed replay and the support choice" do
    ex = pilot_exercise("P18")
    post login_path, params: { email: pilot_admin.email, password: PASSWORD }
    with_pilot_release(ex) do
      path = admin_support_pilot_path("P18")
      get path
      assert_select 'input[type=checkbox][name="answer[pick][]"]', count: 4
      trace = css_select("[data-grading-form] input[name=trace]").sole["value"]
      post path, params: { trace: trace, answer: { pick: ["1"] } }
      assert_response :success
      assert_select ".adaptive-decisions", count: 0
      assert_select ".adaptive-panel", text: /0 \/ 3 erreurs/
      post path, params: { trace: trace, answer: { pick: %w[2 3] } }
      assert_response :success
      assert_select ".adaptive-answer", text: /ouvrir le sac → prendre le cahier · porter le seau → montrer la boîte/
      post path, params: { trace: css_select(".adaptive-decisions input[name=trace]").sole["value"],
        decision_ref: css_select("input[name=decision_ref]").sole["value"], choice: "s1" }
      assert_response :success
      assert_select ".adaptive-reading-line mark", count: 3
      trace = css_select("[data-grading-form] input[name=trace]").sole["value"]
      post path, params: { trace: trace, answer: { pick: %w[1 0] } }
      assert_response :success
      assert_select ".adaptive-panel h2", text: "Réussite"
      assert_select "[data-grading-form], [data-adaptive-demo]", count: 0
    end
  end

  test "admin workshop uses authorized revisions only and does not create studies" do
    get admin_support_pilot_path
    assert_redirected_to login_path
    viewer = User.create!(email: "viewer@example.test", password: PASSWORD, name: "Relecture", role: "reviewer")
    post login_path, params: { email: viewer.email, password: PASSWORD }
    get admin_support_pilot_path
    assert_response :forbidden
    reset!
    post login_path, params: { email: pilot_admin.email, password: PASSWORD }
    get admin_support_pilot_path("P12")
    assert_response :not_found
    cards = UNITS.keys.map { |id| pilot_exercise(id) }
    get admin_support_pilot_path("P06")
    assert_response :unprocessable_entity
    with_pilot_release(*cards) do
      assert_no_difference ["Pupil::Study.count", "Pupil::Turn.count", "Pupil::Profile.count"] do
        UNITS.each_key do |id|
          get admin_support_pilot_path(id)
          assert_response :success
          assert_select "[data-adaptive-board]", count: 1
          assert_select "[data-grading-form]", count: 1
          assert_select ".adaptive-demo, .adaptive-decisions", count: 0
        end
        path = admin_support_pilot_path("P06")
        get path
        trace = css_select("input[name=trace]").first["value"]
        post admin_support_pilot_path("P11"), params: { trace: trace, answer: { total: "42" } }
        assert_response :unprocessable_entity
        post path, params: { trace: trace, answer: { join: "2" } }
        assert_response :success
        assert_select ".adaptive-decisions button", count: 3
        trace = css_select(".adaptive-decisions input[name=trace]").sole["value"]
        ref = css_select("input[name=decision_ref]").sole["value"]
        post path, params: { trace: trace, choice: "s2", decision_ref: "périmé" }
        assert_response :unprocessable_entity
        post path, params: { trace: trace, choice: "s2", decision_ref: ref }
        assert_response :success
        assert_select ".adaptive-letter.is-masked", count: 1
        assert_select "[data-adaptive-board]", text: /L\s*→/, count: 0
        assert_select "[data-grading-form] input[checked]", count: 0
      end
    end
  end

  test "pupil can use a real alternative, a duplicate gesture is inert and only answers count" do
    pilot_admin
    MekaV2::Importer.new(subject: "MATH", grade: "CP2", lot: UNITS.fetch("P11")).run!
    ex = Exercise.find_by!(code: MekaV2::Pupil::Workshop::PILOTS.fetch("P11").first)
    child = pilot_family("test", [ex])
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    study = child.studies.sole
    unit = ex.curriculum_unit
    task = MekaV2::Pupil::Task.new(ex, study: study)
    assert_nil MekaV2::Pupil::Workshop.support_for(task, study)
    refute_respond_to MekaV2::Pupil::AdaptiveSupport.for(task, study), :compass_steps
    get practice_eleve_unit_path(unit)
    assert_response :success
    assert_select "[data-adaptive-action]", count: 1
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { total: "54" } }
    follow_redirect!
    assert_select "[data-draft-line]", count: 4
    assert_select "[data-tutor-hint]", text: /écrire ton calcul/
    ref = css_select("input[name=support_action]").first["value"]
    post gesture_eleve_unit_path(unit), params: { turn: study.reload.turn_token, support_action: ref }
    follow_redirect!
    assert_select ".adaptive-pack", count: 5
    assert_select ".adaptive-loose i", count: 14
    ref = css_select("form:has(button.stick-target) input[name=support_action]").first["value"]
    token = study.reload.turn_token
    assert_no_difference "Pupil::Turn.count" do
      2.times { post gesture_eleve_unit_path(unit), params: { turn: token, support_action: ref } }
    end
    assert_equal 1, study.reload.errors_count
    assert_equal 1, study.observations.grep(String).size
    %w[50 53 55].each do |number|
      post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: { total: number } }
      follow_redirect!
      assert_response :success
    end
    assert_select "[data-adaptive-frame]", count: 3
    assert_select ".adaptive-result", text: "64 bâtonnets"
    assert_select "[data-grading-form]", count: 0
    assert_equal 4, study.turns.count
    post advance_eleve_unit_path(unit), params: { turn: study.reload.turn_token }
    assert_equal 0, study.reload.errors_count
    assert_empty study.observations
    assert_equal 4, study.turns.count
    assert_nil study.last_submission
  end
end
