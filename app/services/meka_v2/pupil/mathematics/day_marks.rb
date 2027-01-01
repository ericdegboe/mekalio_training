# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A position denotes the same date on the calendar and on the strip.
      # Retain dates already marked outside the interval when shortening the strip.
      class DayMarks < Marks
        attr_reader :window

        def initialize(history, dates, window)
          labels = dates.map { |day| "#{day.day} #{Calendar::MONTHS[day.month - 1]} #{day.year}" }
          super(:days, history, labels, cue: "Touche les jours pour les marquer.", mode: :route)
          first, last = [window.first, window.last, *selected].minmax
          @window = first..last
        end

        def controls
          super.select { |position, _| position.is_a?(Symbol) || window.cover?(position) }
        end
      end
    end
  end
end
