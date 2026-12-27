require "test_helper"

class SyncBundleTest < ActionDispatch::IntegrationTest
  setup do
    admin = User.create!(email: "sync@example.org", name: "Éric", role: "admin", password: "sync-test-password")
    @admin = admin
    _, raw = ApiToken.issue_for!(user: admin)
    @headers = { "Authorization" => "Bearer #{raw}", "Content-Type" => "application/json" }
    level = GradeLevel.create!(code: "CI", name: "CI")
    subject = Subject.create!(code: "maths", name: "Mathématiques")
    chapter = Chapter.create!(grade_level: level, subject: subject, code: "B1", name: "Classements")
    @notion = Notion.create!(chapter: chapter, code: "N02", name: "Trier")
    @bundle = {
      "schema_version" => 2, "notion_code" => "N02", "bundle_name" => "Lot de tri",
      "exercises" => [{ "code" => "E1", "title" => "Les formes", "prompt_text" => "Touche le carré." }],
      "exercise_versions" => [{ "exercise_code" => "E1", "version_number" => 1, "prompt_text" => "Touche le carré." }],
      "simulated_dialogues" => [{ "code" => "D1", "exercise_code" => "E1", "turns" => [{ "role" => "enfant", "geste" => "cercle" }], "ai_review_details" => { "raw" => "Avis de l’évaluateur" } }],
      "datasets" => [{ "code" => "V1", "train_count" => 1, "val_count" => 1, "examples_complete" => true }],
      "training_examples" => [
        { "dataset_code" => "V1", "code" => "T1", "exercise_code" => "E1", "simulated_dialogue_code" => "D1", "split" => "train", "user_prompt" => "Le cercle est touché.", "target_message_enfant" => "Regarde les côtés." },
        { "dataset_code" => "V1", "code" => "T2", "split" => "val", "user_prompt" => "Une autre forme.", "target_raw" => { "indice" => "Compte les côtés." } }
      ],
      "training_runs" => [{ "code" => "R1", "dataset_code" => "V1", "base_model" => "Gemma", "best_checkpoint" => "45" }],
      "model_versions" => [{ "code" => "M1", "training_run_code" => "R1", "dataset_code" => "V1" }, { "code" => "M2" }],
      "predictions" => [{ "model_code" => "M1", "exercise_code" => "E1", "case_code" => "T2", "benchmark_name" => "val", "raw_output" => "Réponse brute", "latency_ms" => 15, "passed_strict" => false }],
      "blind_duels" => [{ "code" => "AB", "model_codes" => %w[M1 M2] }],
      "blind_duel_items" => [{ "blind_duel_code" => "AB", "case_code" => "C1", "exercise_code" => "E1", "prompt_text" => "Touche le carré.", "child_gesture_summary" => "Un cercle est touché.",
        "candidate_payloads" => { "A" => { "message_enfant" => "Compte les côtés." }, "B" => { "message_enfant" => "Cherche les coins." } }, "sealed_mapping" => { "A" => "M2", "B" => "M1" } }]
    }
  end

  def push(bundle)
    post "/api/v1/sync/import", params: JSON.generate(bundle), headers: @headers
  end

  test "all sections, exact file checksum, portable references and retry survive a full round trip" do
    push(@bundle)
    assert_response :created, response.body
    receipt = response.parsed_body.fetch("import_batch_id")
    assert_equal Digest::SHA256.hexdigest(JSON.generate(@bundle)), response.parsed_body["payload_sha256"]
    assert_equal (@bundle.keys & SyncBundle::FIELDS.keys).sort, response.parsed_body["counts"].keys.sort
    exercise = @notion.exercises.sole
    assert_equal "Touche le carré.", exercise.exercise_versions.sole.prompt_text
    assert_equal exercise, SimulatedDialogue.sole.exercise
    assert_equal "Avis de l’évaluateur", SimulatedDialogue.sole.ai_review_details["raw"]
    assert_equal SimulatedDialogue.sole, TrainingExample.train_split.sole.simulated_dialogue
    assert_equal %w[T2], DatasetVersion.sole.training_examples.val_split.pluck(:code)
    assert_equal TrainingRun.sole, ModelVersion.find_by!(code: "M1").training_run
    assert_equal [exercise, "Réponse brute", false], ModelPrediction.sole.then { |p| [p.exercise, p.raw_output, p.passed_strict] }
    assert_equal "M2", BlindDuelItem.sole.revealed_model_for("A").code

    push(@bundle)
    assert_response :created
    assert_equal receipt, response.parsed_body.fetch("import_batch_id")
    assert_equal 2, TrainingExample.count

    exported = SyncBundleExporter.new(@notion).as_json
    assert_equal({ "A" => "M2", "B" => "M1" }, exported["blind_duel_items"].sole["sealed_mapping"])
    assert_equal true, exported["datasets"].sole["examples_complete"]
    push(exported)
    assert_response :created, response.body
    assert_equal admin_exercise_path(exercise), response.parsed_body["first_record_path"]
    assert_equal({ "sent" => 2, "stored" => 2, "rejected" => 0 }, response.parsed_body["sections"]["training_examples"])
    assert_equal 1, BlindDuelItem.count
    assert_equal 2, TrainingExample.count
  end

  test "unknown section, unknown field, missing references, duplicate keys and incomplete dataset roll back" do
    [
      ->(b) { b["training_example"] = [] },
      ->(b) { b["datasets"].first["val_exampels"] = [] },
      ->(b) { b["training_runs"].first["dataset_code"] = "missing" },
      ->(b) { b["blind_duel_items"].first["sealed_mapping"]["B"] = "missing" },
      ->(b) { b["blind_duel_items"].first["candidate_payloads"].delete("A") },
      ->(b) { b["training_examples"] << b["training_examples"].last.dup },
      ->(b) { b["training_examples"].pop },
      ->(b) { b["training_examples"].first.delete("user_prompt") },
      ->(b) { b["predictions"].first["passed_strict"] = "false" },
      ->(b) { b["training_runs"].first["started_at"] = "pas une date" },
      ->(b) { b["datasets"].first["source_teacher_review_ids"] = [7654] }
    ].each do |change|
      payload = @bundle.deep_dup
      change.call(payload)
      push(payload)
      assert_response :unprocessable_entity, response.body
      assert response.parsed_body["error"].present?
      assert_equal 0, ImportBatch.where(status: "completed").count
      rejected = ImportBatch.find(response.parsed_body.fetch("import_batch_id"))
      assert_equal "failed", rejected.status
      assert_equal({ "sent" => 1, "stored" => 0, "rejected" => 1 }, rejected.sync_report["sections"]["exercises"])
      assert_equal 0, Exercise.count
    end
  end

  test "a malformed JSON upload yields a readable receipt without echoing its contents" do
    post "/api/v1/sync/import", params: '{"secret":"private-attachment"', headers: @headers
    assert_response :bad_request
    assert_not_includes response.body, "private-attachment"
    assert_equal "invalid_json", ImportBatch.find(response.parsed_body.fetch("import_batch_id")).status
  end

  test "a later local snapshot preserves server model decisions and a closed teacher duel" do
    @bundle["model_versions"].first["status"] = "champion"
    @bundle["blind_duels"].first.merge!("evaluator_type" => "teacher_blind", "status" => "open")
    push(@bundle)
    assert_response :created
    post login_path, params: { email: @admin.email, password: "sync-test-password" }
    post decide_admin_model_path(ModelVersion.find_by!(code: "M2")), params: { status: "champion", decision_rationale: "Retenu par le comité." }
    post complete_admin_duel_path(BlindDuel.sole)
    assert_equal "completed", BlindDuel.sole.status

    @bundle["bundle_name"] = "Deuxième envoi"
    @bundle["training_runs"].first["notes"] = "Nouveau journal."
    @bundle["model_versions"].last.merge!("status" => "rejected", "decision_rationale" => "Ancien arbitrage.")
    push(@bundle)
    assert_response :created, response.body
    assert_equal ["M2"], ModelVersion.where(status: "champion").pluck(:code)
    assert_equal "Retenu par le comité.", ModelVersion.find_by!(code: "M2").decision_rationale
    assert_equal "archived", ModelVersion.find_by!(code: "M1").status
    assert_equal "completed", BlindDuel.sole.status
    assert_equal "Nouveau journal.", TrainingRun.sole.notes
  end

  test "partial metadata updates keep provenance and existing snapshots" do
    push(@bundle)
    assert_response :created
    push("notion_code" => "N02", "training_runs" => [{ "code" => "R1", "notes" => "Poids relus." }])
    assert_response :created
    assert_equal DatasetVersion.sole, TrainingRun.sole.dataset_version
    assert_equal "Gemma", TrainingRun.sole.base_model
    assert_equal "45", TrainingRun.sole.best_checkpoint

    push("notion_code" => "N02", "exercises" => [{ "code" => "E1", "prompt_text" => "Touche le rond." }])
    assert_response :unprocessable_entity
    assert_equal "Touche le carré.", Exercise.sole.prompt_text
  end
end
