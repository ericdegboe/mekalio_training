# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class LineDrawing < Diagram
        def description = page.task.table_coverage(page.table).description
        def cue = "Touche les points pour les relier."

        def build(stage, example)
          case template
          when "line_type" then path(stage)
          when "straight_path", "paths" then compare(stage)
          else join_points(stage, example)
          end
        end

        private

        def path(stage)
          plot = Sketch.new(6, 6, join: true)
          points = rows.map { |row| row.last(2) }
          if values.first == "arc"
            curve(plot, *points)
          else
            points.each_cons(2) { |a, b| plot.line(*a, *b) }
          end
          endpoints(plot, points.first, points.last, stage)
          plot
        end

        def compare(stage)
          plot = Sketch.new(10, examples.size * 3.3, join: true)
          examples.each_with_index do |(name, kind, a, b, offset), i|
            y = 1.8 + 3.3 * i
            start, stop, middle = [2, y], [9, y + (a - b) * 0.7], [5.5, y - offset]
            plot.text(0.5, y, name)
            case kind
            when "arc", "fil" then curve(plot, start, middle, stop)
            when "coude", "règle"
              plot.line(*start, *middle)
              plot.line(*middle, *stop)
            else plot.line(*start, *stop)
            end
            endpoints(plot, start, stop, stage, name)
          end
          plot
        end

        def examples
          return rows.map { |name, kind, a, b| [name, kind, a, b, 1.35] } if template == "straight_path"

          values.drop(2).each_slice(2).map.with_index do |(h, kind), i|
            [%w[A B][i], kind, values[1], values[1], (h - values[1]) * 0.64]
          end
        end

        def curve(plot, a, mid, b)
          plot.path("M #{a.join(' ')} Q #{mid.join(' ')} #{b.join(' ')}")
        end

        def endpoints(plot, start, stop, stage, name = nil)
          [start, stop].each_with_index do |point, i|
            plot.dot(*point)
            endpoint = i.zero? ? "Départ" : "Arrivée"
            plot.target(*point, [endpoint, name].compact.join(" du tracé "))
            plot.text(point.first + (i.zero? ? -0.46 : 0.46), point.last, %w[A B][i]) unless template == "paths"
          end
          plot.tools.ruler(start, stop) if stage == 2
          plot.line(*start, *stop, "trace dash") if stage > 1
        end

        def join_points(stage, example)
          locations = points
          plot = Sketch.new([10, *locations.values.map(&:first)].max, [10, *locations.values.map(&:last)].max, join: true)
          locations.each do |letter, (x, y)|
            plot.dot(x, plot.height - y)
            plot.text(x - 0.45, plot.height + 0.34 - y, letter)
            plot.target(x, plot.height - y, "Point #{letter}")
          end
          draw_segment(plot, locations, stage, example) if stage > 1
          plot
        end

        def points
          return rows.to_h { |name, x, y| [name, [x, y]] } if template == "connect"

          points = values.each_slice(2).with_index.to_h { |pair, i| [("A".ord + i).chr, pair] }
          { "O" => [0, 0] }.merge(points)
        end

        def draw_segment(plot, points, stage, example)
          origin = points.keys.first
          destination = template == "rays" ? example.answers.fetch("choix") : points.keys.second
          a, b = [origin, destination].map do |label|
            x, y = points.fetch(label)
            [x, plot.height - y]
          end
          plot.tools.ruler(a, b) if stage == 2
          plot.line(*a, *b, "trace")
          plot.circle(*b, 0.35, "trace") if template == "rays" && stage == 3
        end
      end
    end
  end
end
