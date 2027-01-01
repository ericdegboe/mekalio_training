# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CircleGrid < CartesianDrawing
        def build(stage, _example)
          a = coordinates(values.first)
          b = coordinates(values[1]) if template == "circle_middle"
          centre = b ? midpoint(a, b) : a
          radius = b ? Math.hypot(a.first - centre.first, a.last - centre.last) : opening
          plot = plane([[centre.first + radius, centre.last + radius]], min: 12)
          if b
            plot.pin(a, "A")
            plot.pin(b, "B")
            plot.segment(a, b) if stage.positive?
          end
          plot.pin(centre, "O") if !b || stage > 1
          if stage.positive?
            edge = b || [a.first + radius, a.last]
            plot.segment(centre, edge, "trace") if !b || stage > 1
            plot.tools.ruler(plot.place(a), plot.place(edge)) if stage == 1 && !b
            plot.tools.compass(plot.place(centre), plot.place(edge), sweep: 360) if stage == 2
            plot.circle(centre.first, plot.height - centre.last, radius) if stage > 1
          end
          plot
        end

        private

        def opening = columns[1].start_with?("Diamètre") ? values[1] / 2.0 : values[1]
      end
    end
  end
end
