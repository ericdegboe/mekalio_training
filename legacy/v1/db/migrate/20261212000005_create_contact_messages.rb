class CreateContactMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :contact_messages do |t|
      t.string :name, null: false, limit: 120
      t.string :email, null: false, limit: 254
      t.string :subject, null: false, limit: 160
      t.text :body, null: false
      t.timestamps
    end
  end
end
