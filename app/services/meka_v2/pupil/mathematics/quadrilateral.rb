# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Quadrilateral < CartesianDrawing
        def build(stage, _example)
          points, missing = vertices
          plot = plane(points)
          if template == "quad_angle" && stage == 2
            plot.tools.square(*points.first(3).values_at(1, 0, 2).map { |point| plot.place(point) })
          end
          positions = points.each_with_index.reject { |_, i| i == missing && stage < 2 }
          if positions.size == 4
            plot.outline(points)
            plot.segment(points[0], points[2], "trace dash") if stage == 3
          else
            positions.each_cons(2) { |(a, i), (b, j)| plot.segment(a, b) if j == i + 1 }
            plot.segment(points[3], points[0]) if missing == 2
          end
          positions.each { |point, i| plot.pin(point, %w[A B C D][i]) }
          plot
        end

        private

        def vertices
          case template
          when "classer_sans_exclure"
            x, y, u, v, bottom, top = values
            [[[x, bottom], [y, bottom], [u, top], [v, top]], nil]
          when "placer_le_sommet"
            a, b, bottom, top_x, top, side = values
            return [[[a, bottom], [b, bottom], [top_x + side, top], [top_x, top]], 2] if side

            complete([a, bottom], [b, bottom], [top_x, top])
          else complete(*rows.map { |row| row.last(2) })
          end
        end

        def complete(a, b, c)
          d = a.zip(b, c).map { |start, finish, end_point| start + end_point - finish }
          [[a, b, c, d], 3]
        end
      end
    end
  end
end
