# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"
require_relative "../support/notebook_mapping"

class PupilGraphemesTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples
  include NotebookMapping

  UNITS = %w[R-CI-D10 R-CI-D11].freeze
  TEMPLATES = %w[vowel nasal].product(%w[unit word peer gap set pair]).map { |a| a.join("_") }

  setup do
    pilot_admin
    UNITS.each { |unit| MekaV2::Importer.new(subject: "READ", grade: "CI", lot: unit).run! }
  end

  test "all 48 mapped editions preserve the public material and support, grade only choices and demonstrate the active edition" do
    seen = Hash.new(0)
    roles = Hash.new(0)
    each_mapped_page(TEMPLATES, [["direct.decoding", nil]], 3, units: UNITS) do |card, seed, row|
      id = row["id"]
      seen[card.code] += 1
      assert_includes UNITS, row["unit"]
      row["views"].each { |v| roles[v["role"]] += 1 }
      scratch = row["views"].find { |v| v["role"] == "scratch" }
      study = open_page(card, seed)
      support = support_for(study)
      assert_equal :graphemes, support&.kind, id
      screen = MekaV2::Pupil::PublicScreen.new(support)
      page = screen.pupil(nil)
      assert_equal row["support"]["text"], support.task.support["text"], id
      assert_includes page.fetch("content"), row["support"]["text"]
      assert_empty support.options
      assert_select ".grapheme-page[data-decoding-stage='0']"
      assert_select "[data-tutor-bar][hidden]"
      assert_select "[data-speak], [data-stimulus], [data-adaptive-frame], [data-verdict], u, .decoding-focus, input[checked]", count: 0
      assert_equal !!scratch, support.workspace.present?, id
      if scratch
        assert_equal %w[document mark], scratch.fetch("scratchpad").values_at("component", "mode")
        assert_equal ["Mark"], scratch.fetch("gestures")
        assert_equal page["actions"].pluck("ref"), css_select("[name=support_action]").map { |a| a["value"] }
        assert_equal page["actions"].pluck("description"), page["available_tools"]
        assert_select ".reading-token[aria-pressed=false]", count: page["actions"].size
      else
        assert_empty page["actions"]
        assert_empty page["available_tools"]
        assert_select "[data-adaptive-action]", count: 0
      end
      if row["template"].end_with?("_gap")
        clue = row["parameters"].find { |p| p["id"] == "instruction_script" }.fetch("value").split(".").first
        assert_includes normal(css_select(".grapheme-page").sole), clue
        assert_includes page["content"], clue
        refute_match(/Écoute/, page["content"])
        assert_select ".grapheme-model", text: row["support"]["text"]
      end
      fields = row.fetch("fields")
      if fields.many?
        assert_equal css_select(".decoding-answers legend").map { |item| normal(item) }, page["fields"].pluck("label")
      end
      multi = fields.first["type"] == "selection_multiple"
      choices = multi ? row["support"]["text"].lines.last.split(" · ") : fields.flat_map { |field| field["options"] }
      labels = multi ? choices.map.with_index(1) { |value, i| "Case #{i} · #{value}" } : choices
      assert_equal choices, css_select(".pupil-choice-card").map { |el| normal(el) }, id
      assert_equal labels, page.fetch("fields").flat_map { |f| f.fetch("choices").pluck("label") }, id
      key = study.presented_exercise.payload.dig("correction", "controls").to_h { |c| c.values_at("field", "reference") }
      correct = fields.to_h do |field|
        name = field.fetch("id")
        positions = Array(key.fetch(name)).map { |value| field.fetch("options").index(value).to_s }
        [name, multi ? positions : positions.first]
      end
      assert_equal key, screen.decode(screen.form_event(correct, nil).fetch("fields"))
      first = fields.first.fetch("id")
      pool = fields.first.fetch("options").each_index.map(&:to_s)
      wrong = ((multi ? pool.combination(2).to_a : pool) - [correct.fetch(first)]).take(3)
      assert_equal 3, wrong.size
      hints = []
      wrong.each_with_index do |value, i|
        attempt = correct.merge(first => value)
        submit(study, attempt)
        assert_equal i + 1, study.errors_count, id
        next if i == 2

        hints << normal(css_select("[data-tutor-hint]").sole)
        assert_select "[data-tutor-bar][open] .message-retry", count: 1
        assert_select "[data-adaptive-frame], .decoding-focus, [data-verdict], u", count: 0
        assert_equal attempt.values.flatten, css_select("input[checked]").map { |el| el["value"] }
        assert_equal screen.form_event(attempt, nil)["fields"].values,
          screen.pupil(study.last_submission)["fields"].pluck("selection")
        assert_equal "PARTIEL", study.last_submission.verdict_deterministe if fields.many?
      end
      assert_not_equal hints.first, hints.last, id
      assert_equal "demonstration", study.phase, id
      assert_select "[data-adaptive-frame]", count: 3
      assert_select "[data-grading-form], [data-adaptive-action], [data-tutor-bar], [data-speak]", count: 0
      each_step = css_select(".notebook-explanation").map { |line| normal(line) }
      assert_equal study.last_submission.tutor_messages, each_step
      ctx = tutor_context(study)
      assert_equal each_step, ctx.fetch("visual_steps")
      assert_equal "demonstrate", ctx.fetch("expected_mode")
      assert_empty ctx.fetch("available_tools")
      assert_nil support_for(study).mark_instruction
      assert_empty ctx.fetch("allowed_answers")
      assert_final_choices(correct, fields, id)
      fresh = open_page(card, seed, "right")
      submit(fresh, correct)
      assert_equal "summary", fresh.phase, id
      assert_equal 0, fresh.errors_count
      assert_select "[data-grading-form], [data-adaptive-action], [data-tutor-bar]", count: 0
      assert_final_choices(correct, fields, id)
    end
    assert_equal [4] * 12, seen.values
    assert_equal UNITS.flat_map { |code| CurriculumUnit.find_by!(code: code).exercises.pluck(:code) }.sort, seen.keys.sort
    assert_equal({ "initial" => 48, "guide" => 40, "scratch" => 16 }, roles)
  end

  test "right and wrong marks never grade the word, and only visible marks can inform another hint" do
    card = card_for("vowel_word")
    [nil, 2, 0].each_with_index do |mark, i|
      study = open_page(card, nil, "mark-#{i}")
      gesture(study, mark) if mark
      assert_empty study.turns
      submit(study, { "word" => "0" })
      assert_equal "FAUX", study.last_submission.verdict_deterministe
      assert_equal 1, study.errors_count
      if mark
        assert_equal [mark.zero? ? "Soulignement · mot 1 « soupe »" : "Soulignement · mot 3 « seau »"],
          tutor_context(study)["observed_actions"]
      else
        refute tutor_context(study).key?("observed_actions")
      end
      submit(study, { "word" => "2" })
      assert_equal "summary", study.phase
      assert_equal 1, study.errors_count
      assert_select ".reading-token, [data-adaptive-action]", count: 0
    end

    study = open_page(card, nil, "supplement")
    submit(study, { "word" => "1" })
    gesture(study, 0)
    assert_select "#word_option_1[checked]"
    submit(study, { "word" => "1" })
    assert_equal "supplement", study.last_submission.phase
    assert_equal 1, study.errors_count
    assert_select "[data-tutor-hint]", text: /tu as souligné/
    gesture(study, 2)
    gesture(study, 0)
    assert_equal ["Soulignement · mot 3 « seau »"], support_for(study).gestures
    gesture(study, :undo)
    assert_select ".has-stroke", count: 2
    gesture(study, :reset)
    assert_empty support_for(study).gestures
    assert_select "#word_option_1[checked]"
    submit(study, { "word" => "1" })
    assert_equal 2, study.turns.size
    assert_equal 1, study.errors_count
    submit(study, { "word" => "3" })
    refute tutor_context(study).key?("observed_actions")
    assert_equal 2, study.errors_count
  end

  test "a retained underline informs the first hint without hiding the next reading strategy" do
    %w[vowel_word vowel_peer vowel_gap].each do |template|
      card = card_for(template)
      study = open_page(card)
      field = card.payload.dig("interaction", "fields").sole
      key = card.payload.dig("correction", "controls").sole.fetch("reference")
      wrong = field["options"].each_index.reject { |index| field["options"][index] == key }
      gesture(study, 1)
      marks = support_for(study).gestures
      hints = wrong.values_at(0, -1).map do |index|
        submit(study, { field["id"] => index.to_s })
        assert_equal marks, tutor_context(study).fetch("observed_actions")
        normal(css_select("[data-tutor-hint]").sole)
      end
      assert_equal 2, study.errors_count
      assert_match(/souligné|ton trait|ton indice/, hints.first)
      assert_not_equal hints.first, hints.last, template
      assert_equal support_for(study).notebook_page.hint({}, {}, retrying: true, marked: false), hints.last
    end
  end

  test "a pupil can correct either row while retaining choices and pencil strokes, including at threshold" do
    %w[vowel_pair nasal_pair].each do |template|
      study = open_page(card_for(template))
      gesture(study, 4) if template == "vowel_pair"
      submit(study, { "above" => "2" })
      assert_equal 0, study.errors_count
      assert_empty study.turns
      submit(study, { "above" => "2", "below" => "1" })
      assert_select "[data-tutor-hint]", text: /Garde le mot du haut/
      assert_equal "mixed_fields", tutor_context(study)["partial_type"]
      assert_select "#above_option_2[checked]"
      submit(study, { "above" => "0", "below" => "0" })
      assert_select "[data-tutor-hint]", text: /Garde le mot du bas/
      assert_select "#below_option_0[checked]"
      assert_equal ["incorrect", "correct"], tutor_context(study).fetch("field_verdicts").values
      assert_select ".has-stroke", count: template == "vowel_pair" ? 1 : 0
      submit(study, { "above" => "1", "below" => "0" })
      assert_equal "PARTIEL", study.last_submission.verdict_deterministe
      assert_equal "demonstration", study.phase
      assert_equal "demonstrate", tutor_context(study)["expected_mode"]
      assert_equal 3, study.errors_count
    end
  end

  test "multiple selections have stable references and permutations do not count twice" do
    study = open_page(card_for("nasal_set"))
    screen = MekaV2::Pupil::PublicScreen.new(support_for(study))
    [%w[c1o1 c1o1], %w[c1o2 c1o5]].each do |tokens|
      assert_raises(MekaV2::Pupil::StudyFlow::Stale) { screen.decode("c1" => tokens) }
    end
    [[], %w[0], %w[0 1 2], %w[0 0]].each do |items|
      submit(study, { "matches" => items })
      assert_equal 0, study.errors_count
      assert_empty study.turns
    end
    submit(study, { "matches" => %w[0 1] })
    submit(study, { "matches" => %w[1 0] })
    assert_equal 1, study.errors_count
    assert_equal 1, study.turns.size
    assert_select "input[checked]", count: 2
    submit(study, { "matches" => %w[2 1] })
    assert_equal "summary", study.phase
  end

  test "marks and their references cannot leak into the next edition or be invented on a direct page" do
    study = open_page(card_for("vowel_peer"))
    old = support_for(study).actions.first.fetch("ref")
    gesture(study, 0)
    support = support_for(study)
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.act!(old) }
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.act!(support.actions.first["ref"], values: ["injected"]) }
    %w[0 1 2].each { |i| submit(study, { "peer" => i }) }
    assert_equal "demonstration", study.phase
    assert_empty support_for(study).actions
    post advance_eleve_unit_path(@unit), params: { turn: study.turn_token }
    follow_redirect!
    assert_equal "exercise", study.reload.phase
    assert_equal 0, study.errors_count
    assert_empty study.observations
    assert_select "[data-adaptive-frame], .has-stroke, input[checked], [data-tutor-bar][open]", count: 0
    refute_includes normal(css_select(".grapheme-page").sole), "taupe"
    direct = open_page(card_for("nasal_peer"))
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support_for(direct).act!(old) }
  end

  test "another task with the same template name, an audio stimulus or a damaged row is not a printed pair" do
    card = card_for("vowel_pair")
    first = MekaV2::Pupil::Task.new(card)
    first.define_singleton_method(:clips) { [{ "stimulus_id" => "spoken" }] }
    refute MekaV2::Pupil::GraphemePage.compatible?(first)
    second = MekaV2::Pupil::Task.new(card)
    second.define_singleton_method(:fields) { [{ "id" => "pick", "type" => "selection_multiple", "options" => %w[clou trou radio noyau] }] }
    refute MekaV2::Pupil::GraphemePage.compatible?(second)
    second.define_singleton_method(:fields) { [{ "id" => "pick", "type" => "selection_multiple" }] }
    refute MekaV2::Pupil::GraphemePage.compatible?(second)
    third = MekaV2::Pupil::Task.new(card)
    other = third.support.merge("text" => third.support["text"].sub("soupe", "table"))
    third.define_singleton_method(:support) { other }
    refute MekaV2::Pupil::GraphemePage.compatible?(third)
  end

  test "an unseen word and reordered choices work without registration and eau stays whole" do
    card = card_for("vowel_unit").dup
    card.code = "R-CI-D10-E99"
    card.template_payload = card.template_payload.merge("reference_id" => card.code)
    card.payload = card.payload.deep_dup
    card.payload["code"] = card.code
    card.payload.dig("source", "support")["text"] = "GÂTEAU"
    card.payload.dig("interaction", "fields").first["options"] = %w[au eau ou é]
    card.payload.dig("correction", "controls").first["reference"] = "eau"
    card.revision = Meka::Exercise.digest(card.payload)
    card.save!
    study = open_page(card)
    assert_select ".grapheme-model", text: "GÂTEAU"
    assert_select ".decoding-focus, u, [data-adaptive-action]", count: 0
    %w[0 2 3].each { |i| submit(study, { "group" => i }) }
    assert_equal "demonstration", study.phase
    assert_select "[data-decoding-stage='2'] .grapheme-model u", text: "EAU"
    assert_select ".decoding-focus u", text: "eau"
    refute card.reload.training_allowed?
    assert_equal "blocked", ADAPTER.call(ADAPTER.request_for(card))["state"]
  end

  private

  def card_for(template)
    @cards ||= UNITS.flat_map { |u| CurriculumUnit.find_by!(code: u).exercises.to_a }.index_by { |e| e.template_payload["family"] }
    @cards.fetch(template)
  end

  def gesture(study, position)
    support = support_for(study)
    action = support.actions.fetch(support.controls.map(&:first).index(position))
    post gesture_eleve_unit_path(@unit), params: { turn: study.turn_token, support_action: action.fetch("ref") }
    follow_redirect!
    assert_response :success
    study.reload
  end

  def normal(el) = el.text.squish

  def support_for(study)
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    MekaV2::Pupil::AdaptiveSupport.for(task, study)
  end

  def tutor_context(study)
    support = support_for(study)
    facts = study.last_submission.attributes.symbolize_keys.merge(seuil_demonstration: 3)
    MekaV2::Pupil::PublicScreen.new(support).tutor_turn(facts, ADAPTER.request_for(support.task.exercise), []).fetch("app_context")
  end

  def assert_final_choices(correct, fields, id)
    sets = css_select("[data-decoding-stage='3'] .decoding-examples")
    assert_equal fields.size, sets.size, id
    sets.each_with_index do |examples, i|
      cards = examples.css(".decoding-tile")
      indices = cards.filter_map.with_index { |card, j| j.to_s if card["class"].include?("decoding-focus") }
      assert_equal Array(correct.fetch(fields[i]["id"])), indices, id
      assert_equal indices.length, examples.css("u").length, id
    end
  end

  def open_page(card, seed = nil, name = "test")
    reset!
    @unit = card.curriculum_unit
    child = pilot_family("graphemes-#{card.id}-#{seed || 'base'}-#{name}", [card])
    study = child.studies.sole
    study.update!(resolved_variant: MekaV2::Pupil::SealedVariant.new(card).resolve(seed)) if seed
    post eleve_connexion_path, params: { email: child.family.email, password: PASSWORD }
    post eleve_select_profile_path(child)
    get practice_eleve_unit_path(@unit)
    assert_response :success
    study
  end

  def submit(study, answer)
    post answer_eleve_unit_path(@unit), params: { turn: study.reload.turn_token, answer: answer }
    follow_redirect!
    assert_response :success
    study.reload
  end
end
