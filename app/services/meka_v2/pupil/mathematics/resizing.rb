# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Resizing < Diagram
        def description = "Modèle sur quadrillage."
        def cue = "Touche les sommets pour suivre le contour."
        def show_data? = true
        def detail? = template == "transformer_les_details"
        def test? = template == "tester_les_angles"

        def build(stage, _example)
          w, h = values
          points = [[0, h], [w, h], [w, 0], [0, 0]]
          if detail?
            x, y = values[2, 2]
            points = [[0, h], [w, h], [w, h - y], [x, h - y], [x, 0], [0, 0]]
          end
          plot = Sketch.new(w, h, inset: 1, join: true)
          plot.grid
          plot.polygon(points)
          points.each_with_index { |(x, y), i| plot.target(x, y, "Sommet #{i + 1}") }
          if detail?
            plot.text(0, h + 0.65, "0")
            plot.dot(*points[3])
            plot.line(0, h, *points[3], "trace dash") if stage.positive?
          end
          plot
        end

        def sheets(stage, example, marks)
          views = super
          return views unless test?

          w, h, angle = values.last(3)
          radians = angle * Math::PI / 180
          x = h * Math.cos(radians)
          y = h * Math.sin(radians)
          left = [-x, 0].max
          plot = Sketch.new(w + x.abs, y)
          plot.caption = "Copie proposée"
          plot.polygon([[left, y], [left + w, y], [left + w + x, 0], [left + x, 0]])
          plot.text(left + w * 0.32, y * 0.65, "#{angle}°", stage > 1 ? "ink-focus" : "ink")
          views << plot
        end
      end
    end
  end
end
