# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Perimeter < Diagram
        def cue = "Touche les côtés pour suivre le contour."
        def description = "Contour d’une figure."
        def triangle? = template == "triangle_edge"
        def rule? = %w[square rectangle].include?(template)

        def build(stage, example)
          plot = Sketch.new(10, 8, inset: 1.55, join: false)
          plot.caption = rule? ? "Règle en centimètres" : "Croquis"
          draw_rulers(plot) if rule?
          ends = corners
          plot.tools.ruler(*ends.take(2)) if stage == 1 && (rule? || template == "border")
          lengths(example, stage).each_with_index do |label, i|
            a, b = ends[i], ends[(i + 1) % ends.size]
            plot.line(*a, *b, stage.positive? && i < 2 * stage ? "trace" : "stroke")
            x = (a.first + b.first) / 2.0
            y = (a.last + b.last) / 2.0
            plot.target(x, y, "Côté #{i + 1}")
            plot.text(x, y, label) if label
          end
          plot
        end

        def annotate(plot, marks)
          points = corners
          marks.selected.each { |i| plot.line(*points[i], *points[(i + 1) % points.size], "trace") }
        end

        private

        def extent
          case template
          when "square", "square_edge" then [1, 1]
          when "rectangle" then [values[1] - values[0], values[2] - values[0]]
          when "border" then [values[1] * 10, values[2]]
          else [8, 5]
          end
        end

        def corners
          return [[1, 7], [4, 1], [9, 7]] if triangle?

          w, h = extent
          factor = [9.0 / w, 7.0 / h].min
          [[0, 0], [w * factor, 0], [w * factor, h * factor], [0, h * factor]]
        end

        def lengths(example, stage)
          found = stage == 3 ? example.results.last.last : "?"
          case template
          when "triangle_edge" then [text(values[1], 1), text(values[2], 2), found]
          when "border" then ["#{values[1]} dm", "#{values[2]} cm", nil, nil]
          when "square_edge" then [found] * 4
          when "rectangle_edge"
            columns.last == "Longueur" ? [text(values[1], 1), found, nil, nil] : [found, text(values[1], 1), nil, nil]
          else [nil] * 4
          end
        end

        def draw_rulers(plot)
          left, finish, bottom = values
          width, height = corners[2]
          step = width / (finish - left)
          (left..finish).each do |n|
            x = step * (n - left)
            plot.line(x, -0.4, x, -0.1, "guide")
            plot.text(x, -0.83, n)
          end
          (left..(bottom || finish)).each do |n|
            y = step * (n - left)
            plot.line(width + 0.1, y, width + 0.4, y, "guide")
            plot.text(width + 0.89, y, n)
          end
        end
      end
    end
  end
end
