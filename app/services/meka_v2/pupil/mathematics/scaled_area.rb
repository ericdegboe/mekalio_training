# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class ScaledArea < Diagram
        def show_data? = true
        def description = "Comparaison des surfaces et du changement de taille."

        def build(stage, _example)
          return mosaic(stage) if values.size == 3

          plot = Sketch.new(12, 7)
          plot.caption = "Croquis sans échelle"
          plot.rect(0.3, 2.5, 2.6, 2, "shape")
          plot.rect(5, 1, 6.5, 5, "shape")
          plot.line(0.3, 4.5, 2.9, 4.5, "trace") if stage.positive?
          plot.line(5, 6, 11.5, 6, "trace") if stage.positive?
          plot.line(0.3, 2.5, 0.3, 4.5, "trace") if stage > 1
          plot.line(5, 1, 5, 6, "trace") if stage > 1
          plot
        end

        private

        def mosaic(stage)
          w, h, factor = values
          plot = Sketch.new(w * factor, h * factor)
          plot.grid
          plot.rect(0, 0, w, h, "shape")
          plot.rect(0, 0, w * factor, stage == 1 ? h : h * factor, "trace") if stage.positive?
          plot
        end
      end
    end
  end
end
