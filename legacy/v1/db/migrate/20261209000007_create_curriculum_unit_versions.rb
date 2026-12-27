class CreateCurriculumUnitVersions < ActiveRecord::Migration[8.0]
  def change
    create_table :curriculum_unit_versions do |t|
      t.references :notion, null: false, foreign_key: true
      t.integer :version_number, null: false
      t.string :title, null: false
      t.text :course, null: false
      t.text :exercises, null: false
      t.text :assessment, null: false
      t.jsonb :source_paths, null: false, default: {}
      t.string :content_sha256, null: false, limit: 64
      t.string :status, null: false, default: "to_review"
      t.timestamps
      t.index %i[notion_id version_number], unique: true
      t.check_constraint "version_number > 0", name: "curriculum_unit_positive_version"
    end
  end
end
