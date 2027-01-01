# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Card layout is derived from the public rows. A rank board has a single
      # marked position. A comparison of two strips must keep both rows intact.
      class Cards < Figure
        Card = Data.define(:name, :face, :scale, :pattern) do
          def self.plain(face, name = nil) = new(name, face, nil, nil)
          def description = [name, face, scale, pattern].compact_blank.join(" ")
        end

        def partial = "cards"
        def description = view == :pattern ? "Des cartes à toucher pour recomposer un motif." : "Les cartes se lisent de gauche à droite."
        def frame(stage, example) = CardFrame.new(self, stage, example)
        def sets = @sets ||= build
        def pattern? = display == "cards.pattern"
        def rank? = grid&.dig("type") == "grille"
        def sorting? = pencil == "cards.sort"
        def timeline? = display == "cards.sequence"
        def span = rows.map(&:last).max
        def offset(index) = sets.take(index).sum(&:size)

        def marks(history)
          titles = sets.flatten.map.with_index(1) { |card, i| "Carte #{i} · #{card.description}" }
          markings(history, titles, **card_actions)
        end

        private

        def card_actions
          return { mode: :sort, verb: "Mettre de côté", cue: "Touche les cartes à mettre ensemble." } if sorting?
          return { mode: :route, verb: "Numéroter", cue: "Touche les cartes pour refaire un morceau du dessin." } if view == :pattern

          { mode: :route, verb: "Numéroter", cue: "Touche les cartes dans l’ordre que tu choisis." }
        end

        def grid = page.task.exercise.payload.dig("source", "support")

        def build
          return ranks if rank?
          return [classified] if display == "cards.sort"
          return [rows.map { |row| Card.plain(nil, row.first) }] if timeline?
          return motifs if pattern?
          return [values.zip(columns).map { |value, label| Card.plain(value, label) }] if rows.one?

          [rows.map { |row| Card.plain(row.last, (row.first if row.many?)) }]
        end

        def ranks
          marked = grid.fetch("squares").map(&:first)
          [Array.new(grid.fetch("columns")) { |i| Card.plain(marked.include?(i) ? "★" : "·") }]
        end

        def classified
          rows.map do |name, shape, colour, size, pattern|
            Card.new(name, "#{shape} #{colour}", size, pattern)
          end
        end

        def motifs
          if rows.each_with_index.all? { |row, index| row.size == 2 && row.first == index + 1 }
            return [rows.map { |row| Card.plain(row.last || "?") }]
          end

          rows.map { |row| row.map { |value| Card.plain(value) } }
        end
      end
    end
  end
end
