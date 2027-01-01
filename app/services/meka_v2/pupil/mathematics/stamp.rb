# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Every object exposes a face. Drawing a flat print in its place
      # belongs to the demonstration.
      class Stamp < SolidDrawing
        def flat_view = "La face et son empreinte"
        def description = multiple? ? "Une empreinte et trois objets." : "Un objet avec une face colorée."
        def multiple? = template == "match_face"

        def build(stage, example)
          plot = Sketch.new(12, multiple? ? 9 : 6)
          if multiple?
            print_shape(plot, 6, 1.7, values.first)
            rows.each_with_index do |(_, letter, object), i|
              x = 2 + 4 * i
              object_shape(plot, x, 6.1, object)
              chosen = stage > 1 && example.answers.values.first.end_with?(letter)
              plot.text(x, 8.5, letter, chosen ? "ink-focus" : "ink")
            end
          else
            object_shape(plot, stage < 2 ? 6 : 3, 3, values.first)
            print_shape(plot, 9, 3, impression(values.first)) if stage > 1
          end
          plot
        end

        private

        def impression(name)
          case name
          when /dé\z/ then "carré"
          when /tente/ then "triangle"
          when /craies/ then "rectangle"
          when /ronde|cône/ then "disque"
          else raise AdaptiveSupport::Unavailable
          end
        end

        def object_shape(plot, x, y, name)
          form = impression(name)
          if form == "disque"
            plot.circle(x, y + 0.47, 1.1, "paint")
            plot.circle(x, y - 0.55, 1.1, "stroke") if name.include?("ronde")
            [-1.1, 1.1].each do |offset|
              plot.line(x + offset, y + 0.47, name.include?("ronde") ? x + offset : x, y - 1.66)
            end
          else
            face = outline(x - 0.35, y + 0.41, form)
            offset = face.map { |u, v| [u + 0.68, v - 0.85] }
            plot.polygon(offset)
            face.zip(offset).each { |a, b| plot.line(*a, *b) }
            plot.polygon(face, "paint")
          end
        end

        def print_shape(plot, x, y, form)
          return plot.circle(x, y, 1.1, "paint") if form == "disque"

          plot.polygon(outline(x, y, form), "paint")
        end

        def outline(x, y, form)
          return [[x - 1.24, y + 0.84], [x + 1.24, y + 0.84], [x, y - 1.24]] if form == "triangle"

          w, h = form == "carré" ? [1.07, 1.07] : [1.33, 0.665]
          [[x - w, y - h], [x + w, y - h], [x + w, y + h], [x - w, y + h]]
        end
      end
    end
  end
end
