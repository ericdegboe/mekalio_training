class CreateExpertApplications < ActiveRecord::Migration[8.0]
  def change
    create_table :expert_applications do |t|
      t.string :name, null: false, limit: 120
      t.string :email, null: false, limit: 254
      t.text :experience, null: false
      t.timestamps
    end
    add_index :expert_applications, :email, unique: true
  end
end
