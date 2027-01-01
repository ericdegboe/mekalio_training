# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Protractor < Diagram
        CENTRE = [6, 6].freeze

        def description = "Un rapporteur gradué dans les deux sens."
        def show_data? = true
        def cue = "Touche le bord du rapporteur pour marquer une direction."

        def build(stage, example)
          plot = Sketch.new(12, 6, inset: 1.1)
          instrument(plot)
          plot.instrument = "protractor" if stage.positive?
          if values.first.to_s.start_with?("Côté")
            draw_directions(plot, stage, example)
          else
            draw_bisector(plot, stage)
          end
          scales(plot)
          plot.text(6, 6.6, "O")
          plot
        end

        private

        def instrument(plot)
          plot.angle(CENTRE, 6, 0, 180, "stroke")
          plot.diameter(CENTRE, 0, 6)
          0.step(180, 5) do |angle|
            anchor = plot.ray(CENTRE, angle, 6)
            plot.line(*anchor, *plot.ray(CENTRE, angle, angle % 10 == 0 ? 5.64 : 5.85))
            plot.target(*anchor, "#{angle}° / #{180 - angle}°")
          end
        end

        # Separate the two scales and put their endpoints below the baseline.
        # Only the lettering moves. The hit targets stay on the calibrated arc.
        def scales(plot)
          0.step(180, 30) do |angle|
            centre = angle == 0 || angle == 180 ? [6, 6.6] : CENTRE
            plot.text(*plot.ray(centre, angle, 5.02), angle, "ink scale-blue")
            plot.text(*plot.ray(centre, angle, 3.5), 180 - angle, "ink scale-green")
          end
        end

        def draw_directions(plot, stage, example)
          rows.each_with_index do |(label, angle), i|
            name = label.split.last[-1]
            selected = stage > 1 && example.answers.value?(name)
            if i.zero? || label.start_with?("Côté") || selected
              plot.line(*CENTRE, *plot.ray(CENTRE, angle, 5.9), i.zero? || selected ? "trace" : "stroke")
            end
            plot.text(*plot.ray(CENTRE, angle, 6.58), name)
          end
          plot.angle(CENTRE, 1.7, values[1], rows.last[1]) if stage > 1 && rows.size == 2
        end

        def draw_bisector(plot, stage)
          a, b, mark = angles
          [a, b].each { |angle| plot.line(*CENTRE, *plot.ray(CENTRE, angle, 5.9)) }
          plot.line(*CENTRE, *plot.ray(CENTRE, mark, 5.9), "stroke dash") if mark
          return if stage < 2

          plot.tools.compass(CENTRE, plot.ray(CENTRE, b, 3.25), sweep: b - a) if stage == 2
          half = (a + b) / 2.0
          plot.line(*CENTRE, *plot.ray(CENTRE, half, 5.9), "trace")
          plot.angle(CENTRE, 1.6, a, half)
          plot.angle(CENTRE, 1.91, half, b) if stage == 3
        end

        def angles
          return [0, values.first] if values[1] == "Angle"
          return values.values_at(0, 2, 1) if columns.first.start_with?("Début")

          values
        end
      end
    end
  end
end
