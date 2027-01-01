# frozen_string_literal: true

require "test_helper"
require_relative "../support/adaptive_support_examples"
require_relative "../support/notebook_mapping"

class PupilDecodingTest < ActionDispatch::IntegrationTest
  include AdaptiveSupportExamples
  include NotebookMapping

  TEMPLATES = %w[assemble_cv start_cv word_cv many_cv end_cv pair_cv].freeze
  UNIT = "R-CI-D06"

  setup do
    pilot_admin
    MekaV2::Importer.new(subject: "READ", grade: "CI", lot: UNIT).run!
    @unit = CurriculumUnit.find_by!(code: UNIT)
  end

  test "the 24 mapped versions keep the printed text, choices and exact three-step demonstration" do
    covered = Hash.new(0)
    each_mapped_page(TEMPLATES, [["direct.decoding", nil]], 3) do |card, seed, row|
      assert_equal UNIT, row["unit"]
      covered[card.code] += 1
      study = open_page(card, seed)
      task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
      support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
      assert_equal :decoding, support&.kind, row["id"]
      screen = MekaV2::Pupil::PublicScreen.new(support)
      public_page = screen.pupil(nil)
      assert_equal row["support"]["text"], task.support["text"]
      assert_includes public_page["content"], row["support"]["text"]
      assert_empty public_page["actions"]
      assert_empty public_page["available_tools"]
      assert_empty support.options
      assert_select ".decoding-material[data-decoding-stage='0']"
      assert_select "[data-adaptive-action], [data-speak], [data-adaptive-frame], .decoding-focus, .decoding-join, input[checked]", count: 0
      assert_select "[data-tutor-bar][hidden]"
      lines = row.dig("support", "text").lines.map(&:strip)
      expected = row.fetch("fields")
      actual = css_select(".decoding-arrow, .decoding-word").map { |el| el.text.gsub(/\s/, "") }
      assert_equal lines.reject { |line| line.include?("·") }.map { |line| line.gsub(/[\s→]/, "") }, actual
      tiles = lines.last.split(" · ") if lines.last.include?("·")
      choices = tiles || expected.flat_map { |field| field.fetch("options") }
      assert_equal choices, css_select(".decoding-answers .pupil-choice-card").map { |label| label.text.strip }
      labels = tiles ? tiles.map.with_index(1) { |tile, i| "Case #{i} · #{tile}" } : choices
      assert_equal labels, public_page["fields"].flat_map { |f| f["choices"].pluck("label") }
      correct = task.exercise.payload.dig("correction", "controls").to_h { |c| c.values_at("field", "reference") }
      indices = task.fields.to_h do |field|
        id = field.fetch("id")
        values = Array(correct.fetch(id)).map { |v| field.fetch("options").index(v).to_s }
        [id, tiles ? values : values.first]
      end
      assert_equal correct, screen.decode(screen.form_event(indices, nil).fetch("fields"))
      first = task.fields.first
      candidates = first.fetch("options").each_index.map(&:to_s)
      errors = tiles ? candidates.combination(indices.values.first.size).to_a : candidates
      errors = errors.reject { |value| value == indices.values.first }.first(3)
      assert_equal 3, errors.length
      hints = []
      errors.each_with_index do |value, i|
        attempt = indices.merge(first.fetch("id") => value)
        submit(study, attempt)
        assert_equal i + 1, study.errors_count
        if i < 2
          hints << css_select("[data-tutor-hint]").sole.text
          assert_select "[data-tutor-bar][open] .message-retry", count: 1
          assert_select ".decoding-focus, [data-adaptive-frame], [data-verdict]", count: 0
          assert_equal attempt.values.flatten, css_select("input[checked]").map { |e| e["value"] }
          assert_equal screen.form_event(attempt, nil)["fields"].values,
            screen.pupil(study.last_submission)["fields"].pluck("selection")
        end
      end
      assert_not_equal hints.first, hints.last, row["id"]
      assert_equal "demonstration", study.phase
      assert_select "[data-adaptive-frame]", count: 3
      assert_select "[data-grading-form], [data-adaptive-action], [data-tutor-bar], [data-speak]", count: 0
      explanations = css_select(".notebook-explanation").map { |line| line.text.tr("\u00a0", " ") }
      assert_equal study.last_submission.tutor_messages, explanations
      assert_equal 3, explanations.length
      facts = study.last_submission.attributes.symbolize_keys.merge(seuil_demonstration: row.dig("demo", "threshold"))
      context = screen.tutor_turn(facts, ADAPTER.request_for(task.exercise), []).fetch("app_context")
      assert_equal "demonstrate", context.fetch("expected_mode")
      assert_equal explanations, context.fetch("visual_steps")
      assert_empty context.fetch("allowed_answers")
      assert_empty context.fetch("available_tools")
      if expected.size == 2
        assert_equal correct.values, css_select("[data-decoding-stage='3'] .decoding-join").map { |e| e.text.strip }
        assert_select "[data-decoding-stage='3'] .decoding-join u", count: 1, text: correct.fetch("word").first(2)
      else
        cards = css_select("[data-decoding-stage='3'] .decoding-tile")
        found = cards.filter_map.with_index { |tile, i| i if tile["class"].include?("decoding-focus") }
        assert_equal Array(indices.values.first).map(&:to_i), found
        assert_select ".decoding-tile u", count: 1, text: correct["word"].first(2) if correct["word"]
      end
      fresh = open_page(card, seed, "success")
      submit(fresh, indices)
      assert_equal "summary", fresh.phase
      assert_equal 0, fresh.errors_count
      assert_select ".decoding-material[data-decoding-stage='3']"
      assert_select "input[checked], [data-tutor-bar], [data-grading-form]", count: 0
    end
    assert_equal @unit.exercises.pluck(:code).sort, covered.keys.sort
    assert_equal [4] * 6, covered.values
  end

  test "a malformed arrow or a mismatch between visible tiles and choices never activates the notebook" do
    [["assemble_cv", "A → B → C"], ["many_cv", "b → a\nBA · ba · LA"]].each do |name, material|
      card = card_for(name)
      task = MekaV2::Pupil::Task.new(card)
      table = task.support.merge("text" => material)
      task.define_singleton_method(:support) { table }
      refute MekaV2::Pupil::DecodingPage.compatible?(task)
    end
  end

  test "the tutor can tell identical tiles apart without offering an unimplemented tool" do
    study = open_page(card_for("many_cv"), 28)
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
    screen = MekaV2::Pupil::PublicScreen.new(support)
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { screen.decode("c1" => %w[c1o3 c1o3 c1o4]) }
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { screen.decode("c1" => %w[c1o3 c1o4 c1o7]) }
    answer = screen.decode("c1" => %w[c1o1 c1o3 c1o4])
    flow = MekaV2::Pupil::StudyFlow.new(study)
    result = flow.assess(task, answer)
    facts = MekaV2::Pupil::TurnContext.new(study, task, theme: "light", support: support).call(
      answer: answer, result: result, repere: nil, mode: flow.guidance_mode, threshold: flow.threshold)
    turn = screen.tutor_turn(facts, ADAPTER.request_for(task.exercise), [])
    assert_equal "Case 1 · BA · Case 3 · BÉ · Case 4 · BÉ", turn["student_answer"]
    assert_equal 3, turn.dig("app_context", "allowed_answers", 0, "expected_count")
    assert_empty turn.dig("app_context", "available_tools")
    refute turn["app_context"].key?("observed_actions")
    refute turn["app_context"].key?("visual_steps")
  end

  test "multiple selections count distinct positions, ignore incomplete attempts and retain both identical tiles" do
    study = open_page(card_for("many_cv"), 28)
    assert_select "[data-answer-count='3']"
    assert_select "input[type=checkbox]", count: 6
    [[], %w[2 3], %w[0 1 2 3], %w[0 0 3]].each do |values|
      submit(study, { "spots" => values })
      assert_equal 0, study.errors_count
      assert_empty study.turns
    end
    submit(study, { "spots" => %w[0 2 3] })
    submit(study, { "spots" => %w[3 2 0] })
    assert_equal 1, study.errors_count
    assert_equal 1, study.turns.count
    assert_select "[data-tutor-notice]", text: /déjà essayé/
    assert_select "input[checked]", count: 3
    submit(study, { "spots" => %w[5 3 2] })
    assert_equal "summary", study.phase
    assert_select ".decoding-tile.decoding-focus", count: 3
  end

  test "the pupil keeps either partial choice and is guided only on the other arrow" do
    card = card_for("pair_cv")
    study = open_page(card)
    submit(study, { "join" => "2", "word" => "0" })
    assert_equal "PARTIEL", study.last_submission.verdict_deterministe
    assert_select "[data-tutor-hint]", text: /Garde la syllabe du haut/
    assert_select "#join_option_2[checked]"
    submit(study, { "join" => "0", "word" => "3" })
    assert_equal "PARTIEL", study.last_submission.verdict_deterministe
    assert_select "[data-tutor-hint]", text: /Garde le mot du bas/
    assert_select "#word_option_3[checked]"
    submit(study, { "join" => "2", "word" => "3" })
    assert_equal "summary", study.phase
  end

  test "an unseen syllable on an unregistered exercise works without a reader" do
    card = card_for("assemble_cv").dup
    card.code = "R-CI-D06-E99"
    card.template_payload = card.template_payload.merge("reference_id" => card.code)
    card.payload = card.payload.deep_dup
    card.payload["code"] = card.code
    card.payload.dig("source", "support")["text"] = "F → É"
    card.payload.dig("interaction", "fields").first["options"] = %w[éf fi fa fé]
    card.payload.dig("correction", "controls").first["reference"] = "fé"
    card.revision = Meka::Exercise.digest(card.payload)
    card.save!
    study = open_page(card)
    assert_select ".decoding-arrow[aria-label='F puis É']"
    %w[0 1 2].each { |i| submit(study, { "join" => i }) }
    assert_select ".decoding-tile.decoding-focus", text: /fé/
    assert_match(/« fé »/, study.last_submission.tutor_messages.last)
    refute card.reload.training_allowed?
    assert_equal "blocked", ADAPTER.call(ADAPTER.request_for(card))["state"]
  end

  test "after a demonstration the next exercise uses a different version without previous answers" do
    study = open_page(card_for("assemble_cv"))
    %w[0 2 3].each { |i| submit(study, { "join" => i }) }
    assert_equal "demonstration", study.phase
    post advance_eleve_unit_path(@unit), params: { turn: study.turn_token }
    follow_redirect!
    assert_response :success
    assert_equal "exercise", study.reload.phase
    assert_equal 0, study.errors_count
    assert_select ".decoding-material"
    assert_select ".decoding-arrow[aria-label='L puis A'], [data-adaptive-frame], input[checked], [data-tutor-bar][open]", count: 0
  end

  private

  def card_for(template)
    @unit.exercises.find { |card| card.template_payload["family"] == template }
  end

  def open_page(card, seed = nil, name = "page")
    reset!
    child = pilot_family("reading-#{card.id}-#{seed || 'base'}-#{name}", [card])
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
