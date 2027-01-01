# frozen_string_literal: true

module MekaV2
  module Pupil
    # Shared by printed syllables and groups of letters. An audio stimulus
    # must always use its own listening screen.
    class PrintedReadingPage < NotebookPage
      def self.compatible?(task)
        return false unless task.reading? && task.support&.dig("type") == "texte_partage"
        return false unless task.clips.empty? && !task.audio_blocked?
        return false unless task.fields.all? { |field| field["options"].is_a?(Array) }
        return false unless task.support["text"].is_a?(String) && task.steps.one? && task.steps.first["prompt"].present?

        new(task).valid_material?
      end

      def screen_description(support)
        [description, *support.observations].join(" ")
      end

      def template = @task.exercise.template_payload.fetch("family")
      def illustration = "book.png"
      def heading
        return scene if short_instruction?(scene)
        return question if short_instruction?(question)

        title
      end
      def numbered? = false
      def print_cards? = false
      def ink? = false
      def long_choices?(field) = field.fetch("options").any? { |value| value.length > 10 }
      def dot_choices?(field) = field.fetch("options").all? { |value| value.match?(/\A●(?: ●)*\z/) }
      def scene = @task.steps.first["scene"]
      def question = @task.steps.first.fetch("prompt").sub(/ +\?\z/, " ?")
      def tiles = @tiles ||= lines.last.split(/\s*·\s*/, -1)
      def count = @task.selection_count(fields.first)
      def count_instruction = "Choisis #{count} #{count == 1 ? 'case' : 'cases'}."
      def show_count? = multiple? && !(count == 2 && question.match?(/\bdeux\b/i))
      def duplicate_message = "Tu as déjà essayé cette réponse. Change ton choix pour réessayer."
      def field_label(field) = field.fetch("label")

      def choice_label(value, _field = nil)
        return value unless multiple?

        index = fields.first.fetch("options").index(value)
        index ? "#{value} · #{tiles.fetch(index)}" : value
      end

      def same_answer?(previous, answer)
        return super unless multiple?

        name = fields.first.fetch("id")
        Array(previous[name]).sort == Array(answer[name]).sort
      end

      def statement
        [heading, context_line, @task.support.fetch("text"), question_line, (count_instruction if show_count?)].compact_blank.join("\n")
      end

      private

      def lines = @lines ||= @task.support.fetch("text").lines.map(&:strip)

      def valid_fields?(names, minimum: 3)
        return false unless names && fields.pluck("id") == names

        fields.all? do |field|
          choices = field["options"]
          field["required"] && field["type"] == (multiple? ? "selection_multiple" : "choix") &&
            choices.is_a?(Array) && choices.size >= minimum && choices.uniq == choices &&
            choices.all? { |choice| choice.is_a?(String) && choice.present? } && field["indexing"] != "position_zero"
        end
      end

      def valid_tiles?
        fields.first["options"] == tiles.each_index.map { |i| "Case #{i + 1}" } &&
          count.is_a?(Integer) && count.between?(1, tiles.size - 1)
      end
    end
  end
end
