class AddProfileToBetaSignups < ActiveRecord::Migration[8.0]
  def change
    change_table :beta_signups do |t|
      t.string :first_name, limit: 60
      t.string :phone, limit: 16
      t.string :country, limit: 2
      t.string :profiles, array: true, null: false, default: []
      t.text :interests
    end
  end
end
