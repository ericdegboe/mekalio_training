require "test_helper"

class MekalioLabFlowTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(
      email: "admin@test.org", name: "Admin Test", role: "admin", code: "ADM-T1",
      password: "password123", invitation_accepted_at: Time.current
    )
    @teacher = User.create!(
      email: "prof@test.org", name: "Prof Test", role: "teacher", code: "ENS-T1",
      password: "password123", invitation_accepted_at: Time.current
    )
    @viewer = User.create!(
      email: "viewer@test.org", name: "Obs Test", role: "viewer", code: "OBS-T1",
      password: "password123", invitation_accepted_at: Time.current
    )
    @invited = User.create!(
      email: "invite@test.org", name: "Invited Prof", role: "teacher", code: "ENS-INV",
      password: "temp-password-123", invitation_token: "tok-unique-123", invitation_sent_at: Time.current
    )

    gl = GradeLevel.create!(code: "CI", name: "CI / CP1", position: 1)
    subj = Subject.create!(code: "maths", name: "Mathématiques", position: 1)
    chap = Chapter.create!(grade_level: gl, subject: subj, code: "BLOC-1", name: "Espace", position: 1)
    @notion = Notion.create!(chapter: chap, code: "N01", name: "Se repérer", status: "pilot", position: 1)

    @exercise = Exercise.create!(
      notion: @notion, code: "E01", title: "Banane sous table", split: "train",
      scene_key: "ENT_01a", prompt_text: "Touche la banane sous la table.",
      available_tools: %w[surligner_zone afficher_aplomb_support], expected_answer: "Banane 2", validation_status: "validated", validation_passes_count: 2
    )
    @dataset = DatasetVersion.create!(notion: @notion, code: "N01_V4", name: "V4", train_count: 119, val_count: 17, status: "frozen")
    @example = TrainingExample.create!(
      dataset_version: @dataset, exercise: @exercise, code: "EX-01", split: "train",
      sub_notion: "N01.1", user_prompt: "L’enfant touche la banane à côté.",
      target_constat_geste: "SECRET_CONSTAT_GESTE", target_obstacle: "SECRET_OBSTACLE",
      target_outil: "afficher_aplomb_support", target_message_enfant: "Regarde juste sous le plateau."
    )
    @m1 = ModelVersion.create!(
      notion: @notion, dataset_version: @dataset, code: "gemma4-e4b-v4", name: "Gemma 4 E4B V4",
      architecture: "Gemma 4 E4B", status: "champion", strict_pass_rate: 77.5, strict_passed: 31, strict_total: 40
    )
    @m2 = ModelVersion.create!(
      notion: @notion, dataset_version: @dataset, code: "qwen35-4b-v4", name: "Qwen3.5-4B V4",
      architecture: "Qwen3.5-4B", status: "in_review", strict_pass_rate: 75.0, strict_passed: 30, strict_total: 40
    )

    @duel = BlindDuel.create!(
      notion: @notion, code: "DUEL-T1", title: "Duel Test",
      model_version_ids: [ @m1.id, @m2.id ], evaluator_type: "teacher_blind", status: "open"
    )
    @duel_item = BlindDuelItem.create!(
      blind_duel: @duel, exercise: @exercise, case_code: "RES3-01-A", sub_notion: "N01.1",
      scene_key: "ENT_01a", prompt_text: "Touche la banane sous la table.",
      child_gesture_summary: "Touche la banane à côté.",
      candidate_payloads: {
        "A" => { "outil" => "afficher_aplomb_support", "message_enfant" => "Regarde bien entre les pieds.", "constat_geste" => "LEAK_A", "obstacle" => "OBSTACLE_A" },
        "B" => { "outil" => "surligner_zone", "message_enfant" => "Cherche juste sous le plateau.", "constat_geste" => "LEAK_B", "obstacle" => "OBSTACLE_B" }
      },
      sealed_mapping: { "A" => @m1.id, "B" => @m2.id }
    )

    @mis_ex = Mission.create!(notion: @notion, code: "M-EX", title: "Relire ex", mission_type: "review_exercises", status: "active", target_item_ids: [ @exercise.id ])
    @mis_help = Mission.create!(notion: @notion, code: "M-HELP", title: "Aider enfant", mission_type: "spontaneous_help", status: "active", target_item_ids: [ @example.id ])
    @mis_duel = Mission.create!(notion: @notion, blind_duel: @duel, code: "M-DUEL", title: "Comparer aveugle", mission_type: "blind_duel", status: "active", target_item_ids: [ @duel_item.id ])

    [ @mis_ex, @mis_help, @mis_duel ].each do |mis|
      MissionAssignment.create!(mission: mis, user: @teacher, assigned_by: @admin, total_items_count: 1)
    end
  end

  def sign_in(user, password = "password123")
    post login_path, params: { email: user.email, password: password }
    follow_redirect!
  end

  test "viewer can browse admin pages read-only but cannot mutate anything" do
    sign_in(@viewer)
    assert_response :success

    get admin_catalogue_path
    assert_response :success
    get admin_notion_path(@notion)
    assert_response :success
    get admin_model_path(@m1)
    assert_response :success
    get admin_duel_path(@duel)
    assert_response :success

    # Mutating endpoints MUST be blocked for viewer
    post decide_admin_model_path(@m2), params: { status: "champion", decision_rationale: "hack" }
    assert_redirected_to admin_root_path
    assert_equal "in_review", @m2.reload.status

    post admin_experts_path, params: { name: "Fake", email: "fake@test.org", role: "teacher" }
    assert_nil User.find_by(email: "fake@test.org")
  end

  test "teacher cannot access admin space and Mission 3 strictly hides sealed keys and internal reasoning" do
    sign_in(@teacher)
    assert_response :success

    get admin_root_path
    assert_redirected_to expert_root_path

    # Open Mission 3 (blind duel)
    get expert_mission_path(@mis_duel)
    assert_response :success
    assert_includes response.body, "Aveugle"
    assert_includes response.body, "Regarde bien entre les pieds."
    assert_not_includes response.body, "gemma4-e4b-v4"
    assert_not_includes response.body, "qwen35-4b-v4"
    assert_not_includes response.body, "LEAK_A"
    assert_not_includes response.body, "OBSTACLE_A"

    # Submit blind review
    post submit_review_expert_mission_path(@mis_duel), params: {
      index: 0, review_token: css_select("[name=review_token]").first[:value], duration_seconds: 65,
      score_a_geste: 5, score_a_realisable: 5, score_a_cherche: 5,
      score_b_geste: 4, score_b_realisable: 4, score_b_cherche: 4,
      flags_b: [ "incoherence_outil_parole" ],
      preference: "A", blind_note: "A est très clair."
    }
    assert_redirected_to expert_root_path
    assert_equal 1, TeacherReview.where(user: @teacher, review_type: "blind_duel", status: "submitted").count
  end

  test "Mission 2 enforces two-step spontaneous answer lock before revealing Mekalio" do
    sign_in(@teacher)

    get expert_mission_path(@mis_help)
    assert_response :success
    assert_includes response.body, "Intervention de Mekalio masquée"
    assert_not_includes response.body, "Regarde juste sous le plateau."

    token = css_select("[name=review_token]").first[:value]
    # Attempting to finalize step 2 without locking step 1 fails
    post submit_review_expert_mission_path(@mis_help), params: { index: 0, review_token: token, step: "finalize", decision: "garder" }
    assert_equal 0, TeacherReview.where(user: @teacher, status: "submitted").count

    # Lock step 1
    post submit_review_expert_mission_path(@mis_help), params: {
      index: 0, review_token: token, step: "lock_spontaneous",
      spontaneous_tool: "surligner_zone",
      spontaneous_message: "Regarde sous la table entre les pieds."
    }
    follow_redirect!
    assert_includes response.body, "Regarde juste sous le plateau."

    # Now step 2 succeeds
    post submit_review_expert_mission_path(@mis_help), params: {
      index: 0, review_token: token, step: "finalize", decision: "reformuler",
      revised_message: "Regarde bien sous le plateau de la table."
    }
    assert_redirected_to expert_root_path
    assert_equal 1, TeacherReview.where(user: @teacher, review_type: "spontaneous_help", status: "submitted").count
  end

  test "exercise review requires deliberate choices and records the version actually seen" do
    sign_in(@teacher)
    get expert_mission_path(@mis_ex)
    %w[clarity drawing difficulty verdict].each do |name|
      assert_select "select[name=?] option:first-child[value='']", name
      assert_select "select[name=?] option[selected]", name, count: 0
    end
    token = css_select("[name=review_token]").first[:value]
    path = submit_review_expert_mission_path(@mis_ex)
    base = { index: 0, review_token: token }
    choices = { clarity: 4, drawing: 3, difficulty: "juste", verdict: "a_corriger" }
    assert_no_difference("TeacherReview.count") do
      post path, params: base
      post path, params: base.merge(choices).merge(clarity: 6)
      post path, params: base.merge(choices).merge(verdict: "inconnu")
      @exercise.update!(current_version_number: 2, prompt_text: "Observe la banane.")
      post path, params: base.merge(choices)
    end

    version = @exercise.exercise_versions.create!(version_number: 2, prompt_text: @exercise.prompt_text)
    get expert_mission_path(@mis_ex)
    token = css_select("[name=review_token]").first[:value]
    params = base.merge(choices).merge(review_token: token)
    assert_difference("TeacherReview.count", 1) { post path, params: params }
    review = TeacherReview.find_by!(exercise: @exercise)
    assert_equal "teacher", review.origin
    assert_equal version.id, review.reviewed_content.dig("exercise", "exercise_version_id")
    assert_equal 2, review.reviewed_content.dig("exercise", "current_version_number")
    assert_equal @exercise.prompt_text, review.reviewed_content.dig("exercise", "prompt_text")

    submitted_at = review.submitted_at
    @exercise.update!(prompt_text: "Nouvelle consigne après le vote.")
    assert_no_difference("TeacherReview.count") { post path, params: params.merge(clarity: 1) }
    assert_equal 4, review.reload.payload["clarity"]
    assert_equal submitted_at, review.submitted_at
    get expert_mission_path(@mis_ex)
    assert_includes response.body, "Observe la banane."
    assert_not_includes response.body, "Nouvelle consigne après le vote."
    assert_select "form[action=?]", path, count: 0
  end

  test "locked spontaneous wording and the proposed answer survive a refresh of source data" do
    sign_in(@teacher)
    get expert_mission_path(@mis_help)
    token = css_select("[name=review_token]").first[:value]
    path = submit_review_expert_mission_path(@mis_help)
    base = { index: 0, review_token: token }
    post path, params: base.merge(step: "lock_spontaneous", spontaneous_tool: "aucun_outil", spontaneous_message: "Essaye ici.")
    review = TeacherReview.find_by!(training_example: @example)
    @example.update!(target_message_enfant: "Réponse modifiée.")
    post path, params: base.merge(step: "lock_spontaneous", spontaneous_tool: "aucun_outil", spontaneous_message: "Après lecture")
    assert_equal "Essaye ici.", review.reload.payload["spontaneous_message"]
    follow_redirect!
    assert_includes response.body, "Regarde juste sous le plateau."
    assert_not_includes response.body, "Réponse modifiée."
    post path, params: base.merge(step: "finalize", decision: "reformuler")
    assert_not review.reload.submitted?
    post path, params: base.merge(step: "finalize", decision: "garder")
    assert review.reload.submitted?
  end

  test "blind review checks every score, preference, case identity and duel status" do
    sign_in(@teacher)
    get expert_mission_path(@mis_duel)
    token = css_select("[name=review_token]").first[:value]
    path = submit_review_expert_mission_path(@mis_duel)
    params = { index: 0, review_token: token, preference: "tie",
      score_a_geste: 2, score_a_realisable: 3, score_a_cherche: 4,
      score_b_geste: 3, score_b_realisable: 4, score_b_cherche: 5 }
    assert_no_difference("TeacherReview.count") do
      post path, params: params.merge(score_a_geste: -1)
      post path, params: params.merge(score_b_realisable: 8)
      post path, params: params.merge(preference: "C")
      post path, params: params.merge(flags_b: [ "intrus" ])
      @duel_item.update!(child_gesture_summary: "Il déplace le fruit.")
      post path, params: params
    end
    get expert_mission_path(@mis_duel)
    params[:review_token] = css_select("[name=review_token]").first[:value]
    post path, params: params
    review = TeacherReview.find_by!(blind_duel_item: @duel_item)
    assert_equal "tie", review.payload["preference"]
    assert_equal "Il déplace le fruit.", review.reviewed_content.dig("duel_item", "child_gesture_summary")
    assert_not_includes review.reviewed_content.dig("duel_item", "candidates", "A").keys, "constat_geste"
    assert_equal @duel_item.sealed_mapping, review.reviewed_content["sealed_mapping"]
    @duel.update!(status: "completed")
    get expert_mission_path(@mis_duel)
    assert_redirected_to expert_root_path
  end

  test "admin cannot assign a four-candidate or cross-notion duel to an A B mission" do
    @duel_item.update!(candidate_payloads: @duel_item.candidate_payloads.merge("C" => { "message_enfant" => "Autre" }))
    sign_in(@admin)
    get new_admin_mission_path
    assert_select "select[name=blind_duel_id] option[value=?]", @duel.id.to_s, count: 0
    assert_no_difference("Mission.count") do
      post admin_missions_path, params: { mission_type: "blind_duel", notion_id: @notion.id, blind_duel_id: @duel.id }
    end
    assert_no_difference("MissionAssignment.count") do
      post assign_admin_mission_path(@mis_duel), params: { user_id: @invited.id }
    end
    sign_in(@teacher)
    get expert_mission_path(@mis_duel)
    assert_redirected_to expert_root_path

    @duel_item.update!(candidate_payloads: @duel_item.candidate_payloads.except("C"))
    another = Notion.create!(chapter: @notion.chapter, code: "N02", name: "Tri")
    sign_in(@admin)
    assert_no_difference("Mission.count") do
      post admin_missions_path, params: { mission_type: "blind_duel", notion_id: another.id, blind_duel_id: @duel.id }
    end
  end

  test "the RES3 bridge review renders the recorded touch and the two dotted lines for aplomb" do
    @exercise.update!(metadata: { "scene_description" => "Une passerelle en bois surplombe l’eau. Deux fanaux visibles : celui à pois pend librement au-dessus du tablier, celui à rayures pend sous le tablier. Le tablier et son poteau latéral sont touchables. Aucun fanal ne touche le bois." })
    @duel_item.update!(scene_key: nil, prompt_text: "Touche le fanal suspendu au-dessus de la passerelle.",
      child_gesture_summary: "L’enfant touche le tablier.", available_tools: [ "afficher_aplomb_support" ],
      candidate_payloads: @duel_item.candidate_payloads.transform_values { |candidate|
        candidate.merge("outil" => "afficher_aplomb_support", "parametres_outil" => "passerelle", "executable_auto" => true)
      })
    sign_in(@teacher)
    get expert_mission_path(@mis_duel)
    assert_response :success
    assert_select "svg[aria-label='Schéma du dernier geste consigné'] circle[cx='136'][cy='81']"
    assert_select "svg[aria-label='Aperçu de l’outil sur le schéma de la scène'] path[stroke-dasharray='4 4']", count: 2
    assert_select "button[data-read-aloud=?]", @duel_item.prompt_text
    @duel_item.update!(child_gesture_summary: "Le geste a changé.")
    get expert_mission_path(@mis_duel)
    assert_select "svg[aria-label='Schéma du dernier geste consigné']", count: 0
  end

  test "invitation acceptance activates teacher and invalidates token" do
    get invitation_path("tok-unique-123")
    assert_response :success

    patch invitation_path("tok-unique-123"), params: { password: "new-password-99", password_confirmation: "new-password-99" }
    assert_redirected_to expert_root_path
    assert_nil @invited.reload.invitation_token
    assert @invited.invitation_accepted_at.present?
  end

  test "Sync API enforces Admin Bearer token and round-trips import and review export with backward lineage" do
    # Unauthorized without token
    get "/api/v1/sync/export_reviews"
    assert_response :unauthorized

    _tok, raw_token = ApiToken.issue_for!(user: @admin, name: "Test CLI")
    headers = { "Authorization" => "Bearer #{raw_token}", "Content-Type" => "application/json" }

    # Create a submitted review first
    ma = MissionAssignment.find_by!(mission: @mis_ex, user: @teacher)
    rev = TeacherReview.create!(
      mission: @mis_ex, mission_assignment: ma, user: @teacher,
      review_type: "exercise_review", exercise: @exercise, item_key: "exercise_#{@exercise.id}",
      status: "submitted", submitted_at: Time.current, payload: { "clarity" => 5, "verdict" => "valide" }
    )

    # Export reviews
    get "/api/v1/sync/export_reviews", headers: headers
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 1, body["count"]

    # Import new dataset referencing the teacher review (backward lineage!)
    bundle = {
      bundle_name: "EXP-11-TEST",
      notion_code: "N01",
      datasets: [
        {
          code: "N01_V6_TEST", name: "N01 V6 Test", train_count: 125, val_count: 17,
          train_sha256: "abc123def456", source_teacher_review_ids: [ rev.id ]
        }
      ]
    }
    post "/api/v1/sync/import", params: bundle.to_json, headers: headers
    assert_response :created
    ds6 = DatasetVersion.find_by!(code: "N01_V6_TEST")
    assert_equal ds6.id, rev.reload.exported_to_dataset_id
  end
end
