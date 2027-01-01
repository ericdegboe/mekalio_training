# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Lines share one scale. Gaps and overlaps are deliberately preserved.
      class Lengths < Figure
        Piece = Data.define(:start, :finish, :label)
        def partial = "lengths"
        def description = "Segments tracés à la même échelle."
        def sticks? = %w[repeat_length joins standards].include?(template)
        def circles? = %w[lire_les_intersections isoler_la_plus_longue ecarter_le_cas_plat].include?(template)

        def construction(stage)
          case template
          when "isoler_la_plus_longue"
            CirclePair.new(*values.sort.reverse)
          when "ecarter_le_cas_plat"
            a, b = bars
            upper = question.include?("grande")
            limit = upper ? a + b : (a - b).abs
            limit += upper ? -values[2] : values[2] if stage == 3
            CirclePair.new(limit, a, b)
          else CirclePair.new(*values)
          end
        end
        def maximum = lines.flatten.map(&:finish).max

        def lines
          @lines ||= case template
          when "standards" then rows.map { |_, size, step| units_of(size, step) }
          when "repeat_length", "joins" then [rows.map { |name, a, b| Piece.new(a, b, name) }]
          else bars.map { |n| [Piece.new(0, n, "#{n} cm")] }
          end
        end

        def headings
          case template
          when "standards" then rows.map(&:first)
          when "repeat_length", "joins" then [values.first.capitalize]
          else columns
          end
        end

        def marks(history)
          labels = lines.flat_map.with_index do |line, index|
            line.each_index.map { |i| "#{headings[index]}, trait #{i + 1}" }
          end
          markings(history, labels, cue: "Touche les longueurs à comparer.")
        end

        private

        def units_of(size, step)
          (0...size).step(step).map { |n| Piece.new(n, n + step, "") }
        end

        def bars
          template == "ecarter_le_cas_plat" ? values.take(2) : values
        end
      end
    end
  end
end
