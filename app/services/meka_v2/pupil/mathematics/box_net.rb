# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class BoxNet < SolidDrawing
        def cue = "Touche une face du patron pour la marquer."
        def description = "Des faces à plat autour d’une bande."
        def show_data? = true

        def build(stage, example)
          rows.one? ? letter_band(stage, example) : numbered_band(stage, example)
        end

        private

        def letter_band(stage, example)
          widths = values.first.scan(/\d+/).map(&:to_i)
          names = %w[A B C D]
          pieces = values[2, 4].each_slice(2).map do |place, sides|
            [names.index(place.split[1]), place.end_with?("haut"), *sides.scan(/\d+/).map(&:to_i)]
          end
          plot = NetBand.new(widths, [values[1]] * widths.size, room: pieces.map(&:last).max, names: names)
          pieces.each_with_index do |(i, above, width, depth), k|
            plot.attach(i, above, depth, label: %w[E F][k], width: width, css: stage == k + 1 ? "band" : "shape")
          end
          plot.emphasize(names.index(example.answers.fetch("contact"))) if stage > 1
          plot
        end

        def numbered_band(stage, example)
          widths = rows.map { |r| r[1] }
          plot = NetBand.new(widths, rows.map { |r| r[2] }, room: widths.max)
          rows.each_with_index do |(_, _, _, place, blank), i|
            depth = widths[(i + 1) % widths.size]
            plot.attach(i, place == "haut", depth) unless place == "—"
            next unless blank == "ici"

            plot.emphasize(i)
            if stage > 1
              plot.attach(i, example.answers.fetch("place") == "En haut", depth, css: "band")
            end
          end
          plot
        end
      end
    end
  end
end
