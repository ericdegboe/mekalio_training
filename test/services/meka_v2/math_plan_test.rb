# frozen_string_literal: true

require "test_helper"
require_relative "../../support/math_examples"

class MathPlanTest < ActiveSupport::TestCase
  include MathExamples

  test "every recipe resolves from the active edition including changes of density and optional supports" do
    assert_equal 6528, math_editions.size
    cards = notebook_cards("MATH", math_editions.pluck("unit").uniq)
    assert_equal 1632, cards.size
    child = pilot_family("math-layout", [])
    math_editions.group_by { |r| r["unit"] }.each_value do |rows|
      unit = cards.fetch(rows.first.fetch("exercise")).curriculum_unit
      study = child.studies.new(curriculum_unit: unit)
      rows.each do |row|
        card = cards.fetch(row.fetch("exercise"))
        study.assign_attributes(exercise: card, resolved_variant: edition(card, row))
        task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
        # Resolve the same desk as the child. A sum with a carry has two
        # paper layouts sharing one draft, in addition to its sticks.
        case MekaV2::Pupil::NotebookRegistry.resolve(task)
        when :bundles then check_bundle_plan(study, row)
        when :math_sheet then check_plan(task, row)
        else flunk "No mathematics page for #{row['id']}"
        end
      end
    end
  end

  private

  def check_bundle_plan(study, row)
    study.assign_attributes(phase: "exercise", errors_count: 1)
    study.save! if study.new_record?
    desk = support_for(study)
    materials = { base: %w[direct.data paper.grid], split: %w[tokens.bundles tokens.bundles],
      decompose: %w[direct.data paper.decomposition] }
    views = [desk.view, *desk.alternatives.keys]
    assert_equal materials.keys, views, row["id"]
    assert_empty requested_materials(row) - materials.fetch_values(*views), row["id"]
    assert_equal row.dig("support", "rows", 0), desk.numbers, row["id"]
    assert desk.action_map.key?(:decompose), row["id"]
  end
end
