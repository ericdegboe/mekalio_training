# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Movement < Diagram
        def description = "Figure et repères sur un quadrillage gradué."
        def cue = "Pose les nouveaux sommets sur le quadrillage."
        def flag? = template.end_with?("_grille")
        def points
          @points ||= if flag?
            rows.to_h { |name, x, y| [name, [x, y]] }
          else
            %w[A B C].zip(values.take(6).each_slice(2)).to_h
          end
        end

        def build(stage, example)
          plot = PlaneGrid.new(14, flag? ? 10 : 12)
          plot.outline(vertices)
          points.each { |letter, pos| plot.pin(pos, letter) }
          draw_reference(plot)
          guide(plot, example.answers, stage) if example
          plot
        end

        private

        def vertices = flag? ? points.values_at("A", "U", "B", "V", "T", "S") : points.values

        def axis
          if flag?
            match = scene.match(/suit la (colonne|ligne) (\d+)/)
            [match[2].to_i, match[1] == "colonne"] if match
          elsif template == "retourner_sur_un_axe"
            [values.last, columns.last.start_with?("Colonne")]
          end
        end

        def draw_reference(plot)
          plot.direction(*axis) if axis
          plot.pin(values.last(2), "O") if template == "tourner_autour_du_centre"
          if template == "deplacer_tous_les_points"
            plot.caption = columns.last(2).zip(values.last(2)).map { |label, n| "#{label} : #{n}" }.join(" · ")
          end
        end

        def guide(plot, answers, stage)
          destination = vertices.map { |point| transform(point, answers) }
          vertices.zip(destination).take(stage == 1 ? 1 : vertices.size).each { |p, q| plot.segment(p, q, "trace dash") }
          return if stage == 1

          if axis && answers["geste"] != "Translation" && stage == 2
            n, vertical = axis
            crease = vertical ? [[n, 0], [n, plot.height]] : [[0, plot.height - n], [plot.width, plot.height - n]]
            plot.tools.fold(crease, vertices.map { |p| plot.place(p) })
          end
          plot.outline(destination, "trace")
          points.keys.zip(destination).each { |name, p| plot.pin(p, "#{name}′") if p }
        end

        def transform(point, answers)
          if axis && answers["geste"] != "Translation"
            value, vertical = axis
            x, y = point
            return vertical ? [2 * value - x, y] : [x, 2 * value - y]
          end
          if template == "tourner_autour_du_centre"
            return point.zip(values.last(2)).map { |n, centre| 2 * centre - n }
          end

          delta = flag? ? flag_delta(answers) : shift
          point.zip(delta).map { |n, d| n + d }
        end

        def flag_delta(answers)
          answers.values_at("colonne", "ligne").zip(points.fetch("T")).map { |a, b| a - b }
        end

        def shift
          dx, dy = values.last(2)
          [columns[-2].include?("gauche") ? -dx : dx, columns.last.include?("bas") ? -dy : dy]
        end
      end
    end
  end
end
