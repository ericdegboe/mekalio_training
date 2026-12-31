module MekaV2
  module Pupil
    # Project a study onto the exercises that are still playable. Attempts,
    # tutor turns and unavailable audio never add steps to the series.
    class Progress
      attr_reader :unit, :study, :completed, :total, :position

      def self.for_unit(unit, study)
        new(unit, study, Programme.exercises(unit).where.not(Voice.blocked_sql).ids)
      end

      def self.for_units(units, studies)
        # Load only the ordered IDs for the whole list, never the exercise payloads.
        ids = Exercise.where(curriculum_unit_id: units.map(&:id), role: "LEARNING")
          .where.not(status: "archived").where.not(Voice.blocked_sql)
          .order(*CurriculumUnit::PublishedOrder.columns).pluck(:curriculum_unit_id, :id).group_by(&:first)
        units.map { |unit| new(unit, studies[unit.id], ids.fetch(unit.id, []).map(&:last)) }
      end

      def initialize(unit, study, ids)
        @unit, @study, @ids = unit, study, ids
        @done = ids & Array(study&.completed_ids)
        @total, @completed = ids.size, @done.size
        return unless study

        # A retry may reuse the original ID or borrow a different exercise.
        original = study.analogue_for_ids.find { |id| ids.include?(id) } if study.analogue?
        index = ids.index(original || study.exercise_id)
        @position = index + 1 if index
      end

      def segments
        @ids.each_with_index.map do |id, index|
          next :done if @done.include?(id)
          index + 1 == position ? :current : :remaining
        end
      end
    end
  end
end
