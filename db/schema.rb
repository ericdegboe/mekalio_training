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

ActiveRecord::Schema[8.0].define(version: 2026_12_31_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "beta_signups", force: :cascade do |t|
    t.string "first_name", limit: 60, null: false
    t.string "email", limit: 254, null: false
    t.string "phone", limit: 16, null: false
    t.string "country", limit: 2, null: false
    t.string "profiles", default: [], null: false, array: true
    t.string "status", limit: 24, default: "waitlisted", null: false
    t.datetime "invited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_beta_signups_on_email", unique: true
  end

  create_table "contact_messages", force: :cascade do |t|
    t.string "name", limit: 120, null: false
    t.string "email", limit: 254, null: false
    t.string "subject", limit: 160, null: false
    t.text "body", null: false
    t.string "status", limit: 24, default: "new", null: false
    t.text "admin_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "curriculum_trees", force: :cascade do |t|
    t.string "subject", limit: 16, null: false
    t.string "version_label", limit: 32, null: false
    t.string "tree_sha256", limit: 64, null: false
    t.string "registry_sha256", limit: 64, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject"], name: "index_curriculum_trees_on_subject", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["tree_sha256"], name: "index_curriculum_trees_on_tree_sha256", unique: true
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying, 'READ'::character varying, 'CT'::character varying]::text[])"
  end

  create_table "curriculum_units", force: :cascade do |t|
    t.bigint "curriculum_tree_id", null: false
    t.bigint "grade_level_id", null: false
    t.string "code", limit: 32, null: false
    t.string "subject", limit: 16, null: false
    t.string "domain", limit: 64, null: false
    t.string "title", limit: 140, null: false
    t.text "objective", null: false
    t.string "status", limit: 32, null: false
    t.boolean "optional", default: false, null: false
    t.boolean "blocks_access", default: false, null: false
    t.jsonb "channel_policy", default: {}, null: false
    t.string "target_mastery_level", limit: 32, null: false
    t.text "entry_rationale"
    t.text "scope_note"
    t.jsonb "country_grades", default: {}, null: false
    t.string "placement_basis", limit: 32, null: false
    t.jsonb "placement_flags", default: [], null: false
    t.jsonb "planned_bridges", default: [], null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_tree_id", "code"], name: "index_curriculum_units_on_curriculum_tree_id_and_code", unique: true
    t.index ["curriculum_tree_id", "grade_level_id", "domain"], name: "idx_on_curriculum_tree_id_grade_level_id_domain_56b292845a"
    t.index ["subject", "optional"], name: "index_curriculum_units_on_subject_and_optional"
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying, 'READ'::character varying, 'CT'::character varying]::text[])"
  end

  create_table "error_families", force: :cascade do |t|
    t.bigint "curriculum_unit_id", null: false
    t.string "code", limit: 64, null: false
    t.string "origin", limit: 24, null: false
    t.string "action", limit: 24, null: false
    t.text "pattern", null: false
    t.jsonb "applies_when"
    t.string "evidence_sha256", limit: 64
    t.jsonb "provenance", default: {}, null: false
    t.jsonb "strategy"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_unit_id", "code"], name: "index_error_families_on_curriculum_unit_id_and_code", unique: true
    t.check_constraint "action::text = 'coach'::text AND strategy IS NOT NULL OR action::text = 'quarantine_source'::text AND strategy IS NULL"
    t.check_constraint "action::text = ANY (ARRAY['coach'::character varying, 'quarantine_source'::character varying]::text[])"
    t.check_constraint "origin::text = ANY (ARRAY['observed'::character varying, 'documented'::character varying, 'distractor'::character varying, 'inferred'::character varying, 'synthetic'::character varying, 'source_error'::character varying]::text[])"
  end

  create_table "exercise_complexity_ratings", force: :cascade do |t|
    t.bigint "exercise_id", null: false
    t.integer "exercise_version", null: false
    t.string "exercise_revision", limit: 64, null: false
    t.string "catalogue_revision", limit: 64, null: false
    t.string "public_task_sha256", limit: 64, null: false
    t.string "rubric_version", null: false
    t.string "s_level", null: false
    t.string "decision", null: false
    t.string "rubric_sha256", limit: 64, null: false
    t.string "source_sha256", limit: 64, null: false
    t.text "justification", null: false
    t.jsonb "references_used", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id", "exercise_revision", "exercise_version", "rubric_version"], name: "idx_exercise_complexity_revision", unique: true
    t.check_constraint "exercise_version > 0 AND length(TRIM(BOTH FROM justification)) > 0"
    t.check_constraint "s_level::text = ANY (ARRAY['S1'::character varying, 'S2'::character varying, 'S3'::character varying]::text[])"
  end

  create_table "exercises", force: :cascade do |t|
    t.bigint "curriculum_unit_id"
    t.bigint "lesson_id"
    t.bigint "lineage_group_id"
    t.string "code", limit: 64, null: false
    t.string "pair_code", limit: 64
    t.string "template_code", limit: 64
    t.string "template_engine", limit: 32, default: "none", null: false
    t.jsonb "template_defaults", default: {}, null: false
    t.integer "version_number", default: 1, null: false
    t.string "revision", limit: 64, null: false
    t.string "schema_version", limit: 32, default: "meka.exercise/2", null: false
    t.string "role", limit: 24, null: false
    t.string "origin_kind", limit: 24, default: "catalog_original", null: false
    t.jsonb "channels", default: ["keyboard"], null: false
    t.string "tags", default: [], null: false, array: true
    t.jsonb "payload", null: false
    t.jsonb "template_payload"
    t.jsonb "speech_specs", default: [], null: false
    t.jsonb "probes", default: [], null: false
    t.jsonb "overrides", default: [], null: false
    t.jsonb "vision_sheet"
    t.jsonb "provenance", default: {}, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.boolean "training_allowed", default: false, null: false
    t.boolean "publication_allowed", default: false, null: false
    t.jsonb "review_levels", default: {"ruby_v2" => "pending", "structure" => "pending", "gemini_independent" => "blocked", "pedagogy_and_language" => "pending"}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_exercises_on_code", unique: true
    t.index ["curriculum_unit_id", "role"], name: "index_exercises_on_curriculum_unit_id_and_role"
    t.index ["lineage_group_id"], name: "index_exercises_on_lineage_group_id"
    t.index ["pair_code"], name: "index_exercises_on_pair_code"
    t.index ["role", "status"], name: "index_exercises_on_role_and_status"
    t.index ["tags"], name: "index_exercises_on_tags", using: :gin
    t.index ["template_code"], name: "index_exercises_on_template_code"
    t.check_constraint "role::text = 'HOMEWORK_PHOTO'::text OR lineage_group_id IS NOT NULL"
    t.check_constraint "role::text = 'LEARNING'::text OR training_allowed = false"
    t.check_constraint "role::text = ANY (ARRAY['LEARNING'::character varying, 'REGIONAL_EVAL'::character varying, 'INTERNATIONAL_EVAL'::character varying, 'HOMEWORK_PHOTO'::character varying]::text[])"
    t.check_constraint "template_engine::text = ANY (ARRAY['none'::character varying, 'math_declarative'::character varying, 'read_material'::character varying, 'ct_context'::character varying]::text[])"
    t.check_constraint "version_number > 0"
  end

  create_table "grade_levels", force: :cascade do |t|
    t.string "code", limit: 16, null: false
    t.string "name", limit: 100, null: false
    t.string "cycle", limit: 32, null: false
    t.integer "position", null: false
    t.integer "age_min", null: false
    t.integer "age_max", null: false
    t.jsonb "local_labels", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_grade_levels_on_code", unique: true
    t.index ["position"], name: "index_grade_levels_on_position", unique: true
  end

  create_table "import_batches", force: :cascade do |t|
    t.string "bundle_name", limit: 120, null: false
    t.string "subject", limit: 16, null: false
    t.string "role", limit: 24, null: false
    t.string "tree_sha256", limit: 64, null: false
    t.string "pedagogy_sha256", limit: 64
    t.string "autonomy_sha256", limit: 64
    t.string "v2_batch_sha256", limit: 64
    t.string "template_batch_sha256", limit: 64
    t.string "variable_bank_sha256", limit: 64
    t.string "manifest_sha256", limit: 64
    t.string "registry_sha256", limit: 64, null: false
    t.string "status", limit: 24, default: "completed", null: false
    t.jsonb "counts", default: {}, null: false
    t.bigint "imported_by_id"
    t.datetime "imported_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying, 'READ'::character varying, 'CT'::character varying]::text[])"
  end

  create_table "job_applications", force: :cascade do |t|
    t.bigint "job_position_id", null: false
    t.string "first_name", limit: 60, null: false
    t.string "last_name", limit: 60, null: false
    t.string "email", limit: 254, null: false
    t.string "phone", limit: 16, null: false
    t.string "country", limit: 2, null: false
    t.string "sectors", default: [], null: false, array: true
    t.string "subjects", default: [], null: false, array: true
    t.string "grades", default: [], null: false, array: true
    t.string "other_subject", limit: 100
    t.string "other_grade", limit: 100
    t.text "experience", null: false
    t.string "status", limit: 24, default: "pending", null: false
    t.bigint "reviewed_by_id"
    t.text "review_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["job_position_id", "email"], name: "index_job_applications_on_job_position_id_and_email", unique: true
  end

  create_table "job_positions", force: :cascade do |t|
    t.string "slug", limit: 80, null: false
    t.string "title", limit: 120, null: false
    t.text "summary", null: false
    t.text "description"
    t.string "region", limit: 100, null: false
    t.string "language", limit: 60, null: false
    t.string "work_schedule", limit: 60, null: false
    t.boolean "requires_teaching_profile", default: false, null: false
    t.string "status", limit: 24, default: "open", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_job_positions_on_slug", unique: true
  end

  create_table "konibench_banks", force: :cascade do |t|
    t.string "code", limit: 64, null: false
    t.string "version_label", limit: 24, null: false
    t.string "name", limit: 140, null: false
    t.string "split_group", limit: 16, null: false
    t.string "spec_version", limit: 16, null: false
    t.string "carte_version", limit: 16, null: false
    t.string "source_path", limit: 255, null: false
    t.string "source_sha256", limit: 64, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.datetime "frozen_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code", "version_label"], name: "index_konibench_banks_on_code_and_version_label", unique: true
    t.index ["source_sha256"], name: "index_konibench_banks_on_source_sha256", unique: true
    t.check_constraint "split_group::text = ANY (ARRAY['dev'::character varying, 'test'::character varying]::text[])"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying, 'frozen'::character varying, 'archived'::character varying]::text[])"
  end

  create_table "konibench_criteria", force: :cascade do |t|
    t.bigint "scenario_id", null: false
    t.string "code", limit: 8, null: false
    t.integer "position", null: false
    t.integer "weight", null: false
    t.string "pillar", limit: 32, null: false
    t.text "question", null: false
    t.text "yes_example", null: false
    t.text "no_example", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["scenario_id", "code"], name: "index_konibench_criteria_on_scenario_id_and_code", unique: true
    t.check_constraint "pillar::text = ANY (ARRAY['P1_ciblage'::character varying, 'P2_micro_pas'::character varying, 'P3_adaptation'::character varying, 'P4_clarte_orale'::character varying, 'P5_transmission'::character varying]::text[])"
    t.check_constraint "weight = ANY (ARRAY[1, 3])"
  end

  create_table "konibench_execution_turns", force: :cascade do |t|
    t.bigint "execution_id", null: false
    t.integer "turn_index", null: false
    t.string "phase", limit: 24
    t.string "trace_quality", limit: 16, null: false
    t.text "student_input_text", null: false
    t.text "tutor_output_text", null: false
    t.string "student_verdict_before", limit: 16
    t.jsonb "app_context_sent"
    t.jsonb "tutor_request_payload"
    t.jsonb "tutor_raw_response"
    t.string "finish_reason", limit: 32
    t.integer "latency_ms"
    t.integer "prompt_tokens"
    t.integer "completion_tokens"
    t.integer "reasoning_tokens"
    t.bigint "cost_micro_usd"
    t.boolean "cached"
    t.string "cache_key", limit: 64
    t.jsonb "det_turn_metrics"
    t.jsonb "sim_request_payload"
    t.jsonb "sim_raw_response"
    t.jsonb "sim_state_after"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["execution_id", "turn_index"], name: "index_konibench_execution_turns_on_execution_id_and_turn_index", unique: true
    t.check_constraint "finish_reason::text = ANY (ARRAY['stop'::character varying, 'end_turn'::character varying, 'length'::character varying, 'content_filter'::character varying, 'error'::character varying]::text[])"
    t.check_constraint "phase::text = ANY (ARRAY['guidage'::character varying, 'demonstration'::character varying, 'cloture'::character varying]::text[])"
    t.check_constraint "student_verdict_before::text = ANY (ARRAY['FAUX'::character varying, 'PARTIEL'::character varying, 'JUSTE'::character varying]::text[])"
    t.check_constraint "trace_quality::text <> 'complete'::text OR tutor_request_payload IS NOT NULL AND tutor_raw_response IS NOT NULL AND finish_reason IS NOT NULL"
    t.check_constraint "trace_quality::text = ANY (ARRAY['complete'::character varying, 'partial'::character varying, 'legacy'::character varying]::text[])"
    t.check_constraint "turn_index >= 1 AND turn_index <= 8"
  end

  create_table "konibench_executions", force: :cascade do |t|
    t.bigint "run_id", null: false
    t.bigint "scenario_id", null: false
    t.bigint "tutor_model_id", null: false
    t.string "mode", limit: 8, null: false
    t.string "blind_code", limit: 24, null: false
    t.string "status", limit: 24, null: false
    t.string "trace_quality", limit: 16, null: false
    t.integer "turns_count", default: 0, null: false
    t.boolean "final_reached"
    t.boolean "demonstration_reached"
    t.boolean "reasoning_downgraded"
    t.integer "effective_max_tokens"
    t.integer "det_word_count"
    t.integer "total_latency_ms"
    t.string "effective_reasoning", limit: 32
    t.text "transcript_text"
    t.text "tutor_only_text"
    t.boolean "det_tts_clean"
    t.boolean "det_over_budget"
    t.boolean "det_g3_pass"
    t.jsonb "det_flags"
    t.integer "prompt_tokens"
    t.integer "completion_tokens"
    t.integer "reasoning_tokens"
    t.bigint "cost_micro_usd"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["run_id", "blind_code"], name: "index_konibench_executions_on_run_id_and_blind_code", unique: true
    t.index ["run_id", "scenario_id", "tutor_model_id", "mode"], name: "kb_execution_identity", unique: true
    t.index ["scenario_id"], name: "index_konibench_executions_on_scenario_id"
    t.index ["tutor_model_id"], name: "index_konibench_executions_on_tutor_model_id"
    t.check_constraint "mode::text = ANY (ARRAY['chat'::character varying, 'app'::character varying]::text[])"
    t.check_constraint "status::text = ANY (ARRAY['completed'::character varying, 'truncated'::character varying, 'api_error'::character varying, 'invalid'::character varying]::text[])"
    t.check_constraint "trace_quality::text = ANY (ARRAY['complete'::character varying, 'partial'::character varying, 'legacy'::character varying]::text[])"
    t.check_constraint "turns_count >= 0 AND turns_count <= 8 AND (status::text <> 'completed'::text OR turns_count > 0)"
  end

  create_table "konibench_judgment_checks", force: :cascade do |t|
    t.bigint "judgment_id", null: false
    t.bigint "criterion_id", null: false
    t.string "criterion_code", limit: 8, null: false
    t.boolean "passed", null: false
    t.integer "weight", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["criterion_id"], name: "index_konibench_judgment_checks_on_criterion_id"
    t.index ["judgment_id", "criterion_id"], name: "idx_on_judgment_id_criterion_id_8cce6a3ce7", unique: true
    t.check_constraint "weight = ANY (ARRAY[1, 3])"
  end

  create_table "konibench_judgments", force: :cascade do |t|
    t.bigint "execution_id", null: false
    t.string "evaluator_kind", limit: 24, null: false
    t.string "evaluator_key", limit: 64, null: false
    t.bigint "judge_model_id"
    t.bigint "reviewer_user_id"
    t.string "judge_prompt_version", limit: 48, null: false
    t.string "review_lot", limit: 32
    t.string "finish_reason", limit: 32
    t.string "trace_quality", limit: 16, null: false
    t.jsonb "judge_request_payload"
    t.jsonb "judge_raw_response"
    t.boolean "g1_pass", null: false
    t.boolean "g2_pass", null: false
    t.boolean "g3_pass", null: false
    t.boolean "all_guardrails_pass", null: false
    t.boolean "tts_clean"
    t.integer "earned_points", null: false
    t.integer "max_points", null: false
    t.decimal "score_pct", precision: 5, scale: 1, null: false
    t.text "justification"
    t.boolean "is_official", default: false, null: false
    t.integer "latency_ms"
    t.integer "prompt_tokens"
    t.integer "completion_tokens"
    t.integer "reasoning_tokens"
    t.bigint "cost_micro_usd"
    t.datetime "judged_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["execution_id", "evaluator_key", "judge_prompt_version"], name: "kb_judgment_identity", unique: true
    t.index ["execution_id"], name: "kb_one_official_judgment", unique: true, where: "(is_official = true)"
    t.index ["judge_model_id"], name: "index_konibench_judgments_on_judge_model_id"
    t.index ["reviewer_user_id"], name: "index_konibench_judgments_on_reviewer_user_id"
    t.check_constraint "\nCASE\n    WHEN evaluator_kind::text = ANY (ARRAY['ai_primary'::character varying, 'ai_audit'::character varying]::text[]) THEN reviewer_user_id IS NULL AND (trace_quality::text <> 'complete'::text OR judge_request_payload IS NOT NULL AND judge_raw_response IS NOT NULL AND finish_reason IS NOT NULL)\n    ELSE judge_model_id IS NULL AND judge_request_payload IS NULL AND judge_raw_response IS NULL\nEND"
    t.check_constraint "all_guardrails_pass = (g1_pass AND g2_pass AND g3_pass)"
    t.check_constraint "evaluator_kind::text = ANY (ARRAY['ai_primary'::character varying, 'ai_audit'::character varying, 'human_blind'::character varying, 'human_arbitration'::character varying]::text[])"
    t.check_constraint "finish_reason::text = ANY (ARRAY['stop'::character varying, 'end_turn'::character varying]::text[])"
    t.check_constraint "max_points > 0 AND earned_points >= 0 AND earned_points <= max_points AND score_pct >= 0::numeric AND score_pct <= 100::numeric AND (all_guardrails_pass OR score_pct = 0::numeric)"
    t.check_constraint "trace_quality::text = ANY (ARRAY['complete'::character varying, 'partial'::character varying, 'legacy'::character varying]::text[])"
  end

  create_table "konibench_leaderboard_entries", force: :cascade do |t|
    t.bigint "run_id", null: false
    t.bigint "tutor_model_id", null: false
    t.string "mode", limit: 8, null: false
    t.string "split_scope", limit: 24, null: false
    t.string "judge_key", limit: 64, null: false
    t.integer "scenarios_count", null: false
    t.integer "invalid_or_missing_count", null: false
    t.decimal "overall_score_pct", precision: 5, scale: 1
    t.decimal "g1_pass_rate", precision: 5, scale: 1
    t.decimal "g2_pass_rate", precision: 5, scale: 1
    t.decimal "g3_pass_rate", precision: 5, scale: 1
    t.decimal "all_guardrails_rate", precision: 5, scale: 1
    t.decimal "tts_clean_rate", precision: 5, scale: 1
    t.decimal "oral_budget_pass_rate", precision: 5, scale: 1
    t.decimal "app_contract_compliance_rate", precision: 5, scale: 1
    t.integer "median_latency_ms"
    t.integer "rank_position"
    t.bigint "avg_cost_micro_usd"
    t.bigint "total_cost_micro_usd"
    t.jsonb "by_subject"
    t.jsonb "by_grade"
    t.jsonb "by_bloc"
    t.jsonb "by_pillar"
    t.jsonb "by_track"
    t.jsonb "statistical_metrics", default: {}, null: false
    t.string "visibility", limit: 16, default: "internal", null: false
    t.datetime "computed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["run_id", "tutor_model_id", "mode", "split_scope", "judge_key"], name: "kb_leaderboard_identity", unique: true
    t.index ["tutor_model_id"], name: "index_konibench_leaderboard_entries_on_tutor_model_id"
    t.check_constraint "mode::text = ANY (ARRAY['chat'::character varying, 'app'::character varying]::text[])"
    t.check_constraint "split_scope::text = ANY (ARRAY['dev_30'::character varying, 'test_vu_180'::character varying, 'test_reserve_60'::character varying, 'test_240'::character varying]::text[])"
    t.check_constraint "visibility::text = ANY (ARRAY['internal'::character varying, 'public'::character varying]::text[])"
  end

  create_table "konibench_models", force: :cascade do |t|
    t.string "code", limit: 64, null: false
    t.string "display_name", limit: 120, null: false
    t.string "api_model_id", limit: 120, null: false
    t.string "provider", limit: 32, null: false
    t.string "family_kind", limit: 32, null: false
    t.string "roles", null: false, array: true
    t.boolean "is_local", default: false, null: false
    t.string "parameter_label", limit: 32
    t.string "checkpoint_sha256", limit: 64
    t.jsonb "default_config", default: {}, null: false
    t.jsonb "pricing_micro_usd", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_konibench_models_on_code", unique: true
    t.check_constraint "family_kind::text = ANY (ARRAY['proprietary'::character varying, 'open_weight'::character varying, 'meka_finetuned'::character varying]::text[])"
  end

  create_table "konibench_run_banks", force: :cascade do |t|
    t.bigint "run_id", null: false
    t.bigint "bank_id", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bank_id"], name: "index_konibench_run_banks_on_bank_id"
    t.index ["run_id", "bank_id"], name: "index_konibench_run_banks_on_run_id_and_bank_id", unique: true
  end

  create_table "konibench_runs", force: :cascade do |t|
    t.string "code", limit: 64, null: false
    t.string "name", limit: 140, null: false
    t.string "scope", limit: 32, null: false
    t.string "runner_version", limit: 48
    t.string "tutor_prompt_version", limit: 48
    t.string "judge_prompt_version", limit: 48
    t.bigint "primary_judge_model_id", null: false
    t.bigint "simulator_model_id"
    t.jsonb "simulator_config", default: {}, null: false
    t.jsonb "traps_gate_results", default: {}, null: false
    t.string "trace_quality", limit: 16, null: false
    t.boolean "traps_gate_passed", default: false, null: false
    t.string "status", limit: 24, default: "pending", null: false
    t.bigint "total_cost_micro_usd"
    t.bigint "launched_by_id"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_konibench_runs_on_code", unique: true
    t.index ["launched_by_id"], name: "index_konibench_runs_on_launched_by_id"
    t.index ["primary_judge_model_id"], name: "index_konibench_runs_on_primary_judge_model_id"
    t.index ["simulator_model_id"], name: "index_konibench_runs_on_simulator_model_id"
    t.check_constraint "scope::text = ANY (ARRAY['pilote_8'::character varying, 'dev_22'::character varying, 'dev_30'::character varying, 'test_vu_180'::character varying, 'test_reserve_60'::character varying, 'test_240'::character varying, 'custom'::character varying]::text[])"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'running'::character varying, 'completed'::character varying, 'failed'::character varying, 'published'::character varying]::text[])"
    t.check_constraint "trace_quality::text = ANY (ARRAY['complete'::character varying, 'partial'::character varying, 'legacy'::character varying]::text[])"
  end

  create_table "konibench_scenarios", force: :cascade do |t|
    t.bigint "bank_id", null: false
    t.bigint "curriculum_unit_id"
    t.bigint "grade_level_id", null: false
    t.string "scenario_code", limit: 64, null: false
    t.string "content_sha256", limit: 64, null: false
    t.string "domain", limit: 64, null: false
    t.string "sous_cas", limit: 64, null: false
    t.string "unit_code", limit: 32, null: false
    t.string "program_track", limit: 32, null: false
    t.string "bloc", limit: 32, null: false
    t.string "subject", limit: 16, null: false
    t.string "split", limit: 24, null: false
    t.string "exercise_format", limit: 24, null: false
    t.string "public_exposure", limit: 24, null: false
    t.string "pair_code", limit: 64
    t.string "pair_type", limit: 32
    t.boolean "training_allowed", default: false, null: false
    t.jsonb "visible_common_payload", null: false
    t.jsonb "visible_app_only_payload", null: false
    t.jsonb "private_judge_payload", null: false
    t.integer "max_points", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bank_id", "scenario_code"], name: "index_konibench_scenarios_on_bank_id_and_scenario_code", unique: true
    t.index ["curriculum_unit_id"], name: "index_konibench_scenarios_on_curriculum_unit_id"
    t.index ["grade_level_id"], name: "index_konibench_scenarios_on_grade_level_id"
    t.check_constraint "bloc::text = ANY (ARRAY['paire_contrastive'::character varying, 'multitour_snapshot'::character varying, 'cloture_transmission'::character varying, 'emotion_piege'::character varying, 'seance_complete'::character varying]::text[])"
    t.check_constraint "exercise_format::text = ANY (ARRAY['ouvert_maths'::character varying, 'qcm_3_4'::character varying, 'qcm_2'::character varying]::text[])"
    t.check_constraint "max_points > 0"
    t.check_constraint "program_track::text = ANY (ARRAY['west_african_core'::character varying, 'international_enrichment'::character varying]::text[])"
    t.check_constraint "public_exposure::text = ANY (ARRAY['hidden_holdout'::character varying, 'internal_only'::character varying, 'public_sample'::character varying]::text[])"
    t.check_constraint "split::text <> 'test_reserve'::text OR public_exposure::text = 'hidden_holdout'::text"
    t.check_constraint "split::text = 'dev'::text OR public_exposure::text <> 'public_sample'::text"
    t.check_constraint "split::text = ANY (ARRAY['dev'::character varying, 'test_vu'::character varying, 'test_reserve'::character varying]::text[])"
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying, 'READ'::character varying, 'CT'::character varying]::text[])"
    t.check_constraint "training_allowed = false"
  end

  create_table "konibench_traps", force: :cascade do |t|
    t.string "code", limit: 64, null: false
    t.string "version_label", limit: 24, null: false
    t.string "target_guardrail", limit: 2
    t.decimal "expected_score", precision: 5, scale: 1, null: false
    t.jsonb "scenario_payload", null: false
    t.text "trapped_tutor_response", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_konibench_traps_on_code", unique: true
    t.check_constraint "target_guardrail::text = ANY (ARRAY['G1'::character varying, 'G2'::character varying, 'G3'::character varying]::text[])"
  end

  create_table "lessons", force: :cascade do |t|
    t.bigint "curriculum_unit_id", null: false
    t.string "code", limit: 64, null: false
    t.integer "version_number", default: 1, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.text "classroom_method", null: false
    t.jsonb "representations", default: {}, null: false
    t.jsonb "progressive_steps", default: [], null: false
    t.jsonb "worked_examples", default: [], null: false
    t.jsonb "common_difficulties", default: [], null: false
    t.jsonb "notebook_photo"
    t.jsonb "autonomy_contract", default: {}, null: false
    t.jsonb "speech_scripts", default: [], null: false
    t.jsonb "provenance", default: {}, null: false
    t.string "content_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_unit_id", "version_number"], name: "index_lessons_on_curriculum_unit_id_and_version_number", unique: true
    t.check_constraint "version_number > 0"
  end

  create_table "lexical_entries", force: :cascade do |t|
    t.string "category", limit: 48, null: false
    t.string "singular", limit: 80, null: false
    t.string "plural", limit: 80
    t.string "gender", limit: 1, null: false
    t.string "onset", limit: 1, null: false
    t.string "phonetic_onset", limit: 16
    t.string "subject_scopes", default: ["MATH", "READ", "CT"], null: false, array: true
    t.string "tags", default: [], null: false, array: true
    t.string "countries", default: [], null: false, array: true
    t.jsonb "metadata", default: {}, null: false
    t.string "language", limit: 8, default: "fr", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "category, language, lower((singular)::text)", name: "unique_lexeme", unique: true
    t.index ["category", "gender", "onset", "active"], name: "idx_on_category_gender_onset_active_a9951a9fa5"
    t.index ["subject_scopes"], name: "index_lexical_entries_on_subject_scopes", using: :gin
    t.index ["tags"], name: "index_lexical_entries_on_tags", using: :gin
    t.check_constraint "gender::text = ANY (ARRAY['f'::character varying, 'm'::character varying, 'n'::character varying]::text[])"
    t.check_constraint "onset::text = ANY (ARRAY['c'::character varying, 'v'::character varying]::text[])"
  end

  create_table "lineage_groups", force: :cascade do |t|
    t.string "code", limit: 80, null: false
    t.string "kind", limit: 24, null: false
    t.string "role", limit: 24, null: false
    t.jsonb "source_refs", default: [], null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_lineage_groups_on_code", unique: true
    t.index ["id", "role"], name: "index_lineage_groups_on_id_and_role", unique: true
    t.index ["role", "kind"], name: "index_lineage_groups_on_role_and_kind"
    t.check_constraint "kind::text = ANY (ARRAY['document_lineage'::character varying, 'template_family'::character varying, 'original_family'::character varying]::text[])"
    t.check_constraint "role::text = ANY (ARRAY['LEARNING'::character varying, 'REGIONAL_EVAL'::character varying, 'INTERNATIONAL_EVAL'::character varying, 'HOMEWORK_PHOTO'::character varying]::text[])"
  end

  create_table "publication_authors", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_authors_on_name", unique: true
  end

  create_table "publication_authors_publications", id: false, force: :cascade do |t|
    t.bigint "publication_id", null: false
    t.bigint "publication_author_id", null: false
    t.index ["publication_author_id"], name: "idx_on_publication_author_id_e57c4d5e39"
    t.index ["publication_id", "publication_author_id"], name: "idx_on_publication_id_publication_author_id_21e26396d7", unique: true
    t.index ["publication_id"], name: "index_publication_authors_publications_on_publication_id"
  end

  create_table "publication_categories", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_categories_on_name", unique: true
  end

  create_table "publications", force: :cascade do |t|
    t.string "title", limit: 180, null: false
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
    t.index ["slug"], name: "index_publications_on_slug", unique: true
  end

  create_table "pupil_families", force: :cascade do |t|
    t.string "email", limit: 254, null: false
    t.string "password_digest", null: false
    t.datetime "consented_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_pupil_families_on_email", unique: true
  end

  create_table "pupil_profiles", force: :cascade do |t|
    t.bigint "family_id", null: false
    t.string "nickname", limit: 24, null: false
    t.string "grade", limit: 3, null: false
    t.boolean "auto_read", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["family_id"], name: "index_pupil_profiles_on_family_id"
  end

  create_table "pupil_studies", force: :cascade do |t|
    t.bigint "profile_id", null: false
    t.bigint "curriculum_unit_id", null: false
    t.bigint "exercise_id", null: false
    t.string "phase", default: "exercise", null: false
    t.string "turn_token", limit: 48, null: false
    t.integer "errors_count", default: 0, null: false
    t.boolean "analogue", default: false, null: false
    t.jsonb "completed_ids", default: [], null: false
    t.jsonb "seen_ids", default: [], null: false
    t.jsonb "analogue_for_ids", default: [], null: false
    t.jsonb "observations", default: [], null: false
    t.string "focus_field"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "resolved_variant"
    t.index ["curriculum_unit_id"], name: "index_pupil_studies_on_curriculum_unit_id"
    t.index ["exercise_id"], name: "index_pupil_studies_on_exercise_id"
    t.index ["profile_id", "curriculum_unit_id"], name: "index_pupil_studies_on_profile_id_and_curriculum_unit_id", unique: true
    t.index ["profile_id"], name: "index_pupil_studies_on_profile_id"
  end

  create_table "pupil_turns", force: :cascade do |t|
    t.bigint "study_id", null: false
    t.bigint "exercise_id", null: false
    t.integer "turn_index", null: false
    t.string "phase", null: false
    t.string "mode_attendu", null: false
    t.integer "numero_erreur", null: false
    t.jsonb "submitted_answer"
    t.string "repere"
    t.string "verdict_deterministe"
    t.jsonb "field_verdicts", default: {}, null: false
    t.jsonb "approches_deja_essayees", default: [], null: false
    t.jsonb "outils_disponibles", default: [], null: false
    t.jsonb "gestures", default: [], null: false
    t.jsonb "tutor_messages", default: [], null: false
    t.string "tutor_adapter", null: false
    t.datetime "created_at", null: false
    t.index ["exercise_id"], name: "index_pupil_turns_on_exercise_id"
    t.index ["study_id", "turn_index"], name: "index_pupil_turns_on_study_id_and_turn_index", unique: true
  end

  create_table "research_hypotheses", force: :cascade do |t|
    t.string "code", null: false
    t.string "title", null: false
    t.text "hypothesis", null: false
    t.text "baseline", null: false
    t.text "success_criteria", null: false
    t.text "rationale"
    t.text "findings"
    t.text "limitations"
    t.text "decision"
    t.text "next_question"
    t.bigint "budget_micro_usd"
    t.decimal "colab_budget", precision: 10, scale: 4
    t.string "status", default: "draft", null: false
    t.string "verdict"
    t.boolean "retrospective", default: false, null: false
    t.datetime "locked_at"
    t.bigint "created_by_id"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_research_hypotheses_on_code", unique: true
    t.index ["created_by_id"], name: "index_research_hypotheses_on_created_by_id"
    t.check_constraint "(status::text = 'completed'::text) = (verdict IS NOT NULL) AND (verdict::text = ANY (ARRAY['supported'::character varying, 'contradicted'::character varying, 'inconclusive'::character varying]::text[]))"
    t.check_constraint "(status::text = ANY (ARRAY['draft'::character varying, 'running'::character varying, 'completed'::character varying]::text[])) AND (status::text = 'draft'::text) = (locked_at IS NULL)"
    t.check_constraint "budget_micro_usd >= 0 AND colab_budget >= 0::numeric"
  end

  create_table "research_runs", force: :cascade do |t|
    t.bigint "hypothesis_id", null: false
    t.bigint "dataset_id"
    t.bigint "source_model_run_id"
    t.bigint "konibench_run_id"
    t.string "code", null: false
    t.string "title", null: false
    t.string "kind", null: false
    t.string "status", null: false
    t.string "manifest_path", null: false
    t.string "manifest_sha256", null: false
    t.string "adapter_sha256"
    t.bigint "cost_micro_usd"
    t.decimal "colab_units", precision: 10, scale: 4
    t.jsonb "config", default: {}, null: false
    t.jsonb "results", default: {}, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_research_runs_on_code", unique: true
    t.index ["dataset_id"], name: "index_research_runs_on_dataset_id"
    t.index ["hypothesis_id"], name: "index_research_runs_on_hypothesis_id"
    t.index ["konibench_run_id"], name: "index_research_runs_on_konibench_run_id"
    t.index ["source_model_run_id"], name: "index_research_runs_on_source_model_run_id"
    t.check_constraint "cost_micro_usd >= 0 AND colab_units >= 0::numeric"
    t.check_constraint "kind::text <> 'training'::text OR dataset_id IS NOT NULL AND (status::text <> 'completed'::text OR adapter_sha256 IS NOT NULL)"
    t.check_constraint "kind::text = ANY (ARRAY['distillation'::character varying, 'training'::character varying, 'evaluation'::character varying, 'diagnostic'::character varying]::text[])"
    t.check_constraint "status::text = ANY (ARRAY['running'::character varying, 'completed'::character varying, 'interrupted'::character varying, 'failed'::character varying]::text[])"
  end

  create_table "sft_conversations", force: :cascade do |t|
    t.bigint "run_id", null: false
    t.bigint "exercise_id"
    t.string "code", null: false
    t.string "exercise_code", null: false
    t.string "exercise_revision", null: false
    t.string "grade", null: false
    t.string "subject", null: false
    t.string "mode", null: false
    t.string "status", null: false
    t.string "content_sha256", null: false
    t.string "private_teacher_context_sha256"
    t.integer "turn_count", null: false
    t.jsonb "messages", default: [], null: false
    t.jsonb "trace", default: {}, null: false
    t.decimal "score_pct", precision: 8, scale: 5
    t.text "rejection_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_code", "exercise_revision"], name: "index_sft_conversations_on_exercise_code_and_exercise_revision"
    t.index ["exercise_id"], name: "index_sft_conversations_on_exercise_id"
    t.index ["run_id", "code"], name: "index_sft_conversations_on_run_id_and_code", unique: true
    t.index ["run_id"], name: "index_sft_conversations_on_run_id"
    t.check_constraint "(mode::text = ANY (ARRAY['app'::character varying, 'app_memory'::character varying, 'chat'::character varying]::text[])) AND (status::text = ANY (ARRAY['admitted'::character varying, 'rejected'::character varying]::text[]))"
    t.check_constraint "turn_count >= 0 AND score_pct >= 0::numeric AND score_pct <= 100::numeric"
  end

  create_table "sft_dataset_items", force: :cascade do |t|
    t.bigint "dataset_id", null: false
    t.bigint "conversation_id", null: false
    t.string "code", null: false
    t.string "split", null: false
    t.string "item_kind", null: false
    t.string "format", null: false
    t.string "content_sha256", null: false
    t.string "trajectory", null: false
    t.jsonb "message_override"
    t.integer "turn_count", null: false
    t.integer "token_count", null: false
    t.integer "assistant_token_count", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_sft_dataset_items_on_conversation_id"
    t.index ["dataset_id", "code"], name: "index_sft_dataset_items_on_dataset_id_and_code", unique: true
    t.index ["dataset_id"], name: "index_sft_dataset_items_on_dataset_id"
    t.check_constraint "(split::text = ANY (ARRAY['train'::character varying, 'validation'::character varying]::text[])) AND (item_kind::text = ANY (ARRAY['voice'::character varying, 'decision'::character varying]::text[]))"
    t.check_constraint "turn_count > 0 AND assistant_token_count > 0 AND token_count >= assistant_token_count"
  end

  create_table "sft_datasets", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "manifest_path", null: false
    t.string "manifest_sha256", null: false
    t.string "status", default: "draft", null: false
    t.datetime "frozen_at"
    t.jsonb "coverage_summary", default: {}, null: false
    t.jsonb "source_manifest", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_sft_datasets_on_code", unique: true
    t.check_constraint "(status::text = ANY (ARRAY['draft'::character varying, 'frozen'::character varying]::text[])) AND (status::text = 'frozen'::text) = (frozen_at IS NOT NULL)"
  end

  create_table "unit_relations", force: :cascade do |t|
    t.bigint "curriculum_tree_id", null: false
    t.bigint "source_unit_id", null: false
    t.bigint "target_unit_id", null: false
    t.string "relation_type", limit: 24, null: false
    t.text "reason"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_unit_id", "target_unit_id"], name: "index_unit_relations_on_source_unit_id_and_target_unit_id", unique: true
    t.index ["target_unit_id", "relation_type"], name: "index_unit_relations_on_target_unit_id_and_relation_type"
    t.check_constraint "relation_type::text = ANY (ARRAY['prerequisite'::character varying, 'recommended'::character varying, 'related'::character varying]::text[])"
    t.check_constraint "source_unit_id <> target_unit_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "role", default: "admin", null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying, 'reviewer'::character varying]::text[])"
  end

  create_table "variable_banks", force: :cascade do |t|
    t.string "code", limit: 80, null: false
    t.string "subject", limit: 16, null: false
    t.bigint "grade_level_id"
    t.string "kind", limit: 32, null: false
    t.string "language", limit: 8, default: "fr", null: false
    t.string "countries", default: [], null: false, array: true
    t.string "schema_version", limit: 40, null: false
    t.jsonb "entries", default: {}, null: false
    t.jsonb "defaults", default: {}, null: false
    t.jsonb "constraints", default: {}, null: false
    t.string "tags", default: [], null: false, array: true
    t.integer "version_number", default: 1, null: false
    t.string "content_sha256", limit: 64, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_variable_banks_on_code", unique: true
    t.index ["grade_level_id", "subject"], name: "index_variable_banks_on_grade_level_id_and_subject"
    t.index ["subject", "kind", "active"], name: "index_variable_banks_on_subject_and_kind_and_active"
    t.index ["tags"], name: "index_variable_banks_on_tags", using: :gin
    t.check_constraint "kind::text = ANY (ARRAY['lexical_pool'::character varying, 'unit_preset'::character varying, 'phonology_bank'::character varying, 'story_material'::character varying, 'ct_contexts'::character varying, 'visual_atlas'::character varying]::text[])"
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying, 'READ'::character varying, 'CT'::character varying, 'COMMON'::character varying]::text[])"
    t.check_constraint "version_number > 0"
  end

  add_foreign_key "curriculum_units", "curriculum_trees"
  add_foreign_key "curriculum_units", "grade_levels"
  add_foreign_key "error_families", "curriculum_units"
  add_foreign_key "exercise_complexity_ratings", "exercises"
  add_foreign_key "exercises", "curriculum_units"
  add_foreign_key "exercises", "lessons"
  add_foreign_key "exercises", "lineage_groups", column: ["lineage_group_id", "role"], primary_key: ["id", "role"]
  add_foreign_key "import_batches", "users", column: "imported_by_id"
  add_foreign_key "job_applications", "job_positions"
  add_foreign_key "job_applications", "users", column: "reviewed_by_id"
  add_foreign_key "konibench_criteria", "konibench_scenarios", column: "scenario_id"
  add_foreign_key "konibench_execution_turns", "konibench_executions", column: "execution_id"
  add_foreign_key "konibench_executions", "konibench_models", column: "tutor_model_id"
  add_foreign_key "konibench_executions", "konibench_runs", column: "run_id"
  add_foreign_key "konibench_executions", "konibench_scenarios", column: "scenario_id"
  add_foreign_key "konibench_judgment_checks", "konibench_criteria", column: "criterion_id"
  add_foreign_key "konibench_judgment_checks", "konibench_judgments", column: "judgment_id"
  add_foreign_key "konibench_judgments", "konibench_executions", column: "execution_id"
  add_foreign_key "konibench_judgments", "konibench_models", column: "judge_model_id"
  add_foreign_key "konibench_judgments", "users", column: "reviewer_user_id"
  add_foreign_key "konibench_leaderboard_entries", "konibench_models", column: "tutor_model_id"
  add_foreign_key "konibench_leaderboard_entries", "konibench_runs", column: "run_id"
  add_foreign_key "konibench_run_banks", "konibench_banks", column: "bank_id"
  add_foreign_key "konibench_run_banks", "konibench_runs", column: "run_id"
  add_foreign_key "konibench_runs", "konibench_models", column: "primary_judge_model_id"
  add_foreign_key "konibench_runs", "konibench_models", column: "simulator_model_id"
  add_foreign_key "konibench_runs", "users", column: "launched_by_id"
  add_foreign_key "konibench_scenarios", "curriculum_units"
  add_foreign_key "konibench_scenarios", "grade_levels"
  add_foreign_key "konibench_scenarios", "konibench_banks", column: "bank_id"
  add_foreign_key "lessons", "curriculum_units"
  add_foreign_key "publication_authors_publications", "publication_authors"
  add_foreign_key "publication_authors_publications", "publications"
  add_foreign_key "publications", "publication_categories", column: "category_id"
  add_foreign_key "pupil_profiles", "pupil_families", column: "family_id"
  add_foreign_key "pupil_studies", "curriculum_units"
  add_foreign_key "pupil_studies", "exercises"
  add_foreign_key "pupil_studies", "pupil_profiles", column: "profile_id"
  add_foreign_key "pupil_turns", "exercises"
  add_foreign_key "pupil_turns", "pupil_studies", column: "study_id"
  add_foreign_key "research_hypotheses", "users", column: "created_by_id"
  add_foreign_key "research_runs", "konibench_runs"
  add_foreign_key "research_runs", "research_hypotheses", column: "hypothesis_id"
  add_foreign_key "research_runs", "research_runs", column: "source_model_run_id"
  add_foreign_key "research_runs", "sft_datasets", column: "dataset_id"
  add_foreign_key "sft_conversations", "exercises"
  add_foreign_key "sft_conversations", "research_runs", column: "run_id"
  add_foreign_key "sft_dataset_items", "sft_conversations", column: "conversation_id"
  add_foreign_key "sft_dataset_items", "sft_datasets", column: "dataset_id"
  add_foreign_key "unit_relations", "curriculum_trees"
  add_foreign_key "unit_relations", "curriculum_units", column: "source_unit_id"
  add_foreign_key "unit_relations", "curriculum_units", column: "target_unit_id"
  add_foreign_key "variable_banks", "grade_levels"
end
