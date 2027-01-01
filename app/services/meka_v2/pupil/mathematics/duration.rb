# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Duration < Figure
        def partial = "duration"
        def label = "Faire des sauts"
        def description = "Ligne du temps graduée en #{scale.join(' et ')}."

        def scale
          return %w[j h] if units.first == "j"
          return %w[min s] if units.first == "min" || values.first.to_s.end_with?(" s")
          return %w[h min s] if units.include?("s") || values.size == 4

          %w[h min]
        end

        def marks(history)
          return unless pencil == "axis.jumps"

          TimeTrail.new(view, history, scale, clock_reading)
        end

        private

        def clock_reading
          return 0 unless values.first.to_s.match?(/\A\d+ h/)

          measurements = values.first.scan(/(\d+) (h|min|s)/).to_h { |value, unit| [unit, value.to_i] }
          measurements.fetch("h") * 3600 + measurements.fetch("min", 0) * 60 + measurements.fetch("s", 0)
        end
      end
    end
  end
end
