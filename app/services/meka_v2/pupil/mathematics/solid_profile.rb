# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class SolidProfile < SolidDrawing
        def flat_view = "Les vues du solide"
        def show_data? = true
        def cue = "Touche une partie pour la marquer."
        def description = "Vue de profil et base du solide."

        def build(stage, _example)
          return profiles(stage) unless values[2].is_a?(Integer) && columns.size == 5

          plot = Sketch.new(10, 10)
          lower = base(plot, 7.7, values[2])
          upper = values.first.include?("pointe") ? Array.new(lower.size, [5, 0.65]) : base(plot, 2.22, values[2])
          plot.polygon(lower, stage.positive? ? "band" : "shape")
          plot.polygon(upper, stage > 1 ? "band" : "shape") if upper.uniq.many?
          lower.zip(upper).each_with_index do |(a, b), i|
            plot.line(*a, *b, a.last < 7.7 ? "stroke dash" : "stroke")
            plot.target(*a, "Sommet #{i + 1}")
          end
          plot
        end

        private

        def base(plot, y, n)
          Array.new(n) do |i|
            x, dy = plot.ray([5, 0], (360.0 * i + 180) / n, 4.34)
            [x, y + dy * 0.42]
          end
        end

        def profiles(stage)
          plot = Sketch.new(12, 6)
          plot.text(2.8, 0, "De profil")
          plot.text(9.2, 0, "Du dessus")
          if values.first == "Un rectangle"
            plot.rect(0.5, 1.55, 4.6, 3.31, "shape")
          else
            plot.circle(2.8, 3.33, 2.3, "shape")
          end
          plot.target(2.8, 3.33, "Profil")
          plot.circle(9.2, 3.33, 2.3, stage.positive? ? "band" : "shape")
          plot.target(9.2, 3.33, "Dessus")
          plot.line(9.2, 3.33, 11.5, 3.33, "trace") if stage > 1
          plot
        end
      end
    end
  end
end
