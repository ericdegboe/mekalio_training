# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Cylinder < Diagram
        def description = "Paroi et bases circulaires du cylindre."
        def show_data? = true

        def build(stage, _example)
          return unrolled(stage) if stage > 1 && surface?

          plot = cylinder_body(stage)
          level = fill_level(plot)
          mark_parts(plot) if stage.zero?
          plot.line(5, level, 5, 8.5, "trace dash") if stage > 1
          plot
        end

        private

        def cylinder_body(stage)
          plot = Sketch.new(10, 10)
          plot.caption = "Croquis sans échelle"
          plot.line(1, 1.5, 1, 8.5)
          plot.line(9, 1.5, 9, 8.5)
          rim(plot, 8.5, stage.positive? ? "band" : "shape")
          rim(plot, 1.5, "stroke")
          plot.line(radius? ? 5 : 1, 1.5, 9, 1.5, stage.positive? ? "trace" : "stroke")
          plot.dot(5, 1.5)
          plot
        end

        def fill_level(plot)
          return 1.5 unless columns.include?("Hauteur vide")

          level = 1.5 + 7 * values[2].fdiv(values[1])
          rim(plot, level, "shape")
          level
        end

        def mark_parts(plot)
          plot.target(1, 5, "Hauteur")
          plot.target(7, 1.5, radius? ? "Rayon" : "Diamètre")
          plot.target(5, 0.6, "Dessus")
          plot.target(5, 8.5, "Fond")
          plot.target(5, 5, "Paroi")
        end

        def surface? = %w[derouler_cylindre compter_disques convertir_paroi].include?(template)
        def radius? = columns.any? { |label| label.start_with?("Rayon") }

        def rim(plot, y, style)
          plot.path("M 1 #{y} a 4 1.28 0 0 1 8 0 a 4 1.28 0 0 1 -8 0 Z", style)
        end

        def cap_count
          return 0 if template == "derouler_cylindre"

          scene.include?("sans couvercle") ? 1 : 2
        end

        def unrolled(stage)
          measure, height = MeasureScale.common_lengths(values.last(3).first(2), units.last(3).first(2))
          radius = radius? ? measure : measure / 2.0
          length = 2 * Math::PI * radius
          disks = stage == 3 ? cap_count : 0
          y = disks == 2 ? 2 * radius : 0
          plot = Sketch.new(length, height + disks * 2 * radius, inset: length * 0.06)
          plot.rect(0, y, length, height, "band")
          plot.line(0, y, length, y, "trace")
          plot.circle(length / 2.0, y + height + radius, radius, "shape") if disks.positive?
          plot.circle(length / 2.0, radius, radius, "shape") if disks == 2
          plot.caption = ["La paroi déroulée", "La paroi et le fond", "La paroi et les deux disques"][disks]
          plot.instrument = "unfold_3d"
          plot
        end
      end
    end
  end
end
