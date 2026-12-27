class CreateBetaSignups < ActiveRecord::Migration[8.0]
  def change
    create_table :beta_signups do |t|
      t.string :email, null: false, limit: 254
      t.timestamps
    end
    add_index :beta_signups, :email, unique: true
  end
end
