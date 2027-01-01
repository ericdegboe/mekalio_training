# frozen_string_literal: true

module MekaV2
  module Pupil
    # Press a real object or cell to mark it. On a plan the order in
    # which locations were touched describes the pupil's route.
    class MaterialMarks < PencilLayer
      attr_reader :mode

      INSTRUCTIONS = { grid: "Touche une case pour suivre sa ligne et sa colonne.",
        route: "Touche les lieux dans l’ordre de ton trajet.", picture: "Touche une image pour la marquer.",
        cards: "Touche une carte pour la regarder de près.", compare: "Touche les éléments à rapprocher." }.freeze

      def initialize(rows, history, mode)
        @mode = mode
        build_layer(rows, history, mode) { |text, _line, _position| text }
      end

      def instruction = full? ? "Annule un geste ou efface les repères." : INSTRUCTIONS.fetch(mode)
      def placed = selected.map { |i| @labels.fetch(i) }

      def observations
        return ["Trajet · #{placed.join(' → ')}"] if mode == :route && selected.any?

        placed.map { |text| "Repère · #{text}" }
      end

      private

      def verb(index)
        return "Retirer le repère" if marked?(index)

        { route: "Passer par", cards: "Agrandir", compare: "Rapprocher" }.fetch(mode, "Marquer")
      end
    end
  end
end
