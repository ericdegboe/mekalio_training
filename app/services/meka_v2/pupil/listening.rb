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

      def initialize(task = nil, clips: task.clips, fields: task.fields, support: task.exercise.payload.dig("source", "support", "text"), scenes: nil)
        @clips = clips
        @options = {}
        @questions = {}
        slots = clips.each_index.index_by { |i| clips[i]["field_id"] }
        fields.each do |field|
          id = field.fetch("id")
          tiles = scenes ? scenes[id] : task.tiles(field)&.fetch("tiles")
          field.fetch("options").each_index do |index|
            key = tiles&.dig(index, "slot") || "#{id}_#{index + 1}"
            @options[[id, index]] = slots[key] if slots.key?(key)
          end
        end

        # CI labels follow the slot order, with a new line per question.
        labels = support.to_s.split(/\s*·\s*|\n/)
        remaining = clips.each_index.to_a - @options.values
        @prompts = remaining.map do |slot|
          label = LABELS.fetch(labels[slot], "Écouter le message")
          [slot, label]
        end
        if fields.many? && @prompts.size >= fields.size
          @questions = fields.pluck("id").zip(@prompts.pop(fields.size)).to_h
        end
        if @prompts.many? && @prompts.map(&:last).uniq.one?
          @prompts.each_with_index { |prompt, i| prompt[1] = "#{prompt.last} #{i + 1}" }
        end
      end

      def option_slot(field, index)
        @options[[field.fetch("id"), index]]
      end

      # Only ordinal navigation is public. A word or a rhyme must stay
      # audio-only, even when the same field name is used in another seed.
      def verse_ranks(field, index)
        slot = option_slot(field, index)
        return unless slot

        ranks = %w[premier deuxième troisième quatrième]
        pair = Voice.transcript(@clips[slot]).to_s.downcase.match(/\Ale (\p{L}+) et le (\p{L}+)\.?\z/)
        return unless pair && pair.captures.all? { |word| ranks.include?(word) }

        "Vers #{pair.captures.map { |word| ranks.index(word) + 1 }.join(' et ')}"
      end
    end
  end
end
