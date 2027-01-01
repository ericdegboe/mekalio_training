# frozen_string_literal: true

require "test_helper"
require_relative "../support/direct_reading_examples"

class PupilDirectReadingTest < ActionDispatch::IntegrationTest
  include DirectReadingExamples

  test "the entire direct decoding inventory resolves from sealed material with exactly its own representations" do
    assert_equal 888, direct_editions.size
    assert_equal 222, direct_editions.group_by { |row| row["exercise"] }.size
    assert_equal({ "CI" => 216, "CP2" => 408, "CE1" => 96, "CE2" => 72, "CM1" => 48, "CM2" => 48 },
      direct_editions.pluck("grade").tally)
    cards = reading_cards(direct_editions.pluck("unit").uniq)
    assert_equal 222, cards.size
    child = pilot_family("direct-reading", [])
    seen = Hash.new(0)
    direct_editions.group_by { |row| row["unit"] }.each do |unit, rows|
      first = cards.fetch(rows.first["exercise"])
      study = child.studies.create!(curriculum_unit: first.curriculum_unit, exercise: first)
      rows.each do |row|
        id = row["id"]
        card = cards.fetch(row.fetch("exercise"))
        study.assign_attributes(exercise: card, resolved_variant: edition(card, row), observations: [], errors_count: 0, phase: "exercise")
        support = support_for(study)
        assert support&.printed_reading?, id
        seen[support.kind] += 1
        page = support.notebook_page
        task = support.task
        assert_equal "qcm_3_4", task.answer_format, id
        assert_equal row.dig("demo", "threshold"), MekaV2::Pupil::StudyFlow.new(study).threshold, id
        assert_equal row.dig("support", "text"), task.support["text"], id
        assert_equal row.fetch("fields").pluck("options"), page.fields.pluck("options"), id
        assert_equal :base, support.view, id
        scratch = row["views"].find { |v| v["role"] == "scratch" }
        assert_equal !!scratch, support.workspace.present?, id
        assert_equal !!scratch, support.actions.present?, id
        alternate = row["views"].find { |v| v["role"] == "alternative" }
        assert_equal !!alternate, support.options.present?, id
        next unless support.kind == :direct_reading

        assert_equal row.fetch("active_targets").sort, page.targets.sort, id
        assert_equal row.fetch("active_errors").sort, task.exercise.possible_errors.map(&:code).sort, id
        screen = MekaV2::Pupil::PublicScreen.new(support)
        public_page = screen.pupil(nil)
        refute_match(/Écoute (?:la devinette|bien|chaque|les deux)|reading_route|error_family_id/, public_page["content"], id)
        assert_equal support.actions.pluck("description"), public_page["available_tools"], id
        assert_equal "counters", scratch.dig("scratchpad", "mode") if scratch
        if alternate
          assert_equal %w[keep s1], support.options.pluck("ref"), id
          support.choose!("s1")
          assert_equal({ "compare" => :aligned_words, "sequence" => :pieces }.fetch(alternate.dig("display", "mode")), support.view, id)
          assert_equal support.view, support_for(study).view, id
          assert_equal [], support.observations, id
          assert support.workspace.rows.flatten.present?, id
          support.choose!("s1")
          assert_equal :base, support.view, id
        end
        right, wrong = answer_options(task.exercise)
        event = screen.form_event(form_for(task.exercise, right), nil)
        assert_equal right, screen.decode(event.fetch("fields")), id
        assert_equal "juste", MekaV2::Grading.grade(task.exercise.payload, right)[:status], id
        wrong.each do |answer|
          result = MekaV2::Grading.grade(task.exercise.payload, answer)
          assert_includes %w[incorrect partiel], result[:status], id
          cues = [false, true].map { |retrying| page.hint(answer, result[:fields], retrying: retrying) }
          assert_not_equal cues.first, cues.last, id
          assert cues.none?(&:blank?), id
          refute_match(/(?:Réécoute|Écoute) (?:encore|(?:bien )?la devinette)/, cues.join(" "), id)
        end
        assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.worked_example }
        study.phase = "demonstration"
        assert_empty support.actions
        assert_empty support.options
        assert_equal right, support.worked_example.answers
        assert_equal 3, MekaV2::Pupil::VisualDemonstration.new(support).steps.length
        assert_not_empty support.worked_example.evidence
        if page.passage.split?
          assert_equal right.values.sole, support.worked_example.evidence.sole.delete(" ·"), id
        end
      end
    end
    assert_equal({ decoding: 24, graphemes: 48, direct_reading: 816 }, seen)
    cards.each_value do |exercise|
      refute exercise.training_allowed?
      assert_equal "blocked", ADAPTER.call(ADAPTER.request_for(exercise)).fetch("state"), exercise.code
    end
  end

  test "the new reading pages render all 816 editions, the real guidance and all three visual frames" do
    rows = direct_editions.reject { |r| %w[R-CI-D06 R-CI-D10 R-CI-D11].include?(r["unit"]) }
    cards = reading_cards(rows.pluck("unit").uniq)
    assert_equal 204, cards.size
    assert_equal 816, rows.size
    rows.group_by { |row| row["grade"] }.each do |grade, group|
      child = sign_in_reader(grade)
      group.group_by { |row| row.fetch("unit") }.each do |unit, editions|
        first = cards.fetch(editions.first.fetch("exercise"))
        @unit = first.curriculum_unit
        study = child.studies.create!(curriculum_unit: @unit, exercise: first)
        editions.each do |row|
          card = cards.fetch(row["exercise"])
          study.update!(exercise: card, resolved_variant: edition(card, row), phase: "exercise", focus_field: nil,
            observations: [], errors_count: 0, seen_ids: [card.id], completed_ids: [])
          check_journey(study, row)
        end
      end
    end
  end

  test "a new template, new vocabulary and a different order need no registered code or board" do
    card = reading_cards(["R-CP2-D01"]).fetch("R-CP2-D01-E01")
    study = pilot_family("unknown-word", [card]).studies.sole
    card = card.dup
    card.code = "R-CP2-D01-E99"
    card.template_payload = card.template_payload.merge("reference_id" => card.code, "family" => "unseen_word", "title" => "Le modèle")
    card.payload = card.payload.deep_dup
    card.payload["code"] = card.code
    card.payload.dig("source", "support")["text"] = "papaye"
    field = card.payload.dig("interaction", "fields").sole
    field["options"] = %w[papier papille papaye papale]
    card.payload.dig("correction", "controls").sole["reference"] = "papaye"
    card.payload["correction"]["steps"] = ["Je lis le modèle.", "Je reconnais « papaye » jusqu’à la fin."]
    card.revision = Meka::Exercise.digest(card.payload)
    task = MekaV2::Pupil::Task.new(card)
    support = MekaV2::Pupil::AdaptiveSupport.for(task, study)
    assert_equal :direct_reading, support.kind
    assert_instance_of MekaV2::Pupil::AdaptiveSupport, support
    assert_equal ["papaye"], support.notebook_page.passage.lines
    assert_equal({ field["id"] => "papaye" }, MekaV2::Pupil::PublicScreen.new(support).decode("c1" => "c1o3"))
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.worked_example }
    study.phase = "demonstration"
    assert_equal ["papaye"], support.worked_example.values(field)
    assert_equal "Je retiens « papaye ».", support.worked_example.steps.last
    assert_no_match(/bouche/i, support.worked_example.steps.join)
    card.payload.dig("correction", "controls").sole["reference"] = "absent"
    assert_raises(MekaV2::Pupil::AdaptiveSupport::Unavailable) { MekaV2::Pupil::ReadingDemonstration.new(support) }
    refute MekaV2::Pupil::AdaptiveSupport.for(task, study)
  end

  test "draft actions can be undone and restored, are revision bound and never replace a real attempt" do
    card = reading_cards(["R-CI-D12"]).fetch("R-CI-D12-E02")
    child = sign_in_reader("CI")
    study = child.studies.create!(curriculum_unit: card.curriculum_unit, exercise: card, seen_ids: [card.id])
    right, misses = answer_options(card)
    flow = MekaV2::Pupil::StudyFlow.new(study)
    assert_empty support_for(study).actions
    flow.submit(study.turn_token, misses.first)
    model = support_for(study)
    switch = model.actions.sole["ref"]
    model.act!(switch)
    assert_equal :pieces, model.view
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { model.act!(switch) }
    token = model.actions.first["ref"]
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { model.act!(token, values: ["injected"]) }
    model.act!(token)
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { model.act!(token) }
    assert_equal 1, model.gestures.size
    saved = model.gestures
    model.act!(model.actions.last["ref"])
    assert_equal :base, model.view
    assert_empty model.gestures
    model.act!(model.actions.sole["ref"])
    assert_equal saved, model.gestures
    study.save!
    assert flow.submit(study.turn_token, misses.first)[:supplement]
    assert_equal saved, study.last_submission.gestures
    assert_equal saved, reading_context(study)["observed_actions"]
    assert_equal "duplicate", flow.submit(study.turn_token, misses.first)[:status]
    assert_equal 1, study.errors_count
    flow.submit(study.turn_token, misses.last)
    flow.submit(study.turn_token, misses.first)
    assert_equal "demonstration", study.phase
    assert_equal right, support_for(study).worked_example.answers
    flow.advance(study.turn_token)
    assert_equal "exercise", study.phase
    assert_not_equal card.revision, study.presented_exercise.revision
    assert_equal 0, study.errors_count
    assert_empty study.observations
    assert_nil study.last_submission
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support_for(study).act!(token) }
    display(study)
    assert_select "[data-adaptive-action], .has-stroke, input[checked], [data-tutor-bar][open]", count: 0
  end

  test "the two partial directions preserve both selections and then the learner can succeed without a draft" do
    card = reading_cards(["R-CP2-D04"]).fetch("R-CP2-D04-E06")
    child = sign_in_reader("CP2")
    study = child.studies.create!(curriculum_unit: card.curriculum_unit, exercise: card)
    right, wrong = answer_options(card)
    field = right.keys.first
    flow = MekaV2::Pupil::StudyFlow.new(study)
    assert_equal "manquant", flow.submit(study.turn_token, right.slice(field))[:status]
    assert_equal 0, study.errors_count
    [wrong.first, wrong.last].each_with_index do |answer, i|
      flow.submit(study.turn_token, answer)
      display(study)
      assert_select "input[checked]", count: 2
      assert_equal "PARTIEL", study.last_submission.verdict_deterministe
      assert_includes study.last_submission.tutor_messages.sole, i.zero? ? "Garde ta deuxième réponse." : "Garde ta première réponse."
      assert_equal "mixed_fields", reading_context(study).fetch("partial_type")
      assert_equal :base, support_for(study).view
    end
    flow.submit(study.turn_token, right)
    display(study)
    assert_equal "summary", study.phase
    assert_select ".reading-result", count: 2
    assert_select "[data-grading-form], [data-adaptive-action], [data-tutor-bar]", count: 0
  end

  test "numbered tokens stay distinct, wrong counts and reordered repeats do not advance the threshold" do
    card = reading_cards(["R-CI-D08"]).fetch("R-CI-D08-E05")
    study = pilot_family("articles", [card]).studies.sole
    study.update!(resolved_variant: MekaV2::Pupil::SealedVariant.new(card).resolve(7))
    task = study.presented_exercise
    right, wrong = answer_options(task)
    page = support_for(study).notebook_page
    assert_equal %w[L’ enfant écoute l’ histoire], page.tiles
    key = right.keys.sole
    assert_equal ["Case 1 · L’", "Case 4 · l’"], right.values.sole.map { |value| page.choice_label(value) }
    screen = MekaV2::Pupil::PublicScreen.new(support_for(study))
    [%w[c1o1 c1o1], %w[c1o1 c1o6], "c1o2"].each do |invalid|
      assert_raises(MekaV2::Pupil::StudyFlow::Stale) { screen.decode("c1" => invalid) }
    end
    flow = MekaV2::Pupil::StudyFlow.new(study)
    [[], ["Case 1"], ["Case 1", "Case 2", "Case 3"]].each do |incomplete|
      flow.submit(study.turn_token, { key => incomplete })
      assert_equal 0, study.errors_count
      assert_empty study.turns
    end
    flow.submit(study.turn_token, wrong.first)
    assert_equal "duplicate", flow.submit(study.turn_token, { key => wrong.first.fetch(key).reverse })[:status]
    assert_equal 1, study.errors_count
    flow.submit(study.turn_token, { key => right.fetch(key).reverse })
    assert_equal "summary", study.phase
  end

  test "missing clues, invalid positions, audio stimuli and non-decoding print cannot become a direct page" do
    cards = reading_cards(%w[R-CI-D03 R-CI-D07 R-CI-D08 R-CI-D12])
    page = MekaV2::Pupil::DirectReadingPage
    task = MekaV2::Pupil::Task.new(cards.fetch("R-CI-D07-E01"))
    task.define_singleton_method(:data_parameters) { {} }
    refute page.compatible?(task)
    task = MekaV2::Pupil::Task.new(cards.fetch("R-CI-D08-E05"))
    task.define_singleton_method(:support) { { "type" => "texte_partage", "text" => "Un mot." } }
    refute page.compatible?(task)
    task = MekaV2::Pupil::Task.new(cards.fetch("R-CI-D12-E02"))
    task.define_singleton_method(:data_parameters) { { "split_after_1" => 45, "instruction_script" => "Ma devinette." } }
    refute page.compatible?(task)
    card = cards.fetch("R-CI-D03-E03")
    task = MekaV2::Pupil::Task.new(card)
    task.define_singleton_method(:clips) { [{ "stimulus_id" => "required" }] }
    refute page.compatible?(task)
    card.template_payload = card.template_payload.except("constraints")
    refute page.matches?(card)
    card = cards.fetch("R-CI-D08-E05")
    card.template_payload = card.template_payload.except("family")
    refute page.compatible?(MekaV2::Pupil::Task.new(card))
  end

  test "an already open variant recovers its own hints without overwriting the saved exercise" do
    card = reading_cards(["R-CI-D07"]).fetch("R-CI-D07-E05")
    study = pilot_family("open-variant", [card]).studies.sole
    previous = MekaV2::Pupil::SealedVariant.new(card).resolve(6)
    previous["provenance"].delete("reading_route")
    previous["provenance"]["error_family_ids"] = card.provenance["error_family_ids"]
    study.update!(resolved_variant: previous, errors_count: 1)
    assert_includes MekaV2::Pupil::ReadingGuidance.new(card).targets, "pieces"
    support = support_for(study)
    assert_equal ["last"], support.notebook_page.targets
    assert_empty support.options
    assert_empty support.actions
    assert_equal previous, study.reload.resolved_variant
    invalid = study.presented_exercise
    invalid.revision = "different"
    assert_empty MekaV2::Pupil::ReadingGuidance.new(invalid).targets
  end

  test "the middle frame keeps the sentence or the current segments without borrowing the last answer" do
    groups = %w[R-CI-D03-E02 R-CI-D03-E04 R-CI-D08-E01 R-CE2-D02-E04 R-CE1-D01-E05 R-CE2-D01-E05]
    rows = direct_editions.select { |r| groups.include?(r["exercise"]) }
    cards = reading_cards(rows.pluck("unit").uniq)
    counts = Hash.new(0)
    rows.group_by { |row| row["grade"] }.each do |grade, items|
      child = sign_in_reader(grade)
      items.group_by { |row| row["unit"] }.each_value do |group|
        unit = cards.fetch(group.first["exercise"]).curriculum_unit
        study = child.studies.new(curriculum_unit: unit)
        group.each do |row|
          card = cards.fetch(row["exercise"])
          study.update!(exercise: card, resolved_variant: edition(card, row), phase: "exercise", observations: [], errors_count: 0)
          flow = MekaV2::Pupil::StudyFlow.new(study)
          answer_options(study.presented_exercise).last.cycle.take(3).each { |answer| flow.submit(study.turn_token, answer) }
          display(study)
          frame = "[data-decoding-stage='2'] .reading-evidence"
          text = css_select(frame).sole.text.squish
          words = study.last_submission.tutor_messages.second
          if words.include?(" · ")
            assert_equal words[/\p{L}+(?: · \p{L}+)+/], text, row["id"]
            counts[:segments] += 1
          elsif !words.include?("«")
            assert_equal row.dig("support", "text").squish, text, row["id"]
            assert_select "#{frame} u", count: 0
            counts[:sentence] += 1
          else
            assert_not_equal row.dig("support", "text").squish, text, row["id"]
            counts[:unchanged] += 1
          end
        end
      end
    end
    assert_equal({ segments: 8, sentence: 14, unchanged: 2 }, counts)
  end

  private

  def check_journey(study, row)
    id = row.fetch("id")
    display(study)
    assert_select ".reading-page[data-decoding-stage='0']", count: 1
    assert_select "[data-tutor-bar][hidden]"
    assert_select "[data-verdict], [data-speak], [data-stimulus], [data-adaptive-frame], .decoding-focus, input[checked], .message-switch, u", count: 0
    support = support_for(study)
    page = support.notebook_page
    assert_equal :direct_reading, support.kind, id
    screen = MekaV2::Pupil::PublicScreen.new(support).pupil(nil)
    assert_equal screen["actions"].pluck("ref"), css_select("[name=support_action]").map { |el| el["value"] }, id
    assert_equal page.fields.size, css_select(".decoding-answers legend").size, id
    assert_equal page.fields.flat_map { |field| field["options"] }.size, css_select(".pupil-choice-card input").size, id
    assert_visible_reading_question(page, id)
    if page.pair?
      assert_equal screen["fields"].pluck("label").map(&:squish), css_select(".decoding-answers legend").map { |e| e.text.squish }, id
    end
    if page.numbered?
      assert_equal page.tiles, css_select(".reading-choice").map { |el| el.text.squish }, id
      assert_equal screen["fields"].first["choices"].pluck("label"), css_select(".pupil-choice-card input").map { |el| el["aria-label"] }, id
    end
    assert_select ".framed-word", count: 1 if page.passage.framed?
    assert_select ".reading-page .split-mark", count: 4 if page.passage.split?
    if page.passage.clue?
      assert_includes css_select(".reading-page").sole.text.squish, page.scene, id
      assert_includes screen["content"], page.scene, id
    end
    right, wrong = answer_options(study.presented_exercise)
    flow = MekaV2::Pupil::StudyFlow.new(study)
    wrong.cycle.take(3).each_with_index do |answer, i|
      result = flow.submit(study.turn_token, answer)
      assert_equal i + 1, study.errors_count, id
      assert_equal "PARTIEL", study.last_submission.verdict_deterministe, id if page.pair?
      next if i == 2

      assert_equal "exercise", study.phase, id
      current = support_for(study)
      expected_view = i.zero? ? :base : (page.alternate_views.first || :base)
      assert_equal expected_view, current.view, id
      assert_includes %w[incorrect partiel], result[:status], id
      if i.zero? && page.alternate_views.any?
        action = current.actions.sole
        current.act!(action.fetch("ref"))
        study.save!
        assert_equal 1, study.errors_count
        display(study)
        assert_select "[data-reading-tool='#{page.alternate_views.sole}']"
        assert_select ".message-switch", text: /Revenir au texte/
        assert_select "[data-tutor-bar][open] .message-retry"
        assert_select ".decoding-focus, [data-adaptive-frame], [data-verdict], u", count: 0
        assert_equal current.actions.pluck("ref").sort, css_select("[name=support_action]").map { |el| el["value"] }.sort, id
        assert_equal form_for(study.presented_exercise, answer).values.flatten.sort,
          css_select(".pupil-choice-card input[checked]").map { |el| el["value"] }.sort, id
      end
      if i.zero? && current.workspace
        current.act!(current.actions.first.fetch("ref"))
        study.save!
        assert_equal 1, current.gestures.size, id
        assert_equal current.gestures, support_for(study).gestures, id
        assert_equal 1, study.errors_count, id
      end
    end
    assert_equal "demonstration", study.phase, id
    messages = study.turns.order(turn_index: :desc).limit(3).pluck(:tutor_messages)
    assert_not_equal messages[1], messages[2], id
    display(study)
    assert_select "[data-adaptive-frame]", count: 3
    assert_select "[data-grading-form], [data-adaptive-action], [data-speak], [data-tutor-bar]", count: 0
    frames = css_select(".notebook-explanation").map { |item| item.text.squish }
    assert_equal messages.first.map(&:squish), frames, id
    context = reading_context(study)
    assert_equal "demonstrate", context["expected_mode"], id
    assert_equal frames, context.fetch("visual_steps").map(&:squish), id
    assert_empty context["allowed_answers"]
    assert_empty context["available_tools"]
    expected = right.values.flatten.map { |value| page.choice_label(value).squish }
    assert_equal expected, css_select(".reading-result .decoding-focus").map { |answer| answer.text.squish }, id

    # A separate attempt on the same edition must lead to success with
    # exactly the same answer, without playing the demonstration.
    study.update!(phase: "exercise", errors_count: 0, observations: [], focus_field: nil)
    flow.submit(study.turn_token, right)
    assert_equal "summary", study.phase, id
    display(study)
    result_context = reading_context(study)
    assert_equal "consolidate", result_context.fetch("expected_mode"), id
    assert_equal [], result_context.fetch("available_tools"), id
    refute result_context.key?("visual_steps"), id
    assert_select "[data-grading-form], [data-adaptive-action], [data-adaptive-frame], [data-tutor-bar]", count: 0
    assert_equal expected, css_select(".pupil-summary .reading-result .decoding-focus").map { |answer| answer.text.squish }, id
  end

end
