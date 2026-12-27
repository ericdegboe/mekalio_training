class AddModelKeyToBetaSignups < ActiveRecord::Migration[8.0]
  def change
    # MEKA 1 was the only beta open to existing subscribers.
    add_column :beta_signups, :model_key, :string, null: false, default: "meka-1"
    change_column_default :beta_signups, :model_key, from: "meka-1", to: nil
    add_index :beta_signups, [ :email, :model_key ], unique: true
    remove_index :beta_signups, :email, unique: true
  end
end
