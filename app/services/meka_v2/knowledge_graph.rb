module MekaV2
  class KnowledgeGraph
    attr_reader :nodes, :relations, :bridges

    def initialize(curriculum = Curriculum.new)
      @curriculum = curriculum
      @nodes = curriculum.units.to_h do |unit|
        lessons, exercises, errors = curriculum.counts(unit)
        [unit.code, { code: unit.code, id: unit.id, grade: unit.grade_level.code, subject: unit.subject,
          title: unit.title, objective: unit.objective, optional: unit.optional, lessons: lessons,
          course_status: CatalogueReview::LABELS[curriculum.course_status(unit)],
          exercises: exercises, errors: errors, intentions: unit.planned_bridges.reject { |b| b["target_unit_id"].present? } }]
      end
      @relations = build_relations
      @bridges = build_bridges
    end

    def connections(code)
      direct = relations.select { |r| r[:source] == code }
      {
        prerequisites: direct.select { |r| r[:type] == "prerequisite" },
        others: direct.reject { |r| r[:type] == "prerequisite" },
        dependents: relations.select { |r| r[:type] == "prerequisite" && r[:target] == code },
        bridges: bridges.select { |b| b[:source] == code || b[:target] == code }
      }
    end

    private

    # Store the original direction. For a prerequisite, the source depends on the target.
    def build_relations
      units = @curriculum.by_id
      UnitRelation.where(source_unit_id: units.keys, target_unit_id: units.keys).order(:source_unit_id, :position, :id)
        .pluck(:source_unit_id, :target_unit_id, :relation_type, :reason).map do |source, target, type, reason|
          { source: units.fetch(source).code, target: units.fetch(target).code, type: type, reason: reason }
        end
    end

    def build_bridges
      links = []
      @curriculum.units.each do |unit|
        next unless unit.subject == "READ"
        unit.planned_bridges.each do |entry|
          target = entry["target_unit_id"]
          next unless entry["subject"] == "MATH" && nodes.dig(target, :subject) == "MATH"
          links << { source: unit.code, target: target, type: "bridge", origin: "planned_bridges",
            intent: entry["intent"], usage: entry["source_intent"], blocking: false }
        end
      end
      review = CurriculumTree.where(id: @curriculum.units.map(&:curriculum_tree_id).uniq, subject: "CT")
        .pick(Arel.sql("metadata->'math_bridge_review'"))
      Array(review).each do |entry|
        source, target = entry.values_at("math_id", "unit_id")
        next unless entry["blocking"] == false && nodes.dig(source, :subject) == "MATH" && nodes.dig(target, :subject) == "CT"
        links << { source: source, target: target, type: "bridge", origin: "math_bridge_review",
          intent: entry["math_intent"], usage: entry["rationale"], fit: entry["fit"], blocking: false }
      end
      links
    end
  end
end
