# frozen_string_literal: true

module MekaV2
  module Pupil
    # Three frames of the correction in source order. This object is never
    # built while an answer is open, including the binary proof phase.
    class WorksheetExample
      attr_reader :answers, :steps

      def initialize(support)
        raise StudyFlow::Stale unless %w[demonstration summary].include?(support.study.phase)

        @task = support.task
        payload = @task.exercise.payload
        solution = payload.fetch("correction")
        @answers = solution.fetch("controls").to_h { |control| control.values_at("field", "reference") }
        raise AdaptiveSupport::Unavailable unless Grading.grade(payload, answers)[:status] == "juste"

        @steps = narration(solution)
      end

      def results
        @task.fields.map do |field|
          [field.fetch("label"), formatted_answer(field)]
        end
      end

      def cell_clue?(table, row, column, stage)
        relevant?(table.rows.fetch(row).fetch(column), stage)
      end

      def relevant?(text, stage)
        value = text.to_s.squish
        return false if value.size < 2 && !value.match?(/\d/)

        steps.fetch(stage - 1).match?(/(?<![\p{L}\d])#{Regexp.escape(value)}(?![\p{L}\d])/i)
      end

      private

      def narration(solution)
        lines = solution.fetch("steps").map(&:squish).compact_blank
        raise AdaptiveSupport::Unavailable if lines.empty?

        lines << solution.fetch("explanation").squish if lines.one?
        lines << solution.fetch("answer").squish if lines.size == 2
        frame_groups(lines).map { |group| group.join(" ") }
      end

      def frame_groups(lines) = lines.in_groups(3, false)

      def formatted_answer(field)
        value = answers.fetch(field.fetch("id"))
        choices = field.fetch("options")
        return [value, field["unit"]].compact_blank.join(" ") if choices.empty?

        values = Array(value).map do |choice|
          index = field["indexing"] == "position_zero" ? choice : choices.index(choice)
          @task.option_label(field, index)
        end
        values.join(%w[passage ordre].include?(field["type"]) ? " → " : " · ")
      end
    end
  end
end
