require "test_helper"

class SyntheticDialogueNavigationTest < ActionDispatch::IntegrationTest
  test "unit navigation only lists attached dialogues and direct archive links still work" do
    grade = GradeLevel.create!(code: "CI", name: "CI")
    maths = Subject.create!(code: "maths", name: "Mathématiques")
    chapter = grade.chapters.create!(subject: maths, code: "CI-MATH", name: "Espace")
    unit = chapter.notions.create!(code: "N01", name: "Se repérer")
    exercise = unit.exercises.create!(code: "E1", title: "Situer la banane", prompt_text: "Touche la banane sous la table.")
    dialogues = %w[A B].map { |code| unit.simulated_dialogues.create!(code: code, exercise: exercise) }
    second = unit.exercises.create!(code: "E2", title: "Repérer le cercle", prompt_text: "Touche le cercle.")
    second_dialogue = unit.simulated_dialogues.create!(code: "CERCLE", exercise: second)
    orphan = unit.simulated_dialogues.create!(code: "C", initial_prompt: "Cherche le manguier.")
    other = chapter.notions.create!(code: "N02", name: "Trier")
    other.simulated_dialogues.create!(code: "D")

    viewer = User.create!(name: "Observatrice", email: "synthetic-navigation@example.invalid", role: "viewer", password: "password123")
    post login_path, params: { email: viewer.email, password: "password123" }
    filters = { grade_level_id: grade.id, subject_id: maths.id, notion_id: unit.id }

    get admin_dialogues_path
    assert_select "main nav[aria-label=Classes] a[href=?]", admin_dialogues_path(grade_level_id: grade.id)
    get admin_dialogues_path(grade_level_id: grade.id)
    assert_select "main nav[aria-label=Matières] a[href=?]", admin_dialogues_path(**filters.except(:notion_id))
    get admin_dialogues_path(**filters.except(:notion_id))
    assert_select "main a[href=?]", admin_dialogues_path(**filters), /M01/
    get admin_dialogues_path(**filters)
    situation_path = admin_dialogues_path(**filters, exercise_id: exercise.id)
    unassigned_path = admin_dialogues_path(**filters, exercise_id: "unassigned")
    assert_select "main .synthetic-dialogues th", text: "Catégorie"
    assert_select "main select[name=exercise_id] option", text: exercise.training_title
    assert_select "main select[name=exercise_id] option", text: second.training_title
    assert_select "main .synthetic-dialogues tr.exercise-row-summary", count: 3
    assert_select "main .synthetic-dialogues .exercise-row-toggle[aria-expanded=false]", text: "CERCLE"
    assert_select "main a[href=?]", unassigned_path, count: 0
    get situation_path
    assert_select "main select[name=exercise_id] option[selected][value=?]", exercise.id.to_s
    assert_select "main .synthetic-dialogues tr.exercise-row-summary", count: 2
    assert_select "main a[href=?]", admin_dialogue_path(second_dialogue), count: 0
    dialogues.each { |dialogue| assert_select "main a[href=?]", admin_dialogue_path(dialogue) }
    get admin_dialogue_path(dialogues.first)
    assert_select "main a[href=?]", situation_path
    get unassigned_path
    assert_redirected_to admin_dialogues_path(**filters)
    get admin_dialogue_path(orphan)
    assert_response :success
    assert_select "main a[href=?]", admin_dialogues_path
    get admin_dialogues_path(**filters.merge(notion_id: other.id), exercise_id: exercise.id)
    assert_response :not_found
  end
end
