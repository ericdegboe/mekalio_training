# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class SquareGrid < Diagram
        def description = "Grille pour construire un carré."
        def cue = "Touche la grille pour choisir la longueur du côté."
        def label = "Poser le calcul"
        def count = template == "doubler" ? 1 : 2
        def maximum = [10, *known_sizes].max
        def known_sizes = template == "agrandir" ? [] : values.take(count)

        def build(stage, _example)
          plot = Sketch.new((maximum + 1) * count - 1, maximum, inset: 0.52)
          count.times do |i|
            x = i * (maximum + 1)
            plot.grid(1, x: x, w: maximum)
            0.upto(maximum) do |n|
              plot.target(x + n, maximum - n, "Carré #{i + 1} · côté #{n}")
            end
          end
          if stage.positive?
            solution.first(stage).each_with_index { |side, i| shade(plot, i, side) }
          end
          plot
        end

        def annotate(plot, marks)
          marks.selected.map { |n| n.divmod(maximum + 1) }.to_h.each { |i, n| shade(plot, i, n) }
        end

        private

        def solution
          return known_sizes unless template == "agrandir"

          side = Integer.sqrt(values.first)
          [side, values[1] == "+" ? side + values.last : side - values.last]
        end

        def shade(plot, i, side)
          left = i * (maximum + 1)
          plot.rect(left, maximum - side, side, side, "shape") unless side.zero?
          plot.text(left + maximum / 2.0, maximum / 2.0, side, "ink-focus")
        end
      end
    end
  end
end
