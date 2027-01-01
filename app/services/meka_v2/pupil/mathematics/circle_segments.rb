# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CircleSegments < CartesianDrawing
        def cue = "Touche un cercle pour le marquer."
        def description = "Le même cercle avec les quatre segments proposés."

        def build(stage, example)
          a, b = coordinates(values.first).each_slice(2).to_a
          centre = midpoint(a, b)
          radius = Math.hypot(a.first - centre.first, a.last - centre.last)
          plot = Sketch.new(12, 12)
          values[1, 4].each_with_index do |item, i|
            label = columns[i + 1].split.last
            x, y = 3 + 6 * (i % 2), 3 + 6 * (i / 2)
            plot.target(x, y, label)
            plot.text(x, y - 2.65, label)
            plot.circle(x, y, 2.15)
            plot.dot(x, y)
            plot.tools.compass([x, y], [x + 2.15, y], sweep: 360) if stage == 1 && i.zero?
            points = coordinates(item).each_slice(2).flat_map do |u, v|
              [x + 2.15 * (u - centre.first) / radius, y - 2.15 * (v - centre.last) / radius]
            end
            selected = stage > 1 && example.answers.value?(label)
            plot.line(*points, selected ? "trace" : "stroke")
          end
          plot
        end
      end
    end
  end
end
