module MekaV2
  module Pupil
    # Public controls for a listening exercise. Only slot numbers and neutral
    # labels go to the page. Keep the order of the original speech bindings.
    class Listening
      LABELS = {
        "Histoire" => "Écouter l’histoire", "Question" => "Écouter la question",
        "But" => "Écouter la demande", "Écoute le récit." => "Écouter le récit",
        "Écoute le poème." => "Écouter le poème"
      }.freeze

      attr_reader :prompts, :questions

      def initialize(task)
        @options = {}
        @questions = {}
        slots = task.clips.each_index.index_by { |i| task.clips[i]["field_id"] }
        task.fields.each do |field|
          tiles = task.tiles(field)&.fetch("tiles")
          id = field.fetch("id")
          field.fetch("options").each_index do |index|
            key = tiles&.dig(index, "slot") || "#{id}_#{index + 1}"
            @options[[id, index]] = slots[key] if slots.key?(key)
          end
        end

        # CI labels follow the slot order, with a new line per question.
        support = task.exercise.payload.dig("source", "support", "text").to_s
        labels = support.split(/\s*·\s*|\n/)
        remaining = task.clips.each_index.to_a - @options.values
        @prompts = remaining.map do |slot|
          label = LABELS.fetch(labels[slot], "Écouter le message")
          [slot, label]
        end
        if task.fields.many? && @prompts.size >= task.fields.size
          @questions = task.fields.pluck("id").zip(@prompts.pop(task.fields.size)).to_h
        end
        if @prompts.many? && @prompts.map(&:last).uniq.one?
          @prompts.each_with_index { |prompt, i| prompt[1] = "#{prompt.last} #{i + 1}" }
        end
      end

      def option_slot(field, index)
        @options[[field.fetch("id"), index]]
      end
    end
  end
end
