# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Prism < Diagram
        def description = "Deux bases de même forme séparées par la hauteur du prisme."
        def show_data? = true

        def build(stage, _example)
          plot = Sketch.new(12, 8)
          points = base
          other = points.map { |x, y| [x + 5, y - 2.5] }
          plot.caption = "Croquis sans échelle"
          plot.polygon(other, stage == 3 ? "band" : "shape")
          points.zip(other).each { |a, b| plot.line(*a, *b) }
          plot.line(*points.last, *other.last, "trace") if stage > 1
          plot.polygon(points, stage.positive? ? "band" : "shape")
          if stage.zero?
            plot.target(*centre(points), "Première base")
            plot.target(*centre(other), "Seconde base")
            plot.target(*centre([points.last, other.last]), "Distance entre les bases")
          end
          plot
        end

        private

        def centre(points) = points.transpose.map { |axis| axis.sum.fdiv(axis.size) }

        def base
          case scene
          when /pentagon/ then [[0, 4], [3, 2.6], [6, 4], [5, 8], [1, 8]]
          when /trapèze/ then [[0, 8], [6, 8], [5, 3], [1, 3]]
          when /losange/ then [[0, 5], [3, 2.5], [6, 5], [3, 7.5]]
          else [[0, 8], [6, 8], [2.5, 3]]
          end
        end
      end
    end
  end
end
