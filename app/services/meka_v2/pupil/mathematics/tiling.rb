# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Tiling < Diagram
        def hundred? = display == "geometry.hundred" || template == "area_scale"
        def width = hundred? ? 10 : values[0]
        def height = hundred? ? 10 : values[1]
        def description = hundred? ? "Grille de dix lignes et dix colonnes." : "Pavage de carreaux égaux."
        def cue = hundred? ? "Touche une case pour colorier jusque-là." : "Touche des cases pour les marquer."

        def build(stage, example)
          raise AdaptiveSupport::Unavailable unless [width, height].all? { |side| side.is_a?(Integer) && side.between?(1, 100) }

          plot = Sketch.new(width, height, inset: 0.35)
          height.times do |row|
            width.times do |column|
              next if missing?(row, column)

              plot.rect(column, row, 1, 1, "guide")
              plot.target(column + 0.5, row + 0.5, "Ligne #{row + 1}, case #{column + 1}")
            end
          end
          teach(plot, stage, example) if example
          plot
        end

        def annotate(plot, marks)
          selected = marks.selected
          selected = (0..selected.last) if hundred? && selected.any?
          selected.each { |i| shade(plot, i) }
        end

        private

        def missing?(row, column)
          !hundred? && values.size == 4 && column >= width - values[2] && row < values[3]
        end

        def shade(plot, i)
          target = plot.targets.fetch(i)
          plot.rect(target.x - 0.5, target.y - 0.5, 1, 1, "shape")
        end

        def first_mark(n)
          return n / 10 * 10 unless (n % 10).zero?

          # One row is one tenth. Show the unit of comparison before counting.
          n == 10 ? 0 : 10
        end

        def teach(plot, stage, example)
          count = plot.targets.size
          if template == "part_sur_cent"
            n = values.first.is_a?(Integer) ? values.first : example.answers.values.first
            count = stage == 1 ? first_mark(n) : n
          elsif stage == 1
            count = width - (values.size == 4 ? values[2] : 0)
          end
          count.times { |i| shade(plot, i) }
        end
      end
    end
  end
end
