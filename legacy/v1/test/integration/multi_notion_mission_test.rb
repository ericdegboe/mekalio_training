require "test_helper"

class MultiNotionMissionTest < ActionDispatch::IntegrationTest
  setup do
    @admin = person("admin", "admin")
    @teacher = person("awa", "teacher")
    @other = person("seconde", "teacher")
    grade = GradeLevel.create!(name: "CI", code: "CI")
    @units = %w[N02 L01].zip(%w[maths lecture]).map do |code, subject_code|
      subject = Subject.create!(name: subject_code, code: subject_code)
      chapter = grade.chapters.create!(subject: subject, name: "Chapitre #{code}", code: "CH-#{code}")
      notion = chapter.notions.create!(code: code, name: "Unité #{code}")
      notion.curriculum_unit_versions.create!(title: "Leçon #{code}", version_number: 1, course: "Cours #{code}",
        exercises: "Pratiquer #{code}", assessment: "Vérifier #{code}")
    end
    sign_in(@admin)
  end

  test "an unassigned cross-subject mission can be assigned afterwards and completed out of order" do
    get admin_missions_path
    assert_response :success
    assert_select "form[action=?]", admin_missions_path, count: 0
    get new_admin_mission_path
    assert_response :success
    assert_select 'input[name="unit_version_ids[]"]', minimum: 2
    assert_select 'select[name="teacher_ids[]"]', count: 0
    assert_no_difference("MissionAssignment.count") do
      post admin_missions_path, params: { mission_type: "review_unit", description: "Vérifie le passage à la pratique.",
        unit_version_ids: @units.map(&:id), teacher_ids: [@teacher.id] }
    end
    mission = Mission.sole
    assert_redirected_to admin_mission_path(mission)
    assert_predicate mission.title, :present?
    assert_equal @units.map(&:notion_id).sort, mission.covered_notions.map(&:id).sort
    assert_equal @units, mission.ordered_target_items
    sign_in(@teacher)
    get expert_mission_path(mission)
    assert_response :not_found
    sign_in(@admin)
    assert_no_difference("MissionAssignment.count") do
      post assign_admin_mission_path(mission), params: { user_ids: [@teacher.id, @admin.id] }
    end
    assert_difference("MissionAssignment.count", 2) do
      post assign_admin_mission_path(mission), params: { user_ids: [@teacher.id, @other.id] }
    end
    assert_no_difference("MissionAssignment.count") do
      post assign_admin_mission_path(mission), params: { user_ids: [@teacher.id, @other.id] }
    end
    sign_in(@teacher)
    get expert_mission_path(mission, index: 1)
    assert_response :success
    assert_select "h1", "Leçon L01"
    assert_select ".mission-instructions", /Vérifie le passage/
    assert_select "select[name=index] option", count: 2
    submit_aligned(mission, 1)
    assert_redirected_to expert_mission_path(mission, index: 0)
    assert_equal "in_progress", mission.mission_assignments.find_by!(user: @teacher).status
    follow_redirect!
    assert_select "h1", "Leçon N02"
    submit_aligned(mission, 0)
    assert_redirected_to expert_root_path
    assert_equal "completed", mission.mission_assignments.find_by!(user: @teacher).status
    assert_equal "pending", mission.mission_assignments.find_by!(user: @other).status
    assert_equal %w[L01 N02], @teacher.teacher_reviews.map { |review| review.reviewed_content.dig("unit", "code") }.sort
    sign_in(@admin)
    get admin_missions_path
    assert_select "a[href=?]", admin_notion_path(@units.last.notion, tab: "unit", version: 1, section: "avis")
    get admin_notion_path(@units.last.notion, tab: "unit", version: 1, section: "avis")
    assert_select "#avis", /awa/
  end

  test "unit selection rejects missing records and two versions of the same notion without partial work" do
    newer = @units.first.dup
    newer.update!(version_number: 2)
    [[@units.first.id, newer.id], [@units.first.id, 999999999], []].each do |selection|
      assert_no_difference(["Mission.count", "MissionAssignment.count"]) do
        post admin_missions_path, params: { mission_type: "review_unit", title: "Mon lot", unit_version_ids: selection }
      end
      assert_response :unprocessable_entity
      assert_select 'input[name="title"][value="Mon lot"]'
    end
  end

  test "review exercises and spontaneous help gather targets from each selected notion" do
    exercises = @units.map do |version|
      version.notion.exercises.create!(code: "E1", split: "train", title: "Pratique", prompt_text: "Choisis.")
    end
    examples = exercises.map do |exercise|
      dataset = exercise.notion.dataset_versions.create!(name: "Lot", code: "V1-#{exercise.notion.code}", status: "frozen")
      dataset.training_examples.create!(code: "A1", split: "train", exercise: exercise)
    end
    { "review_exercises" => exercises, "spontaneous_help" => examples }.each do |type, expected|
      post admin_missions_path, params: { mission_type: type, notion_ids: @units.map(&:notion_id) }
      assert_response :redirect
      mission = Mission.find_by!(mission_type: type)
      assert_equal expected, mission.ordered_target_items
      assert_empty mission.assigned_users
    end
  end

  private

  def person(name, role)
    User.create!(name: name, role: role, email: "#{name}@missions.example", password: "local-test-pass")
  end

  def sign_in(user)
    post login_path, params: { email: user.email, password: "local-test-pass" }
  end

  def submit_aligned(mission, index)
    token = css_select("input[name=review_token]").first["value"]
    post submit_review_expert_mission_path(mission), params: { index: index, review_token: token, alignment: "aligned" }
  end
end
