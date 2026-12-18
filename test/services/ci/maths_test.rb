# frozen_string_literal: true

# Also runs in isolation with ruby test/services/ci/maths_test.rb.
require "minitest/autorun"
require_relative "../../../app/models/ci"
require_relative "../../../app/services/ci/maths"

class Ci::MathsTest < Minitest::Test
  def setup
    @units = Ci::Maths.units
    @items = @units.flat_map { |unit| unit[:skills] }.flat_map { |skill| skill[:items] }
  end

  def test_each_skill_reserves_fresh_material_for_independent_work
    assert_equal ("M01".."M22").to_a, @units.map { |unit| unit[:code] }
    @units.each do |unit|
      unit[:skills].each do |skill|
        items = skill.fetch(:items)
        assert_equal %w[PRAC PRAC IND IND ASMT ASMT RET], items.map { |item| item[:kind] }
        assert_equal items.size, items.uniq { |item| item.values_at(:prompt, :scene, :options) }.size, skill[:title]
      end
    end
  end

  def test_numbers_and_signs_do_not_appear_before_their_first_lesson
    early = @units.first(3).flat_map { |unit| unit[:skills] }.flat_map { |skill| skill[:items] }
    early.each { |item| refute_match(/[0-9]/, item[:prompt]) }
    @units.first(8).each do |unit|
      unit[:skills].each do |skill|
        skill[:items].each { |item| refute_match(/[+−=]/, item[:prompt]) }
      end
    end
  end

  def test_arithmetic_and_inequality_answer_keys
    @items.each do |item|
      answer = item[:answer]
      scene = item[:scene] || {}
      if scene[:type] == :compare
        expected = case answer
        when ">" then scene[:a] > scene[:b]
        when "<" then scene[:a] < scene[:b]
        when "=" then scene[:a] == scene[:b]
        end
        assert expected, scene.inspect
      elsif scene[:type] == :column
        assert_equal scene[:a] + scene[:b], Integer(answer)
        assert_includes 0..9, scene[:a] % 10 + scene[:b].remainder(10)
      elsif item[:prompt].include?("=")
        equality = item[:prompt].sub("?", answer)
        expr, result = equality.split(" = ").sort_by(&:size).reverse
        a, sign, b = expr.split
        assert_includes ["+", "−"], sign
        assert_equal Integer(result), Integer(a).public_send(sign == "+" ? :+ : :-, Integer(b)), equality
      end
    end
  end

  def test_m15_preserves_two_groups_and_crosses_ten
    scenes = @units.fetch(14)[:skills].flat_map { |skill| skill[:items] }
      .select { |item| item[:ui] == "number" }
    assert_includes scenes.map { |item| item[:prompt] }, "9 + 5 = ?"
    assert_includes scenes.map { |item| item[:prompt] }, "8 + 5 = ?"
    scenes.each do |item|
      a, b = item[:scene].values_at(:a, :b)
      assert_operator 10 - a, :>, 0
      assert_operator b - (10 - a), :>, 0
      assert_equal item[:answer], (a + b).to_s
    end
  end
end
