class CreateMekaV2 < ActiveRecord::Migration[8.0]
  def up
    raise "Base hors périmètre" unless connection.current_database == "meka_v2_#{Rails.env}" && Rails.env.local?

    create_table :users do |t|
      t.string :email, null: false, index: { unique: true }
      t.string :password_digest, null: false
      t.string :name, null: false
      t.string :role, null: false, default: "admin"
      t.check_constraint "role IN ('admin','reviewer')"
      t.boolean :active, null: false, default: true
      t.datetime :last_sign_in_at
      t.timestamps
    end

    create_table :publication_categories do |t|
      t.string :name, null: false, index: { unique: true }
    end

    create_table :publication_authors do |t|
      t.string :name, null: false, index: { unique: true }
    end

    create_table :publications do |t|
      t.string :title, limit: 180, null: false
      t.string :slug, null: false, index: { unique: true }
      t.text :summary, :body, :sources
      t.references :category, foreign_key: { to_table: :publication_categories }
      t.string :cover, :cover_alt
      t.datetime :published_at, :featured_at
      t.timestamps
    end

    create_table :publication_authors_publications, id: false do |t|
      t.references :publication, null: false, foreign_key: true
      t.references :publication_author, null: false, foreign_key: true
      t.index %i[publication_id publication_author_id], unique: true
    end

    create_table :grade_levels do |t|
      t.string :code, limit: 16, null: false, index: { unique: true }
      t.string :name, limit: 100, null: false
      t.string :cycle, limit: 32, null: false
      t.integer :position, null: false, index: { unique: true }
      t.integer :age_min, null: false
      t.integer :age_max, null: false
      t.jsonb :local_labels, null: false, default: {}
      t.timestamps
    end

    create_table :curriculum_trees do |t|
      t.string :subject, limit: 16, null: false
      t.check_constraint "subject IN ('MATH','READ','CT')"
      t.string :version_label, limit: 32, null: false
      t.string :tree_sha256, limit: 64, null: false, index: { unique: true }
      t.string :registry_sha256, limit: 64, null: false
      t.string :status, limit: 24, null: false, default: "draft"
      t.jsonb :metadata, null: false, default: {}
      t.index :subject, unique: true, where: "status = 'active'"
      t.timestamps
    end

    create_table :curriculum_units do |t|
      t.bigint :curriculum_tree_id, null: false
      t.foreign_key :curriculum_trees, column: :curriculum_tree_id
      t.bigint :grade_level_id, null: false
      t.foreign_key :grade_levels, column: :grade_level_id
      t.string :code, limit: 32, null: false
      t.string :subject, limit: 16, null: false
      t.check_constraint "subject IN ('MATH','READ','CT')"
      t.string :domain, limit: 64, null: false
      t.string :title, limit: 140, null: false
      t.text :objective, null: false
      t.string :status, limit: 32, null: false
      t.boolean :optional, null: false, default: false
      t.boolean :blocks_access, null: false, default: false
      t.jsonb :channel_policy, null: false, default: {}
      t.string :target_mastery_level, limit: 32, null: false
      t.text :entry_rationale
      t.text :scope_note
      t.jsonb :country_grades, null: false, default: {}
      t.string :placement_basis, limit: 32, null: false
      t.jsonb :placement_flags, null: false, default: []
      t.jsonb :planned_bridges, null: false, default: []
      t.jsonb :metadata, null: false, default: {}
      t.index %i[curriculum_tree_id code], unique: true
      t.index %i[curriculum_tree_id grade_level_id domain]
      t.index %i[subject optional]
      t.timestamps
    end

    create_table :unit_relations do |t|
      t.bigint :curriculum_tree_id, null: false
      t.foreign_key :curriculum_trees, column: :curriculum_tree_id
      t.bigint :source_unit_id, null: false
      t.foreign_key :curriculum_units, column: :source_unit_id
      t.bigint :target_unit_id, null: false
      t.foreign_key :curriculum_units, column: :target_unit_id
      t.string :relation_type, limit: 24, null: false
      t.check_constraint "relation_type IN ('prerequisite','recommended','related')"
      t.text :reason
      t.integer :position, null: false, default: 0
      t.check_constraint "source_unit_id <> target_unit_id"
      t.index %i[source_unit_id target_unit_id], unique: true
      t.index %i[target_unit_id relation_type]
      t.timestamps
    end

    create_table :lessons do |t|
      t.bigint :curriculum_unit_id, null: false
      t.foreign_key :curriculum_units, column: :curriculum_unit_id
      t.string :code, limit: 64, null: false
      t.integer :version_number, null: false, default: 1
      t.check_constraint "version_number > 0"
      t.string :status, limit: 24, null: false, default: "draft"
      t.text :classroom_method, null: false
      t.jsonb :representations, null: false, default: {}
      t.jsonb :progressive_steps, null: false, default: []
      t.jsonb :worked_examples, null: false, default: []
      t.jsonb :common_difficulties, null: false, default: []
      t.jsonb :notebook_photo
      t.jsonb :autonomy_contract, null: false, default: {}
      t.jsonb :speech_scripts, null: false, default: []
      t.jsonb :provenance, null: false, default: {}
      t.string :content_sha256, limit: 64, null: false
      t.index %i[curriculum_unit_id version_number], unique: true
      t.timestamps
    end

    create_table :error_families do |t|
      t.bigint :curriculum_unit_id, null: false
      t.foreign_key :curriculum_units, column: :curriculum_unit_id
      t.string :code, limit: 64, null: false
      t.string :origin, limit: 24, null: false
      t.check_constraint "origin IN ('observed','documented','distractor','inferred','synthetic','source_error')"
      t.string :action, limit: 24, null: false
      t.check_constraint "action IN ('coach','quarantine_source')"
      t.text :pattern, null: false
      t.jsonb :applies_when
      t.string :evidence_sha256, limit: 64
      t.jsonb :provenance, null: false, default: {}
      t.jsonb :strategy
      t.index %i[curriculum_unit_id code], unique: true
      t.check_constraint "(action = 'coach' AND strategy IS NOT NULL) OR (action = 'quarantine_source' AND strategy IS NULL)"
      t.timestamps
    end

    create_table :lineage_groups do |t|
      t.string :code, limit: 80, null: false, index: { unique: true }
      t.string :kind, limit: 24, null: false
      t.check_constraint "kind IN ('document_lineage','template_family','original_family')"
      t.string :role, limit: 24, null: false
      t.check_constraint "role IN ('LEARNING','REGIONAL_EVAL','INTERNATIONAL_EVAL','HOMEWORK_PHOTO')"
      t.jsonb :source_refs, null: false, default: []
      t.text :notes
      t.index %i[id role], unique: true
      t.index %i[role kind]
      t.timestamps
    end

    create_table :exercises do |t|
      t.bigint :curriculum_unit_id
      t.foreign_key :curriculum_units, column: :curriculum_unit_id
      t.bigint :lesson_id
      t.foreign_key :lessons, column: :lesson_id
      t.bigint :lineage_group_id
      t.string :code, limit: 64, null: false, index: { unique: true }
      t.string :pair_code, limit: 64
      t.string :template_code, limit: 64
      t.string :template_engine, limit: 32, null: false, default: "none"
      t.check_constraint "template_engine IN ('none','math_declarative','read_material','ct_context')"
      t.jsonb :template_defaults, null: false, default: {}
      t.integer :version_number, null: false, default: 1
      t.check_constraint "version_number > 0"
      t.string :revision, limit: 64, null: false
      t.string :schema_version, limit: 32, null: false, default: "meka.exercise/2"
      t.string :role, limit: 24, null: false
      t.check_constraint "role IN ('LEARNING','REGIONAL_EVAL','INTERNATIONAL_EVAL','HOMEWORK_PHOTO')"
      t.string :origin_kind, limit: 24, null: false, default: "catalog_original"
      t.jsonb :channels, null: false, default: ["keyboard"]
      t.string :tags, array: true, null: false, default: []
      t.jsonb :payload, null: false
      t.jsonb :template_payload
      t.jsonb :speech_specs, null: false, default: []
      t.jsonb :probes, null: false, default: []
      t.jsonb :overrides, null: false, default: []
      t.jsonb :vision_sheet
      t.jsonb :provenance, null: false, default: {}
      t.string :status, limit: 24, null: false, default: "draft"
      t.boolean :training_allowed, null: false, default: false
      t.boolean :publication_allowed, null: false, default: false
      t.jsonb :review_levels, null: false, default: {"structure" => "pending","ruby_v2" => "pending","pedagogy_and_language" => "pending","gemini_independent" => "blocked"}
      t.index %i[role status]
      t.index %i[curriculum_unit_id role]
      t.index :lineage_group_id
      t.index :template_code
      t.index :pair_code
      t.index :tags, using: :gin
      t.check_constraint "role = 'HOMEWORK_PHOTO' OR lineage_group_id IS NOT NULL"
      t.check_constraint "role = 'LEARNING' OR training_allowed = false"
      t.foreign_key :lineage_groups, column: %i[lineage_group_id role], primary_key: %i[id role]
      t.timestamps
    end

    create_table :lexical_entries do |t|
      t.string :category, limit: 48, null: false
      t.string :singular, limit: 80, null: false
      t.string :plural, limit: 80
      t.string :gender, limit: 1, null: false
      t.check_constraint "gender IN ('f','m','n')"
      t.string :onset, limit: 1, null: false
      t.check_constraint "onset IN ('c','v')"
      t.string :phonetic_onset, limit: 16
      t.string :subject_scopes, array: true, null: false, default: ["MATH","READ","CT"]
      t.string :tags, array: true, null: false, default: []
      t.string :countries, array: true, null: false, default: []
      t.jsonb :metadata, null: false, default: {}
      t.string :language, limit: 8, null: false, default: "fr"
      t.boolean :active, null: false, default: true
      t.index "category, language, lower(singular)", unique: true, name: "unique_lexeme"
      t.index %i[category gender onset active]
      t.index :tags, using: :gin
      t.index :subject_scopes, using: :gin
      t.timestamps
    end

    create_table :variable_banks do |t|
      t.string :code, limit: 80, null: false, index: { unique: true }
      t.string :subject, limit: 16, null: false
      t.check_constraint "subject IN ('MATH','READ','CT','COMMON')"
      t.bigint :grade_level_id
      t.foreign_key :grade_levels, column: :grade_level_id
      t.string :kind, limit: 32, null: false
      t.check_constraint "kind IN ('lexical_pool','unit_preset','phonology_bank','story_material','ct_contexts','visual_atlas')"
      t.string :language, limit: 8, null: false, default: "fr"
      t.string :countries, array: true, null: false, default: []
      t.string :schema_version, limit: 40, null: false
      t.jsonb :entries, null: false, default: {}
      t.jsonb :defaults, null: false, default: {}
      t.jsonb :constraints, null: false, default: {}
      t.string :tags, array: true, null: false, default: []
      t.integer :version_number, null: false, default: 1
      t.check_constraint "version_number > 0"
      t.string :content_sha256, limit: 64, null: false
      t.boolean :active, null: false, default: true
      t.index %i[subject kind active]
      t.index %i[grade_level_id subject]
      t.index :tags, using: :gin
      t.timestamps
    end

    create_table :import_batches do |t|
      t.string :bundle_name, limit: 120, null: false
      t.string :subject, limit: 16, null: false
      t.check_constraint "subject IN ('MATH','READ','CT')"
      t.string :role, limit: 24, null: false
      t.string :tree_sha256, limit: 64, null: false
      t.string :pedagogy_sha256, limit: 64
      t.string :autonomy_sha256, limit: 64
      t.string :v2_batch_sha256, limit: 64
      t.string :template_batch_sha256, limit: 64
      t.string :variable_bank_sha256, limit: 64
      t.string :manifest_sha256, limit: 64
      t.string :registry_sha256, limit: 64, null: false
      t.string :status, limit: 24, null: false, default: "completed"
      t.jsonb :counts, null: false, default: {}
      t.bigint :imported_by_id
      t.foreign_key :users, column: :imported_by_id
      t.datetime :imported_at, null: false
      t.timestamps
    end

    create_table :contact_messages do |t|
      t.string :name, limit: 120, null: false
      t.string :email, limit: 254, null: false
      t.string :subject, limit: 160, null: false
      t.text :body, null: false
      t.string :status, limit: 24, null: false, default: "new"
      t.text :admin_notes
      t.timestamps
    end

    create_table :job_positions do |t|
      t.string :slug, limit: 80, null: false, index: { unique: true }
      t.string :title, limit: 120, null: false
      t.text :summary, null: false
      t.text :description
      t.string :region, limit: 100, null: false
      t.string :language, limit: 60, null: false
      t.string :work_schedule, limit: 60, null: false
      t.boolean :requires_teaching_profile, null: false, default: false
      t.string :status, limit: 24, null: false, default: "open"
      t.datetime :published_at
      t.timestamps
    end

    create_table :job_applications do |t|
      t.bigint :job_position_id, null: false
      t.foreign_key :job_positions, column: :job_position_id
      t.string :first_name, limit: 60, null: false
      t.string :last_name, limit: 60, null: false
      t.string :email, limit: 254, null: false
      t.string :phone, limit: 16, null: false
      t.string :country, limit: 2, null: false
      t.string :sectors, array: true, null: false, default: []
      t.string :subjects, array: true, null: false, default: []
      t.string :grades, array: true, null: false, default: []
      t.string :other_subject, limit: 100
      t.string :other_grade, limit: 100
      t.text :experience, null: false
      t.string :status, limit: 24, null: false, default: "pending"
      t.bigint :reviewed_by_id
      t.foreign_key :users, column: :reviewed_by_id
      t.text :review_notes
      t.index %i[job_position_id email], unique: true
      t.timestamps
    end

    create_table :beta_signups do |t|
      t.string :first_name, limit: 60, null: false
      t.string :email, limit: 254, null: false, index: { unique: true }
      t.string :phone, limit: 16, null: false
      t.string :country, limit: 2, null: false
      t.string :profiles, array: true, null: false, default: []
      t.string :status, limit: 24, null: false, default: "waitlisted"
      t.datetime :invited_at
      t.timestamps
    end

  end
end
