# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class BarPlot < Figure
        def partial = "bar_plot"
        def description = construction? ? "Une grille pour tracer les barres." : "Barres graduées depuis zéro."
        def construction? = display == "chart.construct"
        def tops? = construction? && columns[1] == "Hauteur en pas"
        def names = construction? ? rows.map(&:first) : columns.drop(2).map { |s| s.sub(/ en intervalles?\z/i, "") }
        def count = construction? ? values.last : values.drop(1).max

        def marks(history)
          return BarPencil.new(view, history, names, count) if construction?

          markings(history, names, cue: "Touche les barres à comparer.")
        end

        def tick(level, stage, example)
          return 0 if level.zero?
          return level * step(example) if stage > 1 || construction? && values[2] != "?"
          return values.first if !construction? && level == values[1]
        end

        def height(i, marks, stage, example)
          return values.fetch(i + 2) unless construction?
          return (marks&.heights || [])[i].to_i if stage < 2

          tops? ? rows[i][1] : rows[i][1] / step(example)
        end

        private

        def step(example)
          return values.first / values[1] unless construction?

          values[2] == "?" ? example.answers.fetch("pas") : values[2]
        end
      end
    end
  end
end
