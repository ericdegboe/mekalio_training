# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only public slot numbers and instructions. No transcript or correction.
    class PhonemeLayout
      FAMILIES = %w[change_duo share_duo swap_duo swap_pairs join_pairs join_series path_duo].freeze

      def self.for(exercise)
        family = exercise.template_payload["family"]
        new(exercise, family) if FAMILIES.include?(family)
      end

      attr_reader :panels

      def initialize(exercise, family)
        @params = Array(exercise.payload.dig("steps", 0, "data", "parameters")).to_h { |p| p.values_at("id", "value") }
        @slots = Voice.bindings(exercise).map { |b| b.fetch("field_id") }
        raise ArgumentError, "Ordre des pistes" unless @slots == (1..@slots.size).map { |i| "audio_#{i}" }

        @offset = 0
        @panels = arrange(family)
        raise ArgumentError, "Pistes incomplètes" unless @offset == @slots.length
      end

      private

      def arrange(family)
        case family
        when "change_duo"
          [line("Ligne 1", "first", ["Modèle", *%w[1 2 3 4]]),
            line("Ligne 2", "second", ["Modèle", "Syllabe à ajouter", *%w[1 2 3 4]])]
        when "share_duo"
          [line("Bloc du haut", "first", ["Mot 1", "Mot 2", *%w[1 2 3 4]]),
            line("Bloc du bas", "second", ["Mot 1", "Mot 2"])]
        when "swap_duo"
          [line("En haut · Change le premier son", "first", %w[Mot Son 1 2 3 4]),
            line("En bas · Change le dernier son", "second", %w[Mot Son 1 2 3 4])]
        when "swap_pairs"
          [cards(4, "Nouveau son", %w[Avant Après], ["→"])]
        when "join_pairs"
          [cards(4, nil, ["Son 1", "Son 2", "Mot"], ["+", "→"])]
        when "join_series"
          [cards(3, "Mot modèle", ["Son 1", "Son 2", "Son 3"], ["·", "·"])]
        when "path_duo"
          [path("Bloc du haut", "first"), path("Bloc du bas", "second")]
        end
      end

      # Repeated sounds share a track. Derive the labels from this row alone.
      def path(title, field)
        boxes = @params.filter_map do |key, value|
          [key, value.split] if key.start_with?("boxes_#{field}_")
        end.sort_by { |key, _| key.split("_").last.to_i }.map(&:last)
        count = boxes.flatten.uniq.size
        labels = ["Mot", *(1..count).map(&:to_s)]
        start = @offset
        row = line(title, field, labels)
        row.merge(boxes: boxes.map { |ids| ids.map { |id| sound_number(id, start) } })
      end

      def sound_number(id, start)
        slot = @slots.index(id)
        raise ArgumentError, "Rangée hors bloc" unless slot && slot > start && slot < @offset

        slot - start
      end

      def buttons(labels)
        labels.map do |label|
          @offset += 1
          [@offset - 1, label]
        end
      end

      def line(title, field, labels)
        { title: title, cue: @params.fetch("instruction_script_#{field}"), buttons: buttons(labels) }
      end

      def cards(count, model, labels, separators)
        { buttons: buttons(Array(model)), cards: Array.new(count) { buttons(labels) }, separators: separators }
      end
    end
  end
end
