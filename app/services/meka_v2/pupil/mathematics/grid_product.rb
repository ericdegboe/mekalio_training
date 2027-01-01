# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The number of printed rectangles depends on the first fraction.
      # A vertical and a horizontal stroke expose their intersection.
      class GridProduct < Diagram
        def description = "Rectangles divisés en colonnes et en lignes."
        def cue = "Touche une colonne, puis une ligne pour les colorier."
        def fractions = @fractions ||= values.take(2).map { |value| value.split("/").map(&:to_i) }
        def width = fractions.first.last
        def height = fractions.last.last
        def count = (fractions.first.first.fdiv(width)).ceil

        def build(stage, _example)
          plot = Sketch.new(count * (width + 1) - 1, height)
          count.times do |i|
            left = i * (width + 1)
            plot.grid(1, x: left, w: width)
            width.times do |x|
              plot.target(left + x + 0.5, -0.43, "Rectangle #{i + 1}, colonne #{x + 1}")
              plot.dot(left + x + 0.5, -0.43)
            end
          end
          height.times do |y|
            plot.dot(-0.42, y + 0.5)
            plot.target(-0.42, y + 0.5, "Ligne #{y + 1}")
          end
          if stage.positive?
            paint(plot, (0...fractions.first.first).to_a, stage > 1 ? (0...fractions.last.first).to_a : [])
          end
          plot
        end

        def annotate(plot, marks)
          columns, rows = marks.selected.partition { |n| n < count * width }
          paint(plot, columns, rows.map { |n| n - count * width })
        end

        private

        def paint(plot, columns, rows)
          rows.each { |y| count.times { |i| plot.rect(i * (width + 1), y, width, 1, "band") } }
          columns.each do |c|
            x = c + c / width
            plot.rect(x, 0, 1, height, "shape")
            rows.each { |y| plot.rect(x, y, 1, 1, "overlap") }
          end
        end
      end
    end
  end
end
