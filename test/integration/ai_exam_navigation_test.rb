require "test_helper"

class AiExamNavigationTest < ActionDispatch::IntegrationTest
  test "reserved cases appear after selecting a class, subject and unit" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation")
    other_grade = GradeLevel.create!(code: "CP2", name: "Cours préparatoire 2")
    maths = Subject.create!(code: "maths", name: "Mathématiques")
    reading = Subject.create!(code: "lecture", name: "Lecture")
    chapter = Chapter.create!(grade_level: grade, subject: maths, code: "MATH-CI", name: "Les formes")
    reading_chapter = Chapter.create!(grade_level: grade, subject: reading, code: "LECT-CI", name: "Les sons")
    Chapter.create!(grade_level: other_grade, subject: maths, code: "MATH-CP2", name: "Les nombres")
    unit = chapter.notions.create!(code: "N02", name: "Trier des formes")
    other_unit = chapter.notions.create!(code: "N03", name: "Former des paires")
    reading_unit = reading_chapter.notions.create!(code: "L01", name: "Écouter")
    validation = unit.exercises.create!(code: "VALIDATION-M02", title: "Validation du tri", prompt_text: "Touche le carré.", split: "val")
    test_case = unit.exercises.create!(code: "TEST-M02", title: "Test du tri", prompt_text: "Touche le triangle.", split: "test",
      metadata: { "evaluation_types" => %w[new_situation error_diagnosis] })
    other_unit.exercises.create!(code: "DIAGNOSTIC-M03", title: "Diagnostic des paires", prompt_text: "Fais une paire.", split: "diag_24")
    reading_unit.exercises.create!(code: "TEST-L01", title: "Test de lecture", prompt_text: "Écoute.", split: "test")
    unit.exercises.create!(code: "TRAIN-M02", title: "Exercice de tri", prompt_text: "Range les cartes.")
    viewer = User.create!(name: "Observatrice", email: "ai-navigation@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }

    grade_filters = { group: "ai", grade_level_id: grade.id }
    subject_filters = grade_filters.merge(subject_id: maths.id)
    unit_filters = subject_filters.merge(notion_id: unit.id)
    unit_path = admin_exercises_path(**unit_filters)
    get admin_exercises_path(group: "ai")
    assert_response :success
    assert_select "main nav[aria-label=Classes] a[href=?]", admin_exercises_path(**grade_filters)
    assert_select "main a[href=?]", admin_exercises_path(group: "ai", grade_level_id: other_grade.id), count: 0
    assert_select "main table", count: 0

    get admin_exercises_path(**grade_filters)
    assert_response :success
    assert_select "main nav[aria-label=Matières] a", count: 2
    assert_select "main a[href=?]", admin_exercises_path(**subject_filters), /Mathématiques/
    assert_select "main table", count: 0

    get admin_exercises_path(**subject_filters)
    assert_response :success
    assert_select "main .catalogue-units a", count: 2
    assert_select "main .catalogue-units a[href=?]", unit_path, /M02.*Trier des formes/
    assert_select "main table", count: 0

    get unit_path
    assert_response :success
    assert_select "main label[for=evaluation_type]", text: "Type de situation"
    assert_select "main select#evaluation_type option[selected][value='']", text: "Toutes les situations (2)"
    assert_select "main select#evaluation_type option[value=unclassified]", text: "À qualifier (1)"
    assert_select "main select#evaluation_type option[value=contrast_pair]", text: "Paire contrastée (0)"
    assert_select "main .table-filter-bar [role=status]", text: "2 situations"
    assert_select "main > .table-wrap tr.exercise-row-summary", count: 2
    assert_select "main table tr[hidden] turbo-frame[src=?]", admin_exercise_path(validation)
    assert_select "main table td", text: "À qualifier"

    get admin_exercises_path(**unit_filters, evaluation_type: "unclassified")
    assert_select "main > .table-wrap tr.exercise-row-summary", count: 1
    assert_select "main > .table-wrap td", text: "À qualifier"
    get admin_exercises_path(**unit_filters, evaluation_type: "contrast_pair")
    assert_select "main > .table-wrap", count: 0
    assert_select "main p", text: "Aucune situation pour cette sélection."

    filtered_path = admin_exercises_path(**unit_filters, evaluation_type: "error_diagnosis")
    get filtered_path, params: { usage: "validation" }
    assert_response :success
    assert_select "main select#evaluation_type option[selected][value=error_diagnosis]", text: "Diagnostic de l’erreur (1)"
    assert_select "main > .table-wrap tr.exercise-row-summary", count: 1
    assert_select "main > .table-wrap td", text: "Test réservé"
    test_path = admin_exercise_path(test_case, evaluation_type: "error_diagnosis")
    frame_id = "exercise_detail_exercise_#{test_case.id}"
    row_id = "exercise_row_exercise_#{test_case.id}"
    assert_select "main table button[aria-expanded=false][aria-controls=?]", row_id, text: "M02-EVAL-DIAG"
    assert_select "main table tr##{row_id}[hidden] td[colspan='9'] turbo-frame##{frame_id}[loading=lazy][src=?]", test_path
    assert_select "main table tr[hidden] a[href=?][data-turbo-frame=_top]", test_path, text: "Ouvrir la fiche complète"

    get test_path, headers: { "Turbo-Frame" => frame_id }
    assert_response :success
    assert_select "turbo-frame##{frame_id}", /Touche le triangle/
    assert_select "turbo-frame##{frame_id} details code", text: test_case.code
    assert_select "main, header.topbar", count: 0

    get admin_exercises_path(**unit_filters, evaluation_type: "new_situation", split: "test")
    assert_select "main form.table-filter-form input[name=split][value=test]"
    assert_select "main .exercise-row-toggle", text: "M02-EVAL-DIAG"
    assert_select "main a[href=?]", admin_exercises_path(**unit_filters, evaluation_type: "new_situation"), text: "Afficher tous les lots"

    get test_path
    assert_select "main h1", text: "M02-EVAL-DIAG — Test du tri"
    assert_select "main details code", text: test_case.code
    assert_response :success
    assert_select "main a[href=?]", filtered_path, text: "← Cas de M02"

    get admin_exercises_path(**unit_filters.merge(subject_id: reading.id))
    assert_response :not_found

    get admin_exercises_path(group: "ai", split: "test")
    assert_response :success
    assert_select "main nav[aria-label=Classes] a[href=?]", admin_exercises_path(**grade_filters, split: "test")
  end
end
