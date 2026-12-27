# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_12_21_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "beta_signups", force: :cascade do |t|
    t.string "first_name", limit: 60, null: false
    t.string "email", limit: 254, null: false
    t.string "phone", limit: 16, null: false
    t.string "country", limit: 2, null: false
    t.string "profiles", default: [], null: false, array: true
    t.string "status", limit: 24, default: "waitlisted", null: false
    t.datetime "invited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_beta_signups_on_email", unique: true
  end

  create_table "contact_messages", force: :cascade do |t|
    t.string "name", limit: 120, null: false
    t.string "email", limit: 254, null: false
    t.string "subject", limit: 160, null: false
    t.text "body", null: false
    t.string "status", limit: 24, default: "new", null: false
    t.text "admin_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "curriculum_trees", force: :cascade do |t|
    t.string "subject", limit: 16, null: false
    t.string "version_label", limit: 32, null: false
    t.string "tree_sha256", limit: 64, null: false
    t.string "registry_sha256", limit: 64, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject"], name: "index_curriculum_trees_on_subject", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["tree_sha256"], name: "index_curriculum_trees_on_tree_sha256", unique: true
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying::text, 'READ'::character varying::text, 'CT'::character varying::text])"
  end

  create_table "curriculum_units", force: :cascade do |t|
    t.bigint "curriculum_tree_id", null: false
    t.bigint "grade_level_id", null: false
    t.string "code", limit: 32, null: false
    t.string "subject", limit: 16, null: false
    t.string "domain", limit: 64, null: false
    t.string "title", limit: 140, null: false
    t.text "objective", null: false
    t.string "status", limit: 32, null: false
    t.boolean "optional", default: false, null: false
    t.boolean "blocks_access", default: false, null: false
    t.jsonb "channel_policy", default: {}, null: false
    t.string "target_mastery_level", limit: 32, null: false
    t.text "entry_rationale"
    t.text "scope_note"
    t.jsonb "country_grades", default: {}, null: false
    t.string "placement_basis", limit: 32, null: false
    t.jsonb "placement_flags", default: [], null: false
    t.jsonb "planned_bridges", default: [], null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_tree_id", "code"], name: "index_curriculum_units_on_curriculum_tree_id_and_code", unique: true
    t.index ["curriculum_tree_id", "grade_level_id", "domain"], name: "idx_on_curriculum_tree_id_grade_level_id_domain_56b292845a"
    t.index ["subject", "optional"], name: "index_curriculum_units_on_subject_and_optional"
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying::text, 'READ'::character varying::text, 'CT'::character varying::text])"
  end

  create_table "error_families", force: :cascade do |t|
    t.bigint "curriculum_unit_id", null: false
    t.string "code", limit: 64, null: false
    t.string "origin", limit: 24, null: false
    t.string "action", limit: 24, null: false
    t.text "pattern", null: false
    t.jsonb "applies_when"
    t.string "evidence_sha256", limit: 64
    t.jsonb "provenance", default: {}, null: false
    t.jsonb "strategy"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_unit_id", "code"], name: "index_error_families_on_curriculum_unit_id_and_code", unique: true
    t.check_constraint "action::text = 'coach'::text AND strategy IS NOT NULL OR action::text = 'quarantine_source'::text AND strategy IS NULL"
    t.check_constraint "action::text = ANY (ARRAY['coach'::character varying::text, 'quarantine_source'::character varying::text])"
    t.check_constraint "origin::text = ANY (ARRAY['observed'::character varying::text, 'documented'::character varying::text, 'distractor'::character varying::text, 'inferred'::character varying::text, 'synthetic'::character varying::text, 'source_error'::character varying::text])"
  end

  create_table "exercises", force: :cascade do |t|
    t.bigint "curriculum_unit_id"
    t.bigint "lesson_id"
    t.bigint "lineage_group_id"
    t.string "code", limit: 64, null: false
    t.string "pair_code", limit: 64
    t.string "template_code", limit: 64
    t.string "template_engine", limit: 32, default: "none", null: false
    t.jsonb "template_defaults", default: {}, null: false
    t.integer "version_number", default: 1, null: false
    t.string "revision", limit: 64, null: false
    t.string "schema_version", limit: 32, default: "meka.exercise/2", null: false
    t.string "role", limit: 24, null: false
    t.string "origin_kind", limit: 24, default: "catalog_original", null: false
    t.jsonb "channels", default: ["keyboard"], null: false
    t.string "tags", default: [], null: false, array: true
    t.jsonb "payload", null: false
    t.jsonb "template_payload"
    t.jsonb "speech_specs", default: [], null: false
    t.jsonb "probes", default: [], null: false
    t.jsonb "overrides", default: [], null: false
    t.jsonb "vision_sheet"
    t.jsonb "provenance", default: {}, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.boolean "training_allowed", default: false, null: false
    t.boolean "publication_allowed", default: false, null: false
    t.jsonb "review_levels", default: {"ruby_v2" => "pending", "structure" => "pending", "gemini_independent" => "blocked", "pedagogy_and_language" => "pending"}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_exercises_on_code", unique: true
    t.index ["curriculum_unit_id", "role"], name: "index_exercises_on_curriculum_unit_id_and_role"
    t.index ["lineage_group_id"], name: "index_exercises_on_lineage_group_id"
    t.index ["pair_code"], name: "index_exercises_on_pair_code"
    t.index ["role", "status"], name: "index_exercises_on_role_and_status"
    t.index ["tags"], name: "index_exercises_on_tags", using: :gin
    t.index ["template_code"], name: "index_exercises_on_template_code"
    t.check_constraint "role::text = 'HOMEWORK_PHOTO'::text OR lineage_group_id IS NOT NULL"
    t.check_constraint "role::text = 'LEARNING'::text OR training_allowed = false"
    t.check_constraint "role::text = ANY (ARRAY['LEARNING'::character varying::text, 'REGIONAL_EVAL'::character varying::text, 'INTERNATIONAL_EVAL'::character varying::text, 'HOMEWORK_PHOTO'::character varying::text])"
    t.check_constraint "template_engine::text = ANY (ARRAY['none'::character varying::text, 'math_declarative'::character varying::text, 'read_material'::character varying::text, 'ct_context'::character varying::text])"
    t.check_constraint "version_number > 0"
  end

  create_table "grade_levels", force: :cascade do |t|
    t.string "code", limit: 16, null: false
    t.string "name", limit: 100, null: false
    t.string "cycle", limit: 32, null: false
    t.integer "position", null: false
    t.integer "age_min", null: false
    t.integer "age_max", null: false
    t.jsonb "local_labels", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_grade_levels_on_code", unique: true
    t.index ["position"], name: "index_grade_levels_on_position", unique: true
  end

  create_table "import_batches", force: :cascade do |t|
    t.string "bundle_name", limit: 120, null: false
    t.string "subject", limit: 16, null: false
    t.string "role", limit: 24, null: false
    t.string "tree_sha256", limit: 64, null: false
    t.string "pedagogy_sha256", limit: 64
    t.string "autonomy_sha256", limit: 64
    t.string "v2_batch_sha256", limit: 64
    t.string "template_batch_sha256", limit: 64
    t.string "variable_bank_sha256", limit: 64
    t.string "manifest_sha256", limit: 64
    t.string "registry_sha256", limit: 64, null: false
    t.string "status", limit: 24, default: "completed", null: false
    t.jsonb "counts", default: {}, null: false
    t.bigint "imported_by_id"
    t.datetime "imported_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying::text, 'READ'::character varying::text, 'CT'::character varying::text])"
  end

  create_table "job_applications", force: :cascade do |t|
    t.bigint "job_position_id", null: false
    t.string "first_name", limit: 60, null: false
    t.string "last_name", limit: 60, null: false
    t.string "email", limit: 254, null: false
    t.string "phone", limit: 16, null: false
    t.string "country", limit: 2, null: false
    t.string "sectors", default: [], null: false, array: true
    t.string "subjects", default: [], null: false, array: true
    t.string "grades", default: [], null: false, array: true
    t.string "other_subject", limit: 100
    t.string "other_grade", limit: 100
    t.text "experience", null: false
    t.string "status", limit: 24, default: "pending", null: false
    t.bigint "reviewed_by_id"
    t.text "review_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["job_position_id", "email"], name: "index_job_applications_on_job_position_id_and_email", unique: true
  end

  create_table "job_positions", force: :cascade do |t|
    t.string "slug", limit: 80, null: false
    t.string "title", limit: 120, null: false
    t.text "summary", null: false
    t.text "description"
    t.string "region", limit: 100, null: false
    t.string "language", limit: 60, null: false
    t.string "work_schedule", limit: 60, null: false
    t.boolean "requires_teaching_profile", default: false, null: false
    t.string "status", limit: 24, default: "open", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_job_positions_on_slug", unique: true
  end

  create_table "lessons", force: :cascade do |t|
    t.bigint "curriculum_unit_id", null: false
    t.string "code", limit: 64, null: false
    t.integer "version_number", default: 1, null: false
    t.string "status", limit: 24, default: "draft", null: false
    t.text "classroom_method", null: false
    t.jsonb "representations", default: {}, null: false
    t.jsonb "progressive_steps", default: [], null: false
    t.jsonb "worked_examples", default: [], null: false
    t.jsonb "common_difficulties", default: [], null: false
    t.jsonb "notebook_photo"
    t.jsonb "autonomy_contract", default: {}, null: false
    t.jsonb "speech_scripts", default: [], null: false
    t.jsonb "provenance", default: {}, null: false
    t.string "content_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["curriculum_unit_id", "version_number"], name: "index_lessons_on_curriculum_unit_id_and_version_number", unique: true
    t.check_constraint "version_number > 0"
  end

  create_table "lexical_entries", force: :cascade do |t|
    t.string "category", limit: 48, null: false
    t.string "singular", limit: 80, null: false
    t.string "plural", limit: 80
    t.string "gender", limit: 1, null: false
    t.string "onset", limit: 1, null: false
    t.string "phonetic_onset", limit: 16
    t.string "subject_scopes", default: ["MATH", "READ", "CT"], null: false, array: true
    t.string "tags", default: [], null: false, array: true
    t.string "countries", default: [], null: false, array: true
    t.jsonb "metadata", default: {}, null: false
    t.string "language", limit: 8, default: "fr", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "category, language, lower((singular)::text)", name: "unique_lexeme", unique: true
    t.index ["category", "gender", "onset", "active"], name: "idx_on_category_gender_onset_active_a9951a9fa5"
    t.index ["subject_scopes"], name: "index_lexical_entries_on_subject_scopes", using: :gin
    t.index ["tags"], name: "index_lexical_entries_on_tags", using: :gin
    t.check_constraint "gender::text = ANY (ARRAY['f'::character varying::text, 'm'::character varying::text, 'n'::character varying::text])"
    t.check_constraint "onset::text = ANY (ARRAY['c'::character varying::text, 'v'::character varying::text])"
  end

  create_table "lineage_groups", force: :cascade do |t|
    t.string "code", limit: 80, null: false
    t.string "kind", limit: 24, null: false
    t.string "role", limit: 24, null: false
    t.jsonb "source_refs", default: [], null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_lineage_groups_on_code", unique: true
    t.index ["id", "role"], name: "index_lineage_groups_on_id_and_role", unique: true
    t.index ["role", "kind"], name: "index_lineage_groups_on_role_and_kind"
    t.check_constraint "kind::text = ANY (ARRAY['document_lineage'::character varying::text, 'template_family'::character varying::text, 'original_family'::character varying::text])"
    t.check_constraint "role::text = ANY (ARRAY['LEARNING'::character varying::text, 'REGIONAL_EVAL'::character varying::text, 'INTERNATIONAL_EVAL'::character varying::text, 'HOMEWORK_PHOTO'::character varying::text])"
  end

  create_table "publication_authors", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_authors_on_name", unique: true
  end

  create_table "publication_authors_publications", id: false, force: :cascade do |t|
    t.bigint "publication_id", null: false
    t.bigint "publication_author_id", null: false
    t.index ["publication_author_id"], name: "idx_on_publication_author_id_e57c4d5e39"
    t.index ["publication_id", "publication_author_id"], name: "idx_on_publication_id_publication_author_id_21e26396d7", unique: true
    t.index ["publication_id"], name: "index_publication_authors_publications_on_publication_id"
  end

  create_table "publication_categories", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_publication_categories_on_name", unique: true
  end

  create_table "publications", force: :cascade do |t|
    t.string "title", limit: 180, null: false
    t.string "slug", null: false
    t.text "summary"
    t.text "body"
    t.text "sources"
    t.bigint "category_id"
    t.string "cover"
    t.string "cover_alt"
    t.datetime "published_at"
    t.datetime "featured_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_publications_on_category_id"
    t.index ["slug"], name: "index_publications_on_slug", unique: true
  end

  create_table "unit_relations", force: :cascade do |t|
    t.bigint "curriculum_tree_id", null: false
    t.bigint "source_unit_id", null: false
    t.bigint "target_unit_id", null: false
    t.string "relation_type", limit: 24, null: false
    t.text "reason"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_unit_id", "target_unit_id"], name: "index_unit_relations_on_source_unit_id_and_target_unit_id", unique: true
    t.index ["target_unit_id", "relation_type"], name: "index_unit_relations_on_target_unit_id_and_relation_type"
    t.check_constraint "relation_type::text = ANY (ARRAY['prerequisite'::character varying::text, 'recommended'::character varying::text, 'related'::character varying::text])"
    t.check_constraint "source_unit_id <> target_unit_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "role", default: "admin", null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying::text, 'reviewer'::character varying::text])"
  end

  create_table "variable_banks", force: :cascade do |t|
    t.string "code", limit: 80, null: false
    t.string "subject", limit: 16, null: false
    t.bigint "grade_level_id"
    t.string "kind", limit: 32, null: false
    t.string "language", limit: 8, default: "fr", null: false
    t.string "countries", default: [], null: false, array: true
    t.string "schema_version", limit: 40, null: false
    t.jsonb "entries", default: {}, null: false
    t.jsonb "defaults", default: {}, null: false
    t.jsonb "constraints", default: {}, null: false
    t.string "tags", default: [], null: false, array: true
    t.integer "version_number", default: 1, null: false
    t.string "content_sha256", limit: 64, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_variable_banks_on_code", unique: true
    t.index ["grade_level_id", "subject"], name: "index_variable_banks_on_grade_level_id_and_subject"
    t.index ["subject", "kind", "active"], name: "index_variable_banks_on_subject_and_kind_and_active"
    t.index ["tags"], name: "index_variable_banks_on_tags", using: :gin
    t.check_constraint "kind::text = ANY (ARRAY['lexical_pool'::character varying::text, 'unit_preset'::character varying::text, 'phonology_bank'::character varying::text, 'story_material'::character varying::text, 'ct_contexts'::character varying::text, 'visual_atlas'::character varying::text])"
    t.check_constraint "subject::text = ANY (ARRAY['MATH'::character varying::text, 'READ'::character varying::text, 'CT'::character varying::text, 'COMMON'::character varying::text])"
    t.check_constraint "version_number > 0"
  end

  add_foreign_key "curriculum_units", "curriculum_trees"
  add_foreign_key "curriculum_units", "grade_levels"
  add_foreign_key "error_families", "curriculum_units"
  add_foreign_key "exercises", "curriculum_units"
  add_foreign_key "exercises", "lessons"
  add_foreign_key "exercises", "lineage_groups", column: ["lineage_group_id", "role"], primary_key: ["id", "role"]
  add_foreign_key "import_batches", "users", column: "imported_by_id"
  add_foreign_key "job_applications", "job_positions"
  add_foreign_key "job_applications", "users", column: "reviewed_by_id"
  add_foreign_key "lessons", "curriculum_units"
  add_foreign_key "publication_authors_publications", "publication_authors"
  add_foreign_key "publication_authors_publications", "publications"
  add_foreign_key "publications", "publication_categories", column: "category_id"
  add_foreign_key "unit_relations", "curriculum_trees"
  add_foreign_key "unit_relations", "curriculum_units", column: "source_unit_id"
  add_foreign_key "unit_relations", "curriculum_units", column: "target_unit_id"
  add_foreign_key "variable_banks", "grade_levels"
end
