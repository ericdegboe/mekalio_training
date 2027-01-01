require "test_helper"

class PupilTaskTest < ActiveSupport::TestCase
  test "the zero step belongs to a graduated axis, not to every cross template" do
    unit = CurriculumUnit.new(subject: "MATH", code: "new-unit")
    original = "Place le point."
    axis = ["Départ", "Taille d’un petit pas", "Sens", "Nombre de petits pas", "Premier trait", "Dernier trait"]
    { axis => "#{original} Le premier trait compte pour zéro pas. Seul le nombre écrit est vérifié.",
      ["Suite", "Case 2"] => original }.each do |columns, expected|
      exercise = Exercise.new(curriculum_unit: unit, template_payload: { "family" => "cross" },
        payload: { "source" => { "support" => { "type" => "tableau", "columns" => columns } },
          "interaction" => { "fields" => [{ "type" => "decimal", "label" => "Nombre" }] } })
      task = MekaV2::Pupil::Task.new(exercise)
      assert_equal expected, MekaV2::Pupil::Mathematics::Directions.new(task).prompt(original)
    end
  end

  test "line and certainty cards retain their source indices on a new unit" do
    { "READ" => ["Ligne 3", "Ligne 1", "Ligne 2"],
      "CT" => ["C’est impossible.", "C’est certain.", "C’est possible sans être certain."] }.each do |subject, options|
      unit = CurriculumUnit.new(subject: subject, code: "new-unit")
      task = MekaV2::Pupil::Task.new(Exercise.new(curriculum_unit: unit))
      assert_equal [1, 2, 0], task.option_indices("options" => options)
      assert_equal [0, 1], task.option_indices("options" => ["Autre", "Choix"])
    end
  end

  test "the protected audio stimulus is masked only at whole word boundaries" do
    exercise = Struct.new(:curriculum_unit).new(Struct.new(:subject).new("READ"))
    task = MekaV2::Pupil::Task.new(exercise)
    task.define_singleton_method(:clips) { [{ "text" => "mer", "transcript_visible" => false }] }

    assert_equal "Écoute la . Regarde la lumière et la merlette.", task.visible_text("Écoute la MER. Regarde la lumière et la merlette.")
  end

  test "a short spoken word is hidden as an option without damaging a longer instruction" do
    task = MekaV2::Pupil::Task.new(Exercise.new(curriculum_unit: CurriculumUnit.new(subject: "READ")))
    task.define_singleton_method(:clips) { [{ "text" => "la", "transcript_visible" => false }] }
    assert_empty task.visible_text("La")
    assert_equal "Écoute la question.", task.visible_text("Écoute la question.")
  end

  test "the pupil accepts ordinary casing for physical units and FCFA" do
    grading = MekaV2::Pupil::Grading
    assert_equal "4,5 kg", grading.correct_unit_case("4,5 KG")
    assert_equal "320 FCFA", grading.correct_unit_case("320 fcfa")
    assert_equal "320 FCFA", grading.correct_unit_case("320 f cfa")
    assert_equal "12 cm", grading.correct_unit_case("12 CM")
    assert_equal "2 km", grading.correct_unit_case("2 KM")
    assert_equal "4 mm", grading.correct_unit_case("4 MM")
    assert_equal "2 m", grading.correct_unit_case("2 M")
    assert_equal "12 g", grading.correct_unit_case("12 G")
    assert_equal "20 L", grading.correct_unit_case("20 L")
    %w[dm dam hm mg cg dg ml cl dl].each do |unit|
      answer = grading.correct_unit_case("12 #{unit.upcase}")
      assert_equal "12 #{unit}", answer
      assert_equal [12, :ok], Meka::Input.read_number(answer, { "type" => "entier", "unit" => unit })
    end
  end

  test "the adapter receives the exercise format and a deterministic grading reason" do
    choice = { "type" => "choix", "options" => %w[oui non] }
    templates = {
      "qcm_2" => [choice],
      "qcm_3_4" => [choice, choice],
      "ouvert_maths" => [{ "type" => "fraction", "options" => [] }]
    }
    unit = Struct.new(:code, :subject).new("M-CI-N02", "MATH")
    exercise = Struct.new(:code, :curriculum_unit, :payload).new("meka", unit)
    adapter = Class.new do
      def initialize(**context) = @context = context
      def call = @context
    end
    tutor = MekaV2::Tutor.new(adapter: adapter)
    templates.each do |format, fields|
      exercise.payload = { "interaction" => { "fields" => fields } }
      context = tutor.call(exercise: exercise, field: "fraction", mode: :hint, reasons: { "fraction" => :reduce })
      assert_equal "meka", context.fetch(:exercise_code)
      assert_equal "M-CI-N02", context.fetch(:unit_code)
      assert_equal "MATH", context.fetch(:subject)
      assert_equal format, context.fetch(:format_exercice)
      assert_equal({ "fraction" => :reduce }, context.fetch(:reasons))
    end
  end
end
