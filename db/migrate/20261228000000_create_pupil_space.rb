class CreatePupilSpace < ActiveRecord::Migration[8.0]
  def change
    create_table :pupil_families do |t|
      t.string :email, limit: 254, null: false
      t.string :password_digest, null: false
      t.datetime :consented_at, null: false
      t.timestamps
      t.index :email, unique: true
    end

    create_table :pupil_profiles do |t|
      t.references :family, null: false, foreign_key: { to_table: :pupil_families }
      t.string :nickname, limit: 24, null: false
      t.string :grade, limit: 3, null: false
      t.boolean :auto_read, null: false
      t.timestamps
    end

    create_table :pupil_studies do |t|
      t.references :profile, null: false, foreign_key: { to_table: :pupil_profiles }
      t.references :curriculum_unit, null: false, foreign_key: true
      t.references :exercise, null: false, foreign_key: true
      t.string :phase, null: false, default: "exercise"
      t.string :turn_token, limit: 48, null: false
      t.integer :errors_count, null: false, default: 0
      t.boolean :analogue, null: false, default: false
      t.jsonb :completed_ids, null: false, default: []
      t.jsonb :seen_ids, null: false, default: []
      t.jsonb :analogue_for_ids, null: false, default: []
      t.jsonb :observations, null: false, default: []
      t.string :focus_field
      t.timestamps
      t.index %i[profile_id curriculum_unit_id], unique: true
    end
  end
end
