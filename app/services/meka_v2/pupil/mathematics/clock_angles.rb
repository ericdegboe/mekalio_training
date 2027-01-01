# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class ClockAngles < Diagram
        def description = "Des ouvertures repérées comme sur une horloge."
        def cue = "Touche un angle pour le marquer."

        def build(stage, example)
          specs = values.grep(/\ADu /).map { |text| text.scan(/\d+/).map(&:to_i) }
          copy = template == "angle_copy"
          total = specs.size + (copy ? 1 : 0)
          plot = Sketch.new(10, (total / 2.0).ceil * 5)
          specs.each_with_index do |spec, i|
            clock(plot, i, columns[i], spec, stage)
          end
          if copy
            last = example.answers.values.first if stage > 1
            clock(plot, 1, "Copie", [values[1], last, 8, 8], stage)
          end
          plot
        end

        private

        def clock(plot, index, name, spec, stage)
          a, b, length, other = spec
          middle = [index % 2 * 5 + 2.5, index / 2 * 5 + 2.6]
          plot.circle(*middle, 2.1, "guide")
          plot.target(*middle, name)
          plot.text(middle[0], middle[1] - 2.32, name.sub("Angle ", "").capitalize)
          1.upto(12) { |n| plot.dot(*plot.ray(middle, 90 - 30 * n, 1.96)) }
          plot.line(*middle, *plot.ray(middle, 90 - 30 * a, length * 0.17))
          return unless b

          plot.line(*middle, *plot.ray(middle, 90 - 30 * b, other * 0.17))
          if stage == 2 && template == "angle_class"
            plot.tools.square(middle, plot.ray(middle, 90 - 30 * a, 1.45), plot.ray(middle, 90 - 30 * b, 1.45))
          end
          turn = (b - a + 6) % 12 - 6
          plot.angle(middle, 0.54, 90 - 30 * a, 90 - 30 * (a + turn)) if stage > 1
        end
      end
    end
  end
end
