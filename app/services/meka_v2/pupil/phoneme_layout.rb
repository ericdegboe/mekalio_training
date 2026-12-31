# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only public slot numbers and instructions. No transcript or correction.
    class PhonemeLayout
      CODES = %w[R-CI-P06-E06 R-CI-P07-E06 R-CI-P08-E05 R-CI-P08-E06
        R-CI-P09-E05 R-CI-P09-E04 R-CI-P10-E06].freeze

      def self.for(exercise)
        code = exercise.payload.fetch("code").sub(/-V\d+\z/, "")
        return unless CODES.include?(code)

        new(exercise, code)
      end

      attr_reader :panels

      def initialize(exercise, code)
        @params = Array(exercise.payload.dig("steps", 0, "data", "parameters")).to_h { |p| p.values_at("id", "value") }
        @slots = Voice.bindings(exercise).map { |b| b.fetch("field_id") }
        raise ArgumentError, "Ordre des pistes" unless @slots == (1..@slots.size).map { |i| "audio_#{i}" }

        @offset = 0
        @panels = case code
        when "R-CI-P06-E06"
          [line("Ligne 1", "first", ["Modèle", *%w[1 2 3 4]]),
            line("Ligne 2", "second", ["Modèle", "Syllabe à ajouter", *%w[1 2 3 4]])]
        when "R-CI-P07-E06"
          [line("Bloc du haut", "first", ["Mot 1", "Mot 2", *%w[1 2 3 4]]),
            line("Bloc du bas", "second", ["Mot 1", "Mot 2"])]
        when "R-CI-P08-E06"
          [line("En haut · Change le premier son", "first", %w[Mot Son 1 2 3 4]),
            line("En bas · Change le dernier son", "second", %w[Mot Son 1 2 3 4])]
        when "R-CI-P08-E05"
          [cards(4, "Nouveau son", %w[Avant Après], ["→"])]
        when "R-CI-P09-E05"
          [cards(4, nil, ["Son 1", "Son 2", "Mot"], ["+", "→"])]
        when "R-CI-P09-E04"
          [cards(3, "Mot modèle", ["Son 1", "Son 2", "Son 3"], ["·", "·"])]
        when "R-CI-P10-E06"
          # Seed 36 uses four distinct sounds in its first row.
          top = @slots.size == 9 ? %w[Mot 1 2 3 4] : %w[Mot 1 2 3]
          [line("Bloc du haut", "first", top, boxes: true),
            line("Bloc du bas", "second", %w[Mot 1 2 3], boxes: true)]
        end
        raise ArgumentError, "Pistes incomplètes" unless @offset == @slots.length
      end

      private

      def buttons(labels)
        labels.map do |label|
          @offset += 1
          [@offset - 1, label]
        end
      end

      def line(title, field, labels, boxes: false)
        start = @offset
        row = { title: title, cue: @params.fetch("instruction_script_#{field}"), buttons: buttons(labels) }
        if boxes
          row[:boxes] = (1..4).map do |i|
            @params.fetch("boxes_#{field}_#{i}").split.map do |id|
              slot = @slots.index(id)
              raise ArgumentError, "Rangée hors bloc" unless slot && slot > start && slot < @offset
              slot - start
            end
          end
        end
        row
      end

      def cards(count, model, labels, separators)
        { buttons: buttons(Array(model)), cards: Array.new(count) { buttons(labels) }, separators: separators }
      end
    end
  end
end
