# frozen_string_literal: true

require "test_helper"
require_relative "../support/direct_reading_examples"
require_relative "../support/notebook_inventory"

class PupilTextReadingTest < ActionDispatch::IntegrationTest
  include DirectReadingExamples
  include NotebookInventory

  test "the 960 editions use only their own supports, labels, hints and evidence" do
    assert_equal({ text_reading: 864, print_reading: 96 }, check_inventory(text_editions, 240))
  end

  test "the other document layouts respect the routes and thresholds for 498 exercises" do
    assert_equal({ text_reading: 1992 }, check_inventory(document_editions, 498))
  end

  test "the 288 illustrated editions keep every plan, card and table aligned" do
    assert_equal({ illustrated_reading: 288 }, check_inventory(illustrated_editions, 72))
  end

  test "illustrated exercises reach their matching demonstration and summary" do
    check_journeys(illustrated_editions)
  end

  def check_inventory(editions, count)
    cards = reading_cards(editions.pluck("unit").uniq)
    assert_equal count, cards.size
    assert_equal count * 4, editions.size
    child = pilot_family("printed-reading", [])
    seen = Hash.new(0)
    editions.group_by { |row| row["unit"] }.each_value do |rows|
      first = cards.fetch(rows.first["exercise"])
      study = child.studies.create!(curriculum_unit: first.curriculum_unit, exercise: first)
      rows.each do |row|
        card = cards.fetch(row["exercise"])
        study.assign_attributes(exercise: card, resolved_variant: edition(card, row), observations: [], errors_count: 0, phase: "exercise")
        support = support_for(study)
        assert support, row["id"]
        seen[support.kind] += 1
        check_material(row, support)
        check_views(row, support)
        check_teaching(row, support)
      end
    end
    seen
  end

  test "the pupil reads, annotates, changes support and reaches the three frames or succeeds on all 960 editions" do
    check_journeys(text_editions)
  end

  test "the pupil follows the complete reading journey on all listed documents" do
    listed = document_editions.select { |row| row["access"] == "listed" }
    assert_equal 1968, listed.size
    check_journeys(listed)
  end

  private

  def check_journeys(inventory)
    cards = reading_cards(inventory.pluck("unit").uniq)
    inventory.group_by { |row| row["grade"] }.each do |grade, rows|
      child = sign_in_reader(grade)
      rows.group_by { |row| row["unit"] }.each_value do |editions|
        study = child.studies.new(curriculum_unit: cards.fetch(editions.first["exercise"]).curriculum_unit)
        editions.each do |row|
          card = cards.fetch(row["exercise"])
          study.update!(exercise: card, resolved_variant: edition(card, row), phase: "exercise", focus_field: nil,
            observations: [], errors_count: 0, seen_ids: [card.id], completed_ids: [])
          check_screen(study, row)
          check_attempts(study, row["id"])
        end
      end
    end
  end

  def check_screen(study, row)
    id = row["id"]
    display(study)
    assert_select ".reading-page[data-decoding-stage='0']", count: 1
    assert_select "[data-tutor-bar][hidden]"
    assert_select "[data-verdict], [data-speak], [data-stimulus], [data-adaptive-frame], .decoding-focus, input[checked], .message-switch, u", count: 0
    support = support_for(study)
    page = support.notebook_page
    screen = MekaV2::Pupil::PublicScreen.new(support).pupil(nil)
    assert_equal screen["actions"].pluck("ref"), rendered_actions, id
    assert_equal page.fields.size, css_select(".decoding-answers legend").size, id
    assert_equal page.fields.sum { |field| field["options"].size }, css_select(".pupil-choice-card input").size, id
    assert_visible_reading_question(page, id)
    if page.pair?
      assert_equal screen["fields"].pluck("label").map(&:squish), css_select(".decoding-answers legend").map { |e| e.text.squish }, id
    end
    if support.kind == :illustrated_reading
      check_illustration(page, id)
    elsif page.ink?
      paths = page.models["paths"] + page.fields.flat_map { |field| page.cards(field)["paths"] }
      assert_equal paths, css_select(".ink-letter path").map { |path| path["d"] }, id
    elsif page.print_cards?
      assert_select ".framed-word", count: 1 if page.passage.framed?
      assert_equal screen["fields"].flat_map { |field| field["choices"].pluck("label") },
        css_select(".pupil-choice-card input").map { |el| el["aria-label"] }, id
    elsif page.show_original?
      assert_select ".source-lines"
      assert_select ".framed-word", count: 1 if page.passage.framed?
    else
      original = css_select(".passage-line .reading-token, .passage-copy").map { |el| el.text.squish }.join(" ")
      assert_equal page.passage.text.squish, original.squish, id
    end
  end

  def rendered_actions = css_select("[name=support_action]").map { |el| el["value"] }

  def check_illustration(page, id)
    material = page.illustration_data
    case page.layout
    when :data
      assert_equal material.table.rows.flatten.map(&:squish), css_select(".notebook-table tbody th, .notebook-table td").map { |cell| cell.text.squish }, id
    when :comic then assert_select "img.notebook-comic", count: material.drawings.size
    when :picture_print
      assert_equal page.fields.flat_map { |f| page.cards(f)["paths"] }, css_select(".pupil-choice-card svg path").map { |p| p["d"] }, id
    else assert_select "figure [data-reading-position]", count: material.positions.flatten.size
    end
  end

  def check_attempts(study, id)
    flow = MekaV2::Pupil::StudyFlow.new(study)
    right, wrong = answer_options(study.presented_exercise)
    wrong.cycle.take(3).each_with_index do |answer, index|
      flow.submit(study.turn_token, answer)
      assert_equal index + 1, study.errors_count, id
      assert_equal "PARTIEL", study.last_submission.verdict_deterministe, id if right.size > 1
      next unless index.zero?

      support = support_for(study)
      assert_equal :base, support.view, id
      check_switches(support, answer, id)
    end
    assert_equal "demonstration", study.phase, id
    display(study)
    assert_select "[data-adaptive-frame]", count: 3
    assert_select "[data-grading-form], [data-adaptive-action], [data-speak], [data-tutor-bar]", count: 0
    check_illustration_focus(id) if css_select(".illustrated-page").any?
    frames = css_select(".notebook-explanation").map { |item| item.text.squish }
    assert_equal study.last_submission.tutor_messages.map(&:squish), frames, id
    assert_equal frames, reading_context(study).fetch("visual_steps").map(&:squish), id
    result = css_select("[data-reading-result]").map(&:to_html)
    assert_equal right.size, result.size, id
    study.update!(phase: "exercise", errors_count: 0, observations: [], focus_field: nil)
    flow.submit(study.turn_token, right)
    assert_equal "summary", study.phase, id
    display(study)
    assert_equal result, css_select("[data-reading-result]").map(&:to_html), id
    assert_select "[data-grading-form], [data-adaptive-action], [data-adaptive-frame], [data-tutor-bar]", count: 0
  end

  def check_illustration_focus(id)
    first, second, last = css_select("[data-adaptive-frame]")
    assert_empty first.css(".reading-focus"), id
    refute_empty second.css(".reading-focus"), id
    check_table_focus(second, id) if second.at_css("table")
    if last.at_css("table") || last.at_css(".notebook-explanation").text.include?("Je croise la ligne")
      check_table_focus(last, id)
    end
  end

  def check_table_focus(frame, id)
    clue = frame.at_css(".notebook-explanation").text
    cells = frame.css("td.reading-focus")
    refute_empty frame.css("thead th.reading-focus"), id
    return assert_empty cells, id if clue.include?("les mois du tableau")

    refute_empty cells, id
    cells.each { |cell| assert_includes clue, cell.text.squish, id }
  end

  def check_switches(support, answer, id)
    support.alternatives.each_key do |view|
      entry = support.controls.index { |position, _| position == view }
      support.act!(support.actions.fetch(entry).fetch("ref"))
      support.act!(support.actions.first.fetch("ref"))
      support.study.save!
      display(support.study)
      assert_select ".message-switch"
      assert_select "[data-tutor-bar]:not([open]) [data-tutor-hint]:not([hidden])"
      assert_select ".decoding-focus, [data-adaptive-frame], [data-verdict], u", count: 0
      assert_equal support.actions.pluck("ref").sort, rendered_actions.sort, id
      assert_equal form_for(support.task.exercise, answer).values.flatten.sort,
        css_select(".pupil-choice-card input[checked]").map { |el| el["value"] }.sort, id
    end
  end

  def check_material(row, support)
    page = support.notebook_page
    id = row["id"]
    assert_equal row.fetch("active_targets").sort, page.targets.sort, id
    assert_equal row.fetch("active_errors").sort, support.task.exercise.possible_errors.map(&:code).sort, id
    assert page.passage.text.start_with?(row.dig("support", "text")), id unless support.kind == :illustrated_reading
    assert_equal row.fetch("fields").pluck("options"), page.fields.pluck("options"), id
    assert_equal row.dig("demo", "threshold"), MekaV2::Pupil::StudyFlow.new(support.study).threshold, id
    assert_equal page.fields.size, page.fields.map { |f| page.field_label(f) }.uniq.size, id
    screen = MekaV2::Pupil::PublicScreen.new(support).pupil(nil)
    assert_equal support.actions.pluck("description"), screen["available_tools"], id
    refute_match(/reading_route|error_family_id|ink_sample|weight_line/, screen["content"], id)
  end

  def check_views(row, support)
    id = row["id"]
    scratch = row["views"].find { |v| v["role"] == "scratch" } || row["views"].first
    mode = scratch.dig("scratchpad", "mode")
    primary = row.dig("views", 0, "scratchpad", "mode")
    expected = if support.kind == :illustrated_reading
      { "cross" => :grid, "route" => :route, "links" => :links, "mark" => (primary ? :picture : :cards) }[mode]
    elsif primary == "sequence"
      :timeline
    elsif %w[links speech].include?(mode)
      :links
    elsif mode
      :mark
    end
    assert_equal [expected], [support.workspace&.mode], id
    assert_equal expected.present?, support.actions.any?, id
    views = row["views"].select { |v| v["role"] == "alternative" }.map { |v| v.dig("display", "mode") }
    names = { "data" => "cross_table", "portraits" => "profiles" }
    assert_equal views.map { |key| names.fetch(key, key) }.uniq.sort, support.alternatives.keys.map(&:to_s).sort, id
    check_pencil(support, id) if mode
    before = support.observations
    support.alternatives.keys.each_with_index do |name, index|
      support.choose!("s#{index + 1}")
      assert_equal name, support.view, id
      assert_equal name, support_for(support.study).view, id
      assert_empty support.observations, id
      check_pencil(support, id)
      support.choose!("s1")
      assert_equal :base, support.view, id
      assert_equal before, support.observations, id
    end
  end

  def check_pencil(support, id)
    first = support.actions.first.fetch("ref")
    support.act!(first)
    assert_predicate support.observations, :present?, id
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.act!(first) }
    assert_equal support.observations, support_for(support.study).observations, id
  end

  def check_teaching(row, support)
    id = row["id"]
    task = support.task
    screen = MekaV2::Pupil::PublicScreen.new(support)
    right, wrong = answer_options(task.exercise)
    event = screen.form_event(form_for(task.exercise, right), nil)
    assert_equal right, screen.decode(event.fetch("fields")), id
    wrong.each do |answer|
      result = MekaV2::Grading.grade(task.exercise.payload, answer)
      assert_includes %w[incorrect partiel], result[:status], id
      cues = [false, true].map { |retrying| support.notebook_page.hint(answer, result[:fields], retrying: retrying) }
      assert_not_equal cues.first, cues.last, id
      assert cues.none?(&:blank?), id
    end
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.worked_example }
    support.study.phase = "demonstration"
    assert_empty support.actions
    assert_empty support.options
    example = support.worked_example
    assert_equal right, example.answers, id
    assert_equal 3, example.steps.size, id
    support.notebook_page.worked_steps(task.exercise.payload.dig("correction", "steps")).each do |step|
      assert_includes example.steps.join(" "), step.squish.gsub("les mots du bouton", "les mots de la réponse"), id
    end
  end
end
