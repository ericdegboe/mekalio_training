# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The arc uses a proportion of the actual whole, which may be a half
      # disk. Only publicly labelled angles are printed before demonstration.
      class Sectors < Figure
        Sector = Data.define(:name, :label, :angle, :colour, :path, :centre)
        COLOURS = %w[#80b9ed #ffcf55 #9cd9be #e7a5a0].freeze
        def partial = "sectors"
        def description = half? ? "Demi-disque en secteurs." : "Disque en secteurs."
        def half? = scene.include?("demi-disque")
        def whole = half? ? 180 : 360
        def wheel? = display == "chart.wheel"
        def numbers? = columns.first == "Nombre A"

        def marks(history)
          markings(history, sectors.map(&:name), cue: "Touche les secteurs à comparer.") if wheel?
        end

        def sectors
          @sectors ||= begin
            start = 180
            angles.map.with_index do |angle, i|
              finish = start + angle
              arc = "M 150 150 L #{at(start)} A 143 143 0 #{angle > 180 ? 1 : 0} 1 #{at(finish)} Z"
              position = point(start + angle / 2.0, 100)
              start = finish
              name = (65 + i).chr
              colour = wheel? && !numbers? ? COLOURS[i % 2] : COLOURS[i]
              Sector.new(name, numbers? ? values[i] : name, angle, colour, arc, position)
            end
          end
        end

        private

        def angles
          return values.last(3) if numbers?
          return values if wheel?

          a, b = values.take(2).map { |n| units.first == "%" ? whole * n / 100.0 : n }
          [a, b, whole - a - b]
        end

        def at(angle) = point(angle, 143).join(" ")

        def point(angle, radius)
          radians = angle * Math::PI / 180
          [Math.cos(radians), Math.sin(radians)].map { |v| (150 + v * radius).round(3) }
        end
      end
    end
  end
end
