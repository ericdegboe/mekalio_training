# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Both schemas encode the positions of the hands. The child's movable
      # pencil is a third, dashed hand; it can never move one of the givens.
      class ClockFace < Figure
        def partial = "clock"
        def label = "Voir la pendule"
        def description = "Une pendule à deux aiguilles et un repère libre."
        def marks(history) = ClockPencil.new(view, history)
        def hour_angle = values.size == 2 ? values.first / 2.0 : values[1] * 30 + minute / 2.0
        def minute_angle = minute * 6
        def minute = values.size == 2 ? values.last * 5 % 60 : values[2] * 5 + values[3]
        def hour = (hour_angle / 30).floor % 12

        def position(n)
          radians = n * Math::PI / 6
          x = (50 + 39 * Math.sin(radians)).round(3)
          y = (50 - 39 * Math.cos(radians)).round(3)
          "left: #{x}%; top: #{y}%"
        end

        def focus?(hour_mark, stage)
          return false if stage.zero?
          return hour_mark % 12 == hour if stage == 1

          stage == 2 ? hour_mark.between?(1, minute / 5) : hour_mark % 12 == hour || hour_mark % 12 == minute / 5
        end
      end
    end
  end
end
