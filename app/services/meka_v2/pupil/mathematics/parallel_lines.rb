# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class ParallelLines < CartesianDrawing
        def build(stage, example)
          plot = PlaneGrid.new(12, 8)
          rows.each do |name, x, y, u, v|
            if u.is_a?(Numeric)
              picked = stage > 1 && example.answers.value?(name)
              css = picked ? "trace" : (name == "AB" ? "stroke" : "stroke dash")
              plot.segment([x, y], [u, v], css)
              if name == "AB" && stage == 2
                start = plot.place([(x + u) / 2.0, (y + v) / 2.0])
                plot.tools.square(start, plot.place([u, v]), [plot.width / 2.0, plot.height / 2.0])
              end
              plot.pin([u, v], "B") if name == "AB"
            end
            plot.pin([x, y], name == "AB" ? "A" : name)
          end
          plot
        end
      end
    end
  end
end
