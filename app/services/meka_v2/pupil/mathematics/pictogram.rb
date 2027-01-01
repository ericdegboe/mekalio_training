# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Pictogram < Figure
        Line = Data.define(:name, :image, :count)
        def partial = "pictogram"
        def description = "Un pictogramme par ligne. #{legend}"
        def grouped? = values.size == 4
        def legend
          return "Un dessin par objet." unless grouped?

          "1 image = #{values[2]} #{values[3]}#{'s' if values[2] > 1}"
        end

        def lines
          @lines ||= if grouped?
            rows.map { |name, count, _, fruit| Line.new(name, Objects.images(fruit).first, count) }
          else
            rows.group_by(&:first).sort.map do |_, data|
              name = data.first[1]
              Line.new(name.capitalize, Objects.images(name).first, data.size)
            end
          end
        end

        def marks(history)
          items = lines.flat_map { |line| (1..line.count).map { |n| "#{line.name}, dessin #{n}" } }
          markings(history, items, cue: "Touche les images pour les marquer.")
        end
      end
    end
  end
end
