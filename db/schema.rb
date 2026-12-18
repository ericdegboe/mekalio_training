# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_12_18_000003) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "api_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "token_digest", null: false
    t.string "token_prefix", null: false
    t.datetime "last_used_at"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "beta_signups", force: :cascade do |t|
    t.string "email", limit: 254, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "first_name", limit: 60
    t.string "phone", limit: 16
    t.string "country", limit: 2
    t.string "profiles", default: [], null: false, array: true
    t.text "interests"
    t.string "model_key", null: false
    t.index ["email", "model_key"], name: "index_beta_signups_on_email_and_model_key", unique: true
  end

  create_table "blind_duel_items", force: :cascade do |t|
    t.bigint "blind_duel_id", null: false
    t.bigint "exercise_id"
    t.string "case_code", null: false
    t.string "sub_notion"
    t.string "scene_key"
    t.text "prompt_text"
    t.text "child_gesture_summary"
    t.jsonb "available_tools", default: [], null: false
    t.jsonb "candidate_payloads", default: {}, null: false
    t.jsonb "sealed_mapping", default: {}, null: false
    t.jsonb "ai_scores", default: {}, null: false
    t.string "ai_preference"
    t.text "ai_notes"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blind_duel_id", "case_code"], name: "index_blind_duel_items_on_blind_duel_id_and_case_code", unique: true
    t.index ["blind_duel_id"], name: "index_blind_duel_items_on_blind_duel_id"
    t.index ["exercise_id"], name: "index_blind_duel_items_on_exercise_id"
  end

  create_table "blind_duels", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.string "code", null: false
    t.string "title", null: false
    t.text "description"
    t.string "benchmark_name"
    t.jsonb "model_version_ids", default: [], null: false
    t.string "evaluator_type", default: "ai_blind", null: false
    t.string "status", default: "completed", null: false
    t.jsonb "summary_stats", default: {}, null: false
    t.text "conclusion"
    t.datetime "conducted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_blind_duels_on_code", unique: true
    t.index ["notion_id"], name: "index_blind_duels_on_notion_id"
  end

  create_table "chapters", force: :cascade do |t|
    t.bigint "grade_level_id", null: false
    t.bigint "subject_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.string "status", default: "planned", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["grade_level_id", "subject_id", "code"], name: "idx_chapters_unique_code", unique: true
    t.index ["grade_level_id"], name: "index_chapters_on_grade_level_id"
    t.index ["subject_id"], name: "index_chapters_on_subject_id"
  end

  create_table "ci_attempts", force: :cascade do |t|
    t.bigint "child_id", null: false
    t.bigint "curriculum_unit_version_id"
    t.string "subject", null: false
    t.string "unit", null: false
    t.string "skill", null: false
    t.string "item_code", null: false
    t.string "kind", null: false
    t.string "turn", null: false
    t.integer "number", null: false
    t.jsonb "activity", default: {}, null: false
    t.jsonb "gestures", default: {}, null: false
    t.text "answer"
    t.text "expected"
    t.text "feedback"
    t.boolean "correct"
    t.string "outcome", null: false
    t.string "guidance"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "campaign"
    t.jsonb "intervention", default: {}, null: false
    t.jsonb "observations", default: [], null: false
    t.index ["child_id", "campaign", "subject", "id"], name: "index_ci_attempts_on_child_id_and_campaign_and_subject_and_id"
    t.index ["child_id", "created_at"], name: "index_ci_attempts_on_child_id_and_created_at"
    t.index ["child_id", "turn"], name: "index_ci_attempts_on_child_id_and_turn", unique: true
    t.index ["child_id"], name: "index_ci_attempts_on_child_id"
    t.index ["curriculum_unit_version_id"], name: "index_ci_attempts_on_curriculum_unit_version_id"
    t.index ["unit", "kind"], name: "index_ci_attempts_on_unit_and_kind"
  end

  create_table "ci_children", force: :cascade do |t|
    t.bigint "family_id", null: false
    t.string "nickname", null: false
    t.integer "avatar", default: 0, null: false
    t.jsonb "progress", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "family_id, lower((nickname)::text)", name: "index_ci_children_on_family_id_lower_nickname", unique: true
    t.index ["family_id"], name: "index_ci_children_on_family_id"
  end

  create_table "ci_exchanges", force: :cascade do |t|
    t.bigint "attempt_id", null: false
    t.string "model", null: false
    t.string "endpoint", null: false
    t.string "status", null: false
    t.text "request_body", null: false
    t.text "response_body"
    t.text "error"
    t.text "rejection"
    t.integer "http_status"
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "stage", default: "choice", null: false
    t.integer "position"
    t.text "delivered_text"
    t.index ["attempt_id", "position"], name: "index_ci_speech_receipts", unique: true, where: "((stage)::text = 'speech'::text)"
    t.index ["attempt_id", "position"], name: "unique_ci_repair", unique: true, where: "((stage)::text = 'repair'::text)"
    t.index ["attempt_id"], name: "index_ci_exchanges_on_attempt_id"
    t.index ["status"], name: "index_ci_exchanges_on_status"
    t.check_constraint "stage::text = 'choice'::text AND \"position\" IS NULL OR (stage::text = ANY (ARRAY['speech'::character varying, 'repair'::character varying]::text[])) AND \"position\" IS NOT NULL AND \"position\" >= 0 AND \"position\" <= 64", name: "ci_exchange_stage"
  end

  create_table "ci_families", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.boolean "demonstration", default: false, null: false
    t.datetime "consented_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_ci_families_on_lower_email", unique: true
  end

  create_table "contact_messages", force: :cascade do |t|
    t.string "name", limit: 120, null: false
    t.string "email", limit: 254, null: false
    t.string "subject", limit: 160, null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "curriculum_unit_versions", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.integer "version_number", null: false
    t.string "title", null: false
    t.text "course", null: false
    t.text "exercises", null: false
    t.text "assessment", null: false
    t.jsonb "source_paths", default: {}, null: false
    t.string "content_sha256", limit: 64, null: false
    t.string "status", default: "to_review", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["notion_id", "version_number"], name: "index_curriculum_unit_versions_on_notion_id_and_version_number", unique: true
    t.index ["notion_id"], name: "index_curriculum_unit_versions_on_notion_id"
    t.check_constraint "version_number > 0", name: "curriculum_unit_positive_version"
  end

  create_table "dataset_versions", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.text "description"
    t.string "status", default: "frozen", null: false
    t.integer "train_count", default: 0, null: false
    t.integer "val_count", default: 0, null: false
    t.string "train_sha256"
    t.string "val_sha256"
    t.jsonb "source_breakdown", default: {}, null: false
    t.string "manifest_path"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "frozen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_dataset_versions_on_code", unique: true
    t.index ["notion_id"], name: "index_dataset_versions_on_notion_id"
  end

  create_table "exercise_versions", force: :cascade do |t|
    t.bigint "exercise_id", null: false
    t.integer "version_number", null: false
    t.text "prompt_text", null: false
    t.text "expected_answer"
    t.string "scene_key"
    t.text "change_summary"
    t.string "validator_label"
    t.string "verdict", default: "approved", null: false
    t.boolean "is_final", default: false, null: false
    t.bigint "created_by_id"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_exercise_versions_on_created_by_id"
    t.index ["exercise_id", "version_number"], name: "index_exercise_versions_on_exercise_id_and_version_number", unique: true
    t.index ["exercise_id"], name: "index_exercise_versions_on_exercise_id"
  end

  create_table "exercises", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.string "code", null: false
    t.string "internal_ref"
    t.string "family"
    t.string "sub_notion"
    t.string "title", null: false
    t.string "split", default: "train", null: false
    t.string "scene_key"
    t.text "prompt_text", null: false
    t.text "expected_answer"
    t.text "pedagogical_intent"
    t.jsonb "available_tools", default: [], null: false
    t.string "validation_status", default: "draft", null: false
    t.integer "validation_passes_count", default: 0, null: false
    t.integer "current_version_number", default: 1, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["notion_id", "code"], name: "index_exercises_on_notion_id_and_code", unique: true
    t.index ["notion_id"], name: "index_exercises_on_notion_id"
    t.index ["split"], name: "index_exercises_on_split"
    t.index ["validation_status"], name: "index_exercises_on_validation_status"
  end

  create_table "expert_applications", force: :cascade do |t|
    t.string "name", limit: 120, null: false
    t.string "email", limit: 254, null: false
    t.text "experience", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "first_name", limit: 60
    t.string "last_name", limit: 60
    t.string "phone", limit: 16
    t.string "country", limit: 2
    t.string "sectors", default: [], null: false, array: true
    t.string "subjects", default: [], null: false, array: true
    t.string "grades", default: [], null: false, array: true
    t.string "other_subject", limit: 100
    t.string "other_grade", limit: 100
    t.string "position", default: "enseignant", null: false
    t.index ["email", "position"], name: "index_expert_applications_on_email_and_position", unique: true
  end

  create_table "grade_levels", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "age_range"
    t.integer "position", default: 0, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_grade_levels_on_code", unique: true
  end

  create_table "import_batches", force: :cascade do |t|
    t.bigint "user_id"
    t.string "source", default: "cli_rake", null: false
    t.string "bundle_name", null: false
    t.string "payload_sha256"
    t.string "status", default: "completed", null: false
    t.jsonb "counts", default: {}, null: false
    t.text "log_summary"
    t.datetime "imported_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "sync_version"
    t.jsonb "sync_report", default: {}, null: false
    t.index ["payload_sha256"], name: "index_import_batches_on_payload_sha256"
    t.index ["user_id"], name: "index_import_batches_on_user_id"
  end

  create_table "mission_assignments", force: :cascade do |t|
    t.bigint "mission_id", null: false
    t.bigint "user_id", null: false
    t.bigint "assigned_by_id"
    t.string "status", default: "pending", null: false
    t.integer "completed_items_count", default: 0, null: false
    t.integer "total_items_count", default: 0, null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assigned_by_id"], name: "index_mission_assignments_on_assigned_by_id"
    t.index ["mission_id", "user_id"], name: "index_mission_assignments_on_mission_id_and_user_id", unique: true
    t.index ["mission_id"], name: "index_mission_assignments_on_mission_id"
    t.index ["user_id"], name: "index_mission_assignments_on_user_id"
  end

  create_table "mission_notions", force: :cascade do |t|
    t.bigint "mission_id", null: false
    t.bigint "notion_id", null: false
    t.index ["mission_id", "notion_id"], name: "index_mission_notions_on_mission_id_and_notion_id", unique: true
    t.index ["mission_id"], name: "index_mission_notions_on_mission_id"
    t.index ["notion_id"], name: "index_mission_notions_on_notion_id"
  end

  create_table "missions", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.bigint "blind_duel_id"
    t.bigint "created_by_id"
    t.string "code", null: false
    t.string "title", null: false
    t.text "description"
    t.string "mission_type", null: false
    t.string "status", default: "active", null: false
    t.datetime "due_at"
    t.integer "estimated_minutes", default: 20
    t.jsonb "target_item_ids", default: [], null: false
    t.text "guidelines"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blind_duel_id"], name: "index_missions_on_blind_duel_id"
    t.index ["code"], name: "index_missions_on_code", unique: true
    t.index ["created_by_id"], name: "index_missions_on_created_by_id"
    t.index ["mission_type"], name: "index_missions_on_mission_type"
    t.index ["notion_id"], name: "index_missions_on_notion_id"
  end

  create_table "model_predictions", force: :cascade do |t|
    t.bigint "model_version_id", null: false
    t.bigint "exercise_id"
    t.string "benchmark_name", null: false
    t.string "case_code", null: false
    t.string "sub_notion"
    t.text "prompt_snapshot"
    t.text "constat_geste"
    t.string "obstacle"
    t.string "outil"
    t.text "message_enfant"
    t.text "action_attendue"
    t.text "prochaine_etape"
    t.text "raw_output"
    t.jsonb "auto_checks", default: {}, null: false
    t.boolean "passed_strict"
    t.integer "latency_ms"
    t.integer "tokens_generated"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_model_predictions_on_exercise_id"
    t.index ["model_version_id", "benchmark_name", "case_code"], name: "idx_predictions_unique_case", unique: true
    t.index ["model_version_id"], name: "index_model_predictions_on_model_version_id"
  end

  create_table "model_versions", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.bigint "training_run_id"
    t.bigint "dataset_version_id"
    t.string "code", null: false
    t.string "name", null: false
    t.string "architecture", null: false
    t.string "size_label"
    t.decimal "quantized_ram_gb", precision: 5, scale: 2
    t.string "status", default: "archived", null: false
    t.decimal "strict_pass_rate", precision: 5, scale: 2
    t.integer "strict_passed"
    t.integer "strict_total"
    t.integer "pairs_passed"
    t.integer "pairs_total"
    t.decimal "geste_score", precision: 5, scale: 2
    t.decimal "false_touch_rate", precision: 5, scale: 2
    t.integer "elo_like_score"
    t.text "decision_rationale"
    t.datetime "decision_made_at"
    t.bigint "decision_by_id"
    t.jsonb "metrics_summary", default: {}, null: false
    t.string "artifact_uri"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_model_versions_on_code", unique: true
    t.index ["dataset_version_id"], name: "index_model_versions_on_dataset_version_id"
    t.index ["decision_by_id"], name: "index_model_versions_on_decision_by_id"
    t.index ["notion_id"], name: "index_model_versions_on_notion_id"
    t.index ["status"], name: "index_model_versions_on_status"
    t.index ["training_run_id"], name: "index_model_versions_on_training_run_id"
  end

  create_table "notions", force: :cascade do |t|
    t.bigint "chapter_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.text "summary"
    t.text "objectives"
    t.jsonb "prerequisites", default: [], null: false
    t.jsonb "invariants", default: [], null: false
    t.jsonb "available_tools", default: [], null: false
    t.jsonb "imperative_rules", default: [], null: false
    t.jsonb "typical_errors", default: [], null: false
    t.string "status", default: "planned", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chapter_id", "code"], name: "index_notions_on_chapter_id_and_code", unique: true
    t.index ["chapter_id"], name: "index_notions_on_chapter_id"
  end

  create_table "publication_authors", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_authors_on_name", unique: true
  end

  create_table "publication_authors_publications", id: false, force: :cascade do |t|
    t.bigint "publication_id", null: false
    t.bigint "publication_author_id", null: false
    t.index ["publication_id", "publication_author_id"], name: "idx_on_publication_id_publication_author_id_21e26396d7", unique: true
  end

  create_table "publication_categories", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_categories_on_name", unique: true
  end

  create_table "publication_images", force: :cascade do |t|
    t.bigint "publication_id", null: false
    t.string "mime", null: false
    t.binary "data", null: false
    t.index ["publication_id"], name: "index_publication_images_on_publication_id", unique: true
  end

  create_table "publications", force: :cascade do |t|
    t.string "title", null: false
    t.string "slug", null: false
    t.text "summary"
    t.text "body"
    t.text "sources"
    t.bigint "category_id"
    t.string "cover"
    t.string "cover_alt"
    t.datetime "published_at"
    t.datetime "featured_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_publications_on_category_id"
    t.index ["published_at"], name: "index_publications_on_published_at"
    t.index ["slug"], name: "index_publications_on_slug", unique: true
  end

  create_table "simulated_dialogues", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.bigint "exercise_id"
    t.string "code", null: false
    t.string "family"
    t.string "sub_notion"
    t.string "pair_id"
    t.string "pair_type"
    t.text "simulated_error_summary"
    t.text "initial_prompt"
    t.jsonb "available_tools", default: [], null: false
    t.string "generator_model"
    t.string "child_model"
    t.string "validator_model"
    t.boolean "teacher_isolation_verified", default: true, null: false
    t.string "deterministic_verdict"
    t.jsonb "deterministic_details", default: {}, null: false
    t.string "ai_review_verdict"
    t.text "ai_review_summary"
    t.jsonb "ai_review_details", default: {}, null: false
    t.string "final_status"
    t.boolean "ready_for_sft", default: false, null: false
    t.jsonb "outcome_summary", default: {}, null: false
    t.jsonb "turns", default: [], null: false
    t.integer "attempts_count", default: 1, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_simulated_dialogues_on_code", unique: true
    t.index ["exercise_id"], name: "index_simulated_dialogues_on_exercise_id"
    t.index ["final_status"], name: "index_simulated_dialogues_on_final_status"
    t.index ["notion_id"], name: "index_simulated_dialogues_on_notion_id"
  end

  create_table "subjects", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "color", default: "#8B7CFF"
    t.integer "position", default: 0, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_subjects_on_code", unique: true
  end

  create_table "teacher_reviews", force: :cascade do |t|
    t.bigint "mission_id", null: false
    t.bigint "mission_assignment_id", null: false
    t.bigint "user_id", null: false
    t.string "review_type", null: false
    t.bigint "exercise_id"
    t.bigint "training_example_id"
    t.bigint "blind_duel_item_id"
    t.string "item_key", null: false
    t.string "status", default: "draft", null: false
    t.jsonb "payload", default: {}, null: false
    t.integer "duration_seconds"
    t.bigint "exported_to_dataset_id"
    t.datetime "submitted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "origin", default: "teacher", null: false
    t.jsonb "reviewed_content"
    t.index ["blind_duel_item_id"], name: "index_teacher_reviews_on_blind_duel_item_id"
    t.index ["exercise_id"], name: "index_teacher_reviews_on_exercise_id"
    t.index ["exported_to_dataset_id"], name: "index_teacher_reviews_on_exported_to_dataset_id"
    t.index ["mission_assignment_id", "item_key"], name: "idx_teacher_reviews_unique_item", unique: true
    t.index ["mission_assignment_id"], name: "index_teacher_reviews_on_mission_assignment_id"
    t.index ["mission_id"], name: "index_teacher_reviews_on_mission_id"
    t.index ["status"], name: "index_teacher_reviews_on_status"
    t.index ["training_example_id"], name: "index_teacher_reviews_on_training_example_id"
    t.index ["user_id"], name: "index_teacher_reviews_on_user_id"
  end

  create_table "training_examples", force: :cascade do |t|
    t.bigint "dataset_version_id", null: false
    t.bigint "simulated_dialogue_id"
    t.bigint "exercise_id"
    t.bigint "parent_example_id"
    t.string "code", null: false
    t.string "split", default: "train", null: false
    t.string "sub_notion"
    t.string "family"
    t.string "coach_role"
    t.string "phase"
    t.string "provenance", default: "simulated_flash_pro", null: false
    t.text "user_prompt"
    t.text "target_constat_geste"
    t.string "target_obstacle"
    t.string "target_outil"
    t.text "target_message_enfant"
    t.text "target_action_attendue"
    t.text "target_prochaine_etape"
    t.jsonb "target_raw", default: {}, null: false
    t.string "review_status", default: "verified_v4_pro", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dataset_version_id", "code"], name: "index_training_examples_on_dataset_version_id_and_code", unique: true
    t.index ["dataset_version_id"], name: "index_training_examples_on_dataset_version_id"
    t.index ["exercise_id"], name: "index_training_examples_on_exercise_id"
    t.index ["provenance"], name: "index_training_examples_on_provenance"
    t.index ["simulated_dialogue_id"], name: "index_training_examples_on_simulated_dialogue_id"
    t.index ["split"], name: "index_training_examples_on_split"
  end

  create_table "training_runs", force: :cascade do |t|
    t.bigint "notion_id", null: false
    t.bigint "dataset_version_id"
    t.string "code", null: false
    t.string "experiment_group"
    t.string "title", null: false
    t.string "base_model", null: false
    t.string "quantization"
    t.string "gpu_type"
    t.string "status", default: "completed", null: false
    t.integer "epochs_completed", default: 0
    t.integer "best_epoch"
    t.string "best_checkpoint"
    t.decimal "final_train_loss", precision: 8, scale: 5
    t.decimal "best_eval_loss", precision: 8, scale: 5
    t.integer "duration_seconds"
    t.string "stop_reason"
    t.boolean "reload_verified", default: false, null: false
    t.jsonb "hyperparameters", default: {}, null: false
    t.jsonb "epoch_metrics", default: [], null: false
    t.string "adapter_sha256"
    t.string "artifact_location"
    t.string "guardrail_version"
    t.text "notes"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_training_runs_on_code", unique: true
    t.index ["dataset_version_id"], name: "index_training_runs_on_dataset_version_id"
    t.index ["experiment_group"], name: "index_training_runs_on_experiment_group"
    t.index ["notion_id"], name: "index_training_runs_on_notion_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "role", default: "teacher", null: false
    t.string "code", null: false
    t.string "specialty"
    t.string "invitation_token"
    t.bigint "invited_by_id"
    t.datetime "invitation_sent_at"
    t.datetime "invitation_accepted_at"
    t.boolean "active", default: true, null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "demo_account", default: false, null: false
    t.index ["code"], name: "index_users_on_code", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["invitation_token"], name: "index_users_on_invitation_token", unique: true
    t.index ["role"], name: "index_users_on_role"
  end

  add_foreign_key "api_tokens", "users"
  add_foreign_key "blind_duel_items", "blind_duels"
  add_foreign_key "blind_duel_items", "exercises"
  add_foreign_key "blind_duels", "notions"
  add_foreign_key "chapters", "grade_levels"
  add_foreign_key "chapters", "subjects"
  add_foreign_key "ci_attempts", "ci_children", column: "child_id"
  add_foreign_key "ci_attempts", "curriculum_unit_versions"
  add_foreign_key "ci_children", "ci_families", column: "family_id"
  add_foreign_key "ci_exchanges", "ci_attempts", column: "attempt_id"
  add_foreign_key "curriculum_unit_versions", "notions"
  add_foreign_key "dataset_versions", "notions"
  add_foreign_key "exercise_versions", "exercises"
  add_foreign_key "exercise_versions", "users", column: "created_by_id"
  add_foreign_key "exercises", "notions"
  add_foreign_key "import_batches", "users"
  add_foreign_key "mission_assignments", "missions"
  add_foreign_key "mission_assignments", "users"
  add_foreign_key "mission_assignments", "users", column: "assigned_by_id"
  add_foreign_key "mission_notions", "missions"
  add_foreign_key "mission_notions", "notions"
  add_foreign_key "missions", "blind_duels"
  add_foreign_key "missions", "notions"
  add_foreign_key "missions", "users", column: "created_by_id"
  add_foreign_key "model_predictions", "exercises"
  add_foreign_key "model_predictions", "model_versions"
  add_foreign_key "model_versions", "dataset_versions"
  add_foreign_key "model_versions", "notions"
  add_foreign_key "model_versions", "training_runs"
  add_foreign_key "model_versions", "users", column: "decision_by_id"
  add_foreign_key "notions", "chapters"
  add_foreign_key "publication_authors_publications", "publication_authors"
  add_foreign_key "publication_authors_publications", "publications"
  add_foreign_key "publication_images", "publications"
  add_foreign_key "publications", "publication_categories", column: "category_id"
  add_foreign_key "simulated_dialogues", "exercises"
  add_foreign_key "simulated_dialogues", "notions"
  add_foreign_key "teacher_reviews", "blind_duel_items"
  add_foreign_key "teacher_reviews", "dataset_versions", column: "exported_to_dataset_id"
  add_foreign_key "teacher_reviews", "exercises"
  add_foreign_key "teacher_reviews", "mission_assignments"
  add_foreign_key "teacher_reviews", "missions"
  add_foreign_key "teacher_reviews", "training_examples"
  add_foreign_key "teacher_reviews", "users"
  add_foreign_key "training_examples", "dataset_versions"
  add_foreign_key "training_examples", "exercises"
  add_foreign_key "training_examples", "simulated_dialogues"
  add_foreign_key "training_runs", "dataset_versions"
  add_foreign_key "training_runs", "notions"
end
