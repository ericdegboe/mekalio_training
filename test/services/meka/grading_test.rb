# frozen_string_literal: true

require "test_helper"

class Meka::GradingTest < ActiveSupport::TestCase
  def expression_status(input, model, unit = nil)
    field = { "type" => "expression", "required" => true, "unit" => unit, "options" => [] }
    control = { "mode" => "automatique", "rule" => "expression_structuree", "reference" => model, "model" => model }
    Meka::Grading.judge(input, field, control)
  end

  test "typed multiplication distinguishes an invalid operation from an unfinished one" do
    model = { "operator" => "×", "operands" => [{ "value" => 175, "unit" => "FCFA" }, 6] }
    ["175 + 6", "175 F CFA + 6", "175 FCFA − 6", "175 FCFA × 6 = 1051 FCFA"].each do |input|
      assert_equal "incorrect", expression_status(input, model, "FCFA"), input
    end
    assert_equal "a_preciser", expression_status("175 FCFA + ", model, "FCFA")
    assert_equal "manquant", expression_status(" ", model, "FCFA")
    assert_equal "juste", expression_status("6 × 175 F CFA = 1 050 FCFA", model, "FCFA")
    assert_equal "juste", expression_status("175 × 6", model, "FCFA")
  end

  test "implicit units retain operand positions when numbers coincide" do
    model = { "operator" => "−", "operands" => [{ "value" => 6, "unit" => "m" }, { "value" => 6, "unit" => "dm" }] }
    assert_equal "juste", expression_status("6 − 6 dm = 54 dm", model, "dm")
    assert_equal "juste", expression_status("6 − 6", model, "dm")
    assert_equal "incorrect", expression_status("6 dm − 6 m", model, "dm")
  end

  test "a division by zero is a wrong operation even on an addition task" do
    model = { "operator" => "+", "operands" => [73, 0] }
    ["73 ÷ 0", "73/0", "73 : 0"].each { |input| assert_equal "incorrect", expression_status(input, model), input }
    assert_equal "a_preciser", expression_status("73 ÷", model)
    assert_raises(ArgumentError) { Meka::Units.combine("div", quantity(7, nil), quantity(0, nil)) }
    assert_equal "juste", expression_status("73 + 0", model)
  end

  test "numeric equality permits a fractional result with spaces" do
    model = { "operator" => "+", "operands" => ["1/6", "1/4"] }
    assert_equal "juste", expression_status("1 / 6 + 1 / 4 = 5 / 12", model)
    assert_equal "incorrect", expression_status("1 / 6 + 1 / 4 = 5 / 13", model)
    assert_equal "a_preciser", expression_status("1/6 + 1/4 = 5 / ", model)
    assert_equal "a_preciser", expression_status("1/6 + 1/4 = 1 + 1", model)
  end

  test "a required unit rejects the wrong dimension and accepts the unit already printed" do
    field = { "type" => "entier", "required" => true, "unit" => "dm³", "options" => [], "unit_required" => true }
    control = { "mode" => "automatique", "rule" => "formule", "reference" => 73 }
    %w[dm dm² L].each do |unit|
      assert_equal "incorrect", Meka::Grading.judge("73 #{unit}", field, control)
    end
    assert_equal "juste", Meka::Grading.judge("73", field, control)
    assert_equal "juste", Meka::Grading.judge("73 dm³", field, control)
    assert_equal "a_preciser", Meka::Grading.judge("73 !", field, control)
    field["unit_required"] = false
    assert_equal "juste", Meka::Grading.judge("73 L", field, control)
    assert_equal "a_preciser", Meka::Grading.judge("73 dm²", field, control)
  end

  test "unit grammar handles franc CFA and composed rates without interpreting unlabelled francs" do
    assert_equal Meka::Units.spec("FCFA/kg"), Meka::Units.spec("F CFA / kg")
    assert_equal Meka::Units.spec("FCFA"), Meka::Units.spec("F\u00a0CFA")
    refute_equal Meka::Units.spec("FCFA"), Meka::Units.spec("F")
    assert_equal 45, Meka::Input.number("45 F / kg", { "type" => "entier", "unit" => "F/kg" })
    assert_equal 72, Meka::Input.number("20 m / s", { "type" => "entier", "unit" => "km/h" })
    assert_nil Meka::Input.number("3 F C F A", { "type" => "entier", "unit" => "FCFA" })
    model = { "operator" => "×", "operands" => [{ "value" => 340, "unit" => "FCFA/kg" }, { "value" => 3, "unit" => "kg" }] }
    assert_equal "juste", expression_status("340 F CFA / kg × 3 kg = 1020 FCFA", model, "FCFA")
    assert_equal "incorrect", expression_status("340 F / kg × 3 kg = 1020 FCFA", model, "FCFA")
  end

  test "calendar dates stay calendar dates with single digit day or month" do
    assert_equal [9, 7, 2026], Meka::Input.calendar("9/7/2026")
    assert_equal [9, 7, nil], Meka::Input.calendar("09/7")
    assert_equal [9, 7, nil], Meka::Input.calendar("9/07")
    ["9", "9/7/26", "0/7", "4/0", "31/4/2025", "29/2/2025", "009/7/2026"].each do |invalid|
      assert_nil Meka::Input.calendar(invalid), invalid
    end
    assert_equal [29, 2, 2028], Meka::Input.calendar("29/2/2028")
  end

  test "grouping compatible units keeps a dimensionless quotient and an exact remainder" do
    [[3, "m", 42, "cm", 7, 6], [4, "L", 65, "cL", 6, 10],
     [1270, "g", 1, "kg", 1, 270], [2, "m²", 3000, "cm²", 6, 2000]].each do |a, u, b, v, q, r|
      dividend, divisor = quantity(a, u), quantity(b, v)
      quotient = Meka::Units.combine("quo", dividend, divisor)
      remainder = Meka::Units.combine("mod", dividend, divisor)
      assert_equal q, Meka::Units.convert(quotient, nil)
      assert_equal r, Meka::Units.convert(remainder, u == "g" ? u : v)
      assert_equal dividend.amount, quotient.amount * divisor.amount + remainder.amount
      assert_operator remainder.amount, :<, divisor.amount
    end
  end

  test "addition and subtraction carry the finer unit through partition" do
    large = quantity(3, "L")
    small = quantity(65, "cL")
    count = quantity(7, nil)
    [Meka::Units.combine("add", large, small), Meka::Units.combine("add", small, large)].each do |sum|
      assert_equal 52, Meka::Units.convert(Meka::Units.combine("quo", sum, count), "cL")
      assert_equal 1, Meka::Units.convert(Meka::Units.combine("mod", sum, count), "cL")
    end
    difference = Meka::Units.combine("sub", large, small)
    assert_equal 33, Meka::Units.convert(Meka::Units.combine("quo", difference, count), "cL")
    assert_equal 4, Meka::Units.convert(Meka::Units.combine("mod", difference, count), "cL")
    assert_raises(ArgumentError) { Meka::Units.combine("mod", large, quantity(0, "cL")) }
    assert_raises(ArgumentError) { Meka::Units.combine("quo", large, quantity(7, "m")) }
    assert_raises(ArgumentError) { Meka::Units.combine("quo", large, quantity("0.5", nil)) }
  end

  test "untrusted answer keys and a malformed source formula are rejected" do
    assert_equal({ status: "bloque" }, Meka::Grading.grade({ "schema" => "meka.exercise/2" }.freeze, {}))
    node = { "op" => "add", "args" => [{ "param" => "weight" }, { "param" => "cost" }] }
    params = { "weight" => { "value" => 7, "unit" => "kg" }, "cost" => { "value" => 37, "unit" => "F" } }
    assert_raises(ArgumentError) { Meka::Proofs.evaluate(node, { params: params }) }
  end

  private

  def quantity(amount, unit)
    Meka::Units.measure(amount, unit)
  end
end
