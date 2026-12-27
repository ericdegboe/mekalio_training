class CreateCiBeta < ActiveRecord::Migration[8.0]
  def change
    create_table :ci_families do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.boolean :demonstration, null: false, default: false
      t.datetime :consented_at, null: false
      t.timestamps
    end
    add_index :ci_families, "lower(email)", unique: true
    create_table :ci_children do |t|
      t.references :family, null: false, foreign_key: { to_table: :ci_families }
      t.string :nickname, null: false
      t.integer :avatar, null: false, default: 0
      t.jsonb :progress, default: {}, null: false
      t.timestamps
    end
    add_index :ci_children, "family_id, lower(nickname)", unique: true
    create_table :ci_attempts do |t|
      t.references :child, null: false, foreign_key: { to_table: :ci_children }
      t.references :curriculum_unit_version, foreign_key: true
      t.string :subject, :unit, :skill, :item_code, :kind, :turn, null: false
      t.integer :number, null: false
      t.jsonb :activity, :gestures, null: false, default: {}
      t.text :answer, :expected, :feedback
      t.boolean :correct
      t.string :outcome, null: false
      t.string :guidance
      t.timestamps
    end
    add_index :ci_attempts, [:child_id, :turn], unique: true
    add_index :ci_attempts, [:child_id, :created_at]
    add_index :ci_attempts, [:unit, :kind]
    create_table :ci_exchanges do |t|
      t.references :attempt, null: false, foreign_key: { to_table: :ci_attempts }
      t.string :model, :endpoint, :status, null: false
      t.text :request_body, null: false
      t.text :response_body, :error, :rejection
      t.integer :http_status, :duration_ms
      t.timestamps
    end
    add_index :ci_exchanges, :status
  end
end
