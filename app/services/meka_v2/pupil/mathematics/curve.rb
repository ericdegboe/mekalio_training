# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The ordinates of a survey are values. A journey uses intervals and
      # real distances between samples, including unequal time steps.
      class Curve < Figure
        Point = Data.define(:label, :value, :x, :y)
        def partial = "curve"
        def description = "Des points reliés. En hauteur : #{quantity.downcase}."
        def temporal? = display == "chart.timeline"
        def quantity = temporal? ? units.first : values.first
        def step = temporal? ? values.first : values[1]
        def count = [ordinates.max, 1].max
        def width = [100 / positions.each_cons(2).map { |a, b| b - a }.min * 54, 280].max.ceil

        def marks(history)
          markings(history, labels, cue: "Touche les points que tu veux repérer.")
        end

        def points
          @points ||= labels.each_with_index.map do |label, i|
            level = ordinates[i]
            Point.new(label, level * step, positions[i], 100.0 - 100.0 * level / count)
          end
        end

        def labels
          @labels ||= temporal? ? columns.grep(/ · pas\z/).map { |item| item.delete_suffix(" · pas") } : columns.drop(2)
        end

        def ordinates
          @ordinates ||= temporal? ? values.slice(1, labels.size) : values.drop(2).map { |y| y / step }
        end

        private

        def positions
          @positions ||= begin
            times = labels.map do |label|
              hour, minute = label.scan(/\d+/).map(&:to_i)
              hour ? hour * 60 + minute.to_i : nil
            end
            times = labels.each_index.to_a if times.any?(&:nil?)
            times.map { |n| 100.0 * (n - times.first) / (times.last - times.first) }
          end
        end
      end
    end
  end
end
