# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class FrameDrawing < Diagram
        def description = "Cadre et repères sur ses côtés."
        def cue = labelled? ? "Touche les points à relier." : "Touche les côtés que tu compares."
        def labelled? = values[3].is_a?(String)
        def rotation = template == "corners" ? values.last : values[2]
        def angle = template == "corners" ? values[2] : 90

        def build(stage, _example)
          span = Math.hypot(*values.take(2)) + 1
          plot = Sketch.new(span, span, join: labelled?)
          frame = corners(plot)
          plot.polygon(frame)
          plot.tools.ruler(*frame.take(2)) if stage == 1
          plot.tools.square(frame.first, frame[1], frame.last) if template == "corners" && stage == 2
          if labelled?
            labels(plot, frame, stage)
          else
            mark_edges(plot, frame, stage)
          end
          plot
        end

        def annotate(plot, marks)
          return plot.highlight(marks.selected) unless labelled?

          marks.selected.each_slice(2) { |pair| plot.highlight(pair) }
        end

        private

        def corners(plot)
          a = [0, 0]
          b = plot.ray(a, rotation, values[0])
          d = plot.ray(a, rotation - angle, values[1])
          c = plot.ray(b, rotation - angle, values[1])
          corners = [a, b, c, d]
          x, y = corners.transpose.map { |vals| vals.minmax.sum / 2.0 }
          corners.map { |u, v| [u - x + plot.width / 2, v - y + plot.height / 2] }
        end

        def edge_points(frame)
          frame.zip(frame.rotate).flat_map do |a, b|
            [a, [(a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0]]
          end
        end

        def labels(plot, frame, stage)
          names = values[3]
          points = edge_points(frame)
          points.each_with_index do |(x, y), i|
            plot.target(x, y, "Point #{names[i]}")
            plot.dot(x, y)
            plot.text(x, y - plot.size * 0.42, names[i])
          end
          values.drop(4).take(stage).each do |name|
            i = names.index(name)
            far = points[(i + 4) % 8]
            plot.tools.ruler(points[i], far) if stage == 2
            plot.line(*points[i], *far, "trace")
          end
        end

        def mark_edges(plot, frame, stage)
          edge_points(frame).each_slice(2).with_index do |(_, point), i|
            plot.target(*point, "Côté #{i + 1}")
            next if stage.zero?

            plot.text(*point, "#{values[i % 2]} cm")
          end
          plot.angle(frame.first, plot.size, rotation, rotation - angle) if stage > 1
        end
      end
    end
  end
end
