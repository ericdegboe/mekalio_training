# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class RightCorner < CartesianDrawing
        def build(stage, example)
          points = values.first(given? ? 3 : 2).map { |value| coordinates(value) }
          plot = plane(points, min: 14)
          trace(plot, points)
          plot.tools.ruler(*points.first(2).map { |point| plot.place(point) }) if stage == 1 && !given?
          if given?
            plot.segment(points.last, points.first)
            mark_corner(plot, points, example.answers.values.first) if stage > 1
          elsif stage > 1
            vertex = example.answers.values_at("horizontal", "vertical")
            plot.pin(vertex, "C")
            plot.segment(points.first, vertex, "trace")
            plot.segment(points.last, vertex) if stage == 3
            mark_corner(plot, [*points, vertex], "A") if stage == 3
          end
          plot
        end

        private

        def given? = template == "right_test"

        def mark_corner(plot, points, name)
          index = %w[A B C].index(name)
          if index.nil?
            points.size.times { |i| plot.tools.square(*points.rotate(i).map { |p| plot.place(p) }, size: 1.2) }
            return
          end

          origin, a, b = points.rotate(index)
          plot.tools.square(*[origin, a, b].map { |point| plot.place(point) })
          left, right = [a, b].map do |point|
            dx, dy = point.zip(origin).map { |x, y| x - y }
            scale = 0.65 / Math.hypot(dx, dy)
            [dx * scale, dy * scale]
          end
          x, y = origin
          corner = [x + left.first + right.first, y + left.last + right.last]
          [left, right].each { |u, v| plot.segment([x + u, y + v], corner, "trace") }
        end
      end
    end
  end
end
