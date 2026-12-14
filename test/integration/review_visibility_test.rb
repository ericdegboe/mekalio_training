require "test_helper"

class ReviewVisibilityTest < ActionDispatch::IntegrationTest
  setup do
    @admin = account("admin")
    @viewer = account("viewer")
    @teacher = account("teacher")
    chapter = Chapter.create!(code: "C", name: "Espace", grade_level: GradeLevel.create!(code: "CI", name: "CI"),
                              subject: Subject.create!(code: "maths", name: "Mathématiques"))
    notion = Notion.create!(chapter: chapter, code: "N01", name: "Espace")
    @duel = BlindDuel.create!(notion: notion, code: "D1", title: "Deux aides", evaluator_type: "teacher_blind", status: "open")
    models = %w[Modele-un Modele-deux].map do |code|
      ModelVersion.create!(notion: notion, code: code, architecture: "test", name: code)
    end
    @duel.update!(model_version_ids: models.map(&:id))
    @item = BlindDuelItem.create!(blind_duel: @duel, case_code: "CAS-1", candidate_payloads: {
      "A" => { "message_enfant" => "Observe le banc." }, "B" => { "message_enfant" => "Regarde les pieds." }
    }, sealed_mapping: { "A" => models.first.id, "B" => models.last.id })
    @mission = Mission.create!(notion: notion, blind_duel: @duel, code: "MISSION", title: "Deux aides",
                               mission_type: "blind_duel", status: "active", target_item_ids: [@item.id])
    @review = record_review(@teacher)
    @captured_key = { "A" => "origine-A", "B" => "origine-B" }
    @review.update_columns(reviewed_content: { "case_code" => @item.case_code, "sealed_mapping" => @captured_key })
    record_review(account("teacher", demo: true))
    record_review(@admin)
  end

  test "dashboard counts human submissions and closes an open duel only on an admin decision" do
    login(@viewer)
    get admin_root_path
    assert_select ".kpi-cell", text: /Relectures enseignants\s+1\s+1 enseignant · 1 avis de démonstration exclus/
    assert_select "a[href=?]", export_reviews_admin_missions_path, count: 0
    get export_reviews_admin_missions_path
    assert_response :forbidden
    get admin_duel_path(@duel, reveal: "1")
    assert_response :success
    assert_select "a[href*='/admin/models/']", count: 0
    post complete_admin_duel_path(@duel)
    assert_predicate @duel.reload, :ready_to_close?

    login(@admin)
    post complete_admin_duel_path(@duel)
    assert_equal "completed", @duel.reload.status
    assert_equal "completed", @mission.reload.status
    get admin_duel_path(@duel, reveal: "1")
    assert_select "a[href*='/admin/models/']", minimum: 2
    login(@viewer)
    get admin_duel_path(@duel, reveal: "1")
    assert_select "a[href*='/admin/models/']", count: 0
  end

  test "web and API expose only authentic submissions and use the historical key only after closure" do
    login(@admin)
    _, raw = ApiToken.issue_for!(user: @admin)
    headers = { "Authorization" => "Bearer #{raw}" }
    [false, true].each do |closed|
      @duel.update!(status: "completed") if closed
      [[export_reviews_admin_missions_path, "sealed_mapping_admin_only"], [api_v1_sync_export_reviews_path, "sealed_mapping"]].each do |path, mapping_key|
        get path, headers: headers
        assert_response :success
        data = JSON.parse(response.body)
        assert_equal [@review.id], data.fetch("reviews").pluck("id")
        row = data["reviews"].first
        assert_equal "teacher", row.fetch("origin")
        assert_equal({ "case_code" => @item.case_code }, row.fetch("reviewed_content"))
        if closed
          assert_equal @captured_key, row.fetch(mapping_key)
        else
          assert_not row.key?(mapping_key)
        end
      end
    end
  end

  test "login does not advertise starter accounts" do
    get login_path
    assert_response :success
    assert_select ".login-panel > img[alt='MEKALIO'] + form.auth-card[action=?]", login_path
    assert_select ".login-panel a", count: 0
    assert_not_includes response.body, "Pilotage modèles"
    assert_select "input[type=password]", count: 1
    assert_not_includes response.body, "Comptes locaux de démonstration"
    assert_not_includes response.body, "mekalio-admin-2026"
  end

  private

  def account(role, demo: false)
    User.create!(role: role, name: role, email: "#{SecureRandom.hex(4)}@test.org", demo_account: demo,
                 password: "verification123", invitation_accepted_at: Time.current)
  end

  def record_review(user)
    assignment = MissionAssignment.create!(mission: @mission, user: user)
    TeacherReview.create!(mission: @mission, mission_assignment: assignment, user: user, blind_duel_item: @item,
                          item_key: "duel_item_#{@item.id}", review_type: "blind_duel", status: "submitted",
                          submitted_at: Time.current, payload: { "preference" => "A" })
  end

  def login(user)
    post login_path, params: { email: user.email, password: "verification123" }
    assert_response :redirect
  end
end
