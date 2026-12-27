require "test_helper"

class CatalogueNavigationTest < ActionDispatch::IntegrationTest
  test "a viewer can open a subject directly from the catalogue and reach the latest curriculum documents" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation", age_range: "6 à 7 ans", position: 1)
    other_grade = GradeLevel.create!(code: "CP2", name: "Cours préparatoire 2", position: 2)
    empty_grade = GradeLevel.create!(code: "CE1", name: "Cours élémentaire 1", position: 3)
    reading = Subject.create!(code: "lecture", name: "Lecture", position: 2)
    maths = Subject.create!(code: "maths", name: "Mathématiques", position: 1)
    chapter = Chapter.create!(grade_level: grade, subject: reading, code: "LECTURE-CI", name: "Lecture au CI")
    unit = chapter.notions.create!(code: "L01", name: "Se repérer dans le livre")
    [1, 2].each do |number|
      unit.curriculum_unit_versions.create!(version_number: number, title: "Se repérer dans le livre",
        course: "Cours pour la version #{number}. [Voir les exercices](02_exercices.md).", exercises: "Chercher la couverture.", assessment: "Montrer le dos du livre.")
    end
    former_chapter = Chapter.create!(grade_level: grade, subject: reading, code: "LEC-1", name: "Ancienne amorce")
    former_unit = former_chapter.notions.create!(code: "L01", name: "Sons d’attaque")
    Chapter.create!(grade_level: other_grade, subject: reading, code: "L1", name: "Lire au CP2")
    Chapter.create!(grade_level: other_grade, subject: maths, code: "M1", name: "Les nombres")
    viewer = User.create!(name: "Observateur", email: "catalogue@example.invalid", role: "viewer",
      code: "OBS-CAT", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }
    assert_response :redirect

    grade_anchor = "grade_level_#{grade.id}"
    grade_path = admin_catalogue_path(anchor: grade_anchor)
    program_path = admin_catalogue_path(grade_level_id: grade.id, subject_id: reading.id)
    get admin_catalogue_path
    assert_response :success
    assert_equal [grade.name, other_grade.name, empty_grade.name], css_select("main section.catalogue-grade h2").map(&:text)
    assert_select "main section##{grade_anchor}" do
      assert_select ".catalogue-grade-heading .text-muted", text: "6 à 7 ans"
      assert_select "ul a[href=?] strong", program_path, text: "Lecture", count: 1
      assert_select "ul a", count: 1
    end
    assert_select "main section#grade_level_#{other_grade.id}" do
      assert_select "ul a strong" do |subjects|
        assert_equal %w[Mathématiques Lecture], subjects.map(&:text)
      end
      assert_select "ul a[href=?]", admin_catalogue_path(grade_level_id: other_grade.id, subject_id: maths.id), count: 1
      assert_select "ul a[href=?]", admin_catalogue_path(grade_level_id: other_grade.id, subject_id: reading.id), count: 1
    end
    assert_select "main section#grade_level_#{empty_grade.id} p", /ne sont pas encore disponibles/
    assert_select 'main a[href*="/admin/notions/"]', count: 0

    get admin_catalogue_path(grade_level_id: grade.id)
    assert_redirected_to grade_path
    get admin_catalogue_path(grade_level_id: grade.id, subject_id: maths.id)
    assert_response :not_found

    get program_path
    assert_response :success
    assert_select ".catalogue-path a[href=?]", grade_path, text: grade.name
    latest_path = admin_notion_path(unit, from: "catalogue", tab: "unit", version: 2)
    assert_select "main a[href=?]", latest_path, count: 1
    assert_select "main a[href^=?]", admin_notion_path(former_unit), count: 0
    assert_select "main a[href=?]", admin_notion_path(unit, from: "catalogue", tab: "unit", version: 1), count: 0

    get latest_path
    assert_response :success
    assert_select 'main #cours[aria-labelledby="curriculum-tab-cours"]', /Cours pour la version 2/
    assert_select "main #cours > h2", count: 0
    assert_select "main #exercices, main #evaluation, main #avis", count: 0
    assert_select 'nav[aria-label="Documents de l’unité"] a[aria-current="page"]', text: "Cours"
    documents = {
      "exercices" => ["Exercices", /Chercher la couverture/],
      "evaluation" => ["Évaluation de l’élève", /Montrer le dos du livre/],
      "avis" => ["Avis enseignants", /Aucun avis enseignant soumis/]
    }
    documents.each do |section, (label, content)|
      assert_select 'nav[aria-label="Documents de l’unité"] a', text: label do |link|
        path = link.first["href"]
        assert_equal section, Rack::Utils.parse_query(URI.parse(path).query).fetch("section")
        assert_nil URI.parse(path).fragment
      end
    end
    exercises_path = admin_notion_path(unit, from: "catalogue", tab: "unit", version: 2, section: "exercices")
    assert_select "main #cours a[href=?]", exercises_path, text: "Voir les exercices"
    documents.each do |section, (label, content)|
      get admin_notion_path(unit, from: "catalogue", tab: "unit", version: 2, section: section)
      assert_response :success
      assert_select "main ##{section}[aria-labelledby=curriculum-tab-#{section}]", content
      assert_select "main ##{section} > h2", count: 0
      if section == "exercices"
        assert_select "main #exercices > p", /ENT · Exercice d’entraînement/
      elsif section == "evaluation"
        assert_select "main #evaluation > p", /BIL-A \/ BIL-B.*VA.*RD/
      end
      other_sections = (%w[cours exercices evaluation avis] - [section]).map { |other| "main ##{other}" }.join(", ")
      assert_select other_sections, count: 0
      assert_select 'nav[aria-label="Documents de l’unité"] a[aria-current="page"]', text: label
    end
    assert_select 'main a[href*="tab=ai_tests"]', count: 0
    assert_select "header.topbar nav.catalogue-path a[href=?]", program_path

    card = unit.exercises.create!(code: "TRAIN", title: "Trouver la couverture", prompt_text: "Touche la couverture.", scene_key: "ENT_01a")
    foreign = former_unit.exercises.create!(code: "ARCHIVE", title: "Ancien exercice", prompt_text: "Cherche le son.", scene_key: "ENT_07a")
    unit.exercises.create!(code: "TEST", title: "Tester un indice", prompt_text: "Écoute.", split: "diag_24")
    dialogue = unit.simulated_dialogues.create!(code: "PARCOURS-A", exercise: card)
    former_unit.simulated_dialogues.create!(code: "AUTRE", exercise: foreign)
    context = { from: "catalogue", tab: "unit", version: 2 }

    training_list_path = admin_notion_path(unit, **context, section: "entrainement")
    get training_list_path
    assert_select "header.topbar nav.catalogue-path a[href=?]", program_path
    training_path = admin_exercise_path(card, from: "catalogue", version: 2)
    training_frame_id = "exercise_detail_exercise_#{card.id}"
    assert_select "main .training-exercises-table tr.exercise-row-summary", count: 1
    assert_select "main .training-exercises-table button[aria-expanded=false][aria-controls=?]", "exercise_row_exercise_#{card.id}"
    assert_select "main tr[hidden] turbo-frame##{training_frame_id}[loading=lazy][src=?]", training_path
    assert_select "main tr[hidden] a[href=?][data-turbo-frame=_top]", training_path, text: "Ouvrir la fiche complète"
    assert_select "main [data-scene-key]", count: 0

    get training_path
    assert_response :success
    assert_select "header.topbar nav.catalogue-path" do
      assert_select "a" do |links|
        assert_equal [
          ["Classes", admin_catalogue_path],
          [grade.name, grade_path],
          [reading.name, program_path],
          [unit.display_code, latest_path],
          ["Situations d’entraînement", training_list_path]
        ], links.map { |link| [link.text, link["href"]] }
      end
      assert_select "[aria-current=page]", count: 0
      assert_select "span[aria-hidden=true]", count: 4
    end
    assert_select "main h1", text: card.training_title

    get training_path, headers: { "Turbo-Frame" => training_frame_id }
    assert_response :success
    assert_select "turbo-frame##{training_frame_id}", /Consigne exacte/
    assert_select "turbo-frame##{training_frame_id} [data-scene-key=ENT_01a]"
    assert_select "turbo-frame##{training_frame_id}", /Touche la couverture/
    assert_select "main, header.topbar", count: 0

    get admin_notion_path(unit, **context, section: "evaluation_ia")
    assert_select "#curriculum-tab-evaluation_ia[aria-current=page]", text: "Situations d’évaluation du coach"
    assert_select "main select#evaluation_type option[selected][value='']", text: "Toutes les situations (1)"
    assert_select "main form.table-filter-form[action=?]", admin_notion_path(unit) do
      assert_select "input[name=section][value=evaluation_ia]"
      assert_select "input[name=version][value='2']"
    end
    assert_select "main table tr.exercise-row-summary", count: 1
    assert_select "main table .exercise-row-toggle", text: "L01-EVAL-DIAG"
    get admin_notion_path(unit, **context, section: "scenes")
    assert_select "main .scene-gallery [data-scene-key=ENT_01a]", count: 1
    assert_select "main .scene-gallery [data-scene-key=ENT_07a]", count: 0
    get admin_notion_path(unit, **context, section: "scenes", scene_key: "ENT_07a")
    assert_response :not_found

    get admin_notion_path(unit, **context, section: "data")
    group_path = admin_notion_path(unit, **context, section: "data", exercise_id: card.id)
    detail_path = admin_dialogue_path(dialogue, from: "catalogue", version: 2)
    detail_frame_id = "synthetic_dialogue_detail_simulated_dialogue_#{dialogue.id}"
    assert_select "main .table-filter-form[action=?]", admin_notion_path(unit) do
      assert_select "input[name=section][value=data]"
      assert_select "input[name=version][value='2']"
      assert_select "select[name=exercise_id] option[selected][value='']", text: "Toutes les catégories"
    end
    assert_select "main .synthetic-dialogues .exercise-row-toggle[aria-expanded=false]", text: "PARCOURS-A"
    assert_select "main .synthetic-dialogues tbody tr[hidden] turbo-frame##{detail_frame_id}[loading=lazy][src=?]", detail_path
    assert_select "main a[href=?]", group_path, count: 0
    get group_path, headers: { "Turbo-Frame" => "curriculum_unit" }
    assert_select "turbo-frame#curriculum_unit select[name=exercise_id] option[selected][value=?]", card.id.to_s
    assert_select "turbo-frame#curriculum_unit .synthetic-dialogues a[href=?]", detail_path
    get detail_path, headers: { "Turbo-Frame" => detail_frame_id }
    assert_response :success
    assert_select "turbo-frame##{detail_frame_id} h2", /Trace tour par tour/
    assert_select "main, header.topbar", count: 0
    get admin_notion_path(unit, **context, section: "data", exercise_id: foreign.id)
    assert_response :not_found

    get exercises_path, headers: { "Turbo-Frame" => "curriculum_unit" }
    assert_response :success
    assert_select "turbo-frame#curriculum_unit #exercices", /Chercher la couverture/
    assert_select "main, header.topbar, #cours, #evaluation, #avis", count: 0
    assert_select 'nav[aria-label="Documents de l’unité"] a[aria-current="page"]', text: "Exercices"
  end
end
