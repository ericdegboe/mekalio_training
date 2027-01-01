# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Shapes for measurement tasks. The labels come from the public data;
      # constructing an unknown length from the answer would reveal the result.
      class AreaModel < Diagram
        def description = "Schéma de la figure et mesures de l’énoncé."
        def show_data? = true

        def build(stage, _example)
          plot = Sketch.new(12, 7)
          plot.caption = "Croquis sans échelle"
          case columns.first
          when /diagonale|Diagonale|motifs/ then diamond(plot, stage)
          when /Grande base/ then trapezium(plot, stage)
          when /Base du/ then slanted(plot, stage, columns.first.end_with?("triangle"))
          else rectangle(plot, stage)
          end
          plot
        end

        private

        def rectangle(plot, stage)
          square = columns.first.include?("carré")
          inverse = columns.first.include?("Aire")
          length = inverse ? (columns.last == "Longueur" ? text(values.last, 1) : "?") : values.first
          width = inverse ? (columns.last == "Largeur" ? text(values.last, 1) : "?") : values[1]
          start = square ? 3.5 : 1.5
          plot.rect(start, 1, 12 - 2 * start, 5, "shape")
          plot.text(6, 0.37, length)
          plot.text(12 - start, 3.45, width) unless square
          plot.text(6, 3.45, inverse ? text(values.first, 0) : "?")
          plot.line(start, 6, 12 - start, 6, "trace") if stage.positive?
          plot.line(start, 1, start, 6, "trace") if stage > 1
        end

        def slanted(plot, stage, triangle)
          points = [[1, 6], [8, 6], [4, 1]]
          points.insert(2, [11, 1]) unless triangle
          plot.polygon(points)
          plot.line(4, 1, 4, 6, stage.between?(1, 3) ? "trace" : "stroke dash")
          plot.rect(4, 5.45, 0.55, 0.55)
          plot.text(4.5, 6.66, text(values.first, 0))
          columns.each_with_index do |header, i|
            next if i.zero?

            pos = header.include?("incliné") ? [2, 3.3] : [4.6, 3.6]
            plot.text(*pos, values.size == 3 ? header.first : text(values[i], i))
          end
          return if stage < 2

          if triangle
            plot.polygon([[4, 1], [8, 6], [11, 1]], "band")
          else
            plot.polygon([[8, 6], [11, 6], [11, 1]], "band")
          end
        end

        def trapezium(plot, stage)
          plot.polygon([[0.5, 6], [11.5, 6], [8, 1], [3, 1]])
          plot.line(3, 1, 3, 6, "stroke dash")
          plot.rect(3, 5.5, 0.5, 0.5)
          plot.line(0.5, 6, 11.5, 6, "trace") if stage.positive?
          plot.line(3, 1, 8, 1, "trace") if stage.positive?
          plot.line(3, 1, 3, 6, "trace") if stage > 1
          plot.text(6, 6.57, text(values.first, 0))
          plot.text(5.5, 0.43, columns[1] == "Petite base" ? text(values[1], 1) : "?")
        end

        def diamond(plot, stage)
          plot.polygon([[0, 3.5], [6, 0], [12, 3.5], [6, 7]])
          plot.diameter([6, 3.5], 0, 6, stage.positive? ? "trace" : "stroke dash")
          plot.diameter([6, 3.5], 90, 3.5, stage > 1 ? "trace" : "stroke dash")
          plot.rect(0, 0, 12, 7, "stroke dash") if stage > 1
        end
      end
    end
  end
end
