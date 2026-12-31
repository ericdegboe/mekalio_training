class CreateExerciseComplexityRatings < ActiveRecord::Migration[8.0]
  def change
    create_table :exercise_complexity_ratings do |t|
      t.references :exercise, null: false, foreign_key: true, index: false
      t.integer :exercise_version, null: false
      t.string :exercise_revision, :catalogue_revision, :public_task_sha256, limit: 64, null: false
      t.string :rubric_version, :s_level, :decision, null: false
      t.string :rubric_sha256, :source_sha256, limit: 64, null: false
      t.text :justification, null: false
      t.jsonb :references_used, null: false
      t.timestamps
      t.index [:exercise_id, :exercise_revision, :exercise_version, :rubric_version],
        unique: true, name: "idx_exercise_complexity_revision"
      t.check_constraint "s_level IN ('S1', 'S2', 'S3')"
      t.check_constraint "exercise_version > 0 AND length(trim(justification)) > 0"
    end
  end
end
