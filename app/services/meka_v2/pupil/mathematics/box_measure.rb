# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Cut the net to the actual lengths in one common unit. Neither the
      # missing lid nor a unit conversion should be inferred from the answer.
      class BoxMeasure < Diagram
        def description = "Croquis du pavé ou du cube et mesures utiles."
        def show_data? = true

        def build(stage, _example)
          return unfolded(stage) if surface? && stage > 1

          plot = cube? ? BoxSketch.new(6, 6, 6) : BoxSketch.new(9, 5, 6)
          plot.caption = "Croquis sans échelle"
          if stage.zero?
            mark_locations(plot)
          elsif surface?
            plot.face("ABCD")
          else
            plot.face("DCGH")
            plot.edge("AD") if stage > 1
          end
          plot
        end

        private

        def cube? = values.one? || values.first == "Cube"
        def surface? = %w[trier_faces_cube mesurer_faces_pave compter_parois].include?(template)

        def mark_locations(plot)
          plot.mark("ABCD", "Face avant")
          plot.mark("ABFE", "Dessus")
          plot.mark("BCGF", "Côté droit")
          plot.mark("DC", "Longueur")
          plot.mark("CG", "Profondeur")
          plot.mark("AD", "Hauteur")
        end

        def side_lengths
          return Array.new(3, values.first) if cube?

          MeasureScale.common_lengths(values, units)
        end

        def unfolded(stage)
          length, width, height = side_lengths
          plot = NetBand.new([length, width] * 2, [height] * 4, room: width)
          plot.instrument = "unfold_3d"
          plot.caption = "Les quatre parois à plat"
          return plot if stage == 2

          if template != "compter_parois" || question.include?("fond")
            plot.attach(0, false, width, css: "band")
            plot.caption = "Les parois et le fond"
          end
          if scene.match?(/fermé/)
            plot.attach(0, true, width, css: "band")
            plot.caption = "Les parois, le fond et le dessus"
          end
          plot
        end
      end
    end
  end
end
