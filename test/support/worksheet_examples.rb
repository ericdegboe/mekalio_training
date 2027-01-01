# frozen_string_literal: true

require_relative "notebook_examples"
require_relative "notebook_inventory"

module WorksheetExamples
  include NotebookExamples
  include NotebookInventory

  def each_sheet(rows, expected_count, browser: false)
    assert_equal expected_count * 4, rows.size
    assert_equal expected_count, rows.pluck("exercise").uniq.size
    cards = notebook_cards(rows.first["subject"], rows.pluck("unit").uniq)
    rows.group_by { |row| row["grade"] }.each do |grade, group|
      pupil = browser ? sign_in_pupil(grade) : pilot_family("sheet-#{grade}", [])
      group.group_by { |row| row["unit"] }.each_value do |editions|
        study = pupil.studies.new(curriculum_unit: cards.fetch(editions.first["exercise"]).curriculum_unit)
        editions.each do |row|
          card = cards.fetch(row["exercise"])
          attrs = { exercise: card, resolved_variant: edition(card, row), phase: "exercise", errors_count: 0,
            observations: [], focus_field: nil, seen_ids: [card.id], completed_ids: [] }
          study.assign_attributes(attrs)
          study.save! if browser || study.new_record?
          support = support_for(study)
          assert support&.worksheet?, row["id"]
          yield support, row
        end
      end
    end
  end

  def expected_views(row) = row["views"].select { |v| v["role"] == "alternative" }

  def check_ink(support, id)
    action = support.actions.find { |item| item["parameters"].empty? }
    return unless support.workspace && action

    before = support.observations
    support.act!(action.fetch("ref"))
    assert_not_equal before, support.observations, id
    assert_raises(MekaV2::Pupil::StudyFlow::Stale) { support.act!(action.fetch("ref")) }
    assert_equal support.observations, support_for(support.study).observations, id
    undo = support.action_map.fetch(:undo)
    support.act!(undo.fetch("ref"))
    assert_equal before, support.observations, id
  end

  def check_demo(support, row, right)
    id = row["id"]
    assert_equal "demonstration", support.study.phase, id
    assert_empty support.actions, id
    assert_empty support.options, id
    worked = support.worked_example
    assert_equal right, worked.answers, id
    assert_equal 3, worked.steps.size, id
    assert worked.steps.all?(&:present?), id
    assert_equal worked.steps, MekaV2::Pupil::VisualDemonstration.new(support).steps, id
    assert_equal support.fields.size, worked.results.size, id
  end

  def check_desk(support, row)
    id = row["id"]
    display(support.study)
    assert_select ".worksheet[data-worksheet-stage='0']", count: 1
    assert_select "[data-adaptive-frame], [data-worksheet-result], [data-speak], [data-verdict]", count: 0
    assert_equal support.actions.pluck("ref").sort, css_select("[name=support_action]").map { |el| el["value"] }.sort, id
    assert_select "[data-grading-form] [type=submit]", count: 1
  end

  def check_frames(support, id)
    display(support.study)
    assert_select "[data-grading-form], [data-adaptive-action], [data-tutor-bar]", count: 0
    assert_select "[data-adaptive-frame]", count: 3
    steps = css_select(".notebook-explanation").map { |item| item.text.squish }
    assert_equal support.study.last_submission.tutor_messages.map(&:squish), steps, id
    assert_equal support.worked_example.results.map { |_, value| value.squish },
      css_select("[data-worksheet-result] dd").map { |item| item.text.squish }, id
  end
end
