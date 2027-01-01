# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Courtyard < Diagram
        def cue = "Touche les dessins pour les repérer."
        def description = "Les objets de la cour et leurs positions."
        def fixed? = columns.last == "Touche le banc"

        def build(stage, example)
          plot = Sketch.new(fixed? ? 12 : 10, fixed? ? 8 : 10, inset: 1.1)
          rows.each_with_index do |(name, x, y, detail), i|
            symbol(plot, name, x, y, detail)
            plot.target(x, y, name.capitalize)
            plot.circle(x, y, 0.95, "trace") if focus?(example, name, stage)
          end
          plot
        end

        private

        def focus?(example, name, stage)
          return unless example
          return name == "enfant" || %w[banc arbre].include?(name) if stage == 1

          example.clue?(name, stage) || stage == 3 && example.answers.values.any? { |label| label.to_s.downcase.include?(name) }
        end

        def symbol(plot, name, x, y, detail)
          case name
          when "enfant"
            plot.circle(x, y, 0.54, "shape")
            plot.text(x, y, direction(detail), scale: 1.4)
            plot.caption = "L’enfant regarde #{detail.sub('dos à toi, ', '').sub('face à toi, ', '')}."
          when "arbre"
            plot.line(x, y, x, y + 0.8, "stroke wood")
            plot.circle(x, y - 0.2, 0.64, "tree")
          when "banc" then plot.picture(x, y, "banc", 2.3)
          else plot.picture(x, y, Objects.images(name).first, 1.5)
          end
        end

        def direction(detail)
          { "haut" => "↑", "bas" => "↓", "gauche" => "←", "droite" => "→" }.fetch(detail.split.last)
        end
      end
    end
  end
end
