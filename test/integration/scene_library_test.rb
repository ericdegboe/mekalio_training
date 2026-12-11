require "test_helper"

class SceneLibraryTest < ActionDispatch::IntegrationTest
  test "the gallery shows one visual shared by two independently imported exercises" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation")
    subject = Subject.create!(code: "maths", name: "Mathématiques")
    chapter = Chapter.create!(grade_level: grade, subject: subject, code: "MATH-CI", name: "Mathématiques au CI")
    notion = chapter.notions.create!(code: "N01", name: "Se repérer dans l’espace")
    under = notion.exercises.create!(code: "E01", title: "Sous la table", scene_key: "ENT_01a",
      prompt_text: "Touche la banane sous la table.")
    above = notion.exercises.create!(code: "E02", title: "Sur la table", scene_key: "ENT_01a",
      prompt_text: "Touche la banane sur la table.")
    transfer = notion.exercises.create!(code: "CI-SYN-V1-N01-T03-TRANSFERT",
      title: "Transfert autonome · N01-T03 · Repérer le bon objet.",
      prompt_text: "Description de la nouvelle scène.", metadata: { scene_id: "N01-T03", phase: "transfer", consigne: "Montre le bon objet." })
    notion.curriculum_unit_versions.create!(version_number: 1, title: notion.name,
      course: "Bienvenue dans N01. Ensuite, N02. [Lire les exercices](03_banque_fiches_entrainement.md).", exercises: "Exercices.", assessment: "Évaluation.")
    viewer = User.create!(name: "Observatrice", email: "scenes@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }

    filters = { grade_level_id: grade.id, subject_id: subject.id, split: "train" }
    exercises_path = admin_exercises_path(group: "student", **filters)
    scene_path = admin_scene_path("ENT_01a")
    get exercises_path
    assert_response :success
    assert_select ".sidebar a.is-active[href=?]", admin_catalogue_path
    assert_select ".sidebar a[href=?]", admin_scenes_path, count: 0
    assert_select "main nav a[href=?]", admin_scenes_path, count: 0
    assert_select "main table a[href=?]", scene_path, count: 2
    assert_equal ["Code", "Catégorie", "Sous-notion", "Titre & Consigne", "Scène SVG", "Statut", "Passes", "Version"],
      css_select("main table th").map(&:text)
    assert_select "main table button[aria-controls=?]", "exercise_row_exercise_#{under.id}", text: "M01-PRAC"
    assert_select "main table button[aria-controls=?]", "exercise_row_exercise_#{transfer.id}", text: "M01-IND"
    assert_select "main table turbo-frame[src=?][loading=lazy]", admin_exercise_path(under)
    assert_select "main table td strong", text: "Repérer le bon objet"
    assert_select "main table td", text: "Vérification autonome"
    assert_select "main table a[href=?]", admin_notion_path(notion, from: "catalogue", tab: "unit", section: "cours"),
      text: "Voir le cours", count: 3
    assert_select "main table td > div", text: "Montre le bon objet."
    assert_select "main table td", text: /CI-SYN|N01-T03/, count: 0

    get admin_scenes_path
    assert_response :success
    assert_select ".sidebar a.is-active[href=?]", admin_catalogue_path
    assert_select "main nav a[href=?]", exercises_path, count: 0
    assert_select "main .scene-gallery [data-scene-key=ENT_01a][data-scene-image-only]", count: 1
    assert_select "main .scene-gallery [data-scene-key]", count: SceneLibrary::TITLES.size
    assert_select "main [data-scene-key=N01-T03]", count: 0

    [under, above].each do |exercise|
      get admin_exercise_path(exercise)
      assert_response :success
      assert_select "main [data-scene-key=ENT_01a]", count: 1
      assert_select "main h1", exercise.title
      assert_select "header.topbar nav.catalogue-path" do
        assert_select "a" do |links|
          assert_equal [
            ["Classes", admin_exercises_path(group: "student")],
            [grade.name, admin_exercises_path(group: "student", grade_level_id: grade.id)],
            [subject.name, exercises_path]
          ], links.map { |link| [link.text, link["href"]] }
        end
        assert_select "[aria-current=page]", count: 0
        assert_select "span[aria-hidden=true]", count: 2
      end
      assert_select "main details code", text: exercise.code
      assert_select "main a[href=?]", scene_path, text: "Table et trois bananes"
      assert_match exercise.prompt_text, response.body
    end

    get scene_path
    assert_response :success
    assert_select "main h1", "Table et trois bananes"
    assert_select "main [data-scene-key=ENT_01a][data-scene-image-only]", count: 1
    assert_select "main button[data-copy-text=ENT_01a]", text: "Copier le code"
    assert_select "main a[href=?]", admin_scenes_path, text: "← Toutes les scènes"
    assert_no_match(/Touche la banane/, response.body)

    get admin_catalogue_path(grade_level_id: grade.id, subject_id: subject.id)
    assert_select ".catalogue-unit-code", text: "M01"
    get admin_notion_path(notion, from: "catalogue", tab: "unit")
    assert_select ".catalogue-path [aria-current=page]", text: "M01"
    assert_select ".curriculum-document p", /Bienvenue dans M01. Ensuite, M02/
    assert_select ".curriculum-document a", text: "Lire les exercices"

    get admin_scene_path("VISUEL-INCONNU")
    assert_response :not_found
  end
end
