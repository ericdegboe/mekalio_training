# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Coordinates in exercises increase upwards. Reverse only at the final
      # projection so that distances, axes and actions share the same origin.
      class PlaneGrid < Sketch
        def initialize(columns, rows)
          super(columns, rows, inset: [1.1, columns * 0.065].max, join: true)
          axes
          (0..columns).each do |x|
            (0..rows).each { |y| target(x, rows - y, "(#{x}, #{y})") }
          end
        end

        def segment(a, b, css = "stroke")
          line(*place(a), *place(b), css)
        end

        def outline(points, css = "shape") = polygon(points.map { |p| place(p) }, css)

        def pin(point, label)
          x, y = place(point)
          dot(x, y)
          text(x + (x == width ? -0.34 : 0.34) * size, y - 0.32 * size, label)
        end

        def direction(value, vertical)
          ends = vertical ? [[value, 0], [value, height]] : [[0, value], [width, value]]
          segment(*ends, "stroke dash")
        end

        def place(point) = [point.first, height - point.last]
      end
    end
  end
end
