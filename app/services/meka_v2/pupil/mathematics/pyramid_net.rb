# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class PyramidNet < SolidDrawing
        def show_data? = true
        def cue = "Marque les faces que tu veux suivre au pliage."
        def description = "Polygone central et triangles du patron."

        def build(stage, _example)
          return attached(stage) if template == "verifier_la_fermeture"

          n, side, length, special = dimensions
          radius = side / (2 * Math.sin(Math::PI / n))
          span = radius + [length, special].max
          plot = Sketch.new(2 * span, 2 * span)
          origin = [span, span]
          plot.target(*origin, "Base")
          corners = Array.new(n) { |i| plot.ray(origin, 180 - (2 * i - 1) * 180.0 / n, radius) }
          plot.polygon(corners, stage.positive? ? "band" : "shape")
          corners.zip(corners.rotate).each_with_index do |(a, b), i|
            edge = i.zero? ? special : length
            distance = radius * Math.cos(Math::PI / n) + Math.sqrt(edge**2 - side**2 / 4.0)
            angle = 180 - 360.0 * i / n
            plot.polygon([a, b, plot.ray(origin, angle, distance)], stage > 1 ? "trace" : "shape")
            pos = plot.ray(origin, angle, (radius + distance) / 2.0)
            plot.text(*pos, "T") if i.zero? && template == "raccorder_les_aretes"
            plot.target(*pos, "Triangle #{i + 1}")
          end
          plot
        end

        private

        def dimensions
          if template == "reperer_la_base"
            n, side, length = values
            [n, side, length, length]
          else
            [scene.include?("triangle équilatéral") ? 3 : 4, *values]
          end
        end

        def attached(stage)
          base = values.first
          side = values[1].to_i
          height = Math.sqrt(side**2 - base**2 / 4.0)
          across = 2 * height + base
          plot = Sketch.new(across + side, across)
          centre = height + base / 2.0
          corners = [[height, height], [height + base, height], [height + base, height + base], [height, height + base]]
          plot.polygon(corners)
          plot.target(centre, centre, "Base")
          vertices = [[centre, 0], [across, centre], [centre, across], [0, centre]]
          vertices.each_with_index do |point, i|
            next unless values[2].include?(%w[AB BC CD AD][i])

            plot.polygon([corners[i], corners[(i + 1) % 4], point])
            plot.target(*point, "Triangle #{i + 1}")
          end
          values.drop(3).each_with_index do |place, i|
            join_flap(plot, place, corners, vertices, i, stage)
          end
          corners.each_with_index { |p, i| plot.text(*p, %w[A B C D][i]) }
          plot
        end

        def join_flap(plot, place, corners, vertices, index, stage)
          top = index.zero?
          point = corners.fetch(%w[A B C D].index(place.last))
          apex = vertices[top ? 0 : 2]
          vector = [point.first - apex.first, point.last - apex.last]
          angle = Math.atan2(-vector.last, vector.first) * 180 / Math::PI
          sign = vector.first.negative? == top ? -1 : 1
          turn = 2 * Math.asin(values.first / (2.0 * values[1].to_i)) * 180 / Math::PI
          outer = plot.ray(apex, angle + sign * turn, values[1].to_i)
          plot.polygon([point, apex, outer], stage > index ? "band" : "shape")
          plot.target(*outer, "Triangle ajouté #{index + 1}")
        end
      end
    end
  end
end
