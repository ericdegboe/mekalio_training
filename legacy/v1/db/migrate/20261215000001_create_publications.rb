class CreatePublications < ActiveRecord::Migration[8.0]
  def change
    create_table :publication_categories do |t|
      t.string :name, null: false
      t.index :name, unique: true
    end
    create_table :publication_authors do |t|
      t.string :name, null: false
      t.index :name, unique: true
    end
    create_table :publications do |t|
      t.string :title, null: false
      t.string :slug, null: false
      t.text :summary
      t.text :body
      t.text :sources
      t.references :category, foreign_key: { to_table: :publication_categories }
      t.string :cover
      t.string :cover_alt
      t.datetime :published_at
      t.datetime :featured_at
      t.timestamps
      t.index :slug, unique: true
      t.index :published_at
    end
    create_join_table :publications, :publication_authors do |t|
      t.index [ :publication_id, :publication_author_id ], unique: true
      t.foreign_key :publications
      t.foreign_key :publication_authors
    end
    create_table :publication_images do |t|
      t.references :publication, null: false, index: { unique: true }, foreign_key: true
      t.string :mime, null: false
      t.binary :data, null: false
    end
    reversible do |dir|
      dir.up do
        execute "INSERT INTO publication_categories (name) VALUES ('Recherche'), ('Modèles'), ('Évaluation'), ('Pédagogie'), ('Actualités')"
        execute "INSERT INTO publication_authors (name) VALUES ('MeKalio')"
      end
    end
  end
end
