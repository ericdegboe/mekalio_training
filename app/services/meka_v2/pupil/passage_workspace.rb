# frozen_string_literal: true

module MekaV2
  module Pupil
    # A first tap underlines an index. On a link layer a second tap pairs
    # it with another index. Removing a pair never reassigns the other links.
    class PassageWorkspace < PencilLayer
      attr_reader :mode

      INSTRUCTIONS = { mark: "Touche un mot pour le souligner.", links: "Touche deux indices pour les relier.",
        compare: "Touche les passages à rapprocher.", print: "Touche les mots à rapprocher.",
        sequence: "Touche les cartes dans l’ordre que tu choisis.", timeline: "Touche les passages pour les mettre dans l’ordre.",
        speech: "Relie deux indices dans les paroles.", profiles: "Relie un indice à un prénom." }.freeze

      def initialize(page, mode, history, regions: nil)
        @mode = mode
        recorded = history.any? { |move| move.start_with?("#{mode}:") }
        @illustrated = regions.present? && !recorded
        if illustrated?
          return build_layer(regions, history, :panels) { |text, _, _| text }
        end

        # A saved mark is an index in a particular segmentation of the text.
        @compact = %i[mark links speech profiles timeline].include?(mode) && !recorded
        build_layer(material(page), history, @compact ? "phrases_#{mode}" : mode) do |text, line, position|
          "ligne #{line}, repère #{position} « #{text} »"
        end
      end

      def instruction
        return "Annule un geste ou efface le brouillon." if full?
        return "Touche une bulle et un personnage pour les relier." if illustrated?
        return "Touche un autre indice pour les relier." if paired? && selected.size.odd?

        INSTRUCTIONS.fetch(mode)
      end

      def paired? = %i[links speech profiles].include?(mode)
      def illustrated? = @illustrated
      def placed = selected.map { |i| tokens.fetch(i) }

      def observations
        case mode
        when :links, :speech, :profiles then selected.each_slice(2).map { |pair| link_label(pair) }
        when :sequence, :timeline then selected.map.with_index(1) { |i, n| "Carte #{n} · #{@labels.fetch(i)}" }
        when :compare, :print then selected.map { |i| "Comparaison · #{@labels.fetch(i)}" }
        else super
        end
      end

      private

      def material(page)
        parts = PassagePieces.new(page.passage.lines)
        case mode
        when :mark, :links then parts.words(compact: @compact)
        when :speech, :profiles then PassagePieces.new(parts.sentences.flatten).words(compact: @compact)
        when :compare then parts.comparisons
        when :timeline then parts.timeline(elisions: @compact)
        when :sequence then parts.cards(page.fields)
        when :print then page.fields.map { |field| page.numbered? ? page.tiles : field.fetch("options") }
        end
      end

      def tokens = @tokens ||= rows.flatten(1).map(&:last)

      def link_label(pair)
        return "Indice souligné · #{@labels.fetch(pair.first)}" if pair.one?

        "Lien · #{@labels.values_at(*pair).join(' ↔ ')}"
      end

      def verb(index)
        case mode
        when :links, :speech, :profiles
          return "Retirer le repère #{number(index)}" if marked?(index)

          selected.size.odd? ? "Relier à l’indice souligné" : "Souligner"
        when :sequence, :timeline then marked?(index) ? "Reprendre" : "Placer à la suite"
        when :compare, :print then marked?(index) ? "Écarter" : "Rapprocher"
        else super
        end
      end
    end
  end
end
