# frozen_string_literal: true

require_relative "notebook_inventory"
require_relative "notebook_examples"

module MathExamples
  include NotebookInventory
  include NotebookExamples

  # Group by the starting edition only. A larger quantity may legitimately
  # make its siblings use a different display or a different scratchpad.
  BATCHES = {
    calculation: [484, %w[direct.data direct.expression direct.words direct.fraction direct.story document.problem direct.estimate]],
    tables: [117, %w[table.invoice table.outcomes table.data table.ratio table.input_output picture.bag]],
    collections: [139, %w[tokens.objects tokens.groups picture.array tokens.ten_frame]],
    place_value: [152, %w[tokens.bundles tokens.place_blocks place.digits place.length place.units place.capacity tokens.coins]],
    number_lines: [122, %w[axis.number cards.order cards.sequence cards.pattern cards.sort]],
    fractions: [78, %w[ribbons.whole ribbons.reference ribbons.model ribbons.pieces ribbons.given ribbons.length]],
    time: [66, %w[measure.clock calendar.week calendar.month calendar.months calendar.month_week calendar.year axis.duration axis.timeline]],
    charts: [44, %w[chart.pictograms chart.bars chart.points chart.construct chart.timeline chart.sectors chart.wheel]],
    measurement: [104, %w[measure.liquid measure.balance geometry.lengths map.scale map.plan]],
    grids: [56, %w[geometry.contour geometry.grid geometry.hundred geometry.rectangle_grid geometry.squares geometry.transform]],
    geometry: [176, %w[geometry.plane geometry.circle geometry.protractor geometry.schematic geometry.segment]],
    solids: [94, %w[solid.diagram solid.net solid.layers]]
  }.freeze

  def math_editions
    @math_editions ||= inventory("MATH", BATCHES.values.flat_map(&:last))
  end

  def math_batch(name)
    expected, layouts = BATCHES.fetch(name)
    codes = math_editions.select do |row|
      row["kind"] == "reference" && layouts.include?(component(row.dig("views", 0, "display")))
    end.pluck("exercise").to_set
    assert_equal expected, codes.size
    math_editions.select { |row| codes.include?(row["exercise"]) }
  end

  def component(item) = item&.values_at("component", "mode")&.join(".")

  def requested_materials(row)
    row["views"].filter_map do |view|
      next unless %w[initial scratch alternative experimental].include?(view["role"])

      [component(view["display"]), component(view["scratchpad"])]
    end.uniq
  end

  def solution(task)
    task.exercise.payload.dig("correction", "controls").to_h { |control| control.values_at("field", "reference") }
  end

  def attempts(task)
    right = solution(task)
    task.fields.flat_map do |field|
      id = field.fetch("id")
      value = right.fetch(id)
      wrong = case field.fetch("type")
      when "choix" then field.fetch("options") - [value]
      when "ordre", "passage"
        field.fetch("options").permutation(value.size).lazy.reject { |option| option == value }.take(4).to_a
      when "fraction" then %w[1/31 2/31 3/31 4/31]
      else (1..4).map { |n| (value.to_s.to_i + n).to_s }
      end
      wrong.filter_map { |other| right.merge(id => other) unless value == other }
    end
  end

  def input(task, right)
    task.fields.to_h do |field|
      id = field.fetch("id")
      value = right.fetch(id)
      options = field.fetch("options")
      values = Array(value).map { |v| options.empty? ? v.to_s : options.index(v).to_s }
      [id, value.is_a?(Array) ? values : values.first]
    end
  end

  def check_plan(task, row)
    id = row["id"]
    assert_equal row["template"], task.exercise.template_payload["family"], id
    guidance = MekaV2::Pupil::WorksheetGuidance.new(task.exercise)
    assert_equal row["active_targets"].sort, guidance.targets.sort, id
    plan = MekaV2::Pupil::Mathematics::Plan.new(task, guidance.targets)
    actual = plan.materials.values.map { |entry| [entry.display, entry.pencil] }
    wanted = requested_materials(row)
    assert_equal wanted.first, actual.first, id
    assert_empty wanted - actual, id
    if (stock = row["material"])
      assert_equal stock.values_at("units", "groups", "other_units"), [plan.stock.units, plan.stock.groups, plan.stock.extra], id
      assert_equal stock["density"], plan.stock.dense?, id
    else
      assert_nil plan.stock, id
    end
  rescue StandardError => e
    raise e.class, "#{id} · #{e.message}", e.backtrace
  end
end
