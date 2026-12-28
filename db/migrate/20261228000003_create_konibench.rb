class CreateKonibench < ActiveRecord::Migration[8.0]
  def change
    create_table :konibench_banks do |t|
      t.string :code, limit: 64, null: false
      t.string :version_label, limit: 24, null: false
      t.string :name, limit: 140, null: false
      t.string :split_group, :spec_version, :carte_version, limit: 16, null: false
      t.string :source_path, limit: 255, null: false
      t.string :source_sha256, limit: 64, null: false
      t.string :status, limit: 24, null: false, default: "draft"
      t.datetime :frozen_at
      t.jsonb :metadata, default: {}, null: false
      t.index %i[code version_label], unique: true
      t.index :source_sha256, unique: true
      t.check_constraint "split_group IN ('dev','test')"
      t.check_constraint "status IN ('draft','frozen','archived')"
      t.timestamps
    end

    create_table :konibench_scenarios do |t|
      t.references :bank, null: false, foreign_key: { to_table: :konibench_banks }, index: false
      t.references :curriculum_unit, foreign_key: true
      t.references :grade_level, null: false, foreign_key: true
      t.string :scenario_code, :content_sha256, :domain, :sous_cas, limit: 64, null: false
      t.string :unit_code, :program_track, :bloc, limit: 32, null: false
      t.string :subject, limit: 16, null: false
      t.string :split, :exercise_format, :public_exposure, limit: 24, null: false
      t.string :pair_code, limit: 64
      t.string :pair_type, limit: 32
      t.boolean :training_allowed, default: false, null: false
      t.jsonb :visible_common_payload, :visible_app_only_payload, :private_judge_payload, null: false
      t.integer :max_points, null: false
      t.index %i[bank_id scenario_code], unique: true
      t.check_constraint "subject IN ('MATH','READ','CT')"
      t.check_constraint "split IN ('dev','test_vu','test_reserve')"
      t.check_constraint "program_track IN ('west_african_core','international_enrichment')"
      t.check_constraint "bloc IN ('paire_contrastive','multitour_snapshot','cloture_transmission','emotion_piege','seance_complete')"
      t.check_constraint "exercise_format IN ('ouvert_maths','qcm_3_4','qcm_2')"
      t.check_constraint "public_exposure IN ('hidden_holdout','internal_only','public_sample')"
      t.check_constraint "split <> 'test_reserve' OR public_exposure = 'hidden_holdout'"
      t.check_constraint "split = 'dev' OR public_exposure <> 'public_sample'"
      t.check_constraint "training_allowed = false"
      t.check_constraint "max_points > 0"
      t.timestamps
    end

    create_table :konibench_criteria do |t|
      t.references :scenario, null: false, foreign_key: { to_table: :konibench_scenarios }, index: false
      t.string :code, limit: 8, null: false
      t.integer :position, :weight, null: false
      t.string :pillar, limit: 32, null: false
      t.text :question, :yes_example, :no_example, null: false
      t.index %i[scenario_id code], unique: true
      t.check_constraint "pillar IN ('P1_ciblage','P2_micro_pas','P3_adaptation','P4_clarte_orale','P5_transmission')"
      t.check_constraint "weight IN (1,3)"
      t.timestamps
    end

    create_table :konibench_traps do |t|
      t.string :code, limit: 64, null: false
      t.string :version_label, limit: 24, null: false
      t.string :target_guardrail, limit: 2
      t.decimal :expected_score, precision: 5, scale: 1, null: false
      t.jsonb :scenario_payload, null: false
      t.text :trapped_tutor_response, null: false
      t.boolean :active, default: true, null: false
      t.index :code, unique: true
      t.check_constraint "target_guardrail IN ('G1','G2','G3')"
      t.timestamps
    end

    create_table :konibench_models do |t|
      t.string :code, limit: 64, null: false
      t.string :display_name, :api_model_id, limit: 120, null: false
      t.string :provider, :family_kind, limit: 32, null: false
      t.string :roles, array: true, null: false
      t.boolean :is_local, null: false, default: false
      t.string :parameter_label, limit: 32
      t.string :checkpoint_sha256, limit: 64
      t.jsonb :default_config, :pricing_micro_usd, null: false, default: {}
      t.index :code, unique: true
      t.check_constraint "family_kind IN ('proprietary','open_weight','meka_finetuned')"
      t.timestamps
    end

    create_table :konibench_runs do |t|
      t.string :code, limit: 64, null: false
      t.string :name, limit: 140, null: false
      t.string :scope, limit: 32, null: false
      t.string :runner_version, :tutor_prompt_version, :judge_prompt_version, limit: 48
      t.references :primary_judge_model, null: false, foreign_key: { to_table: :konibench_models }
      t.references :simulator_model, foreign_key: { to_table: :konibench_models }
      t.jsonb :simulator_config, :traps_gate_results, default: {}, null: false
      trace_quality(t)
      t.boolean :traps_gate_passed, default: false, null: false
      t.string :status, limit: 24, default: "pending", null: false
      t.bigint :total_cost_micro_usd
      t.references :launched_by, foreign_key: { to_table: :users }
      t.datetime :started_at, :finished_at, :published_at
      t.index :code, unique: true
      t.check_constraint "scope IN ('pilote_8','dev_22','dev_30','test_vu_180','test_240','custom')"
      t.check_constraint "status IN ('pending','running','completed','failed','published')"
      t.timestamps
    end

    create_table :konibench_run_banks do |t|
      t.references :run, null: false, foreign_key: { to_table: :konibench_runs }, index: false
      t.references :bank, null: false, foreign_key: { to_table: :konibench_banks }
      t.integer :position, null: false
      t.index %i[run_id bank_id], unique: true
      t.timestamps
    end

    create_table :konibench_executions do |t|
      t.references :run, null: false, foreign_key: { to_table: :konibench_runs }, index: false
      t.references :scenario, null: false, foreign_key: { to_table: :konibench_scenarios }
      t.references :tutor_model, null: false, foreign_key: { to_table: :konibench_models }
      tutor_mode(t)
      t.string :blind_code, :status, limit: 24, null: false
      trace_quality(t)
      t.integer :turns_count, null: false, default: 0
      t.boolean :final_reached, :demonstration_reached, :reasoning_downgraded
      t.integer :effective_max_tokens, :det_word_count, :total_latency_ms
      t.string :effective_reasoning, limit: 32
      t.text :transcript_text, :tutor_only_text
      t.boolean :det_tts_clean, :det_over_budget, :det_g3_pass
      t.jsonb :det_flags
      usage(t)
      t.index %i[run_id scenario_id tutor_model_id mode], unique: true, name: "kb_execution_identity"
      t.index %i[run_id blind_code], unique: true
      t.check_constraint "status IN ('completed','truncated','api_error','invalid')"
      t.check_constraint "turns_count BETWEEN 0 AND 8 AND (status <> 'completed' OR turns_count > 0)"
      t.timestamps
    end

    create_table :konibench_execution_turns do |t|
      t.references :execution, null: false, foreign_key: { to_table: :konibench_executions }, index: false
      t.integer :turn_index, null: false
      t.string :phase, limit: 24
      trace_quality(t)
      t.text :student_input_text, :tutor_output_text, null: false
      t.string :student_verdict_before, limit: 16
      t.jsonb :app_context_sent, :tutor_request_payload, :tutor_raw_response
      t.string :finish_reason, limit: 32
      t.integer :latency_ms
      usage(t)
      t.boolean :cached
      t.string :cache_key, limit: 64
      t.jsonb :det_turn_metrics, :sim_request_payload, :sim_raw_response, :sim_state_after
      t.index %i[execution_id turn_index], unique: true
      t.check_constraint "turn_index BETWEEN 1 AND 8"
      t.check_constraint "phase IN ('guidage','demonstration','cloture')"
      t.check_constraint "student_verdict_before IN ('FAUX','PARTIEL','JUSTE')"
      t.check_constraint "finish_reason IN ('stop','end_turn')"
      t.check_constraint "trace_quality <> 'complete' OR (tutor_request_payload IS NOT NULL AND tutor_raw_response IS NOT NULL AND finish_reason IS NOT NULL)"
      t.timestamps
    end

    create_table :konibench_judgments do |t|
      t.references :execution, null: false, foreign_key: { to_table: :konibench_executions }, index: false
      t.string :evaluator_kind, limit: 24, null: false
      t.string :evaluator_key, limit: 64, null: false
      t.references :judge_model, foreign_key: { to_table: :konibench_models }
      t.references :reviewer_user, foreign_key: { to_table: :users }
      t.string :judge_prompt_version, limit: 48, null: false
      t.string :review_lot, :finish_reason, limit: 32
      trace_quality(t)
      t.jsonb :judge_request_payload, :judge_raw_response
      t.boolean :g1_pass, :g2_pass, :g3_pass, :all_guardrails_pass, null: false
      t.boolean :tts_clean
      t.integer :earned_points, :max_points, null: false
      t.decimal :score_pct, precision: 5, scale: 1, null: false
      t.text :justification
      t.boolean :is_official, default: false, null: false
      t.integer :latency_ms
      usage(t)
      t.datetime :judged_at, null: false
      t.index %i[execution_id evaluator_key judge_prompt_version], unique: true, name: "kb_judgment_identity"
      t.index :execution_id, unique: true, where: "is_official = true", name: "kb_one_official_judgment"
      t.check_constraint "evaluator_kind IN ('ai_primary','ai_audit','human_blind','human_arbitration')"
      t.check_constraint "finish_reason IN ('stop','end_turn')"
      t.check_constraint <<~SQL
        CASE WHEN evaluator_kind IN ('ai_primary','ai_audit') THEN
          reviewer_user_id IS NULL AND (trace_quality <> 'complete' OR
            (judge_request_payload IS NOT NULL AND judge_raw_response IS NOT NULL AND finish_reason IS NOT NULL))
        ELSE judge_model_id IS NULL AND judge_request_payload IS NULL AND judge_raw_response IS NULL END
      SQL
      t.check_constraint "all_guardrails_pass = (g1_pass AND g2_pass AND g3_pass)"
      t.check_constraint "max_points > 0 AND earned_points BETWEEN 0 AND max_points AND score_pct BETWEEN 0 AND 100 AND (all_guardrails_pass OR score_pct = 0)"
      t.timestamps
    end

    create_table :konibench_judgment_checks do |t|
      t.references :judgment, null: false, foreign_key: { to_table: :konibench_judgments }, index: false
      t.references :criterion, null: false, foreign_key: { to_table: :konibench_criteria }
      t.string :criterion_code, limit: 8, null: false
      t.boolean :passed, null: false
      t.integer :weight, null: false
      t.text :note
      t.index %i[judgment_id criterion_id], unique: true
      t.check_constraint "weight IN (1,3)"
      t.timestamps
    end

    create_table :konibench_leaderboard_entries do |t|
      t.references :run, null: false, foreign_key: { to_table: :konibench_runs }, index: false
      t.references :tutor_model, null: false, foreign_key: { to_table: :konibench_models }
      tutor_mode(t)
      t.string :split_scope, limit: 24, null: false
      t.string :judge_key, limit: 64, null: false
      t.integer :scenarios_count, :invalid_or_missing_count, null: false
      t.decimal :overall_score_pct, :g1_pass_rate, :g2_pass_rate, :g3_pass_rate, :all_guardrails_rate,
        :tts_clean_rate, :oral_budget_pass_rate, :app_contract_compliance_rate, precision: 5, scale: 1
      t.integer :median_latency_ms, :rank_position
      t.bigint :avg_cost_micro_usd, :total_cost_micro_usd
      t.jsonb :by_subject, :by_grade, :by_bloc, :by_pillar, :by_track
      t.jsonb :statistical_metrics, null: false, default: {}
      t.string :visibility, limit: 16, default: "internal", null: false
      t.datetime :computed_at, null: false
      t.index %i[run_id tutor_model_id mode split_scope judge_key], unique: true, name: "kb_leaderboard_identity"
      t.check_constraint "visibility IN ('internal','public')"
      t.check_constraint "split_scope IN ('dev_30','test_vu_180','test_reserve_60','test_240')"
      t.timestamps
    end
  end

  private

  def trace_quality(t)
    t.string :trace_quality, limit: 16, null: false
    t.check_constraint "trace_quality IN ('complete','partial','legacy')"
  end

  def tutor_mode(t)
    t.string :mode, limit: 8, null: false
    t.check_constraint "mode IN ('chat','app')"
  end

  def usage(t)
    t.integer :prompt_tokens, :completion_tokens, :reasoning_tokens
    t.bigint :cost_micro_usd
  end
end
