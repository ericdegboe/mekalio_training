class CreateMissionNotions < ActiveRecord::Migration[8.0]
  def change
    create_table :mission_notions do |t|
      t.references :mission, null: false, foreign_key: true
      t.references :notion, null: false, foreign_key: true
      t.index %i[mission_id notion_id], unique: true
    end
  end
end
