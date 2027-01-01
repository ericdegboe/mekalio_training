# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CoordinateMap < Diagram
        def description = "Quadrillage. Origine en bas à gauche."
        def cue = "Touche des croisements pour y poser des points."

        def build(stage, example)
          plot = Sketch.new(10, 10, join: true)
          plot.axes
          points.each { |name, position| pin(plot, name, position) }
          (0..10).each do |x|
            (0..10).each { |y| plot.target(x, 10 - y, "(#{x}, #{y})") }
          end
          guide(plot, example.answers, stage) if example
          plot
        end

        private

        def pin(plot, name, point)
          x, y = point
          plot.dot(x, y)
          plot.text(x + (x == 10 ? -0.32 : 0.32), y - 0.32, name)
        end

        def points
          @points ||= if values.first.include?("·")
            matrix = values.first.split("/")
            y = matrix.index { |row| row.include?("P") }
            { "P" => [matrix[y].index("P"), y] }
          else
            columns.zip(values).filter_map do |column, value|
              next unless column.match?(/\b[A-Z]\z/) && value.to_s.start_with?("(")

              x, y = value.scan(/\d+/).map(&:to_i)
              [column.last, [x, 10 - y]]
            end.to_h
          end
        end

        def guide(plot, answers, stage)
          if template == "grid_route"
            path = points.values_at(*(answers["ordre"] || points.keys))
            path.each_cons(2).take(stage).each { |p, q| plot.line(*p, *q, "trace") }
          else
            x, y = answers.fetch("horizontal"), 10 - answers.fetch("vertical")
            plot.line(x, y, x, 10, "trace dash")
            plot.line(x, y, 0, y, "trace dash") if stage > 1
            plot.line(*points.values.first, x, y, "trace") unless values.first.include?("·")
            if template == "grid_elbow"
              pin(plot, "B", [x, y])
              plot.line(x, y, *points.fetch("C"), "trace") if stage > 1
            elsif !values.first.include?("·")
              pin(plot, "Q", [x, y])
            end
          end
        end
      end
    end
  end
end
