# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CartesianDrawing < Diagram
        def show_data? = true
        def cue = "Touche les nœuds du quadrillage pour les relier."
        def description = "Quadrillage numéroté vers la droite et vers le haut."

        private

        def coordinates(pair) = pair.scan(/\d+/).map(&:to_i)
        def midpoint(a, b) = a.zip(b).map { |x, y| (x + y) / 2.0 }

        def plane(points, min: 10)
          x, y = points.transpose
          PlaneGrid.new([min, x.max.ceil + 1].max, [min, y.max.ceil + 1].max)
        end

        def trace(plot, points)
          points.each_cons(2) { |a, b| plot.segment(a, b) }
          points.each_with_index { |p, i| plot.pin(p, ("A".ord + i).chr) }
        end
      end
    end
  end
end
