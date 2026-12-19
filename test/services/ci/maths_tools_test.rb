# frozen_string_literal: true

require "minitest/autorun"
require "json"
require_relative "../../../app/models/ci"
require_relative "../../../app/services/ci/maths"
require_relative "../../../app/services/ci/maths_tools"

class Ci::MathsToolsTest < Minitest::Test
  def setup
    @units = Ci::Maths.units
  end

  def each_task
    @units.each do |unit|
      unit[:skills].each do |skill|
        skill[:items].each do |item|
          next unless %w[PRAC IND].include?(item[:kind])
          yield({ unit: unit, skill: skill, item: item, role: item[:kind] == "PRAC" ? "PRAC" : "FREE" })
        end
      end
    end
  end

  def test_all_workshops_use_a_fixed_contract_with_no_solution_and_are_independent_of_the_key
    each_task do |task|
      offers = Ci::MathsTools.options(task)
      names = offers.map { |o| o.fetch(:name) }
      assert_operator names.size, :>=, 2, task.dig(:skill, :title)
      assert_equal names.uniq, names
      assert_equal offers, Ci::MathsTools.options(task.merge(item: task[:item].merge(answer: "AUTRE")))
      offers.each do |tool|
        assert_equal %i[data description name title], tool.keys.sort
        assert_match(/\A[a-z][a-z_]+\z/, tool[:name])
        refute_match(/"(answer|reveal|solution|expected|hint)":/, JSON.generate(tool))
        assert_kind_of Hash, tool[:data]
      end
      refute_includes names, "doigts" if task.dig(:unit, :code) > "M12"
    end
  end

  def test_reserved_assessments_never_offer_a_workshop
    each_task do |task|
      %w[IND ASMT RET].each do |role|
        assert_empty Ci::MathsTools.options(task.merge(role: role))
      end
    end
  end

  def test_both_orientation_tools_keep_their_layout_and_the_card_owns_the_direction
    unit = @units.first
    unit[:skills].each_with_index do |skill, index|
      skill[:items].each do |item|
        scene = item[:scene]
        tools = Ci::MathsTools.options(unit: unit, skill: skill, item: item, role: "FREE")
        assert_equal %w[repere_mobile mots_position], tools.map { |tool| tool[:name] }
        layout = %w[table shelf height circle queue distance between path sides].fetch(index)
        tools.each { |tool| assert_equal({ layout: layout, topic: "M01.#{index + 1}" }, tool[:data]) }
        next unless [:path, :line].include?(scene[:layout])
        from_start = item[:prompt].match?(/avant|derrière/)
        assert_equal (from_start == scene[:mirror] ? "droite" : "gauche"), item[:answer]
      end
    end
  end

  def test_missing_start_uses_the_remaining_amount
    unit = @units.find { |u| u[:code] == "M11" }
    skill = unit[:skills].last
    skill[:items].each do |item|
      tools = Ci::MathsTools.options(unit: unit, skill: skill, item: item, role: "FREE")
      starts = tools.filter_map { |tool| tool.dig(:data, :start) }
      assert_equal [item[:prompt].split.last.to_i] * 2, starts
    end
  end

  def test_ten_frame_has_only_visible_operands_and_never_executes_supplied_data
    each_task do |task|
      next unless task.dig(:unit, :code) == "M15" && task.dig(:item, :ui) == "number"
      options = Ci::MathsTools.options(task)
      frame = options.find { |o| o[:name] == "boite_dix" }.fetch(:data)
      a, b = frame.values_at(:a, :b)
      assert_equal "#{a} + #{b} = ?", task[:item][:prompt]
      assert_equal "bridge", frame[:mode]
      assert_equal 10, frame[:capacity]
      refute_includes options.last.dig(:data, :pairs), [a, b]
      invalid = task[:item].merge(scene: { a: 900, b: "<script>" })
      unsupported = Ci::MathsTools.options(task.merge(item: invalid))
      assert_nil unsupported.first.dig(:data, :mode)
      refute_includes JSON.generate(unsupported), "<script>"
    end
  end

  def test_progressive_calculations_approach_the_gap_not_the_total
    unit = @units.find { |u| u[:code] == "M14" }
    skill = unit[:skills].last
    skill[:items].each do |item|
      task = { unit: unit, skill: skill, item: item, role: "FREE" }
      series = Ci::MathsTools.options(task).find { |tool| tool[:name] == "serie_progressive" }[:data]
      a, b = item[:prompt].scan(/\d+/).map(&:to_i)
      delta = (a - b).abs
      assert_equal [[a, delta-3], [a, delta-2], [a, delta-1]], series[:pairs]
      assert_equal a > b ? "−" : "+", series[:sign]
      refute_includes series[:pairs], [a, delta]
    end
  end

  def test_completing_the_frame_uses_the_mangoes_visible_in_the_question
    unit = @units.find { |u| u[:code] == "M15" }
    skill = unit[:skills].last
    skill[:items].each do |item|
      frame = Ci::MathsTools.options(unit: unit, skill: skill, item: item, role: "FREE").first
      assert_equal item[:scene][:count], frame.dig(:data, :start)
      assert_equal "boite_dix", frame[:name]
    end
  end
end
