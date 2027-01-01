# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Interpret each public diagram according to its data schema. Keep the
      # colours, candidate names, unequal widths and starred positions intact.
      class StripData
        delegate :values, :rows, :template, :display, :columns, to: :@figure

        def initialize(figure)
          @figure = figure
        end

        def given
          case template
          when "fair_share" then rows.map { |name, *sizes| Strip.new(name, sizes) }
          when "unit_fraction" then [Strip.new("Galette", values[0], symbols: { values[1] => "★" })]
          when "pick_fraction" then rows.map { |name, n, index| Strip.new(name, n, symbols: { index => "★" }) }
          when "read_parts" then [Strip.new("Bande", values.size, colours: values.each_index.select { |i| values[i] == "bleue" })]
          when "pick_strip" then rows.map { |name, sizes, n| Strip.new(name, sizes.split.map(&:to_i), colours: n) }
          when "complete_strip" then [Strip.new("Bande", values[0], colours: values[1])]
          when "comparaisons" then rows.flat_map { |key, a, b| fractions(["#{key} · Gauche", "#{key} · Droite"], [a, b]) }
          else fractions(%w[A B], values.first(2))
          end
        end

        def references
          return fractions(%w[Ruban Modèle], values.first(2)) if display == "ribbons.model"

          fractions(%w[A B], values.grep(/\A\d+\/\d+\z/).first(2))
        end

        def lengths
          span = rows.map(&:last).max
          rows.map do |colour, from, to|
            pieces = display == "ribbons.units" ? to - from : 1
            Strip.new(colour.capitalize, pieces, colours: pieces, offset: from.fdiv(span),
              length: (to - from).fdiv(span), graduations: span)
          end
        end

        def pieces
          a, b, c = values
          case template
          when "whole"
            return [piece("Morceau", b.split("/").last.to_i, nil)] if b.to_s.include?("/")

            [piece("Morceaux", a / b, a / b)]
          when "unit_test", "join"
            denominator = c.split("/").last.to_i
            [piece("Lot A", denominator, a), piece("Lot B", denominator, b)]
          when "mixed" then [piece("Morceaux", b.split("/").last.to_i, a)]
          when "reconstruire" then [piece("Morceaux", c, a * c + b)]
          else [piece("Morceaux", b, a)]
          end
        end

        private

        def piece(name, denominator, amount)
          Strip.new(name, denominator, limit: amount || denominator)
        end

        def fractions(labels, parts)
          parts.flat_map.with_index { |part, i| Strip.fraction(labels.fetch(i), part) }
        end
      end
    end
  end
end
