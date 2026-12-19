# frozen_string_literal: true

require "test_helper"

class Meka::ExerciseTest < ActiveSupport::TestCase
  def fields
    { code: "task-11", grade: "CE2", subject: "READ", unit: nil, role: "HOMEWORK",
      source: { kind: "homework", reference: "page-local" }, skill: "Identifier un personnage",
      prerequisites: [], modality: "saisie_clavier", interaction: Meka::Exercise.single(kind: "text", manual: true),
      steps: [{ scene: "", prompt: "Qui rend visite à Lala ?" }],
      correction: {}, pedagogy: { method: "Chercher un indice" } }
  end

  def build(**changes)
    changes[:interaction] = Meka::Exercise.single(changes[:interaction]) if changes.key?(:interaction)
    Meka::Exercise.new(**fields.merge(changes))
  end

  test "stable revision, deep immutability and opt-in student projection" do
    data = fields
    exercise = Meka::Exercise.new(**data)
    data[:steps][0][:scene] = "nouveau"
    assert_empty exercise.public_step[:scene]
    assert_equal exercise.revision, build(source: fields[:source].to_a.reverse.to_h).revision
    refute_equal exercise.revision, build(pedagogy: { method: "Autre" }).revision
    assert_raises(FrozenError) { exercise.steps.first[:scene] << "modification" }
    assert_raises(ArgumentError) { exercise.as_json }
    assert_raises(ArgumentError) { exercise.public_step(-1) }
    assert_raises(ArgumentError) { build(grade: "6e") }
    assert_raises(ArgumentError) { build(subject: "OTHER") }
    assert_raises(ArgumentError) { build(interaction: { kind: "text", answer: "x" }) }
    assert_raises(ArgumentError) { build(correction: { answer: "copie" }) }
    assert_raises(ArgumentError) { build(role: "PRAC") }
    assert_raises(ArgumentError) { Meka::Exercise.from_record(exercise.record.merge(schema: "version-inconnue")) }
    assert_raises(ArgumentError) { build(steps: [{ scene: "", prompt: "Observe.", visual: { expected: 7 } }]) }
  end

  test "the constructor and JSON importer normalize nested values identically" do
    exercise = build(pedagogy: { "approaches" => [{ "tool" => :cards, steps: [:look] }] })
    restored = Meka::Exercise.from_record(JSON.parse(JSON.generate(exercise.record)))
    assert_equal exercise.record, restored.record
    assert_equal exercise.revision, restored.revision
    assert_equal({ tool: "cards", steps: ["look"] }, exercise.pedagogy[:approaches].first)
    assert_raises(FrozenError) { restored.pedagogy[:approaches][0][:steps].first << "x" }
    assert_raises(ArgumentError) { build(pedagogy: { "x" => 1, x: 2 }) }
    assert_raises(ArgumentError) { build(pedagogy: { 2 => "deux" }) }
    assert_raises(ArgumentError) { build(pedagogy: { quantity: Rational(1, 2) }) }
    assert_raises(ArgumentError) { build(pedagogy: { quantity: Float::INFINITY }) }
    assert_raises(ArgumentError) { Meka::Exercise.from_record(exercise.record.merge("grade" => "CE1")) }
  end

  test "selection mode is restricted to a selection and dates have their own control" do
    selection = { kind: "select", manual: true, ranges: [[0, 3]], selection: "word" }
    assert_equal Meka::Exercise.single(selection), build(interaction: selection).public_step[:interaction]
    assert_equal "range", build(interaction: selection.merge(selection: "range")).primary_field[:selection]
    assert_raises(ArgumentError) { build(interaction: selection.merge(selection: "letter")) }
    assert_raises(ArgumentError) { build(interaction: { kind: "text", manual: true, selection: "word" }) }
    assert_equal "date", build(interaction: { kind: "date", manual: true }).primary_field[:kind]
  end

  test "a worksheet preserves shared text, question order, page regions and uncertainty privately" do
    one = { id: "q1", supports: ["récit"], exercise: build, region: [0, 0, 1, 0.25], student_work: "trace manuscrite" }
    two = { id: "q2", requires: ["q1"], supports: ["récit"], exercise: build(code: "task-12",
      steps: [{ scene: "", prompt: "Lis.", mask: true }, { scene: "", prompt: "Quel indice ?", mask: true }]) }
    three = { id: "q3", clarification: "Peux-tu montrer le bas de la feuille ?" }
    sheet = ->(*qs) { Meka::Worksheet.new(document: "feuille", page: 2, supports: { "récit" => "Un texte" }, questions: qs) }
    page = sheet.call(one, two, three)
    restored = Meka::Worksheet.from_record(JSON.parse(JSON.generate(page.record)))
    assert_equal page.public_question("q1"), restored.public_question("q1")
    assert_equal page.record, restored.record
    assert_equal ["Un texte"], page.public_question("q2")[:supports]
    assert_empty page.public_question("q2", 1)[:supports]
    assert_equal "clarify", page.public_question("q3")[:phase]
    assert_raises(ArgumentError) { page.public_question("q3", 999) }
    assert_raises(ArgumentError) { page.public_question("q3", 0.0) }
    refute_includes page.public_question("q1").to_json, "manuscrite"
    assert_equal "trace manuscrite", page.record.dig(:questions, 0, :student_work)
    assert_raises(ArgumentError) { page.as_json }
    assert_raises(ArgumentError) { sheet.call(two, one) }
    assert_raises(ArgumentError) { sheet.call(one, one) }
    assert_raises(ArgumentError) { sheet.call(one.merge(region: [0.7, 0.5, 0.6, 0.1])) }
    assert_raises(ArgumentError) { sheet.call(one.merge(supports: ["absent"])) }
    assert_raises(ArgumentError) { sheet.call(three.merge(exercise: build)) }
  end

  test "a worksheet isolates and freezes each question and support" do
    text = +"Un texte"
    ids = [+"support"]
    answer = +"réponse manuscrite"
    sheet = Meka::Worksheet.new(document: "page", page: 1, supports: { "support" => text },
      questions: [{ id: "q", supports: ids, student_work: answer, exercise: build }])
    text.clear
    ids.first.clear
    answer.clear
    assert_predicate sheet, :frozen?
    questions = sheet.instance_variable_get(:@questions)
    assert_predicate questions, :frozen?
    assert_raises(FrozenError) { questions["q"][:supports].first.clear }
    assert_raises(FrozenError) { questions["q"][:student_work].clear }
    assert_raises(FrozenError) { sheet.public_question("q")[:supports].first.clear }
    sheet.record[:questions].first[:student_work].clear
    assert_equal "réponse manuscrite", sheet.record.dig(:questions, 0, :student_work)
    assert_equal ["Un texte"], sheet.public_question("q")[:supports]
  end

  test "multiple reading stages keep their shared support until recall" do
    steps = [{ scene: "", prompt: "Lis.", mask: true },
             { scene: "La suite", prompt: "Relis.", mask: true },
             { scene: "", prompt: "Finis.", mask: true, hide_supports: false },
             { scene: "Question", prompt: "Raconte.", mask: true, hide_supports: true }]
    sheet = Meka::Worksheet.new(document: "page", page: 1, supports: { "r" => "Récit" },
      questions: [{ id: "q", supports: ["r"], exercise: build(steps: steps) }])
    3.times { |stage| assert_equal ["Récit"], sheet.public_question("q", stage)[:supports] }
    assert_empty sheet.public_question("q", 3)[:supports]
    assert_raises(ArgumentError) { build(steps: [steps.first.merge(hide_supports: "false")]) }
  end

  test "uncertain handwriting leaves a legible question available while uncertain data block it" do
    sheet = ->(*qs) { Meka::Worksheet.new(document: "page", page: 1, supports: {}, questions: qs) }
    one = { id: "a", exercise: build, student_work: "trace privée", uncertain_field: "student_work",
            clarification: "Que voulais-tu écrire ?" }
    two = one.merge(id: "b", uncertain_field: "datum", clarification: "Quel prénom est imprimé ?")
    page = sheet.call(one, two)
    restored = Meka::Worksheet.from_record(JSON.parse(JSON.generate(page.record)))
    assert_equal page.record, restored.record
    assert_equal "answer", restored.public_question("a")[:phase]
    assert_equal one[:clarification], restored.public_question("a")[:clarification]
    assert_equal one[:exercise].public_step[:prompt], restored.public_question("a")[:prompt]
    refute_includes restored.public_question("a").to_json, "trace privée"
    assert_equal({ phase: "clarify", prompt: two[:clarification] }, restored.public_question("b"))
    assert_raises(ArgumentError) { restored.public_question("b", 1) }
    assert_raises(ArgumentError) { sheet.call(one.except(:exercise)) }
    assert_raises(ArgumentError) { sheet.call(one.except(:clarification)) }
    assert_raises(ArgumentError) { sheet.call(one.merge(uncertain_field: "solution")) }
    practice = build(unit: "CE2-L01", role: "PRAC", source: { kind: "catalogue" }, correction: { answer: "Lala" })
    assert_raises(ArgumentError) { sheet.call(one.merge(exercise: practice)) }
  end
end
