require "test_helper"

class PupilTableCoverageTest < ActiveSupport::TestCase
  test "a picture hides technical layout and counting rows by default, even with no SVG text" do
    [["A, colonne", "Ligne de B"], ["Portée des chemins", "Milieu A"], ["Paquets de 10", "Bâtonnets seuls"],
      ["Plaques", "Barres"]].each do |columns|
      support = coverage({ "columns" => columns, "rows" => [[3, 4]] })
      assert support.fallback?(material: nil, figures: [{ "labels" => [] }]), columns.inspect
      assert support.fallback?(material: { "subject" => "MATH", "family" => "quantity" }, figures: [])
      refute support.fallback?(material: nil, figures: [])
      assert_includes support.description, "#{columns.first} : 3"
    end
  end

  test "a necessary measurement or a requested table stays available until the board shows it" do
    measurements = { "columns" => ["Ruban AB", "Ruban BC"], "rows" => [[12, 17]], "units" => %w[cm cm] }
    partial = { "labels" => [[50, 50, "AB"], [80, 80, "12 cm"]] }
    refute coverage(measurements).fallback?(material: nil, figures: [partial])
    assert coverage(measurements, "BC mesure 17 cm.").fallback?(material: nil, figures: [partial])
    triangle = coverage(measurements.merge("columns" => ["Côté AB", "Côté BC"]))
    assert triangle.fallback?(material: nil, figures: [partial])
    assert_equal ["AB = 12 cm · BC = 17 cm"], triangle.captions([partial])

    table = { "columns" => ["Jour", "Livres"], "rows" => [["Lundi", 8], ["Mardi", 5]] }
    support = coverage(table, "Lis le tableau.")
    titles = [[20, 20, "Jour"], [100, 20, "Livres"]]
    days = [[20, 80, "Lundi"], [20, 150, "Mardi"]]
    refute support.fallback?(material: nil, figures: [{ "labels" => titles + days }])
    labels = titles + days + [[100, 80, "8"], [100, 150, "5"]]
    assert support.fallback?(material: nil, figures: [{ "labels" => labels }])
  end

  test "a thinking dossier keeps text while a series of pictures keeps its captions" do
    table = { "columns" => ["Jour", "Lieu", "Plantation"], "rows" => [["Lundi", "Près du mur", "Le maïs"]] }
    support = coverage(table, subject: "CT")
    family = MekaV2::VisualMaterial::CT_DOSSIER_FAMILIES.first
    refute support.fallback?(material: { "subject" => "CT", "family" => family }, figures: [])
    refute support.fallback?(material: nil, figures: [{ "label" => "Un jardin" }])
    figures = [{ "label" => "Près du mur, Le maïs" }]
    assert support.fallback?(material: nil, figures: figures)
    assert_equal ["Lundi · Le maïs"], support.captions(figures)
    rows = [["Au départ", "Le jardin est libre"], ["Maintenant", "Le jardin est réservé"]]
    places = coverage({ "columns" => ["Notre enquête", "Information"], "rows" => rows }, subject: "CT")
    images = rows.map { |row| { "label" => row.last } }
    assert_equal ["Au départ · Le jardin est libre", "Maintenant · Le jardin est réservé"], places.captions(images)
  end

  test "a drawing must preserve the associations between labelled values and units" do
    table = { "columns" => ["Ruban A", "Ruban B"], "rows" => [[12, 7]], "units" => ["cm", "cm"] }
    diagram = { "labels" => [[100, 100, "Ruban A"], [400, 100, "Ruban B"], [100, 250, "12 cm"], [400, 250, "7 cm"]] }
    swapped = diagram.merge("labels" => [[100, 100, "Ruban A"], [400, 100, "Ruban B"], [100, 250, "7 cm"], [400, 250, "12 cm"]])
    unlabelled = diagram.merge("labels" => [[100, 250, "12 cm"], [400, 250, "7 cm"]])

    assert_equal 0, coverage(table).duplicate(material: nil, figures: [diagram])
    assert_nil coverage(table).duplicate(material: nil, figures: [swapped])
    assert_nil coverage(table).duplicate(material: nil, figures: [unlabelled])
    assert_nil coverage(table, "Lis le tableau.").duplicate(material: nil, figures: [diagram])
    assert_nil coverage(table).duplicate(material: nil, figures: [])
  end

  test "an operation can replace its operand table when all operands keep their role" do
    table = { "columns" => ["Dividende", "Diviseur"], "rows" => [[42, 6]] }
    assert_equal 0, coverage(table).duplicate(material: nil, figures: [{ "labels" => [[100, 100, "42 ÷ 6"]] }])
    assert_nil coverage(table).duplicate(material: nil, figures: [{ "labels" => [[100, 100, "6 ÷ 42"]] }])
  end

  test "a shared currency legend qualifies the amounts only when it is visible" do
    table = { "columns" => ["Prix d’achat", "Transport"], "rows" => [[7500, 250]], "units" => ["FCFA", "FCFA"] }
    amounts = [[100, 100, "Prix d’achat"], [100, 220, "7\u202f500"], [400, 100, "Transport"], [400, 220, "250"]]

    assert_equal 0, coverage(table).duplicate(material: nil, figures: [{ "labels" => [*amounts, [400, 600, "Montants en FCFA"]] }])
    assert_nil coverage(table).duplicate(material: nil, figures: [{ "labels" => amounts }])
  end

  test "stacked fractions keep their orientation and their operation" do
    table = { "columns" => ["Première fraction", "Second facteur"], "rows" => [["2/7", "3/5"]] }
    diagram = [[95, 350, "2"], [95, 600, "7"], [188, 475, "×"], [282, 350, "3"], [282, 600, "5"]]
    inverted = [[95, 350, "7"], [95, 600, "2"], *diagram.drop(2)]

    assert_equal 0, coverage(table).duplicate(material: nil, figures: [{ "labels" => diagram }])
    assert_nil coverage(table).duplicate(material: nil, figures: [{ "labels" => inverted }])
  end

  private

  def coverage(table, prompt = "Observe la planche.", subject: "MATH")
    unit = Struct.new(:subject).new(subject)
    exercise = Struct.new(:curriculum_unit).new(unit)
    MekaV2::Pupil::TableCoverage.new(table, exercise: exercise, steps: [{ "prompt" => prompt }])
  end
end
