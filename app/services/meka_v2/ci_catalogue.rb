module MekaV2
  # One clean baseline for the three signed CI catalogues. No schema changes,
  # cascade, seed, site writes or sequence resets. Old record URLs stay stale.
  class CiCatalogue
    TABLES = [Exercise, ErrorFamily, Lesson, UnitRelation, ImportBatch, LineageGroup,
      VariableBank, LexicalEntry, CurriculumUnit, CurriculumTree, GradeLevel].freeze

    def self.replace!(grade: "CI")
      db = ApplicationRecord.connection
      raise "Base interdite" unless Rails.env.local? && db.current_database == "meka_v2_#{Rails.env}"
      importer = Importer.new(grade: grade)
      plan = importer.run!(preflight: true)
      expected = grade ? Sources::EXPECTED : Sources::COUNTS.transform_values { |counts| counts.values.sum }
      raise "Plan incomplet" unless plan.transform_values(&:size) == expected

      ApplicationRecord.transaction(requires_new: true) do
        db.execute("SET LOCAL lock_timeout = '5s'")
        db.execute("SELECT pg_advisory_xact_lock(20261221)")
        names = TABLES.map { |model| model.quoted_table_name }
        db.execute("LOCK TABLE #{names.join(', ')} IN SHARE ROW EXCLUSIVE MODE")
        if Exercise.where("status <> 'draft' OR training_allowed OR publication_allowed OR review_levels ? 'receipt'").exists?
          raise "Le remplacement supprimerait des validations du catalogue"
        end
        before = site_fingerprints(db)
        TABLES.each(&:delete_all)
        importer.run!
        counts = grade ? verify! : PrimaryCatalogue.verify!
        unless grade
          after_import = ImportBatch.order(:id).pluck(:id, :bundle_name, :updated_at)
          importer.run!
          raise "Réimport non idempotent" unless after_import == ImportBatch.order(:id).pluck(:id, :bundle_name, :updated_at)
          counts[:idempotent] = true
        end
        raise "Données hors catalogue modifiées" unless before == site_fingerprints(db)
        counts.merge(preserved: before.keys, fingerprints: before)
      end
    end

    def self.verify!
      units = CurriculumUnit.includes(:lessons, :exercises).to_a
      raise "Classe incorrecte" unless GradeLevel.pluck(:code) == ["CI"]
      raise "Arbres incorrects" unless CurriculumTree.count == 3 &&
        CurriculumTree.where(status: "active").pluck(:subject, :tree_sha256).to_h == Sources::TREES
      raise "Unités incorrectes" unless units.map(&:subject).tally == Sources::EXPECTED &&
        units.all? { |u| u.code.split("-")[1] == "CI" && u.status == "draft" && !u.blocks_access? }
      raise "Cours ou exercices isolés" unless Lesson.count == 86 && Exercise.count == 516 &&
        LineageGroup.count == 86 && Exercise.group(:lineage_group_id).count.values == [6] * 86 &&
        Exercise.where(lineage_group_id: nil).none?
      raise "Versions de banques incorrectes" unless VariableBank.where.not(version_number: 1).none?
      linked = Set.new
      pages = []
      sources = ReviewSources.index
      units.each do |unit|
        lesson = unit.lessons.sole
        expected_version = Sources.sealed_version(nil, unit.code)
        raise unit.code unless lesson.version_number == expected_version && lesson.status == "draft" &&
          lesson.autonomy_contract.slice(*Importer::LOCKS.keys) == Importer::LOCKS &&
          lesson.speech_scripts.all? { |script| script["media_available"] == false }
        refs = sources.pages(unit, lessons: [lesson])
        raise "Sources absentes · #{unit.code}" if refs.empty?
        pages.concat(refs.map { |page| page.values_at(:sha, :page) })
        raise unit.code unless unit.exercises.size == 6 && unit.exercises.map(&:lineage_group_id).uniq.one?
        unit.exercises.each do |ex|
          raise ex.code unless ex.lesson_id == lesson.id && ex.version_number == expected_version && ex.status == "draft" &&
            !ex.publication_allowed && !ex.training_allowed && ex.speech_specs.present? &&
            ex.speech_specs.all? { |s| s["media_available"] == false && s["transcript_visible"] == false }
          linked.merge(ex.template_defaults.fetch("variable_bank_codes"))
        end
      end
      banks = VariableBank.pluck(:code).to_set
      raise "Banques sans correspondance · #{(linked ^ banks).to_a}" unless linked == banks
      receipts = ImportBatch.all.map do |batch|
        raise batch.bundle_name unless batch.status == "completed" &&
          batch.manifest_sha256 == Sources.stamp(batch.subject, batch.bundle_name.split("/").last)
        batch.bundle_name.split("/").last
      end
      raise "Reçus incorrects" unless receipts.sort == units.map(&:code).sort
      graph = KnowledgeGraph.new
      raise "Graphe incomplet" unless graph.nodes.keys.sort == receipts.sort && graph.relations.size == 185 &&
        UnitRelation.count == graph.relations.size && graph.bridges.size == 23
      { units: units.map(&:subject).tally, lessons: Lesson.count, exercises: Exercise.count,
        receipts: receipts.size, banks: banks.size, references: pages.size, pages: pages.uniq.size,
        relations: graph.relations.size, bridges: graph.bridges.size }
    end

    def self.site_fingerprints(db)
      (db.tables - TABLES.map(&:table_name)).sort.index_with do |table|
        rows = db.select_values("SELECT to_jsonb(t)::text FROM #{db.quote_table_name(table)} AS t ORDER BY 1")
        Digest::SHA256.hexdigest(rows.to_json)
      end
    end
    private_class_method :site_fingerprints
  end
end
