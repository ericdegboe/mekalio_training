# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Geometry in centimetres. Keep a true tangency at height zero and
      # distinguish it from two separate or nested circles.
      class CirclePair
        attr_reader :base, :left, :right
        def initialize(base, left, right)
          @base, @left, @right = base, left, right
        end

        def count
          return 0 if base > left + right || base < (left - right).abs
          return 1 if base == left + right || base == (left - right).abs

          2
        end

        def x = (base**2 + left**2 - right**2).fdiv(2 * base)
        def y = Math.sqrt([left**2 - x**2, 0].max)

        def illustration(stage)
          offset = [left, right - base].max
          max_x = [left, base + right].max
          centre = [left, right].max
          plot = Sketch.new(offset + max_x, centre * 2, inset: 1.8)
          plot.line(offset, centre, offset + base, centre)
          plot.circle(offset, centre, left, "stroke dash")
          plot.circle(offset + base, centre, right, "trace dash") if stage > 1
          position_compass(plot, stage, offset, centre) if stage < 3
          plot.text(offset, centre + 1, "A")
          plot.text(offset + base, centre + 1, "B")
          intersections(plot, offset, centre) if stage == 3
          plot
        end

        private

        def position_compass(plot, stage, offset, centre)
          origin = stage == 1 ? offset : offset + base
          radius = stage == 1 ? left : right
          plot.tools.compass([origin, centre], [origin, centre - radius], sweep: 360)
        end

        def intersections(plot, offset, centre)
          return if count.zero?

          plot.dot(offset + x, centre - y)
          return if count == 1

          plot.dot(offset + x, centre + y)
          plot.polygon([[offset, centre], [offset + base, centre], [offset + x, centre - y]])
        end
      end
    end
  end
end
