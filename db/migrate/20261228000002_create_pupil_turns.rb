class CreatePupilTurns < ActiveRecord::Migration[8.0]
  def change
    create_table :pupil_turns do |t|
      t.references :study, null: false, index: false, foreign_key: { to_table: :pupil_studies }
      t.references :exercise, null: false, foreign_key: true
      t.integer :turn_index, null: false
      t.string :phase, null: false
      t.string :mode_attendu, null: false
      t.integer :numero_erreur, null: false
      t.jsonb :submitted_answer
      t.string :repere
      t.string :verdict_deterministe
      t.jsonb :field_verdicts, default: {}, null: false
      t.jsonb :approches_deja_essayees, default: [], null: false
      t.jsonb :outils_disponibles, default: [], null: false
      t.jsonb :gestures, default: [], null: false
      t.jsonb :tutor_messages, default: [], null: false
      t.string :tutor_adapter, null: false
      t.datetime :created_at, null: false

      t.index [:study_id, :turn_index], unique: true
    end
  end
end
