# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"
require_relative "../support/notebook_mapping"

class PupilCalculationsTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples
  include NotebookMapping

  test "every mapped carry sum uses its own scene, sticks and three demonstration steps" do
    current_card
    layouts = [%w[direct.data paper.grid], %w[tokens.bundles tokens.bundles]]
    each_mapped_page("carry_sum", layouts, 4) do |card, seed, row|
      a, b = row.dig("support", "rows", 0)
      study = open_page(card, seed)
      assert_select ".notebook-heading", text: "Trouve le total."
      assert_select ".calculation-value", text: /bâtonnets/
      assert_select ".calculation-story", text: row.fetch("scene")
      assert_select "[data-draft-line]", count: 4
      assert_select "[data-number-entry][required]", count: 1
      assert_select ".calculation-switch", text: /Bâtonnets/
      assert_select "[data-tutor-bar][hidden]"
      assert_select ".adaptive-result, [data-speak], .adaptive-pack", count: 0
      move_on_page(".calculation-switch", ["#{a}", "+#{b}", "=", ""])
      assert_select ".adaptive-pack", count: a / 10 + b / 10
      assert_select ".adaptive-loose i", count: a % 10 + b % 10
      move_on_page("button.stick-target")
      assert_select ".stick-target i", count: 10
      assert_select ".stick-rows > .adaptive-loose", count: (a + b) % 10 == 0 ? 0 : 1
      move_on_page("button.stick-target")
      assert_select ".adaptive-pack.is-new", count: 1
      assert_select ".adaptive-loose i", count: (a + b) % 10
      move_on_page(".calculation-switch")
      assert_equal [a.to_s, "+#{b}", "=", ""], css_select("[data-draft-line]").map { |input| input["value"] }
      assert_equal 0, study.reload.errors_count
      assert_empty study.turns
      %w[1 2 3 4].each_with_index do |value, index|
        send_number(study, value)
        assert_equal index + 1, study.errors_count
        assert_select "[data-adaptive-frame]", count: index == 3 ? 3 : 0
      end
      assert_equal "demonstration", study.phase
      assert_select "[data-adaptive-frame] .stick-rows > .adaptive-loose", count: (a + b) % 10 == 0 ? 0 : 1
      assert_select "[data-tutor-bar], [data-grading-form], [data-adaptive-action], [data-number-pad]", count: 0
      assert_select ".adaptive-result", text: "#{a + b} bâtonnets"
      assert_select ".notebook-explanation", text: /aucun bâtonnet seul/ if (a + b) % 10 == 0
      assert_select ".notebook-explanation", text: /il reste un bâtonnet seul/ if (a + b) % 10 == 1
      assert_equal 3, study.last_submission.tutor_messages.size
      assert_equal study.last_submission.tutor_messages, css_select(".notebook-explanation").map(&:text)
    end
  end

  test "an unseen carry sum keeps the draft, grouping, answer unit and demo without a reader board" do
    card = current_card.dup
    card.code = "M-CP2-C02-SOMME9"
    card.provenance = card.provenance.except("sealed_reader_route")
    card.template_payload = card.template_payload.merge("reference_id" => card.code)
    card.payload = card.payload.deep_dup
    card.payload["code"] = card.code
    card.payload["steps"].first.merge!("scene" => "Bintou a 26 mangues. Son oncle lui donne 17 mangues.",
      "prompt" => "Combien de mangues a-t-elle en tout ?")
    card.payload.dig("source", "support").merge!("rows" => [[26, 17]], "title" => "Les mangues réunies")
    card.payload.dig("interaction", "fields").first["unit"] = "mangues"
    card.payload.dig("correction", "controls").first.merge!("reference" => 43, "formula" => { "constant" => 43 })
    card.revision = Meka::Exercise.digest(card.payload)
    card.save!
    assert_nil MekaV2::SealedReader.exercise_route(card)

    study = open_page(card)
    assert_select ".notebook-heading", text: "Trouve le total."
    assert_select ".calculation-story", text: /Bintou.*mangues/
    assert_select ".calculation-value", text: /mangues/
    draft = ["26+17=33", "", "", ""]
    send_number(study, "33", draft)
    assert_select "[data-tutor-hint]", text: /nouveau paquet de dix/
    move_on_page(".calculation-switch")
    assert_select ".adaptive-loose i", count: 13
    2.times { move_on_page("button.stick-target") }
    assert_select ".adaptive-pack", count: 4
    assert_select ".adaptive-loose i", count: 3
    move_on_page(".calculation-history[aria-label='Annuler']")
    assert_select ".stick-target i", count: 10
    move_on_page("button.stick-target")
    move_on_page(".calculation-history[aria-label='Recommencer']")
    assert_select ".adaptive-loose i", count: 13
    move_on_page(".calculation-switch")
    assert_equal draft, css_select("[data-draft-line]").map { |input| input["value"] }
    assert_equal 1, study.reload.errors_count
    assert_equal 1, study.turns.count
    send_number(study, "43")
    assert_select ".bundle-total", text: "26 + 17 = 43 mangues"

    study = open_page(card, nil, "demo")
    %w[9 10 11 12].each { |value| send_number(study, value) }
    assert_select "[data-adaptive-frame]", count: 3
    assert_select ".adaptive-result", text: "43 mangues"
    assert_match(/43 mangues en tout/, study.last_submission.tutor_messages.last)
  end

  test "a different task in the same unit and a malformed carry model never get the bundle page" do
    card = current_card
    other = card.curriculum_unit.exercises.find_by!(code: "M-CP2-C02-LIEN1")
    study = pilot_family("two-fields", [other]).studies.sole
    support = MekaV2::Pupil::AdaptiveSupport.for(MekaV2::Pupil::Task.new(other, study: study), study)
    assert_equal :math_sheet, support.kind
    assert_not support.alternatives.key?(:split)

    study = pilot_family("no-carry", [card]).studies.sole
    task = MekaV2::Pupil::Task.new(card, study: study)
    table = task.support.merge("rows" => [[21, 12]])
    task.define_singleton_method(:support) { table }
    assert_nil MekaV2::Pupil::AdaptiveSupport.for(task, study)
  end

  test "P11 distinguishes a missing ten from an extra ten and follows the child's split addition" do
    study = open_page(current_card)
    send_number(study, "54", ["40+10=50", "8+6=14", "50+14=54", ""])
    assert_select "[data-tutor-hint]", text: "Peux-tu vérifier 50 + 14 ?"
    send_number(study, "74", ["48+16=74", "", "", ""])
    assert_select "[data-tutor-hint]", text: "Recompte les dizaines. Combien en trouves-tu en tout ?"
    send_number(study, "32", ["48-16=32", "", "", ""])
    assert_select "[data-tutor-hint]", text: /bâtonnets.*augmente ou diminue/
    assert_equal 3, study.errors_count
  end

  test "a missing ten does not override progress and a fresh draft does not spend another attempt" do
    study = open_page(current_card)
    old = study.turn_token
    post gesture_eleve_unit_path(study.curriculum_unit), params: { turn: old, position: 0 }
    assert_empty study.reload.observations
    post answer_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token, answer: { total: "64" }, draft: ["hello"] }
    assert_empty study.reload.turns
    assert_equal old, study.turn_token
    send_number(study, "54")
    assert_select "[data-tutor-hint]", text: /montrer comment/
    send_number(study, "054")
    assert_equal 1, study.turns.count
    send_number(study, "54", ["48+16=54", "", "", ""])
    assert_equal "supplement", study.last_submission.phase
    assert_select "[data-tutor-hint]", text: /paquet de dix/
    send_number(study, "54", ["48", "+16", "=", "54"])
    assert_equal 3, study.turns.count
    send_number(study, "54", ["48+10=58", "58+6=54", "", ""])
    assert_equal 3, study.turns.count
    assert_equal 1, study.errors_count
    assert_select "[data-tutor-notice]", text: /brouillon est gardé/
    assert_select "[data-draft-line='1'][value='58+6=54']"
    send_number(study, "63", ["48+10=58", "58+6=63", "", ""])
    assert_select "[data-tutor-hint]", text: /Tu as bien ajouté 10.*58 \+ 6/
    assert_select "[data-draft-line]", count: 4
    assert_equal 2, study.errors_count
    send_number(study, "63", ["48", "+16", "", ""])
    assert_equal "supplement", study.last_submission.phase
    send_number(study, "64")
    assert_equal "summary", study.phase
    assert_equal 2, study.errors_count
    assert_select ".bundle-total", text: /48 \+ 16 = 64/
    assert_select "[data-number-pad], [data-tutor-bar]", count: 0
  end

  test "the two place columns and the sticks reuse the same draft on every edition" do
    current_card
    layouts = [%w[direct.data paper.grid], %w[tokens.bundles tokens.bundles]]
    each_mapped_page("carry_sum", layouts, 4) do |card, seed, row|
      study = open_page(card, seed, "columns")
      assert_select ".calculation-ranks", count: 0
      a, b = row.dig("support", "rows", 0)
      draft = [a.to_s, "+#{b}", "", ""]
      send_number(study, "1", draft)
      move_on_page(".calculation-board .message-switch", draft)
      assert_select ".calculation-ranks abbr", count: 2
      assert_select "input[data-draft-line='1'][value=?]", "+#{b}"
      move_on_page(".calculation-switch", draft)
      move_on_page("button.stick-target")
      move_on_page(".calculation-board .message-switch")
      assert_select ".calculation-ranks"
      assert_select "input[data-draft-line='0'][value=?]", a.to_s
      assert_equal 1, study.reload.errors_count
      send_number(study, (a + b).to_s, draft)
      assert_equal "summary", study.phase
    end
  end

  test "a material switch depends on the obstacle at the same rank" do
    card = current_card
    study = open_page(card)
    send_number(study, "54")
    send_number(study, "60")
    assert_select ".calculation-paper"
    assert_equal 2, study.errors_count
    study = open_page(card, nil, "stuck")
    send_number(study, "54")
    send_number(study, "50")
    assert_select ".stick-groups"
    assert_select "[data-number-entry][value='50']"
    assert_equal 2, study.errors_count
    move_on_page(".calculation-switch")
    assert_select ".calculation-paper"
    assert_equal 2, study.reload.errors_count
  end

  test "the signed workshop replays the calculation before the choice and never grades it" do
    card = pilot_exercise("P11")
    post login_path, params: { email: pilot_admin.email, password: PASSWORD }
    path = admin_support_pilot_path("P11")
    with_pilot_release(card) do
      get path
      trace = css_select("[data-grading-form] input[name=trace]").sole["value"]
      draft = ["48+10=58", "58+6=63", "", ""]
      post path, params: { trace: trace, answer: { total: "63" }, draft: draft }
      assert_response :success
      assert_select ".adaptive-observations", text: /48\+10=58.*58\+6=63/m
      post path, params: { trace: css_select(".adaptive-decisions input[name=trace]").sole["value"],
        decision_ref: css_select("input[name=decision_ref]").sole["value"], choice: "keep" }
      assert_response :success
      assert_select "[data-tutor-hint]", text: /58 \+ 6/
      trace = css_select("[data-grading-form] input[name=trace]").sole["value"]
      post path, params: { trace: trace, answer: { total: "64" }, draft: draft }
      assert_response :success
      assert_select ".adaptive-panel h2", text: "Réussite"
      assert_select ".bundle-total", text: /64 bâtonnets/
    end
  end

  private

  def current_card
    pilot_admin
    MekaV2::Importer.new(subject: "MATH", grade: "CP2", lot: UNITS.fetch("P11")).run!
    Exercise.find_by!(code: "M-CP2-C02-SOMME1")
  end

  def open_page(card, seed = nil, name = "page")
    reset!
    child = pilot_family("calculation-#{card.id}-#{name}-#{seed || 'base'}", [card])
    child.update!(grade: "CP2", auto_read: true)
    study = child.studies.sole
    study.update!(resolved_variant: MekaV2::Pupil::SealedVariant.new(card).resolve(seed)) if seed
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    get practice_eleve_unit_path(card.curriculum_unit)
    assert_response :success
    study
  end

  def send_number(study, number, draft = nil)
    post answer_eleve_unit_path(study.curriculum_unit),
      params: { turn: study.reload.turn_token, answer: { total: number }, draft: draft }.compact
    follow_redirect!
    assert_response :success
    study.reload
  end

  def move_on_page(selector, draft = nil)
    form = css_select(selector).sole.ancestors("form").first
    post form["action"], params: { turn: form.at_css("input[name=turn]")["value"],
      support_action: form.at_css("input[name=support_action]")["value"], draft: draft }.compact
    follow_redirect!
    assert_response :success
  end
end
