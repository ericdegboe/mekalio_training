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

    get admin_scene_path("TOOL_M08_AMIS10")
    assert_response :success
    assert_select "main [data-scene-key=TOOL_M08_AMIS10][data-scene-image-only]", count: 1
    assert_select "main .scene-reference code", text: "boite_de_10"

    get admin_scene_path("VISUEL-INCONNU")
    assert_response :not_found
  end

  test "unit scenes tab and exercise details render parametric tool scenes for M01 and M02-M22" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation")
    subject = Subject.create!(code: "maths", name: "Mathématiques")
    chapter = Chapter.create!(grade_level: grade, subject: subject, code: "BLOC-2", name: "Nombres 0 à 10")
    m08 = chapter.notions.create!(code: "M08", name: "Les amis du 10")
    m08.curriculum_unit_versions.create!(version_number: 3, title: m08.name,
      course: "# M08 · Les amis du 10\n\nCours.", exercises: "# M08 · Exercices\n\nEx.", assessment: "# M08 · Éval\n\nEv.")
    card = m08.exercises.create!(
      code: "CI-SYN-V2-M08-T01-INIT",
      title: "Exercice · M08-T01 · Ami de 7",
      split: "train",
      scene_key: "M08-T01_INIT",
      prompt_text: "Boîte à 10 avec 7 graines.",
      metadata: {
        "scene_title" => "M08 · Ami de 7",
        "tool_id" => "boite_de_10",
        "tool_state" => { "title" => "M08 · Ami de 7", "tokens_a" => 7 },
        "curriculum_source_codes" => [ "CI-MATH-08-PRAC-02" ]
      }
    )
    viewer = User.create!(name: "Obs", email: "param@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }

    get admin_notion_path(m08, from: "catalogue", tab: "unit", section: "scenes")
    assert_response :success
    assert_select ".scene-gallery [data-tool-scene]", count: 1
    assert_select ".scene-gallery strong", text: "M08 · Ami de 7"

    get admin_notion_path(m08, from: "catalogue", tab: "unit", section: "scenes", scene_key: "M08-T01_INIT")
    assert_response :success
    assert_select "[data-tool-scene]", count: 1
    assert_select ".scene-reference code", text: "boite_de_10"
    assert_select ".scene-reference .badge-green", text: "CI-MATH-08-PRAC-02"

    get admin_exercise_path(card, from: "catalogue", version: 3)
    assert_response :success
    assert_select "main [data-tool-scene]", count: 1
    assert_select "main a[href=?]", admin_notion_path(m08, from: "catalogue", section: "scenes", version: 3, scene_key: "M08-T01_INIT"), text: "M08 · Ami de 7"

    get admin_scene_path("M08-T01_INIT")
    assert_response :success
    assert_select "main [data-tool-scene]", count: 1

    get admin_scene_path("TOOL_L05_RAIL")
    assert_response :success
    assert_select "main .scene-reference code", text: "rail_fusion"

    get admin_scene_path("TOOL_PC03_MACHINE")
    assert_response :success
    assert_select "main .scene-reference code", text: "pc_tri_machine"
  end

  test "v2 situations hide archived v1 by default and surface all three coach evaluation categories" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation")
    subject = Subject.create!(code: "lecture", name: "Lecture")
    chapter = Chapter.create!(grade_level: grade, subject: subject, code: "LECTURE-CI", name: "Parcours annuel de lecture du CI")
    l05 = chapter.notions.create!(code: "L05", name: "Assembler a, l, t et o")
    l05.curriculum_unit_versions.create!(version_number: 3, title: l05.name,
      course: "# L05 · Cours\n\nCours.", exercises: "# L05 · Exercices\n\nEx.", assessment: "# L05 · Éval\n\nEv.")

    l05.exercises.create!(code: "CI-SYN-V1-L05-T01-INIT", title: "Ancienne V1", split: "train", prompt_text: "Ancien QCM V1.")
    v2_train = l05.exercises.create!(
      code: "CI-SYN-V2-L05-T01-INIT", title: "Exercice · L05-T01 · Lire la", split: "train", scene_key: "L05-T01_INIT",
      prompt_text: "Rail avec l et a.",
      metadata: {
        "consigne" => "Lis les lettres de gauche à droite.", "tool_id" => "rail_fusion",
        "tool_state" => { "mode" => "merge", "wagons" => %w[l a], "result" => "la" },
        "planned_profiles" => %w[regle_fausse progres_gradue]
      }
    )
    pair_a = l05.exercises.create!(
      code: "CI-SYN-V2-L05-E02-PAIR-A", title: "Paire A · L05-E02 · Inverser al et la", split: "test", scene_key: "L05-E02_INIT",
      prompt_text: "Rail avec al et la.",
      metadata: {
        "consigne" => "Touche la carte qui fait la.", "paire_id" => "L05-PAIR-TEST",
        "contrast_case" => { "slot" => "A", "profile" => "regle_fausse", "child_action" => "Touche al", "telemetry" => "tap_choice_3", "expected_coach_focus" => "Comparer ordre", "expected_tool" => "comparer_inversion" },
        "tool_id" => "rail_fusion", "tool_state" => { "mode" => "invert", "pair" => %w[la al] },
        "evaluation_types" => %w[contrast_pair error_diagnosis], "primary_evaluation_type" => "contrast_pair"
      }
    )
    l05.exercises.create!(
      code: "CI-SYN-V2-L05-E02-TRANSFERT", title: "Transfert · L05-E02 · Lire ta", split: "test", scene_key: "L05-E02_TRANSFERT",
      prompt_text: "Rail avec ta et at.",
      metadata: {
        "consigne" => "Touche la carte qui fait ta.",
        "tool_id" => "rail_fusion", "tool_state" => { "mode" => "invert", "pair" => %w[ta at] },
        "evaluation_types" => %w[new_situation], "primary_evaluation_type" => "new_situation"
      }
    )

    viewer = User.create!(name: "ObsV2", email: "v2situations@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }

    # Active V2 by default hides V1 archive
    get admin_notion_path(l05, from: "catalogue", tab: "unit", section: "entrainement")
    assert_response :success
    assert_match "Lis les lettres de gauche à droite", response.body
    assert_no_match(/Ancienne V1/, response.body)

    # Archive V1 toggle shows legacy EXP-11 card
    get admin_notion_path(l05, from: "catalogue", tab: "unit", section: "entrainement", sit_gen: "v1")
    assert_response :success
    assert_match "Ancienne V1", response.body

    # Coach evaluation tab displays all 3 categories (Diagnostic, Situation nouvelle, Paire contrastée)
    get admin_notion_path(l05, from: "catalogue", tab: "unit", section: "evaluation_ia")
    assert_response :success
    assert_match "Diagnostic de l’erreur (1)", response.body
    assert_match "Situation nouvelle (1)", response.body
    assert_match "Paire contrastée (1)", response.body

    # Detail views display planned profiles and contrast pair callout
    get admin_exercise_path(v2_train, from: "catalogue", version: 3)
    assert_response :success
    assert_match "Idée fausse tenace", response.body
    assert_match "Progrès partiel / étayage gradué", response.body

    get admin_exercise_path(pair_a, from: "catalogue", version: 3)
    assert_response :success
    assert_match "Paire contrastée · Cas A (L05-PAIR-TEST)", response.body
    assert_match "comparer_inversion", response.body
  end
end
