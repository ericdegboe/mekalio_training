# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # All positions are in the figure's coordinates. Overlaying a tool must not
      # change any point or add a target to the child's work surface.
      class DraftingTools
        def initialize(plot)
          @plot = plot
        end

        def compass(pivot, tip, sweep: 36)
          dx, dy = difference(pivot, tip)
          radius = Math.hypot(dx, dy)
          return if radius.zero?

          angle = Math.atan2(dy, dx) * 180 / Math::PI
          inside = room(pivot, tip) < 0 ? -1 : 1
          rise = inside * [radius * 0.44, @plot.size * 2].min
          draw(:compass, pivot, angle, radius: radius, rise: rise, sweep: sweep)
        end

        def ruler(a, b, divisions: nil)
          dx, dy = difference(a, b)
          length = Math.hypot(dx, dy)
          return if length.zero?

          depth = [@plot.size * 0.54, length * 0.18].min
          draw(:ruler, a, Math.atan2(dy, dx) * 180 / Math::PI,
            length: length, depth: depth, direction: room(a, b), divisions: divisions)
        end

        # The other arm of the square stays perpendicular to the first arm,
        # including when the vertex being tested is not a right angle.
        def square(vertex, along, towards, size: nil)
          dx, dy = difference(vertex, along)
          return if dx.zero? && dy.zero?

          x, y = difference(vertex, towards)
          direction = dx * y < dy * x ? -1 : 1
          length = size || [@plot.size * 1.85, Math.hypot(dx, dy)].min
          draw(:set_square, vertex, Math.atan2(dy, dx) * 180 / Math::PI, length: length, direction: direction)
        end

        def fold(axis, outline)
          a, b = axis
          dx, dy = difference(a, b)
          radians = Math.atan2(dy, dx)
          along, across = Math.cos(radians), Math.sin(radians)
          points = outline.map do |point|
            x, y = difference(a, point)
            [along * x + across * y, along * y - across * x].join(",")
          end
          draw(:fold_2d, a, radians * 180 / Math::PI, points: points.join(" "))
        end

        private

        def difference(a, b) = [b[0] - a[0], b[1] - a[1]]

        def room(a, b)
          dx, dy = difference(a, b)
          x, y = difference(a, [@plot.width / 2.0, @plot.height / 2.0])
          dx * y < dy * x ? -1 : 1
        end

        def draw(name, point, angle, **properties)
          transform = "translate(#{point.join(' ')}) rotate(#{angle})"
          @plot.shapes << Sketch::Shape.new(name, { transform: transform }, properties)
        end
      end
    end
  end
end
