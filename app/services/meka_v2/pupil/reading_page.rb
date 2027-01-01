# frozen_string_literal: true

module MekaV2
  module Pupil
    # Common contract for printed exercises whose routes and evidence vary
    # between editions. A page offers only the views supported by this task.
    class ReadingPage < PrintedReadingPage
      include InteractivePage

      def title = @task.exercise.template_payload["title"]
      def multiple? = fields.first["type"] == "selection_multiple"
      def pair? = fields.size == 2
      def numbered? = @task.numbered_reading?
      def passage = @passage ||= ReadingPassage.new(@task)
      def scene = passage.introduction
      def field_label(field) = passage.label(field)
      def tiles = numbered? ? passage.positions : fields.first.fetch("options")
      def choice_label(value, _field = nil) = numbered? ? passage.choice_label(value) : value
      def statement = [heading, passage.transcript(context_line), question_line, (count_instruction if show_count?)].compact_blank.join("\n")
      def count_instruction = numbered? ? super : "Choisis #{count} réponses."
      def missing_message = pair? ? super : (multiple? ? count_instruction : "Choisis une réponse.")
      def guidance = @guidance ||= ReadingGuidance.new(@task.exercise)
      def targets = guidance.targets
      def worked_steps(steps) = steps

      def alternate_views
        @alternate_views ||= self.class::REPRESENTATIONS.filter_map { |view, cues| view if targets.intersect?(cues) }
      end

      def demonstration_description = "Démonstration sur le texte."
      def demonstration(support) = ReadingDemonstration.new(support)

      def valid_material?
        return false unless self.class.matches?(@task.exercise) && title.present? && lines.any?(&:present?)
        return false unless valid_choices?
        return false if numbered? && tiles.size != fields.first["options"].size
        return false if fields.first["options"].any? { |s| s.match?(/\ACase \d+\z/) } && !numbered?

        passage.complete?
      end

      def valid_choices?
        return false unless fields.size.between?(1, 2) && !fields.pluck("id").any?(&:blank?)
        return false if pair? && multiple?
        return false unless valid_fields?(fields.pluck("id").uniq, minimum: pair? ? 2 : 3)

        !multiple? || (count.is_a?(Integer) && count.between?(1, fields.first["options"].size - 1))
      end

      def hint(answer, verdicts, retrying:)
        guidance.hint(answer, verdicts, retrying: retrying, order: fields.pluck("id"))
      end

      def transmission = guidance.transmission
    end
  end
end
