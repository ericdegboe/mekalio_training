# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Midpoint < Diagram
        def description = "Segment AB gradué."
        def show_data? = true
        def cue = "Touche une graduation sur le segment."
        def direction
          return 90 - 30 * values[2] if template == "mid_build"
          return 90 if values[2] == "Verticale" || values.first == "vertical"
          0
        end

        def build(stage, _example)
          first, last = grades
          span = [last - first, 6].max
          plot = Sketch.new(span, span, inset: [span * 0.15, 1.15].max)
          centre = [span / 2.0, span / 2.0]
          mark_grades(plot, centre, first, last)
          draw_segment(plot, stage)
          ruler(plot, last - first) if stage == 1
          crossing(plot, centre) if template == "mid_test" || columns[2] == "Graduation de P"
          illustrate(plot, centre, stage) if stage > 1
          plot
        end

        private

        def mark_grades(plot, centre, first, last)
          first.upto(last) do |n|
            pos = plot.ray(centre, direction, n - (first + last) / 2.0)
            plot.diameter(pos, direction + 90, plot.width * 0.018)
            plot.target(*pos, "Graduation #{n}")
          end
        end

        def ruler(plot, divisions)
          a, b = plot.targets.first, plot.targets.last
          plot.tools.ruler([a.x, a.y], [b.x, b.y], divisions: divisions)
        end

        def illustrate(plot, centre, stage)
          perpendicular(plot, centre, stage) unless template == "mid_mark"
          plot.circle(*centre, 0.25 * plot.size, "trace")
        end

        def perpendicular(plot, centre, stage)
          if stage == 3
            plot.diameter(centre, direction + 90, plot.width * 0.46, "trace dash")
          elsif %w[dresser_la_mediatrice distinguer_les_partages].include?(template)
            construction_arcs(plot, centre)
          else
            plot.tools.square(centre, plot.ray(centre, direction, plot.width), plot.ray(centre, direction + 90, plot.width))
          end
        end

        def construction_arcs(plot, centre)
          tip = plot.ray(centre, direction + 90, plot.width * 0.35)
          [plot.targets.first, plot.targets.last].each_with_index do |p, index|
            angle = Math.atan2(p.y - tip[1], tip[0] - p.x) * 180 / Math::PI
            radius = Math.hypot(tip[0] - p.x, tip[1] - p.y)
            plot.angle([p.x, p.y], radius, angle - 10, angle + 10, "trace")
            plot.tools.compass([p.x, p.y], tip, sweep: 10) if index == 1
          end
        end

        def grades = values[1] == "Segment" ? [0, values.first] : values.grep(Integer).first(2)

        def draw_segment(plot, stage)
          a, b = plot.targets.first, plot.targets.last
          plot.line(a.x, a.y, b.x, b.y)
          [a, b].each_with_index do |p, i|
            plot.text(*plot.ray([p.x, p.y], direction + 90, -0.65 * plot.size), "#{%w[A B][i]} · #{grades[i]}")
          end
          return unless stage > 1

          plot.line(a.x, a.y, plot.width / 2.0, plot.height / 2.0, "trace")
        end

        def crossing(plot, centre)
          at, angle = template == "mid_test" ? [values[3], 90 - 30 * values[4]] : values[2..3]
          point = plot.ray(centre, direction, at - grades.sum / 2.0)
          plot.diameter(point, angle, plot.width * 0.44, "stroke dash")
        end
      end
    end
  end
end
