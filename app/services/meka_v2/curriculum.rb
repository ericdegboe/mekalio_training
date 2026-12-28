module MekaV2
  # A single ordered inventory for the overview, classroom and map.
  class Curriculum
    SUBJECTS = { "MATH" => "Mathématiques", "READ" => "Lecture", "CT" => "Pensée critique" }.freeze
    ORDER = "grade_levels.position, CASE curriculum_units.subject WHEN 'MATH' THEN 1 WHEN 'READ' THEN 2 ELSE 3 END, " \
      "curriculum_units.domain, curriculum_units.code".freeze

    attr_reader :units, :by_id

    def self.active
      CurriculumUnit.joins(:grade_level, :curriculum_tree).where(curriculum_trees: { status: "active" })
    end

    def self.filter_course(scope, course)
      return scope if course.nil?

      taught = Lesson.where.not(curriculum_unit_id: nil).select(:curriculum_unit_id)
      case course
      when "with" then scope.where(id: taught)
      when "without" then scope.where.not(id: taught)
      else raise ActiveRecord::RecordNotFound
      end
    end

    def self.search_units(scope, query, classroom: false)
      return scope if query.blank?

      columns = %w[curriculum_units.code curriculum_units.title]
      columns << "curriculum_units.domain" if classroom
      scope.where(columns.map { |column| "#{column} ILIKE :q" }.join(" OR "),
        q: "%#{ApplicationRecord.sanitize_sql_like(query)}%")
    end

    def initialize(scope = self.class.active)
      @units = scope.order(Arel.sql(ORDER)).preload(:grade_level).select(
        :id, :curriculum_tree_id, :grade_level_id, :code, :subject, :domain, :title,
        :objective, :optional, :planned_bridges
      ).to_a
      @by_id = units.index_by(&:id)
    end

    def counts(unit)
      @counts ||= [Lesson, Exercise, ErrorFamily].map do |model|
        model.where(curriculum_unit_id: by_id.keys).group(:curriculum_unit_id).count
      end
      @counts.map { |index| index.fetch(unit.id, 0) }
    end

    def prerequisites(unit)
      @prerequisites ||= UnitRelation.where(source_unit_id: by_id.keys, relation_type: "prerequisite").group(:source_unit_id).count
      @prerequisites.fetch(unit.id, 0)
    end

    def course_status(unit)
      @course_statuses ||= Lesson.where(curriculum_unit_id: by_id.keys).pluck(:curriculum_unit_id, :status).to_h
      @course_statuses[unit.id]
    end

    # A global bank counts only where an exercise actually references it.
    def bank_codes(group = units)
      @bank_codes ||= begin
        active = VariableBank.where(active: true).pluck(:code)
        Exercise.where(curriculum_unit_id: by_id.keys)
          .pluck(:curriculum_unit_id, Arel.sql("template_defaults->'variable_bank_codes'"))
          .group_by(&:first).transform_values { |rows| rows.flat_map(&:last) & active }
      end
      group.flat_map { |unit| @bank_codes.fetch(unit.id, []) }.uniq
    end

    def grade_totals
      units.group_by(&:grade_level_id).transform_values do |group|
        lessons, exercises, = group.map { |unit| counts(unit) }.transpose.map(&:sum)
        { units: group.size, lessons: lessons, exercises: exercises }
      end
    end

    def overview
      reviewed = Exercise.where(status: %w[reviewed approved]).group(:curriculum_unit_id).count
      units.group_by { |u| [u.grade_level.code, u.subject] }.transform_values do |group|
        lessons, exercises, errors = group.map { |unit| counts(unit) }.transpose.map(&:sum)
        { units: group.size, lessons: lessons, exercises: exercises, errors: errors, banks: bank_codes(group).size,
          reviewed: group.sum { |unit| reviewed.fetch(unit.id, 0) },
          courses: group.filter_map { |unit| course_status(unit) }.uniq }
      end
    end
  end
end
