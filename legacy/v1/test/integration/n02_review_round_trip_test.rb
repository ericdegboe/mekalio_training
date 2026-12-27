require "test_helper"

class N02ReviewRoundTripTest < ActionDispatch::IntegrationTest
  # Tiny PNG fixture used as all three frames to verify lossless transport.
  PNG = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMQT6gFAAGGAPVpAFWrAAAAAElFTkSuQmCC"

  test "a truncated simulator image cannot become the scene of a review" do
    assert ReviewCapture.valid?(PNG)
    assert_not ReviewCapture.valid?(PNG.delete_suffix(PNG.last(8)))
  end

  test "N02 capture travels from the Mac bundle through a teacher vote to the authorized export" do
    admin = User.create!(name: "Admin", email: "admin@n02.test", role: "admin", password: "local-test-password")
    teacher = User.create!(name: "Prof", email: "prof@n02.test", role: "teacher", password: "local-test-password")
    chapter = Chapter.create!(grade_level: GradeLevel.create!(code: "CI", name: "CI"),
                              subject: Subject.create!(code: "maths", name: "Mathématiques"), code: "BLOC-1", name: "Logique")
    notion = Notion.create!(chapter: chapter, code: "N02", name: "Trier et classer")
    _, raw = ApiToken.issue_for!(user: admin)
    api = { "Authorization" => "Bearer #{raw}", "Content-Type" => "application/json" }
    prompt = "Range les ronds ensemble."
    bundle = {
      notion_code: "N02", bundle_name: "Essai N02", schema_version: 2,
      exercises: [{ code: "TRI", title: "Les ronds", prompt_text: prompt, current_version_number: 2,
                    metadata: { capture_scene: PNG, captures_gestes: { "TRI-1" => PNG } } }],
      exercise_versions: [{ exercise_code: "TRI", version_number: 2, prompt_text: prompt }],
      datasets: [{ code: "V1-N02", train_count: 1, val_count: 0, examples_complete: true }],
      training_examples: [{ dataset_code: "V1-N02", code: "EX-1", exercise_code: "TRI", split: "train",
                            user_prompt: prompt, target_message_enfant: "Compare les formes." }],
      model_versions: %w[modele-un modele-deux].map { |code| { code: code, architecture: "test", name: code } },
      blind_duels: [{ code: "D-1", title: "Trier", evaluator_type: "teacher_blind", status: "open", model_codes: %w[modele-un modele-deux] }],
      blind_duel_items: [{ blind_duel_code: "D-1", case_code: "TRI-1", exercise_code: "TRI",
                           prompt_text: prompt, child_gesture_summary: "Un carré a été déposé parmi les ronds.",
                           candidate_payloads: { A: { outil: "surligner_zone", message_enfant: "Observe leurs bords.", capture_effet: PNG },
                                                 B: { outil: "aucun_outil", message_enfant: "Compare les deux formes." } },
                           sealed_mapping: { A: "modele-un", B: "modele-deux" } }]
    }
    post api_v1_sync_import_path, params: bundle.to_json, headers: api
    assert_response :created, response.body
    assert_equal 1, response.parsed_body.dig("counts", "blind_duel_items")
    assert_equal 2, notion.exercises.sole.current_version_number
    duel = notion.blind_duels.sole
    post login_path, params: { email: admin.email, password: "local-test-password" }
    post admin_missions_path, params: { notion_id: notion.id, mission_type: "blind_duel", blind_duel_id: duel.id, teacher_ids: [teacher.id] }
    mission = duel.missions.sole
    assert_empty mission.assigned_users
    post assign_admin_mission_path(mission), params: { user_ids: [teacher.id] }
    post login_path, params: { email: teacher.email, password: "local-test-password" }
    get expert_mission_path(mission)
    assert_response :success
    assert_select "figure img[src=?]", PNG, count: 3
    assert_not_includes response.body, "modele-un"
    token = css_select("input[name=review_token]").first["value"]
    post submit_review_expert_mission_path(mission), params: {
      index: 0, review_token: token, preference: "none", score_a_geste: 1, score_a_realisable: 2, score_a_cherche: 2,
      score_b_geste: 2, score_b_realisable: 2, score_b_cherche: 1
    }
    assert_response :redirect
    get api_v1_sync_export_reviews_path, headers: api
    row = response.parsed_body.fetch("reviews").sole
    assert_equal "none", row.dig("payload", "preference")
    assert_equal 2, row.dig("reviewed_content", "exercise", "current_version_number")
    assert_equal PNG, row.dig("reviewed_content", "duel_item", "candidates", "A", "capture_effet")
    assert_equal PNG, row.dig("reviewed_content", "duel_item", "capture_geste")
    assert_not row.key?("sealed_mapping")
    assert_not_includes response.body, "modele-un"
    post login_path, params: { email: admin.email, password: "local-test-password" }
    post complete_admin_duel_path(duel)
    get api_v1_sync_export_reviews_path, headers: api
    assert_equal({ "A" => "modele-un", "B" => "modele-deux" }, response.parsed_body.dig("reviews", 0, "sealed_model_codes"))
  end
end
