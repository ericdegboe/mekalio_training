require "test_helper"

class ReadingInstructionsTest < ActionView::TestCase
  include Admin::ExercisesHelper

  setup do
    @controller.lookup_context.prefixes.unshift("admin/catalogue")
  end

  def task(params, bank: "case_sets.words", prompt: "Lis cette phrase.", engine: "read_material",
           fields_by_id: { "words" => "Les mots", "pause" => "La pause" }, title: "À écouter", text: "Awa va en classe.")
    fields = fields_by_id.map do |id, label|
      { "id" => id, "label" => label, "type" => "choix", "options" => %w[Oui Non] }
    end
    step = { "scene" => "Dans la cour.", "prompt" => prompt,
             "data" => { "parameters" => params.map { |k, v| { "id" => k, "value" => v } } } }
    payload = { "steps" => [step], "interaction" => { "fields" => fields } }
    payload["source"] = { "support" => { "type" => "texte_partage", "title" => title, "text" => text } } if text
    exercise = Exercise.new(template_engine: engine, speech_specs: [], payload: payload,
      template_payload: { "variables" => { "case" => { "source" => bank } }, "family" => "document" })
    if engine == "math_declarative"
      exercise.lesson = Lesson.new(autonomy_contract: { "support_layout" => {}, "task_tools" => { "document" => "visit" } })
    end
    render partial: "admin/catalogue/task_content", locals: { exercise: exercise, show_prompts: true }
  end

  test "R-CI-T02-E04 figures shows the drawing action" do
    task({ "instruction_script" => "Je veux tracer un dessin. Quel bouton choisir ?" },
      bank: "figures", prompt: "Touche le bon bouton.", text: nil)
    assert_select ".spoken-content li", count: 1
    assert_select "[data-stimulus=instruction] span", "Je veux tracer un dessin. Quel bouton choisir ?"
  end

  test "R-CI-T02-E06 figures keeps general and labelled questions" do
    task({ "instruction_script" => "Trouve le mot en haut. Écoute quelle action faire en bas.",
           "instruction_script_action" => "Je veux entendre la consigne. Quel bouton choisir ?",
           "instruction_script_writing" => "Sur la première ligne, montre le mot écrit." },
      bank: "figures", prompt: "Touche les bonnes réponses.", text: nil,
      fields_by_id: { "writing" => "Le mot en haut", "action" => "Le bouton en bas" })
    assert_select ".spoken-content li", count: 3
    assert_select "[data-stimulus=writing] strong", "Le mot en haut"
    assert_select "[data-stimulus=writing] span", "Sur la première ligne, montre le mot écrit."
    assert_select "[data-stimulus=action] strong", "Le bouton en bas"
    assert_select "[data-stimulus=action] span", "Je veux entendre la consigne. Quel bouton choisir ?"
  end

  test "CP2 F03 keeps field order and shows text even with a listening title" do
    task({ "instruction_script_pause" => "Où fais-tu une pause ?", "instruction_script_words" => "Quels mots lis-tu ?",
           "instruction_script_extra" => "Hors champ", "instruction_script" => " Lis   cette phrase. " })
    assert_select ".spoken-content li", count: 2
    assert_select "[data-stimulus=words] strong", "Les mots"
    assert_select "[data-stimulus=words] span", "Quels mots lis-tu ?"
    assert_select "[data-stimulus=words] + [data-stimulus=pause] strong", "La pause"
    assert_select "[data-stimulus=pause] span", "Où fais-tu une pause ?"
    assert_select ".reading-support", "Awa va en classe."
  end

  test "simple prompt and blank fields create no spoken duplicate" do
    task({ "instruction_script" => " Lis\n cette phrase. ", "instruction_script_pause" => "  " }, bank: "figures")
    assert_select ".spoken-content", count: 0
    assert_select ".prompt", "Lis cette phrase."
  end

  test "riddles keep the clue even if it matches the prompt" do
    task({ "instruction_script" => "Lis cette phrase." }, bank: "meanings.ci")
    assert_select ".spoken-content [data-stimulus=instruction] span", "Lis cette phrase."
  end

  test "only actual stimulus legends can be hidden" do
    support = { "type" => "texte_partage", "title" => "À écouter", "text" => "Son 1 · Son 2" }
    assert reading_legend?(support, [1, 2])
    refute reading_legend?(support, [])
    refute reading_legend?(support, [1])
    assert reading_legend?(support.merge("text" => "Carte 1 · Carte 2"), [1, 2, 3, 4])
    refute reading_legend?(support.merge("text" => "Sali se lève."), [1])
  end

  %w[math_declarative ct_context].each do |engine|
    test "#{engine} ignores reading scripts" do
      task({ "instruction_script" => "Question supplémentaire." }, engine: engine, text: nil)
      assert_select ".spoken-content", count: 0
      assert_select ".prompt", "Lis cette phrase."
    end
  end
end
