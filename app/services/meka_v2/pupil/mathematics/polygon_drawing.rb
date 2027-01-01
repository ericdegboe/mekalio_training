# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class PolygonDrawing < Diagram
        CENTRE = [5, 5].freeze

        def show_data? = true
        def description = drawn? ? "Un polygone avec ses sommets repérés." : "Cercle et repères du polygone."
        def cue = drawn? ? "Touche les sommets que tu veux relier." : "Touche le cercle pour relier tes repères."

        def build(stage, _example)
          return polygon(stage) if drawn?

          plot = Sketch.new(10, 10, join: true)
          plot.circle(*CENTRE, 5)
          plot.dot(*CENTRE)
          plot.text(5, 5.45, "O")
          0.step(355, 5) { |n| plot.target(*plot.ray(CENTRE, n, 5), "#{n}°") }
          steps = sector_angles
          steps.each { |n| plot.line(*CENTRE, *plot.ray(CENTRE, n, 5), "stroke dash") } if sectors?
          build_sides(plot, stage, steps) if stage.positive?
          plot
        end

        private

        def drawn? = template == "verifier_la_regularite"
        def sectors? = columns.first.start_with?("Nombre de secteurs")

        def sector_angles
          return Array.new(values.first) { |i| i / 2 * values.last(2).sum + i % 2 * values[2] } if sectors?

          spacing = columns.first.start_with?("Rayon") ? 45 : 60
          (0...360).step(spacing).to_a
        end

        def build_sides(plot, stage, steps)
          points = steps.map { |n| plot.ray(CENTRE, n, 5) }
          plot.line(*CENTRE, *points.first, "trace")
          plot.tools.compass(CENTRE, points.first, sweep: 360) if stage == 1
          plot.tools.ruler(points[0], points[1]) if stage == 2
          plot.line(*points[0], *points[1], "trace") if stage > 1
          plot.polygon(points) if stage == 3
        end

        def polygon(stage)
          hexagon = columns.first == "Chaque côté"
          angles = hexagon ? [values[1], values[1], values[2]] * 2 : [values[2]] * 8
          sides = hexagon ? [values.first] * 6 : values.first(2) * 4
          plot = Sketch.new(10, 10, join: true)
          vertices = walk(plot, angles, sides)
          plot.polygon(vertices)
          plot.tools.compass(vertices.first, vertices[1]) if stage == 1
          plot.tools.ruler(vertices[1], vertices[2]) if stage == 2
          vertices.each_with_index do |point, i|
            name = ("A".ord + i).chr
            plot.target(*point, name)
            plot.text(*point, name)
            plot.line(*point, *vertices[i - 1], "trace") if stage > 1 && i.odd?
          end
          plot
        end

        def walk(plot, angles, lengths)
          heading = 0
          points = [[0, 0]]
          lengths[0...-1].each_with_index do |length, i|
            points << plot.ray(points.last, heading, length)
            heading += 180 - angles[i + 1]
          end
          xs, ys = points.transpose
          factor = 9.fdiv([xs.max - xs.min, ys.max - ys.min].max)
          points.map { |x, y| [0.5 + (x - xs.min) * factor, 0.5 + (y - ys.min) * factor] }
        end
      end
    end
  end
end
