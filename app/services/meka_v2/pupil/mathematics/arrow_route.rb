# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class ArrowRoute < Diagram
        ARROWS = { "haut" => ["↑", 0, -2], "bas" => ["↓", 0, 2],
          "droite" => ["→", 2, 0], "gauche" => ["←", -2, 0] }.freeze

        def cue = "Touche les étapes de ton chemin."
        def arrows = rows.select { |item| item.first == "flèche" }.map { |item| ARROWS.fetch(item[2]) }
        def description = "Quadrillage. Flèches #{arrows.map(&:first).join(' ')}."

        def build(stage, _example)
          plot = Sketch.new(*values.last(2), join: true)
          plot.grid(2)
          plot.caption = arrows.map(&:first).join("  ")
          x, y = rows.find { |row| row.first == "départ" }.last(2)
          draw_track(plot, x, y, stage)
          rows.select { |item| item.first == "dessin" }.each do |_, _, name, a, b|
            plot.picture(a, b, Objects.images(name).first, 1.42)
          end
          plot.circle(x, y, 0.49, "pawn")
          plot
        end

        private

        def draw_track(plot, x, y, stage)
          start = x % 2
          start.step(plot.height, 2) do |j|
            start.step(plot.width, 2) { |i| plot.target(i, j, "Repère #{(i - start) / 2 + 1}, #{(j - start) / 2 + 1}") }
          end
          return if stage.zero?

          length = stage == 1 ? 1 : arrows.size
          arrows.take(length).each do |_, dx, dy|
            plot.line(x, y, x + dx, y + dy, "trace")
            x, y = x + dx, y + dy
          end
          plot.circle(x, y, 0.87, "trace")
        end
      end
    end
  end
end
