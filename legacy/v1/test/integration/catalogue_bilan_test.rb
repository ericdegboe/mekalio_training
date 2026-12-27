require "test_helper"

class CatalogueBilanTest < ActionDispatch::IntegrationTest
  test "bilan cards are linked only on the matching assessment questions" do
    grade = GradeLevel.create!(code: "CI", name: "Cours d’initiation")
    subject = Subject.create!(code: "maths", name: "Mathématiques")
    chapter = Chapter.create!(grade_level: grade, subject: subject, code: "MATH-CI", name: "Mathématiques au CI")
    notion = chapter.notions.create!(code: "N01", name: "Se repérer dans l’espace")
    assessment = <<~MARKDOWN
      ## Bilan

      | Question | Consigne |
      | --- | --- |
      | `CI-MATH-01-ASMT-A-01` | Touche ce qui est sous la chaise. |
      | `CI-MATH-01-ASMT-B-06` | Touche l’oiseau au-dessus de l’étagère. |
      | `CI-MATH-01-ASMT-B-07` | Touche l’objet en haut. |

      | Difficulté | Reprise |
      | --- | --- |
      | `CI-MATH-01-ASMT-A-01` (sous) | Remédiation ciblée. |
    MARKDOWN
    notion.curriculum_unit_versions.create!(version_number: 1, title: notion.name,
      course: "Repérer des objets.", exercises: "Présenter les objets.", assessment: assessment)
    training = notion.exercises.create!(code: "E01", title: "Sous la table", prompt_text: "Touche la banane sous la table.")
    bilan_a = notion.exercises.create!(code: "B01", title: "Sous la chaise", prompt_text: "Touche ce qui est sous la chaise.",
      split: "bilan", internal_ref: "N01-BIL-A-01", scene_key: "BIL_A_01")
    bilan_b = notion.exercises.create!(code: "B12", title: "Au-dessus de l’étagère", prompt_text: "Montre l’oiseau.",
      split: "bilan", metadata: { curriculum_source_codes: ["CI-MATH-01-ASMT-B-06"] })
    viewer = User.create!(name: "Observatrice", email: "bilan@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }

    scope = { group: "student", grade_level_id: grade.id, subject_id: subject.id }
    get admin_exercises_path(scope)
    assert_response :success
    assert_select "main a[href^=?]", admin_exercise_path(training)
    assert_select "main a[href^=?]", admin_exercise_path(bilan_a), count: 0
    assert_select "main a[href*='split=bilan']", count: 0

    evaluation_path = admin_notion_path(notion, from: "catalogue", tab: "unit", section: "evaluation")
    get admin_exercises_path(**scope, split: "bilan")
    assert_redirected_to evaluation_path
    follow_redirect!
    assert_response :success
    assert_select "#CI-MATH-01-ASMT-A-01 a[href=?][data-turbo-frame=_top]", admin_exercise_path(bilan_a), text: "Voir la fiche"
    assert_select "#CI-MATH-01-ASMT-B-06 a[href=?][data-turbo-frame=_top]", admin_exercise_path(bilan_b), text: "Voir la fiche"
    assert_select "#evaluation .curriculum-document a", count: 2

    get evaluation_path, headers: { "Turbo-Frame" => "curriculum_unit" }
    assert_select "turbo-frame#curriculum_unit #CI-MATH-01-ASMT-A-01 a[href=?]", admin_exercise_path(bilan_a)

    get admin_exercise_path(bilan_a)
    assert_response :success
    assert_select "main [data-scene-key=BIL_A_01]"
    assert_select "main a[href=?]", evaluation_path + "#CI-MATH-01-ASMT-A-01", text: "← Catalogue · Évaluation de l’élève"
  end
end
