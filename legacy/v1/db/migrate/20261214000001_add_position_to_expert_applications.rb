class AddPositionToExpertApplications < ActiveRecord::Migration[8.0]
  def change
    # The previous form collected teaching profiles only.
    add_column :expert_applications, :position, :string, null: false, default: "enseignant"
    add_index :expert_applications, [ :email, :position ], unique: true
    remove_index :expert_applications, :email, unique: true
  end
end
