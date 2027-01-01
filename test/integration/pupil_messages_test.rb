# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"
require_relative "../support/notebook_mapping"

class PupilMessagesTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples
  include NotebookMapping

  test "every mapped opinion story uses the same page and its active edition without SFT" do
    pilot_admin
    MekaV2::Importer.new(subject: "CT", grade: "CE1", lot: UNITS.fetch("P29")).run!
    layouts = [%w[document.speech document.speech], %w[table.data table.cross]]
    each_mapped_page("opinion", layouts, 3) do |card, seed, row|
      study = open_story(card, seed)
      assert_equal row.dig("support", "rows"), study.presented_exercise.payload.dig("source", "support", "rows")
      check_story(study, row.dig("support", "title"))
    end
  end

  test "the choice of a message page ignores the artwork but requires two matching speakers" do
    pilot_admin
    MekaV2::Importer.new(subject: "CT", grade: "CE1", lot: UNITS.fetch("P29")).run!
    card = Exercise.find_by!(code: "CE1-CT-OPINIONC")
    study = pilot_family("story-layout", [card]).studies.sole
    task = MekaV2::Pupil::Task.new(card, study: study)
    table = task.support.deep_dup.merge("title" => "Au marché")
    task.define_singleton_method(:support) { table }
    page = MekaV2::Pupil::AdaptiveSupport.for(task, study).notebook_page
    assert_equal "Au marché", page.title
    assert_nil page.illustration
    table["rows"].last[1] = table["rows"].first[1]
    assert_nil MekaV2::Pupil::AdaptiveSupport.for(task, study)
  end

  test "a new token or view is not an attempt and a new mark only adds evidence" do
    pilot_admin
    MekaV2::Importer.new(subject: "CT", grade: "CE1", lot: UNITS.fetch("P29")).run!
    study = open_story(Exercise.find_by!(code: "CE1-CT-OPINIONA"))
    answer = { "event" => "0", "judgement" => "0", "owner" => "0" }
    submit_story(study, answer)
    first = study.last_submission
    assert_equal "PARTIEL", first.verdict_deterministe
    assert_select "[data-tutor-bar][open] [data-tutor-hint]", text: /deux fois le même message/
    submit_story(study, answer)
    assert_select "[data-tutor-bar][open] [data-tutor-notice]:not([hidden])", text: /déjà essayé/
    assert_select "[data-tutor-hint][hidden]", text: /deux fois le même message/
    assert_select ".pupil-notice, .message-retry", count: 0
    assert_equal 1, study.turns.count
    move_on_page(".message-switch")
    assert_select ".message-table"
    submit_story(study, answer)
    assert_equal 1, study.turns.count
    move_on_page("[data-message-position='1']")
    move_on_page(".message-switch")
    assert_select ".message-line.is-marked", text: /Afi/
    submit_story(study, answer)
    extra = study.last_submission
    assert_equal "supplement", extra.phase
    assert_equal ["Repère · Afi"], extra.gestures
    assert_empty first.reload.gestures
    assert_equal first.field_verdicts, extra.field_verdicts
    assert_equal first.verdict_deterministe, extra.verdict_deterministe
    assert_equal 1, extra.numero_erreur
    submit_story(study, answer)
    assert_equal 2, study.turns.count
    assert_equal 1, study.reload.errors_count
    submit_story(study, answer.merge("judgement" => "1", "owner" => "1"))
    assert_equal "summary", study.phase
    assert_select ".message-recap .message-bubble b", text: "Ce qui s’est passé"
    assert_select ".message-recap .message-bubble b", text: "L’avis de Moussa"
    assert_select ".message-recap button, [data-adaptive-action], .message-instruction, .is-marked", count: 0
    assert_select "[data-tutor-bar], .message-retry, [data-speak], [data-automatic=true]", count: 0
  end

  test "the fallback waits for a persistent obstacle and always lets the pupil return" do
    pilot_admin
    MekaV2::Importer.new(subject: "CT", grade: "CE1", lot: UNITS.fetch("P29")).run!
    study = open_story(Exercise.find_by!(code: "CE1-CT-OPINIONA"))
    answer = { "event" => "0", "judgement" => "0", "owner" => "0" }
    submit_story(study, answer)
    assert_select ".message-scene"
    submit_story(study, answer.merge("event" => "1"))
    assert_select ".message-table"
    assert_select "[data-tutor-bar][open] [data-tutor-hint]", text: /ligne/
    assert_select "[data-grading-form] input[checked]", count: 3
    move_on_page(".message-switch")
    assert_select ".message-scene"
    assert_equal 2, study.reload.errors_count
    assert_select "[data-grading-form] input[checked]", count: 3
    assert_select ".message-retry", count: 1
  end

  test "a signed workshop hint remains current until the pupil changes the observed action" do
    card = pilot_exercise("P29")
    post login_path, params: { email: pilot_admin.email, password: PASSWORD }
    with_pilot_release(card) do
      path = admin_support_pilot_path("P29")
      get path
      point_at(path, 1)
      post path, params: { trace: css_select("[data-grading-form] input[name=trace]").sole["value"],
        answer: { event: "0", judgement: "0", owner: "0" } }
      assert_select ".adaptive-decisions", count: 1
      assert_select "[data-adaptive-action]", count: 0
      post path, params: { trace: css_select(".adaptive-decisions input[name=trace]").sole["value"],
        decision_ref: css_select("input[name=decision_ref]").sole["value"], choice: "keep" }
      assert_response :success
      assert_select "[data-tutor-bar][open] [data-tutor-hint]:not([hidden])", count: 1
      hint = css_select("[data-tutor-hint]").sole.text
      assert_not_empty hint
      assert_select ".pupil-guidance, .adaptive-previous", count: 0
      assert_select ".adaptive-answer span", text: "Juste", count: 1
      assert_select ".adaptive-answer span", text: "À revoir", count: 2
      assert_select "[data-tutor-bar] .message-retry", count: 1
      assert_select ".pupil-exercise [data-verdict], .pupil-exercise [data-speak]", count: 0
      assert_select "[data-grading-form] input[checked]", count: 3
      point_at(path, 2)
      assert_select "[data-tutor-bar]:not([open]):not([hidden]) [data-tutor-hint]", text: hint
      assert_select ".message-retry, .pupil-guidance", count: 0
      point_at(path, 1)
      assert_select "[data-tutor-bar][open] [data-tutor-hint]", text: hint
      assert_select "#event_option_0[checked]"
      assert_select ".adaptive-panel", text: /1 \/ 3 erreurs/
    end
  end

  private

  def open_story(card, seed = nil)
    reset!
    child = pilot_family("messages-#{card.id}-#{seed || 'base'}", [card])
    child.update!(auto_read: true)
    study = child.studies.sole
    if seed
      edition = MekaV2::Pupil::SealedVariant.new(card).resolve(seed)
      assert_equal seed, edition.dig("template_defaults", "reference_seed")
      study.update!(resolved_variant: edition)
    end
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    get practice_eleve_unit_path(card.curriculum_unit)
    assert_response :success
    study
  end

  def submit_story(study, answer)
    post answer_eleve_unit_path(study.curriculum_unit), params: { turn: study.reload.turn_token, answer: answer }
    follow_redirect!
    assert_response :success
    study.reload
  end

  def move_on_page(selector)
    form = css_select(selector).sole.ancestors("form").first
    post form["action"], params: { turn: form.at_css("input[name=turn]")["value"],
      support_action: form.at_css("input[name=support_action]")["value"] }
    follow_redirect!
    assert_response :success
  end

  def check_table_switch(study, rows, answer)
    move_on_page(".message-switch")
    assert_equal rows, css_select(".message-table tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
    assert_equal answer.values, css_select("[data-grading-form] input[checked]").pluck("value")
    move_on_page(".message-switch")
    assert_select ".message-scene"
    assert_equal 1, study.reload.errors_count
  end

  def check_story(study, title)
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
    assert_select ".notebook-heading", text: title
    assert_select "[data-tutor-bar][hidden]:not([open])", count: 1
    assert_select ".message-line button[aria-pressed=false]", count: 2
    assert_select ".message-author img", count: 2
    assert_select ".adaptive-actions, .adaptive-result, .message-bubble strong, [data-adaptive-frame], .message-switch", count: 0
    assert_select ".pupil-choice-card input[type=radio][required]", count: 6
    assert_select "[data-grading-form] input[checked], [data-speak], [data-automatic=true]", count: 0
    assert_raises(MekaV2::Pupil::AdaptiveSupport::Unavailable) { support.opinion_messages }
    assert_equal support.actions.pluck("ref"), css_select("[data-adaptive-action] input[name=support_action]").pluck("value")
    public_screen = MekaV2::Pupil::PublicScreen.new(support)
    screen = public_screen.pupil(nil)
    assert_equal screen["fields"].pluck("label"), css_select("legend").map { |n| n.text.strip }
    assert_equal task.support["rows"], screen.dig("structured_table", "rows")
    assert_includes public_screen.problem_statement, css_select(".message-instruction").sole.text.strip
    expected = task.exercise.payload.dig("correction", "controls").to_h { |item| item.values_at("field", "reference") }
    right = task.fields.to_h { |f| [f["id"], f["options"].index(expected.fetch(f["id"])).to_s] }
    wrong = right.transform_values { |value| value == "0" ? "1" : "0" }
    [wrong, wrong.merge(right.slice("event")), right.merge("owner" => wrong["owner"])].each_with_index do |answer, i|
      submit_story(study, answer)
      assert_equal i + 1, study.errors_count
      assert_select "[data-speak], [data-automatic=true], [data-verdict]", count: 0
      assert_select "[data-adaptive-frame]", count: i == 2 ? 3 : 0
      next if i == 2

      assert_select ".message-scene"
      assert_select ".tutor-sheet + details[data-tutor-bar][open]:not([hidden]) summary", text: /Coup de pouce/, count: 1
      assert_select "[data-tutor-hint]:not([hidden])", text: study.last_submission.tutor_messages.join(" ")
      assert_select "main [data-tutor-bar], main [data-adaptive-hint], .pupil-notice", count: 0
      assert_select ".message-retry", count: 1
      assert_select ".message-bubble strong, .adaptive-result, .message-table", count: 0
      assert_equal answer.values, css_select("[data-grading-form] input[checked]").pluck("value")
      refute_includes response.body, "À revoir"
      refute_includes response.body, "impression personnelle"
      check_table_switch(study, task.support.fetch("rows"), answer) if i.zero?
    end
    assert_select "form[data-grading-form], [data-adaptive-action], .message-retry, [data-tutor-bar]", count: 0
    assert_equal "demonstration", study.phase
    assert_empty support.actions
    refute_match(/touche|souligner/i, public_screen.problem_statement)
    frames = css_select("[data-adaptive-frame]")
    %w[event judgement].each_with_index do |field, index|
      assert_equal expected[field], frames[index].at_css(".is-marked .message-bubble b").text
      assert_includes study.last_submission.tutor_messages[index], expected[field].downcase
    end
    owner = expected["owner"]
    assert_equal owner, frames.last.at_css(".show-author .message-author b").text
    assert_includes study.last_submission.tutor_messages.second, frames[1].at_css("mark").text
    assert_includes study.last_submission.tutor_messages.last, owner
    prefix = owner.start_with?("A") ? "d’" : "de "
    assert_select ".adaptive-result", text: "L’avis #{prefix}#{owner}"
    refute_match(/danse|Moussa|Afi|superbe/, response.body) if title == "Après la partie"
    post advance_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token }
    follow_redirect!
    assert_response :success
    assert_equal "exercise", study.reload.phase
    assert study.analogue?
    assert_equal 0, study.errors_count
    assert_empty study.observations
    assert_select "[data-grading-form]", count: 1
    assert_select "[data-adaptive-frame], .pupil-field-result, [data-grading-form] input[checked]", count: 0
  end

  def point_at(path, position)
    form = css_select("[data-message-position='#{position}']").sole.ancestors("form").first
    post path, params: { trace: form.at_css("input[name=trace]")["value"],
      support_action: form.at_css("input[name=support_action]")["value"] }
    assert_response :success
  end
end
