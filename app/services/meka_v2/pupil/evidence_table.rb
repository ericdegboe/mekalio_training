# frozen_string_literal: true

module MekaV2
  module Pupil
    # Each cell belongs to an option and to a sentence. No match is
    # suggested and the marks never modify the answer form.
    class EvidenceTable < PencilLayer
      attr_reader :sentences, :headings

      def initialize(page, history)
        @sentences = PassagePieces.new(page.passage.lines).sentences.flatten
        @headings = page.fields.flat_map { |field| field.fetch("options") }
        build_layer(headings.map { sentences }, history, mode) do |_text, row, column|
          "« #{headings.fetch(row - 1)} » et phrase #{column}"
        end
      end

      def mode = :cross_table
      def instruction = full? ? "Annule un geste ou efface le tableau." : "Touche une case pour relier un objet à une phrase."
      def observations = selected.map { |i| "Croix · #{@labels.fetch(i)}" }

      private

      def verb(index) = marked?(index) ? "Enlever la croix" : "Mettre une croix"
    end
  end
end
