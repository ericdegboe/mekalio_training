require "test_helper"

class CurriculumUnitReviewTest < ActionDispatch::IntegrationTest
  setup do
    @grade = GradeLevel.create!(code: "CI", name: "CI")
    @reading = Subject.create!(code: "lecture", name: "Lecture")
    @old_unit = Chapter.create!(grade_level: @grade, subject: @reading, code: "LEC-1", name: "Ancien chapitre")
      .notions.create!(code: "L01", name: "Sons d’attaque")
    @admin = create_user("admin", "admin")
    @teacher = create_user("premier", "teacher")
    @other = create_user("second", "teacher")
    @documents = { "version_number" => 1, "title" => "Découvrir le livre", "course" => "## Cours du livre",
      "exercises" => "Trouver la couverture.", "assessment" => "Montrer la couverture d’un autre livre.",
      "source_paths" => {}, "status" => "to_review" }
    @documents["content_sha256"] = CurriculumUnitVersion.digest(*@documents.values_at("course", "exercises", "assessment"))
    @bundle = { "schema_version" => SyncBundle::VERSION, "grade_code" => "CI", "subject_code" => "lecture",
      "chapter_code" => "LECTURE-CI", "notion_code" => "L01", "curriculum_unit_versions" => [@documents] }
    _, token = ApiToken.issue_for!(user: @admin)
    @api = { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json" }
  end

  test "portable unit, independent opinions and original mission survive a curriculum revision" do
    upload(@bundle)
    assert_response :created, response.body
    receipt_id = response.parsed_body.fetch("import_batch_id")
    assert_equal 1, response.parsed_body.dig("counts", "curriculum_unit_versions")
    version = CurriculumUnitVersion.sole
    assert_not_equal @old_unit, version.notion
    assert_equal [@documents], SyncBundleExporter.new(version.notion).as_json["curriculum_unit_versions"]
    upload(@bundle)
    assert_equal receipt_id, response.parsed_body.fetch("import_batch_id")
    sign_in(@admin)
    post admin_missions_path, params: { mission_type: "review_unit", unit_version_id: version.id, teacher_ids: [@teacher.id] }
    mission = Mission.find_by!(mission_type: "review_unit")
    assert_empty mission.assigned_users
    post assign_admin_mission_path(mission), params: { user_ids: [@teacher.id] }
    sign_in(@other)
    get expert_mission_path(mission)
    assert_response :not_found

    sign_in(@teacher)
    get expert_mission_path(mission)
    assert_response :success
    assert_select "#unit-course h4", "Cours du livre"
    assert_select "#unit-exercises", /Trouver la couverture/
    assert_select "#unit-assessment", /autre livre/
    token = css_select("input[name=review_token]").first["value"]
    assert_no_difference("TeacherReview.count") do
      post submit_review_expert_mission_path(mission), params: { index: 0, review_token: token, alignment: "needs_revision" }
    end
    answer = { index: 0, review_token: token, alignment: "needs_revision", comment: "Préciser le geste." }
    post submit_review_expert_mission_path(mission), params: answer
    assert_no_difference("TeacherReview.count") do
      post submit_review_expert_mission_path(mission), params: answer.merge(alignment: "aligned", comment: "")
    end
    sign_in(@admin)
    post assign_admin_mission_path(mission), params: { user_id: @other.id }
    sign_in(@other)
    get expert_mission_path(mission)
    assert_select "form #comment", text: ""
    assert_not_includes response.body, "Préciser le geste."
    post submit_review_expert_mission_path(mission), params: { index: 0,
      review_token: css_select("input[name=review_token]").first["value"], alignment: "aligned" }

    revised = @bundle.deep_dup
    row = revised["curriculum_unit_versions"].first
    row["version_number"] = 2
    row["assessment"] = "Montrer la couverture et le dos."
    row["content_sha256"] = CurriculumUnitVersion.digest(*row.values_at("course", "exercises", "assessment"))
    upload(revised)
    assert_response :created, response.body
    assert_equal [version], mission.ordered_target_items
    get expert_mission_path(mission)
    assert_select "#unit-assessment", /autre livre/
    assert_select "form.unit-review-form", count: 0
    get api_v1_sync_export_reviews_path, params: { review_type: "unit_review" }, headers: @api
    opinions = response.parsed_body.fetch("reviews")
    assert_equal %w[aligned needs_revision], opinions.map { |r| r.dig("payload", "alignment") }.sort
    assert_equal [@documents["assessment"]], opinions.map { |r| r.dig("reviewed_content", "unit", "assessment") }.uniq
    sign_in(@admin)
    get admin_notion_path(version.notion, tab: "unit", version: 1, section: "avis")
    assert_select "#avis", /Préciser le geste/
    get admin_notion_path(version.notion, tab: "unit", version: 2, section: "avis")
    assert_select "#avis", /Aucun avis/
  end

  test "the last critical thinking unit travels through the sync API with its three documents" do
    Subject.create!(code: "critical_thinking", name: "Pensée critique")
    unit = @bundle.merge("subject_code" => "critical_thinking", "chapter_code" => "PENSEE-CRITIQUE-CI", "notion_code" => "PC12")
    upload(unit)
    assert_response :created, response.body
    version = CurriculumUnitVersion.sole
    assert_equal "PC12", version.notion.code
    exported = SyncBundleExporter.new(version.notion).as_json
    assert_equal unit.fetch("curriculum_unit_versions"), exported.fetch("curriculum_unit_versions")
    assert_no_difference("CurriculumUnitVersion.count") { upload(exported) }
    assert_response :created, response.body
  end

  test "failed imports roll back the catalogue and preserve immutable versions" do
    mismatched = @bundle.merge("chapter_code" => "LEC-1")
    upload(mismatched)
    assert_response :unprocessable_entity
    altered = @bundle.deep_dup
    altered["curriculum_unit_versions"].first["course"] = "Changement non signé"
    upload(altered)
    assert_response :unprocessable_entity
    assert_equal [@old_unit], Notion.all
    upload(@bundle)
    assert_response :created
    changed = altered["curriculum_unit_versions"].first
    changed["content_sha256"] = CurriculumUnitVersion.digest(*changed.values_at("course", "exercises", "assessment"))
    upload(altered)
    assert_response :unprocessable_entity
    assert_equal @documents["course"], CurriculumUnitVersion.sole.course
  end

  private

  def create_user(name, role)
    User.create!(email: "#{name}@unit.example", name: name, role: role, password: "local-test-password")
  end

  def sign_in(user)
    post login_path, params: { email: user.email, password: "local-test-password" }
  end

  def upload(bundle)
    post api_v1_sync_import_path, params: JSON.generate(bundle), headers: @api
  end
end
