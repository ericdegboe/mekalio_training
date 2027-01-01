# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class AngleSum < Diagram
        def show_data? = true
        def description = "Croquis des angles, sans échelle."
        def cue = "Touche un angle pour le marquer."

        def build(stage, _example)
          plot = Sketch.new(10, 6)
          if template == "demi_tour"
            straight(plot, stage)
          else
            triangle(plot, stage)
          end
          plot
        end

        private

        def straight(plot, stage)
          plot.line(0, 5, 10, 5)
          plot.line(5, 5, 3, 0)
          angles = values[1..3].compact.reject { |a| a == "—" }
          plot.line(5, 5, 8, 0) if angles.size == 3
          positions = angles.size == 3 ? [[2, 4], [5, 2.1], [8.4, 4]] : [[2.5, 3.9], [7.4, 3.7]]
          angles.zip(positions).each { |value, point| portion(plot, point, value, stage) }
          plot.angle([5, 5], 1.55, 0, 180) if stage > 1
        end

        def triangle(plot, stage)
          plot.polygon([[0, 5], [3.5, 0.3], [8, 5]])
          plot.text(0, 5.5, "A")
          plot.text(3.5, -0.2, "B")
          plot.text(8, 5.5, "C")
          portion(plot, [1.6, 4.4], values[1], stage)
          portion(plot, [3.6, 1.64], values[2], stage)
          portion(plot, [6.4, 4.4], values[3], stage)
          return if values.last == "—"

          plot.line(8, 5, 10, 5)
          plot.text(10, 5.5, "D")
          portion(plot, [9, 4.4], values.last, stage)
          plot.angle([8, 5], 0.83, 0, 180) if stage == 1
        end

        def portion(plot, point, value, stage)
          label = value.is_a?(Integer) ? "#{value}°" : value.to_s
          plot.target(*point, label)
          plot.text(*point, label, stage > 1 && value == "X" ? "ink-focus" : "ink")
        end
      end
    end
  end
end
