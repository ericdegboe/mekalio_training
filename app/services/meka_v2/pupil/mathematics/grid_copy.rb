# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The model and the pupil's drawing are separate sheets at the same scale.
      # The given point need not be one of the model's four corners.
      class GridCopy < Diagram
        def description = "Une figure sur quadrillage et un point de départ pour la reproduire."
        def cue = "Pars du point coloré. Touche les autres coins, puis reviens au point."

        def sheets(stage, example, marks) = [model(stage), *super]

        def build(stage, _example)
          plot = sheet("Copie")
          if stage.zero?
            add_targets(plot)
          else
            illustrate(plot, stage)
          end
          plot.circle(*origin, 0.16, "pawn")
          plot
        end

        def annotate(plot, marks)
          path = [origin] + marks.selected.map { |i| plot.targets.fetch(i).then { |p| [p.x, p.y] } }
          trace(plot, path)
        end

        private

        def origin = rows.last.last(2)
        def corners = rows.take(4).map { |row| row.last(2) }

        def copy_corners
          x, y = origin
          xs, ys = corners.transpose
          dx = xs.max - xs.min
          dy = ys.max - ys.min
          dx = -dx if question.include?("gauche")
          dy = -dy if question.match?(/\bhaut\b/)
          [[x, y], [x + dx, y], [x + dx, y + dy], [x, y + dy]]
        end

        def sheet(caption)
          points = corners + copy_corners
          right = points.map(&:first).max
          bottom = points.map(&:last).max
          plot = Sketch.new([7, right + 1].max, [6, bottom + 1].max, join: true)
          plot.caption = caption
          plot.grid
          plot
        end

        def model(stage)
          plot = sheet("Modèle")
          plot.polygon(corners)
          trace(plot, corners.take(stage + 1)) if stage.between?(1, 2)
          plot
        end

        def add_targets(plot)
          (0..plot.height).each do |y|
            (0..plot.width).each do |x|
              label = [x, y] == origin ? "Retour au départ" : "Colonne #{x}, ligne #{y}"
              plot.target(x, y, label)
            end
          end
        end

        def illustrate(plot, stage)
          path = copy_corners
          stage == 3 ? plot.polygon(path, "trace") : trace(plot, path.take(stage + 1))
        end

        def trace(plot, path)
          path.each_cons(2) { |a, b| plot.line(*a, *b, "trace") }
        end
      end
    end
  end
end
