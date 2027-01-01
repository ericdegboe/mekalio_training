# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only used when the lesson has no dedicated example cards. Its board
    # must belong to the lesson and must not reproduce an exercise's data.
    class LessonExample
      Candidate = Data.define(:repeated, :level, :example)

      def initialize(lesson, exercises, theme:)
        @lesson = lesson
        @theme = theme
        @native = lesson.autonomy_contract.fetch("native_course", {})
        rows = exercises.pluck(Arel.sql("payload #> '{steps,0}'"), Arel.sql("payload #> '{source,support,rows}'"))
        @steps = rows.map(&:first)
        @materials = rows.map(&:last).compact
      end

      def first
        scenes = @steps.map { |step| normalize(step["scene"]) }.select { |text| text.size > 16 }
        worked = @lesson.worked_examples.find do |item|
          problem = normalize(item["problem"])
          answered?(item) && problem.present? && scenes.none? { |scene| problem.include?(scene) }
        end
        worked || native_example
      end

      private

      def normalize(text) = text.to_s.downcase.gsub(/[^[:alnum:]]/, "")
      def answered?(item) = item["answer"].is_a?(String) && item["answer"].present?

      def native_example
        problems = @steps.map { |step| normalize(step.values_at("scene", "prompt").join) }
        candidates = Array(@native["examples"]).filter_map { |item| candidate(item, problems) }
        candidates.sort_by { |item| item.repeated ? 1 : 0 }.each do |item|
          return item.example unless item.level

          board = ReaderBoard.example(@lesson, item.level, theme: @theme)
          next if item.repeated && board.fetch("drawings").empty?

          return item.example.merge("board" => board)
        end
        nil
      end

      # Native levels may reuse an instruction with different measurements.
      # A repeated instruction requires an exact match to a drawable view.
      def candidate(item, problems)
        view, demo = item.values_at("view", "demo")
        return unless view && demo && answered?(demo)

        problem = view.values_at("scene", "prompt").compact_blank.join(" ")
        data = view.dig("support", "rows")
        return if problem.blank? || (data.present? && @materials.include?(data))

        level = Array(@native["levels"]).index { |entry| entry["view"] == view } if data.present?
        repeated = problems.include?(normalize(problem))
        return if repeated && level.nil?

        Candidate.new(repeated, level, demo.slice("steps", "answer").merge("problem" => problem))
      end
    end
  end
end
