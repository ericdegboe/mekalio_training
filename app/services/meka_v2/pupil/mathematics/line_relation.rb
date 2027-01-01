# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class LineRelation < Diagram
        def description = "Droites et directions à comparer."
        def cue = "Touche un trait pour le marquer."

        def build(stage, _example)
          plot = Sketch.new(10, 7)
          case template
          when "through" then through(plot, stage)
          when "match_lines"
            values.drop(1).each_with_index do |direction, i|
              plot.text(2.35 + 5.3 * i, 0.5, %w[A B][i])
              pair(plot, [2.35 + i * 5.3, 3.8], direction, 2.12, stage)
            end
          else pair(plot, [5, 3.5], values[1], 3, stage)
          end
          plot
        end

        private

        def pair(plot, centre, angle, length, stage)
          parallel = values.first == angle
          [values.first, angle].each_with_index do |direction, i|
            anchor = parallel ? plot.ray(centre, direction + 90, i.zero? ? 0.8 : -0.8) : centre
            if stage == 2 && i.zero?
              plot.tools.square(anchor, plot.ray(anchor, direction, length), plot.ray(anchor, direction + 90, length))
            end
            plot.diameter(anchor, direction, length, stage == i + 1 ? "trace" : "stroke")
            plot.target(*plot.ray(anchor, direction, length / 2.0), "Trait #{plot.targets.size + 1}")
          end
        end

        def through(plot, stage)
          point = [5, 2.6]
          angle = values.first
          plot.dot(*point)
          plot.text(5, 1.95, "P")
          base = plot.ray(point, angle % 180 < 90 ? angle - 90 : angle + 90, values[1] / 25.0)
          plot.diameter(base, angle, 4, stage == 1 ? "trace" : "stroke")
          plot.tools.square(base, plot.ray(base, angle, 2), point, size: 2.3) if stage == 2
          values.last(2).each_with_index do |direction, i|
            finish = plot.ray(point, direction, 2.3)
            plot.diameter(point, direction, 2.25, "stroke dash")
            plot.text(*finish, %w[A B][i])
            plot.target(*finish, "Bord #{%w[A B][i]}")
          end
        end
      end
    end
  end
end
