# frozen_string_literal: true

module MekaV2
  module Pupil
    class ReasoningMarks < PencilLayer
      attr_reader :mode

      INVITATIONS = {
        evidence: "Touche un indice pour le souligner.",
        compare: "Touche deux éléments pour les rapprocher.",
        links: "Touche deux éléments pour les relier.",
        picture: "Touche un élément pour le marquer.",
        grid: "Touche une case pour suivre sa ligne et sa colonne.",
        sort: "Touche les cartes que tu veux réunir.",
        pattern: "Touche les éléments pour former ta suite.",
        route: "Touche les lieux dans l’ordre de ton trajet.",
        legend: "Touche un dessin pour le marquer."
      }.freeze

      def initialize(table, moves, mode, view, panels: false)
        @mode = mode
        # Existing cell marks must never silently move to a different drawing.
        @panels = panels && moves.none? { |move| move.start_with?("notes_#{view}:") }
        positions = whole_cards? || @panels ? table.rows.map { |row| [row.join(" · ")] } : table.positions
        build_layer(positions, moves, @panels ? "panels_#{view}" : "notes_#{view}") { |value, _, _| value }
      end

      def panels? = @panels

      def instruction = full? ? "Annule un geste ou efface les repères." : INVITATIONS.fetch(mode)
      def whole_cards? = mode == :sort
      def arrange? = whole_cards? || mode == :pattern
      def paired? = %i[compare links].include?(mode)
      def groups = paired? ? selected.each_slice(2).to_a : []
      def places = selected.map { |i| @labels.fetch(i) }

      def observations
        return groups.map { |pair| @labels.values_at(*pair).join(" ↔ ") } if paired?
        return places.map { |label| "Carte mise de côté · #{label}" } if whole_cards?
        return ["Suite · #{places.join(' → ')}"] if mode == :pattern && selected.any?

        places.map { |label| "Repère · #{label}" }
      end

      private

      def verb(index)
        return marked?(index) ? "Replacer" : "Mettre de côté" if whole_cards?
        return "Enlever le repère" if marked?(index)

        paired? && selected.size.odd? ? "Relier" : "Marquer"
      end
    end
  end
end
