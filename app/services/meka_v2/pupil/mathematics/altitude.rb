# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Altitude < CartesianDrawing
        def build(stage, _example)
          a, b, c, foot, middle = coordinates_and_feet
          plot = plane([a, b, c])
          plot.outline([a, b, c])
          trace(plot, [a, b, c])
          plot.tools.ruler(plot.place(b), plot.place(c)) if stage == 1
          if stage > 1
            plot.segment(b, foot, "stroke dash")
            plot.segment(a, foot, "trace")
            plot.tools.square(plot.place(foot), plot.place(foot == b ? c : b), plot.place(a))
            plot.pin(foot, "H")
          end
          if stage == 3 && template != "choisir_le_trace"
            plot.segment(a, middle, "trace dash")
            plot.pin(middle, "M") unless foot == middle
          end
          plot
        end

        private

        def coordinates_and_feet
          if columns.first.start_with?("Côté")
            pair = CirclePair.new(*values)
            return vertices(1, pair.base + 1, 1, pair.x + 1, pair.y + 1)
          end

          points = vertices(*values)
          columns.first.start_with?("Ligne") ? points.map(&:reverse) : points
        end

        def vertices(left, right, level, x, y)
          [[x, y], [left, level], [right, level], [x, level], [(left + right) / 2.0, level]]
        end
      end
    end
  end
end
