# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Fold < Diagram
        def cue = "Pose des points de l’autre côté du pli."
        def description = "Pli tracé sur le quadrillage."
        def test? = template == "fold_test"

        def build(stage, _example)
          extent = [10, *(points + axis).flatten].max
          plot = PlaneGrid.new(extent, extent)
          plot.segment(*axis, "stroke dash")
          draw_shape(plot)
          fold(plot, stage) if stage.positive?
          plot
        end

        private

        def points
          @points ||= (test? ? values.take(4) : values[1, 2]).map { |s| s.scan(/\d+/).map(&:to_i) }
        end

        def axis
          @axis ||= values[test? ? 4 : 0].scan(/\d+/).map(&:to_i).each_slice(2).to_a
        end

        def draw_shape(plot)
          if test?
            plot.outline(points)
          else
            plot.pin(axis.first, "P")
            plot.pin(axis.last, "Q")
            [axis.first, *points, axis.last].each_cons(2) { |a, b| plot.segment(a, b) }
          end
          points.each_with_index { |pos, i| plot.pin(pos, (65 + i).chr) }
        end

        def fold(plot, stage)
          reflected = points.map { |point| mirror(*point) }
          points.zip(reflected).take(stage == 1 ? 1 : points.size).each { |a, b| plot.segment(a, b, "trace dash") }
          return if stage == 1

          if stage == 2
            side = test? ? points : [axis.first, *points, axis.last]
            line = axis.map { |p| plot.place(p) }
            plot.tools.fold(line, side.map { |p| plot.place(p) })
            if template == "fold_slant"
              foot = points.first.zip(reflected.first).map { |a, b| (a + b) / 2.0 }
              plot.tools.square(plot.place(foot), line.last, plot.place(points.first))
            end
          end

          if test?
            plot.outline(reflected, "trace")
          else
            [axis.first, *reflected, axis.last].each_cons(2) { |a, b| plot.segment(a, b, "trace") }
            reflected.each_with_index { |pos, i| plot.pin(pos, "#{(65 + i).chr}′") }
          end
        end

        # Orthogonal projection onto PQ works for diagonal folds as well.
        def mirror(x, y)
          (a, b), (c, d) = axis
          u, v = c - a, d - b
          k = ((x - a) * u + (y - b) * v).fdiv(u * u + v * v)
          [2 * (a + k * u) - x, 2 * (b + k * v) - y]
        end
      end
    end
  end
end
