# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The middle frame compares a solid with its flat view. For flat objects
      # and spheres this means a projection or an imprint, never a fictitious net.
      class SolidDrawing < Diagram
        def flat_view = "Le patron à plat"

        def drawing(stage, example)
          plot = super
          return plot unless stage == 2

          plot.instrument = "unfold_3d"
          plot.caption ||= flat_view
          plot
        end
      end
    end
  end
end
