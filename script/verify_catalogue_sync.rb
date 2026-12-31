# frozen_string_literal: true

# Integrates with the previous imported edition, including historical reviews.
# Runs exclusively inside a private test cluster with synthetic pupil activity.
require "digest"
require_relative "../test/support/edition_variants"
$stdout.sync = true
db = ApplicationRecord.connection
raise "Instance de test isolée obligatoire" unless Rails.env.test? &&
  db.current_database == "meka_v2_test" && db.select_value("SHOW data_directory") == ENV.fetch("MEKA_TEST_PGDATA") &&
  db.select_value("SELECT datcollate FROM pg_database WHERE datname=current_database()") == "en_US.UTF-8"

def check(value, message)
  raise "Échec · #{message}" unless value
end

def snapshot(tables)
  tables.to_h do |name|
    sql = "SELECT row_to_json(t)::text FROM #{ApplicationRecord.connection.quote_table_name(name)} t ORDER BY id"
    digest = Digest::SHA256.new
    rows = ApplicationRecord.connection.select_values(sql)
    rows.each { |row| digest << row << "\n" }
    [name, { count: rows.size, sha256: digest.hexdigest }]
  end
end

def primary_keys
  [CurriculumUnit, Lesson, Exercise, ErrorFamily, ImportBatch, LineageGroup].to_h do |klass|
    label = klass == ImportBatch ? :bundle_name : :code
    [klass.name, klass.order(:id).pluck(:id, label)]
  end
end

def verify_equivalence!
  compiler = MekaV2::Importer.new
  items = []
  MekaV2::CatalogueEditions.index.each_key do |code|
    unit = CurriculumUnit.find_by!(code:)
    receipt = ImportBatch.where("bundle_name LIKE ?", "%/#{code}").sole
    lot = receipt.bundle_name.split("/")[1]
    folder = MekaV2::Sources.units(unit.subject, unit.grade_level.code).join(code)
    target = compiler.project(unit, folder, lot)
    published = target.exercises.pluck(:code)
    if MekaV2::CatalogueEditions.for_unit(code).any? { |step| step.sequence.any? }
      check(MekaV2::Pupil::Programme.exercises(unit).pluck(:code) == published, "ordre élève · #{code}")
      check(unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).pluck(:code) == published, "ordre admin · #{code}")
    end
    if (aim = MekaV2::CatalogueEditions.objective(code, target.lesson[:version_number]))
      check(unit.objective == aim, "objectif · #{code}")
    end
    unit.exercises.each do |ex|
      expected = target.exercises.find { |attrs| attrs.fetch(:code) == ex.code }.deep_stringify_keys
      check(ex.attributes.slice(*expected.keys) == expected, "import neuf · #{ex.code}")
      items << ex
    end
  end
  variants = EditionVariants.all(items)
  check(variants.size == 3 * items.size, "variantes de nouvel essai")
end

admin = User.find_by!(role: "admin", active: true)
service = MekaV2::CatalogueSync.new
report = service.preview
expected = JSON.parse(File.binread(ENV.fetch("MEKA_UNIT_SCOPES"))).fetch(ENV.fetch("MEKA_WAVE"))
check(expected.sort == report.fetch(:units).keys.sort, "périmètre · #{report.fetch(:units).keys}")
Konibench::BankImporter.new.run! unless Konibench::Scenario.exists?
family = Pupil::Family.find_or_create_by!(email: "synchro@example.test") do |row|
  row.password = SecureRandom.hex(22)
  row.consented_at = Time.current
end
expected.each do |code|
  unit = CurriculumUnit.find_by!(code:)
  grade = unit.grade_level.code
  profile = family.profiles.find_or_create_by!(nickname: "Test #{grade}", grade:)
  next if profile.studies.exists?(curriculum_unit: unit)
  item = unit.exercises.order(:id).first
  study = profile.studies.create!(curriculum_unit: unit, exercise: item, seen_ids: [item.id])
  study.turns.create!(exercise: item, turn_index: 1, phase: "exercise", mode_attendu: "GUIDER",
    verdict_deterministe: "FAUX", numero_erreur: 1, tutor_adapter: "StaticBaseline", submitted_answer: { "essai" => "12" })
end
frozen_tables = %w[pupil_studies pupil_turns konibench_scenarios]
before = snapshot(frozen_tables)
check(before.values.all? { |x| x[:count].positive? } && before["konibench_scenarios"][:count] == 270, "témoins de parcours")
ids = primary_keys
rows = Exercise.order(:id).pluck(:id, :code, :revision, :status, :review_levels, :version_number)
other = CurriculumUnit.where.not(code: expected)
safety = -> do
  Digest::SHA256.hexdigest([Exercise.where(curriculum_unit: other).order(:id).pluck(:id, :updated_at),
    Lesson.where(curriculum_unit: other).order(:id).pluck(:id, :updated_at),
    ErrorFamily.where(curriculum_unit: other).order(:id).pluck(:id, :updated_at)].to_json)
end
stable = safety.call
puts "Avant · #{before.transform_values { |x| x[:count] }} · #{expected.size} unités visées"
ApplicationRecord.transaction do
  begin
    service.apply!(actor: admin, expected_sha256: "0"*64)
    raise "Une empreinte arbitraire a été acceptée"
  rescue MekaV2::CatalogueSync::Conflict => e
    raise unless e.message.include?("périmé")
  end
  results = service.apply!(actor: admin, expected_sha256: report.fetch(:sha256))
  raise "Application incohérente" unless results == report.merge(applied: true)
  check(primary_keys == ids && safety.call == stable, "identités et unités intactes")
  changes = results[:units].values.flatten.flat_map { |v| v[:revisions] }.to_set
  retained = results[:units].values.flatten.flat_map { |v| v[:retained] }.to_set
  variants_only = results[:units].values.flatten.flat_map { |v| v[:variants_only] }.to_set
  check(variants_only.subset?(changes), "variantes sans nouvelle validation")
  after = Exercise.order(:id).pluck(:id, :code, :revision, :status, :review_levels, :version_number)
  rows.zip(after).each do |old, current|
    code = old[1]
    check(current[0..1] == old[0..1], "identité #{code}")
    if changes.include?(code)
      check((current[2] == old[2]) == variants_only.include?(code) && current[3] == "draft" && current[4] == Exercise.column_defaults.fetch("review_levels"),
        "décision à reprendre #{code}")
    else
      check(old[2..4] == current[2..4], "décision perdue #{code}")
    end
    check(current[5] == old[5] + ((changes | retained).include?(code) ? 1 : 0), "version #{code}")
  end
  check(before == snapshot(frozen_tables), "parcours après mise à jour")
  check(!Exercise.where("training_allowed OR publication_allowed").exists?, "verrous SFT")
  verify_equivalence!
  MekaV2::PrimaryCatalogue.verify!
  audit = MekaV2::ReviewConsolidation.new.preview
  check(changes.subset?(audit[:stale].to_set), "anciens reçus appliqués à la nouvelle version")
  puts "Révisions modifiées #{changes.size} · conservées #{retained.size} · rapprochements en attente #{audit[:stale].size}"
  touched = %w[curriculum_units lessons exercises error_families import_batches lineage_groups]
  first = snapshot(touched)
  again = service.preview
  check(again[:updated].zero?, "deuxième aperçu")
  second = service.apply!(actor: admin, expected_sha256: again.fetch(:sha256))
  check(second[:updated].zero? && first == snapshot(touched) && before == snapshot(frozen_tables), "idempotence")
  trace = ImportBatch.order(:id).filter_map do |row|
    history = row.counts["reconciliation"]
    next unless history
    record = history.last
    check(record["exercises"].size == 6 && record["manifest_sha256"] == row.manifest_sha256, "historique")
    [row.bundle_name, record.except("actor_id", "at").merge("exercises" => record.fetch("exercises").transform_values do |item|
      item.except("id", "previous_review")
    end)]
  end.to_h
  results = { update: results, retained: retained.size, changed: changes.size, history: trace,
    identities: ids.transform_values { |pairs| { count: pairs.size, sha256: Digest::SHA256.hexdigest(pairs.to_json) } },
    protected: before, repeated_writes: 0, reviews_pending: audit[:stale].sort, after: first }
  File.write(ENV.fetch("MEKA_REPORT"), JSON.pretty_generate(results) + "\n")
  puts "Idempotence · OK · zéro changement de parcours ou autorisation"
end
