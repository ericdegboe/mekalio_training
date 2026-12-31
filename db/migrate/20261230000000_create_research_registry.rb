class CreateResearchRegistry < ActiveRecord::Migration[8.0]
  def change
    create_table :research_hypotheses do |t|
      t.string :code, null: false, index: { unique: true }
      t.string :title, null: false
      t.text :hypothesis, :baseline, :success_criteria, null: false
      t.text :rationale, :findings, :limitations, :decision, :next_question
      t.bigint :budget_micro_usd
      t.decimal :colab_budget, precision: 10, scale: 4
      t.string :status, default: "draft", null: false
      t.string :verdict
      t.boolean :retrospective, default: false, null: false
      t.datetime :locked_at
      t.references :created_by, foreign_key: { to_table: :users }
      t.integer :lock_version, default: 0, null: false
      t.timestamps
      t.check_constraint "status IN ('draft','running','completed') AND (status = 'draft') = (locked_at IS NULL)"
      t.check_constraint "(status = 'completed') = (verdict IS NOT NULL) AND verdict IN ('supported','contradicted','inconclusive')"
      t.check_constraint "budget_micro_usd >= 0 AND colab_budget >= 0"
    end

    create_table :sft_datasets do |t|
      t.string :code, null: false, index: { unique: true }
      t.string :name, :manifest_path, :manifest_sha256, null: false
      t.string :status, default: "draft", null: false
      t.datetime :frozen_at
      t.jsonb :coverage_summary, default: {}, null: false
      t.jsonb :source_manifest, default: {}, null: false
      t.timestamps
      t.check_constraint "status IN ('draft','frozen') AND (status = 'frozen') = (frozen_at IS NOT NULL)"
    end

    create_table :research_runs do |t|
      t.references :hypothesis, null: false, foreign_key: { to_table: :research_hypotheses }
      t.references :dataset, foreign_key: { to_table: :sft_datasets }
      t.references :source_model_run, foreign_key: { to_table: :research_runs }
      t.references :konibench_run, foreign_key: true
      t.string :code, null: false, index: { unique: true }
      t.string :title, :kind, :status, :manifest_path, :manifest_sha256, null: false
      t.string :adapter_sha256
      t.bigint :cost_micro_usd
      t.decimal :colab_units, precision: 10, scale: 4
      t.jsonb :config, :results, default: {}, null: false
      t.datetime :started_at, :finished_at
      t.timestamps
      t.check_constraint "kind IN ('distillation','training','evaluation','diagnostic')"
      t.check_constraint "status IN ('running','completed','interrupted','failed')"
      t.check_constraint "kind <> 'training' OR (dataset_id IS NOT NULL AND (status <> 'completed' OR adapter_sha256 IS NOT NULL))"
      t.check_constraint "cost_micro_usd >= 0 AND colab_units >= 0"
    end

    create_table :sft_conversations do |t|
      t.references :run, null: false, foreign_key: { to_table: :research_runs }
      t.references :exercise, foreign_key: true
      t.string :code, :exercise_code, :exercise_revision, :grade, :subject, :mode, :status, null: false
      t.string :content_sha256, null: false
      t.string :private_teacher_context_sha256
      t.integer :turn_count, null: false
      t.jsonb :messages, default: [], null: false
      t.jsonb :trace, default: {}, null: false
      t.decimal :score_pct, precision: 8, scale: 5
      t.text :rejection_reason
      t.timestamps
      t.index [:run_id, :code], unique: true
      t.index [:exercise_code, :exercise_revision]
      t.check_constraint "mode IN ('app','app_memory','chat') AND status IN ('admitted','rejected')"
      t.check_constraint "turn_count >= 0 AND score_pct BETWEEN 0 AND 100"
    end

    create_table :sft_dataset_items do |t|
      t.references :dataset, null: false, foreign_key: { to_table: :sft_datasets }
      t.references :conversation, null: false, foreign_key: { to_table: :sft_conversations }
      t.string :code, :split, :item_kind, :format, :content_sha256, :trajectory, null: false
      t.jsonb :message_override
      t.integer :turn_count, :token_count, :assistant_token_count, null: false
      t.timestamps
      t.index [:dataset_id, :code], unique: true
      t.check_constraint "split IN ('train','validation') AND item_kind IN ('voice','decision')"
      t.check_constraint "turn_count > 0 AND assistant_token_count > 0 AND token_count >= assistant_token_count"
    end
  end
end
