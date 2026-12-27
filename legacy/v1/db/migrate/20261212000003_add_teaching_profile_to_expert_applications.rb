class AddTeachingProfileToExpertApplications < ActiveRecord::Migration[8.0]
  def change
    # Existing applications only have a full name and free-text experience.
    change_table :expert_applications do |t|
      t.string :first_name, :last_name, limit: 60
      t.string :phone, limit: 16
      t.string :country, limit: 2
      t.string :sectors, :subjects, :grades, array: true, null: false, default: []
      t.string :other_subject, :other_grade, limit: 100
    end
  end
end
