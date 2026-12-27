class CreateMekalioLabSchema < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :name, null: false
      t.string :role, null: false, default: "teacher" # admin, teacher, viewer
      t.string :code, null: false
      t.string :specialty
      t.string :invitation_token
      t.bigint :invited_by_id
      t.datetime :invitation_sent_at
      t.datetime :invitation_accepted_at
      t.boolean :active, null: false, default: true
      t.datetime :last_sign_in_at
      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :code, unique: true
    add_index :users, :invitation_token, unique: true
    add_index :users, :role

    create_table :api_tokens do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :token_digest, null: false
      t.string :token_prefix, null: false
      t.datetime :last_used_at
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :api_tokens, :token_digest, unique: true

    create_table :grade_levels do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :age_range
      t.integer :position, null: false, default: 0
      t.text :description
      t.timestamps
    end
    add_index :grade_levels, :code, unique: true

    create_table :subjects do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :color, default: "#8B7CFF"
      t.integer :position, null: false, default: 0
      t.text :description
      t.timestamps
    end
    add_index :subjects, :code, unique: true

    create_table :chapters do |t|
      t.references :grade_level, null: false, foreign_key: true
      t.references :subject, null: false, foreign_key: true
      t.string :code, null: false
      t.string :name, null: false
      t.text :description
      t.integer :position, null: false, default: 0
      t.string :status, null: false, default: "planned" # active, in_progress, planned
      t.timestamps
    end
    add_index :chapters, %i[grade_level_id subject_id code], unique: true, name: "idx_chapters_unique_code"

    create_table :notions do |t|
      t.references :chapter, null: false, foreign_key: true
      t.string :code, null: false
      t.string :name, null: false
      t.text :summary
      t.text :objectives
      t.jsonb :prerequisites, null: false, default: []
      t.jsonb :invariants, null: false, default: []
      t.jsonb :available_tools, null: false, default: []
      t.jsonb :imperative_rules, null: false, default: []
      t.jsonb :typical_errors, null: false, default: []
      t.string :status, null: false, default: "planned" # pilot, validated, planned
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :notions, %i[chapter_id code], unique: true

    create_table :exercises do |t|
      t.references :notion, null: false, foreign_key: true
      t.string :code, null: false
      t.string :internal_ref
      t.string :family
      t.string :sub_notion
      t.string :title, null: false
      t.string :split, null: false, default: "train" # train, val, bilan, holdout_res3, holdout_duel2, diag_24
      t.string :scene_key
      t.text :prompt_text, null: false
      t.text :expected_answer
      t.text :pedagogical_intent
      t.jsonb :available_tools, null: false, default: []
      t.string :validation_status, null: false, default: "draft" # draft, in_review, validated, revision_needed
      t.integer :validation_passes_count, null: false, default: 0
      t.integer :current_version_number, null: false, default: 1
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :exercises, %i[notion_id code], unique: true
    add_index :exercises, :split
    add_index :exercises, :validation_status

    create_table :exercise_versions do |t|
      t.references :exercise, null: false, foreign_key: true
      t.integer :version_number, null: false
      t.text :prompt_text, null: false
      t.text :expected_answer
      t.string :scene_key
      t.text :change_summary
      t.string :validator_label
      t.string :verdict, null: false, default: "approved" # approved, revised, rejected, draft
      t.boolean :is_final, null: false, default: false
      t.references :created_by, foreign_key: { to_table: :users }
      t.datetime :reviewed_at
      t.timestamps
    end
    add_index :exercise_versions, %i[exercise_id version_number], unique: true

    create_table :simulated_dialogues do |t|
      t.references :notion, null: false, foreign_key: true
      t.references :exercise, foreign_key: true
      t.string :code, null: false
      t.string :family
      t.string :sub_notion
      t.string :pair_id
      t.string :pair_type
      t.text :simulated_error_summary
      t.text :initial_prompt
      t.jsonb :available_tools, null: false, default: []
      t.string :generator_model
      t.string :child_model
      t.string :validator_model
      t.boolean :teacher_isolation_verified, null: false, default: true
      t.string :deterministic_verdict
      t.jsonb :deterministic_details, null: false, default: {}
      t.string :ai_review_verdict
      t.text :ai_review_summary
      t.jsonb :ai_review_details, null: false, default: {}
      t.string :final_status
      t.boolean :ready_for_sft, null: false, default: false
      t.jsonb :outcome_summary, null: false, default: {}
      t.jsonb :turns, null: false, default: []
      t.integer :attempts_count, null: false, default: 1
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :simulated_dialogues, :code, unique: true
    add_index :simulated_dialogues, :final_status

    create_table :dataset_versions do |t|
      t.references :notion, null: false, foreign_key: true
      t.string :code, null: false
      t.string :name, null: false
      t.text :description
      t.string :status, null: false, default: "frozen" # frozen, draft, deprecated
      t.integer :train_count, null: false, default: 0
      t.integer :val_count, null: false, default: 0
      t.string :train_sha256
      t.string :val_sha256
      t.jsonb :source_breakdown, null: false, default: {}
      t.string :manifest_path
      t.jsonb :metadata, null: false, default: {}
      t.datetime :frozen_at
      t.timestamps
    end
    add_index :dataset_versions, :code, unique: true

    create_table :training_examples do |t|
      t.references :dataset_version, null: false, foreign_key: true
      t.references :simulated_dialogue, foreign_key: true
      t.references :exercise, foreign_key: true
      t.bigint :parent_example_id
      t.string :code, null: false
      t.string :split, null: false, default: "train" # train, val
      t.string :sub_notion
      t.string :family
      t.string :coach_role
      t.string :phase
      t.string :provenance, null: false, default: "simulated_flash_pro"
      t.text :user_prompt
      t.text :target_constat_geste
      t.string :target_obstacle
      t.string :target_outil
      t.text :target_message_enfant
      t.text :target_action_attendue
      t.text :target_prochaine_etape
      t.jsonb :target_raw, null: false, default: {}
      t.string :review_status, null: false, default: "verified_v4_pro"
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :training_examples, %i[dataset_version_id code], unique: true
    add_index :training_examples, :split
    add_index :training_examples, :provenance

    create_table :training_runs do |t|
      t.references :notion, null: false, foreign_key: true
      t.references :dataset_version, foreign_key: true
      t.string :code, null: false
      t.string :experiment_group
      t.string :title, null: false
      t.string :base_model, null: false
      t.string :quantization
      t.string :gpu_type
      t.string :status, null: false, default: "completed" # completed, failed, aborted
      t.integer :epochs_completed, default: 0
      t.integer :best_epoch
      t.string :best_checkpoint
      t.decimal :final_train_loss, precision: 8, scale: 5
      t.decimal :best_eval_loss, precision: 8, scale: 5
      t.integer :duration_seconds
      t.string :stop_reason
      t.boolean :reload_verified, null: false, default: false
      t.jsonb :hyperparameters, null: false, default: {}
      t.jsonb :epoch_metrics, null: false, default: []
      t.string :adapter_sha256
      t.string :artifact_location
      t.string :guardrail_version
      t.text :notes
      t.datetime :started_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :training_runs, :code, unique: true
    add_index :training_runs, :experiment_group

    create_table :model_versions do |t|
      t.references :notion, null: false, foreign_key: true
      t.references :training_run, foreign_key: true
      t.references :dataset_version, foreign_key: true
      t.string :code, null: false
      t.string :name, null: false
      t.string :architecture, null: false
      t.string :size_label
      t.decimal :quantized_ram_gb, precision: 5, scale: 2
      t.string :status, null: false, default: "archived" # champion, in_review, rejected, archived, baseline
      t.decimal :strict_pass_rate, precision: 5, scale: 2
      t.integer :strict_passed
      t.integer :strict_total
      t.integer :pairs_passed
      t.integer :pairs_total
      t.decimal :geste_score, precision: 5, scale: 2
      t.decimal :false_touch_rate, precision: 5, scale: 2
      t.integer :elo_like_score
      t.text :decision_rationale
      t.datetime :decision_made_at
      t.references :decision_by, foreign_key: { to_table: :users }
      t.jsonb :metrics_summary, null: false, default: {}
      t.string :artifact_uri
      t.timestamps
    end
    add_index :model_versions, :code, unique: true
    add_index :model_versions, :status

    create_table :model_predictions do |t|
      t.references :model_version, null: false, foreign_key: true
      t.references :exercise, foreign_key: true
      t.string :benchmark_name, null: false
      t.string :case_code, null: false
      t.string :sub_notion
      t.text :prompt_snapshot
      t.text :constat_geste
      t.string :obstacle
      t.string :outil
      t.text :message_enfant
      t.text :action_attendue
      t.text :prochaine_etape
      t.text :raw_output
      t.jsonb :auto_checks, null: false, default: {}
      t.boolean :passed_strict
      t.integer :latency_ms
      t.integer :tokens_generated
      t.timestamps
    end
    add_index :model_predictions, %i[model_version_id benchmark_name case_code], unique: true, name: "idx_predictions_unique_case"

    create_table :blind_duels do |t|
      t.references :notion, null: false, foreign_key: true
      t.string :code, null: false
      t.string :title, null: false
      t.text :description
      t.string :benchmark_name
      t.jsonb :model_version_ids, null: false, default: []
      t.string :evaluator_type, null: false, default: "ai_blind" # ai_blind, teacher_blind, hybrid
      t.string :status, null: false, default: "completed" # open, completed
      t.jsonb :summary_stats, null: false, default: {}
      t.text :conclusion
      t.datetime :conducted_at
      t.timestamps
    end
    add_index :blind_duels, :code, unique: true

    create_table :blind_duel_items do |t|
      t.references :blind_duel, null: false, foreign_key: true
      t.references :exercise, foreign_key: true
      t.string :case_code, null: false
      t.string :sub_notion
      t.string :scene_key
      t.text :prompt_text
      t.text :child_gesture_summary
      t.jsonb :available_tools, null: false, default: []
      t.jsonb :candidate_payloads, null: false, default: {}
      t.jsonb :sealed_mapping, null: false, default: {}
      t.jsonb :ai_scores, null: false, default: {}
      t.string :ai_preference
      t.text :ai_notes
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :blind_duel_items, %i[blind_duel_id case_code], unique: true

    create_table :missions do |t|
      t.references :notion, null: false, foreign_key: true
      t.references :blind_duel, foreign_key: true
      t.references :created_by, foreign_key: { to_table: :users }
      t.string :code, null: false
      t.string :title, null: false
      t.text :description
      t.string :mission_type, null: false # review_exercises, spontaneous_help, blind_duel
      t.string :status, null: false, default: "active" # draft, active, completed, archived
      t.datetime :due_at
      t.integer :estimated_minutes, default: 20
      t.jsonb :target_item_ids, null: false, default: []
      t.text :guidelines
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :missions, :code, unique: true
    add_index :missions, :mission_type

    create_table :mission_assignments do |t|
      t.references :mission, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :assigned_by, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "pending" # pending, in_progress, completed
      t.integer :completed_items_count, null: false, default: 0
      t.integer :total_items_count, null: false, default: 0
      t.datetime :started_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :mission_assignments, %i[mission_id user_id], unique: true

    create_table :teacher_reviews do |t|
      t.references :mission, null: false, foreign_key: true
      t.references :mission_assignment, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :review_type, null: false # exercise_review, spontaneous_help, blind_duel
      t.references :exercise, foreign_key: true
      t.references :training_example, foreign_key: true
      t.references :blind_duel_item, foreign_key: true
      t.string :item_key, null: false
      t.string :status, null: false, default: "draft" # draft, submitted
      t.jsonb :payload, null: false, default: {}
      t.integer :duration_seconds
      t.references :exported_to_dataset, foreign_key: { to_table: :dataset_versions }
      t.datetime :submitted_at
      t.timestamps
    end
    add_index :teacher_reviews, %i[mission_assignment_id item_key], unique: true, name: "idx_teacher_reviews_unique_item"
    add_index :teacher_reviews, :status

    create_table :import_batches do |t|
      t.references :user, foreign_key: true
      t.string :source, null: false, default: "cli_rake" # cli_rake, api_sync, web_upload
      t.string :bundle_name, null: false
      t.string :payload_sha256
      t.string :status, null: false, default: "completed" # completed, failed
      t.jsonb :counts, null: false, default: {}
      t.text :log_summary
      t.datetime :imported_at
      t.timestamps
    end
    add_index :import_batches, :payload_sha256
  end
end
