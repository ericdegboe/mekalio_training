# bin/rails runner script/v2_verify.rb
# LOT=V2-2 REPLAY=1 checks N01, N05, P01 and P05 only.
# LOT=V2-1 REPLAY=1 checks the six calculation units. LOT=M-CI-C01
# limits grading and regeneration to the pilot. Omit LOT for a full audit.
db = ApplicationRecord.connection
raise "Base incorrecte" unless Rails.env.development? && db.current_database == "meka_v2_development"
pilot = MekaV2::Sources::MATH_PILOT
scopes = ENV.values_at("LOT", "MEKA_MATH_SCOPE").filter_map(&:presence).uniq
raise "Périmètres de relecture contradictoires" if scopes.many?
scope = scopes.first
targets = case scope
when nil then nil
when pilot then [pilot]
when *MekaV2::Sources::MATH_RELEASES.keys then MekaV2::Sources::MATH_RELEASES.fetch(scope)
else raise "Filtre inconnu"
end
db.transaction do
  db.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY")
  tables = (db.tables - %w[ar_internal_metadata schema_migrations]).sort
  expected = Rails.root.join("db/schema.rb").read.scan(/create_table "([^"]+)"/).flatten.sort
  raise "Schéma" unless tables.size == 20 && tables == expected
  counts = {}
  tables.each do |name|
    table = db.quote_table_name(name)
    # Content comparison occurs inside PostgreSQL. Only aggregate hashes leave the DB.
    signature = db.select_value(<<~SQL)
      SELECT md5(string_agg(h, '' ORDER BY h))
      FROM (SELECT md5(to_jsonb(r)::text) h FROM #{table} r) AS rows
    SQL
    counts[name] = db.select_value("SELECT count(*) FROM #{table}")
    puts [name, counts[name], signature].join(" | ")
  end
  raise "Volumes" unless counts.values_at("curriculum_trees", "curriculum_units", "lessons", "error_families",
    "lineage_groups", "exercises", "variable_banks", "lexical_entries") == [3,86,86,308,86,516,28,61]
  receipts = ImportBatch.order(:id).group_by(&:bundle_name)
  raise "Lots" unless receipts.size == 86 && GradeLevel.pluck(:code) == ["CI"] && receipts.keys.map { |key| key.split("/").last }.sort ==
    CurriculumUnit.joins(:lessons).pluck(:code).sort
  receipts.each do |key, rows|
    subject, _, unit = key.split("/")
    raise "Reçu incomplet · #{key}" unless rows.all? { |row| row.subject == subject && row.status == "completed" }
    raise "Reçu incohérent · #{key}" unless rows.sole.manifest_sha256 == MekaV2::Sources.stamp(subject, unit)
  end
  puts "#{receipts.size} lots · #{counts.fetch('import_batches')} reçus vérifiés"
  raise "Blog" unless Publication.order(:slug).pluck(:slug) == %w[konibench meka-primary-1]
  %w[konibench meka_primary_1].each do |name|
    raise "Article" unless Publication.find_by!(slug: name.tr("_","-")).body == Rails.root.join("db/publications/#{name}.md").read
  end
  puts "subject | grade | units | lessons | errors | exercises | probes | speech"
  db.select_rows(<<~SQL).each { |row| puts row.join(" | ") }
    WITH totals AS (
      SELECT curriculum_unit_id, count(*) exercises, sum(jsonb_array_length(probes)) probes,
        sum(jsonb_array_length(speech_specs)) speech FROM exercises GROUP BY 1
    )
    SELECT u.subject,g.code,count(*),count(l.id),sum((SELECT count(*) FROM error_families f WHERE f.curriculum_unit_id=u.id)),
      coalesce(sum(t.exercises),0),coalesce(sum(t.probes),0),coalesce(sum(t.speech),0)
    FROM curriculum_units u JOIN grade_levels g ON g.id=u.grade_level_id
    LEFT JOIN lessons l ON l.curriculum_unit_id=u.id LEFT JOIN totals t ON t.curriculum_unit_id=u.id
    GROUP BY u.subject,g.code,g.position ORDER BY u.subject,g.position
  SQL
  puts UnitRelation.group(:relation_type).order(:relation_type).count.inspect
  puts VariableBank.group(:subject, :kind).order(:subject,:kind).count.inspect
  puts "Optional units: #{CurriculumUnit.where(optional: true).group(:subject).order(:subject).count}"
  raise "Arbre" unless CurriculumTree.where(status: "active").count == 3
  raise "Accès direct" if CurriculumUnit.where(blocks_access: true).exists?
  raise "Lecture CP2" if Lesson.joins(:curriculum_unit).where("curriculum_units.code LIKE 'R-CP2-%'").exists? ||
    Exercise.joins(:curriculum_unit).where("curriculum_units.code LIKE 'R-CP2-%'").exists? ||
    VariableBank.where(subject: "READ").where("code LIKE '%CP2%'").exists?
  locks = MekaV2::Importer::LOCKS
  checked_units = targets ? CurriculumUnit.where(code: targets, subject: "MATH") : CurriculumUnit.all
  checked_lessons = targets ? Lesson.where(curriculum_unit_id: checked_units.select(:id)) : Lesson.all
  if targets
    raise "Périmètre inattendu" unless checked_units.count == targets.size && checked_lessons.count == targets.size
    raise "Verrous globaux" if CurriculumUnit.where.not(status: "draft").exists? ||
      Lesson.where.not(status: "draft").exists? ||
      Exercise.where.not(status: "draft", training_allowed: false, publication_allowed: false).exists?
  end
  checked_units.find_each do |unit|
    raise unit.code unless unit.status == "draft" && unit.metadata.slice(*locks.keys) == locks && !unit.channel_policy.fetch("media_available")
  end
  checked_lessons.find_each do |lesson|
    raise lesson.code unless lesson.status == "draft" && lesson.autonomy_contract.slice(*locks.keys) == locks &&
      lesson.speech_scripts.all? { |s| s["media_available"] == false }
  end
  probes = partial = 0
  drawing_counts = Hash.new(0)
  atlases = VariableBank.where(subject: "READ", kind: "visual_atlas", active: true).index_by(&:code)
  exercises = Exercise.includes(:curriculum_unit, :lesson, :lineage_group)
  if scope
    MekaV2::Sources.verify!("MATH")
    exercises = exercises.where(curriculum_unit_id: checked_units.select(:id))
    raise "Unité incomplète" unless exercises.group(:curriculum_unit_id).count.values == [6] * targets.size
  end
  exercises.find_each do |e|
    raise e.code unless e.valid? && e.role == "LEARNING" && e.status == "draft" && !e.training_allowed && !e.publication_allowed &&
      e.review_levels.fetch("pedagogy_and_language") == "pending" && e.provenance.fetch("media_available") == false &&
      e.speech_specs.any? && e.speech_specs.all? { |s| s["media_available"] == false && s["transcript_visible"] == false } &&
      e.template_payload.present? &&
      e.template_defaults.present? && e.tags.any? && e.pair_code.present? && e.curriculum_unit.code == e.payload["unit"] &&
      e.payload.dig("source","alignment","unit") == e.curriculum_unit.code
    if e.curriculum_unit.subject == "READ"
      sheet = MekaV2::ReadingScenes.build(e.payload, e.vision_sheet&.fetch("scenes"),
        e.template_defaults.fetch("variable_bank_codes"), e.speech_specs)
      raise "Scène différente · #{e.code}" unless sheet == e.vision_sheet
      if sheet
        bank = atlases.fetch(sheet.fetch("rendering_bank"))
        raise "Atlas incomplet" unless bank.entries.dig("atlas", "glyphs").present?
        drawing_counts[bank.code] += 1
      end
    end
    e.probes.each do |p|
      result = MekaV2::Grading.grade(e.payload, p.fetch("fields"))
      raise e.code unless result[:status] == p.fetch("expected")
      partial += 1 if result[:penalty] == 0
      probes += 1
    end
  end
  puts "#{probes} probes OK, #{partial} partial"
  if scope
    raise "Sondes du lot" unless probes == { pilot => 24, "V2-1" => 176, "V2-2" => 116 }.fetch(scope)
    if scope == MekaV2::Sources::MATCHING_RELEASE
      raise "Versions de la vague" unless checked_lessons.where(version_number: 1).count == 4 &&
        exercises.where(version_number: 1).count == 24 && checked_lessons.all? { |l| l.autonomy_contract.dig("support_layout", "matching") }
      folder = MekaV2::Sources.catalogue("MATH")
      report = MekaV2::Sources.json(folder.join("matching_audit.json"))
      audit = report.fetch("originality")
      programme = audit.fetch("programme")
      expected = (audit.fetch("pages") + programme.fetch("additional_pages")).map { |r| r.values_at("sha256", "page") }.to_set
      index = MekaV2::ReviewSources.index
      pages = checked_units.flat_map do |unit|
        refs = index.pages(unit, lessons: unit.lessons)
        main, extra = refs.partition { |page| !page[:supplement] }
        raise "Onglets · #{unit.code}" unless programme.fetch("tabs").fetch(unit.code).values_at("primary", "programme") == [main.size, extra.size]
        raise "Notes · #{unit.code}" unless refs.all? { |page| page[:application].present? && page[:finding].present? }
        source = MekaV2::Sources.json(folder.join("units", unit.code, "v2_batch.json")).fetch("exercises").index_by { |r| r.fetch("id") }
        unit.exercises.each do |exercise|
          view = MekaV2::VisualMaterial.board(exercise).fetch("view")
          fields = source.fetch(exercise.code).fetch("public")
          raise "Récit ou consigne · #{exercise.code}" unless fields.values_at("situation", "instruction") == view.values_at("scene", "prompt")
          raise "Aide d’édition · #{exercise.code}" unless exercise.template_defaults["editor_pairs"] == report.fetch("editor_pairs")[exercise.code]
        end
        refs.map { |page| page.values_at(:sha, :page) }
      end
      raise "Sources de #{scope}" unless pages.to_set == expected && pages.size == 24 && expected.size == 21
      puts "#{scope} · 4 cours et 24 fiches en version 1 · 24 onglets pour 21 pages physiques"
    end
  else
    raise "Couverture des scènes" unless drawing_counts == { "READ-CI-6-RENDERING" => 30, "READ-CI-7-RENDERING" => 24 }
    puts "54 reading scene sets OK · 30 CI-6, 24 CI-7"
  end
  if ENV["REPLAY"] == "1"
    subjects = scope ? ["MATH"] : MekaV2::Sources::NAMES.keys
    subjects.each do |subject|
      group = exercises.where(curriculum_unit: { subject: subject }).order(:code).to_a
      MekaV2::Resolver.call(group)
      raise "Dérive #{subject}" if group.any?(&:changed?)
      warn "#{subject} · #{group.size} identical"
    end
  end
end
