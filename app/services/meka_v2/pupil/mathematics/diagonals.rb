# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Diagonals < CartesianDrawing
        def build(stage, _example)
          return diamond(stage) unless columns.first == "AO"

          left, right, up, down, opening = values
          size = [left, right, up, down].max
          plot = Sketch.new(2 * size, 2 * size, inset: size * 0.21, join: true)
          o = [size, size]
          b = plot.ray(o, 180 - (opening || 90), up)
          d = plot.ray(o, -(opening || 90), down)
          corners = [[size - left, size], b, [size + right, size], d]
          plot.polygon(corners)
          corners.each_with_index do |p, i|
            name = %w[A B C D][i]
            plot.line(*o, *p, stage == i % 2 + 1 ? "trace" : "stroke dash")
            plot.target(*p, name)
            plot.text(p.first, p.last - 0.5 * plot.size, name)
          end
          plot.text(size + 0.48 * plot.size, size + 0.38 * plot.size, "O")
          plot
        end

        private

        def diamond(stage)
          x, y, across, high = values
          points = [[x - across / 2, y], [x, y + high / 2], [x + across / 2, y], [x, y - high / 2]]
          plot = plane(points)
          plot.pin([x, y], "O")
          plot.segment(points[0], points[2]) if stage.positive?
          plot.segment(points[1], points[3], "trace") if stage > 1
          trace(plot, points) if stage == 3
          plot.outline(points) if stage == 3
          plot
        end
      end
    end
  end
end
