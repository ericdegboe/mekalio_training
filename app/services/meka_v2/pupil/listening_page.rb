# frozen_string_literal: true

module MekaV2
  module Pupil
    # Track numbers are public. The hidden studio script never becomes a
    # passage, a choice label, a mark or a hint on a listening exercise.
    class ListeningPage < ReadingPage
      VIEWS = { base: "Réécouter" }.freeze
      DESCRIPTIONS = { base: "Référence sonore et choix." }.freeze
      COUNTERS = %w[tokens join dots slide tiles trail swap path ribbon points taps shapes pairs token].freeze
      MARKS = %w[link steps mask focus point trace frame sort].freeze

      def self.compatible?(task)
        task.reading? && task.listening && new(task).valid_material?
      end

      def valid_material?
        title.present? && question.present? && fields.size.between?(1, 2) &&
          valid_fields?(fields.pluck("id").uniq, minimum: 2)
      end

      def alternate_views = []
      def numbered? = false
      def demonstration(support) = ReadingSolution.new(support)
      def scene = @task.visible_text(@task.steps.first["scene"])
      def heading = short_instruction?(scene) ? scene : "Écoute puis réponds."
      def field_label(field) = @task.visible_text(field.fetch("label"))
      def question = @task.visible_text(super)
      def cues = @task.reading_cues
      def guidance = @guidance ||= ReadingGuidance.new(@task.exercise, listening: true)
      def statement = [heading, context_line, question_line, *cues].compact_blank.uniq.join("\n")

      def choice_label(value, field)
        index = field.fetch("options").index(value)
        index ? @task.option_label(field, index) : value
      end

      def demonstration_description = "Démonstration sur les pistes de l’exercice."

      def workspace(_view, moves)
        return unless targets.intersect?(COUNTERS + MARKS)

        ListeningMarks.new(self, moves, counters: targets.intersect?(COUNTERS), cards: targets.intersect?(MARKS))
      end
    end
  end
end
