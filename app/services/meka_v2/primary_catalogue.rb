module MekaV2
  class PrimaryCatalogue
    def self.verify!(evidence: nil)
      units = CurriculumUnit.preload(:grade_level, :lessons, :exercises, :error_families).to_a
      raise "Classes incorrectes" unless GradeLevel.order(:position).pluck(:code) == Sources::GRADES
      raise "Arbres incorrects" unless CurriculumTree.count == 3 &&
        CurriculumTree.where(status: "active").pluck(:subject, :tree_sha256).to_h == Sources::TREES
      totals = Sources::COUNTS.transform_values { |grades| grades.values.sum }
      expected = totals.values.sum
      raise "Volumes ou liaisons incorrects" unless units.size == expected && Lesson.count == expected &&
        Exercise.count == expected * 6 && LineageGroup.count == expected &&
        Exercise.group(:lineage_group_id).count.values.tally == { 6 => expected }

      receipts = ImportBatch.all.group_by { |row| row.bundle_name.split("/").last }
      raise "Reçus orphelins ou dupliqués" unless receipts.keys.to_set == units.pluck(:code).to_set &&
        receipts.values.all?(&:one?)

      sources = ReviewSources.index
      raise "Index des sources incomplet" unless sources.respond_to?(:complete?) && sources.complete?
      pages_by_grade = Hash.new { |groups, grade| groups[grade] = Set.new }
      matrix = units.group_by { |unit| [unit.grade_level.code, unit.subject] }.map do |(grade, subject), group|
        raise "Couverture incorrecte · #{grade} #{subject}" unless group.size == Sources::COUNTS.fetch(subject).fetch(grade)
        pages = group.flat_map do |unit|
          lesson = unit.lessons.sole
          raise "Unité ou cours déverrouillé · #{unit.code}" unless unit.status == "draft" && lesson.status == "draft" &&
            unit.metadata.slice(*Importer::LOCKS.keys) == Importer::LOCKS &&
            lesson.autonomy_contract.slice(*Importer::LOCKS.keys) == Importer::LOCKS &&
            lesson.speech_scripts.all? { |script| script["media_available"] == false }

          receipt = receipts.fetch(unit.code).sole
          raise "Reçu incorrect · #{unit.code}" unless receipt.status == "completed" && receipt.subject == subject &&
            receipt.manifest_sha256 == Sources.stamp(subject, unit.code) && receipt.counts.fetch("error_families") == unit.error_families.size
          raise "Exercices incomplets · #{unit.code}" unless unit.exercises.size == 6 && unit.exercises.pluck(:lineage_group_id).uniq.one?
          unit.exercises.each do |exercise|
            raise "Exercice incohérent · #{exercise.code}" unless exercise.lesson_id == lesson.id &&
              exercise.role == "LEARNING" && !exercise.publication_allowed &&
              exercise.provenance.values_at("approved", "media_available") == [false, false] &&
              exercise.template_defaults["reference_seed"].is_a?(Integer) && exercise.provenance["revision"].present? &&
              exercise.revision == Meka::Exercise.digest(exercise.payload) &&
              exercise.speech_specs.all? { |script| script.values_at("media_available", "transcript_visible") == [false, false] }
            next if exercise.status == "draft" && exercise.review_levels == Exercise.column_defaults.fetch("review_levels") &&
              !exercise.training_allowed

            evidence ||= ReviewEvidence.new
            CatalogueReview.verify!(exercise, evidence.entries[exercise.code])
          end
          refs = sources.pages(unit, lessons: [lesson])
          raise "Aucune page PDF scellée · #{unit.code}" if refs.empty?
          refs.map { |page| page.values_at(:sha, :page) }
        end
        pages_by_grade[grade].merge(pages)
        { grade: grade, subject: subject, units: group.size, lessons: group.size, exercises: group.size * 6,
          errors: group.sum { |unit| unit.error_families.size }, receipts: group.size, locks_active: 0, pages: pages.uniq.size }
      end
      raise "Matrice incomplète" unless matrix.size == Sources::GRADES.size * totals.size
      graph = KnowledgeGraph.new
      raise "Graphe incomplet" unless graph.nodes.size == expected && graph.relations.size == UnitRelation.count
      { matrix: matrix.sort_by { |row| [Sources::GRADES.index(row[:grade]), Sources::NAMES.keys.index(row[:subject])] },
        pages_by_grade: pages_by_grade.transform_values(&:size),
        units: expected, lessons: expected, exercises: expected * 6, receipts: receipts.size,
        relations: graph.relations.size, bridges: graph.bridges.size,
        cross_grade_prerequisites: graph.relations.count { |edge| edge[:type] == "prerequisite" &&
          graph.nodes.fetch(edge[:source])[:grade] != graph.nodes.fetch(edge[:target])[:grade] } }
    end
  end
end
