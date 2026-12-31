# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"

class SupportPilotsTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples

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
      assert_select ".aide-decisions", count: 0
      assert_select ".aide-panel", text: /0 \/ 3 erreurs/
      post path, params: { trace: trace, answer: { pick: %w[2 3] } }
      assert_response :success
      assert_select ".aide-answer", text: /ouvrir le sac → prendre le cahier · porter le seau → montrer la boîte/
      post path, params: { trace: css_select(".aide-decisions input[name=trace]").sole["value"],
        ref_decision: css_select("input[name=ref_decision]").sole["value"], choix: "s1" }
      assert_response :success
      assert_select ".aide-reading-line mark", count: 3
      trace = css_select("[data-grading-form] input[name=trace]").sole["value"]
      post path, params: { trace: trace, answer: { pick: %w[1 0] } }
      assert_response :success
      assert_select ".aide-panel h2", text: "Réussite"
      assert_select "[data-grading-form], [data-aide-demo]", count: 0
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
          assert_select "[data-aide-board]", count: 1
          assert_select "[data-grading-form]", count: 1
          assert_select ".aide-demo, .aide-decisions", count: 0
        end
        path = admin_support_pilot_path("P06")
        get path
        trace = css_select("input[name=trace]").first["value"]
        post admin_support_pilot_path("P11"), params: { trace: trace, answer: { total: "42" } }
        assert_response :unprocessable_entity
        post path, params: { trace: trace, answer: { join: "2" } }
        assert_response :success
        assert_select ".aide-decisions button", count: 3
        trace = css_select(".aide-decisions input[name=trace]").sole["value"]
        ref = css_select("input[name=ref_decision]").sole["value"]
        post path, params: { trace: trace, choix: "s2", ref_decision: "périmé" }
        assert_response :unprocessable_entity
        post path, params: { trace: trace, choix: "s2", ref_decision: ref }
        assert_response :success
        assert_select ".aide-letter.is-masked", count: 1
        assert_select "[data-aide-board]", text: /L\s*→/, count: 0
        assert_select "[data-grading-form] input[checked]", count: 0
      end
    end
  end

  test "pupil can use a real alternative, a duplicate gesture is inert and only answers count" do
    ex = pilot_exercise("P11")
    child = pilot_family("test", [ex])
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    study = child.studies.sole
    unit = ex.curriculum_unit
    get practice_eleve_unit_path(unit)
    assert_response :success
    assert_select "[data-aide-action]", count: 1
    post answer_eleve_unit_path(unit), params: { turn: study.turn_token, answer: { total: "54" } }
    follow_redirect!
    assert_select ".aide-pack", count: 5
    assert_select ".aide-loose i", count: 14
    ref = css_select("input[name=support_action]").first["value"]
    token = study.reload.turn_token
    assert_no_difference "Pupil::Turn.count" do
      2.times { post gesture_eleve_unit_path(unit), params: { turn: token, support_action: ref } }
    end
    assert_equal 1, study.reload.errors_count
    assert_equal 1, study.observations.grep(String).size
    3.times do
      post answer_eleve_unit_path(unit), params: { turn: study.reload.turn_token, answer: { total: "54" } }
      follow_redirect!
      assert_response :success
    end
    assert_select "[data-aide-frame]", count: 3
    assert_select ".aide-result", text: "64 bâtonnets"
    assert_select "[data-grading-form]", count: 0
    assert_equal 4, study.turns.count
    post advance_eleve_unit_path(unit), params: { turn: study.reload.turn_token }
    assert_equal 0, study.reload.errors_count
    assert_empty study.observations
    assert_equal 4, study.turns.count
    assert_nil study.last_submission
  end
end
