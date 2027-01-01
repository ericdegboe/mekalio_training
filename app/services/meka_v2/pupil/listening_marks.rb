# frozen_string_literal: true

module MekaV2
  module Pupil
    # Separate markers from the answer inputs, even for numbered audio cards.
    # The empty rack has a fixed size, independent of the right answer.
    class ListeningMarks < PencilLayer
      attr_reader :counters, :cards

      def initialize(page, moves, counters:, cards:)
        labels = []
        labels << Array.new(6) { |i| "Jeton #{i + 1}" } if counters
        if cards
          page.fields.each_with_index do |field, i|
            labels << field.fetch("options").map do |value|
              [("Ligne #{i + 1}" if page.pair?), page.choice_label(value, field)].compact.join(" · ")
            end
          end
        end
        build_layer(labels, moves, :listening) { |label, _row, _index| label }
        @counters = counters ? rows.first : []
        @cards = rows.drop(counters ? 1 : 0)
      end

      def mode = :listening
      def instruction = full? ? "Annule un geste ou efface les repères." : "Touche pour poser ou retirer un repère."
      def observations = selected.map { |i| "Repère · #{@labels.fetch(i)}" }

      private

      def verb(index) = marked?(index) ? "Retirer" : "Marquer"
    end
  end
end
