class AddCiInterventions < ActiveRecord::Migration[8.0]
  def change
    add_column :ci_attempts, :campaign, :string
    add_column :ci_attempts, :intervention, :jsonb, null: false, default: {}
    add_column :ci_attempts, :observations, :jsonb, null: false, default: []
    add_index :ci_attempts, [:child_id, :campaign, :subject, :id]
  end
end
