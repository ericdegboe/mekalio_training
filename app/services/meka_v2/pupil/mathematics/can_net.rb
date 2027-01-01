# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class CanNet < SolidDrawing
        def cue = "Marque les bords et les disques à rapprocher."
        def show_data? = true
        def description = "Patron du cylindre et position des deux disques."

        def build(stage, _example)
          vertical = values.first.include?("vertical")
          r = columns[2].start_with?("Diamètre") ? values[2] / 2.0 : values[2]
          length = 2 * Math::PI * r
          side = values[1]
          w, h = vertical ? [side, length] : [length, side]
          x, y = vertical ? [2 * r, 0] : [0, 2 * r]
          plot = Sketch.new(w + 2 * x, h + 2 * y)
          plot.rect(x, y, w, h, "shape")
          2.times do |i|
            factor = i.zero? ? 0.25 : 0.75
            edge = values[3 + i]
            cx = vertical ? (edge == "gauche" ? r : x + side + r) : length * factor
            cy = vertical ? length * factor : (edge == "haut" ? r : y + side + r)
            name = i.zero? ? "A" : "B"
            plot.circle(cx, cy, r, stage > i ? "band" : "stroke")
            plot.text(cx, cy, name)
            plot.target(cx, cy, "Disque #{name}")
          end
          [[x, y], [x + w, y + h]].each_with_index { |p, i| plot.target(*p, "Bord #{i + 1}") }
          plot
        end
      end
    end
  end
end
