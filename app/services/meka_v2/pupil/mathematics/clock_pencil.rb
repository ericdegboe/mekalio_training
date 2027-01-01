# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class ClockPencil < Instrument
        attr_reader :position

        def initialize(view, history)
          super(view, history, cue: "Touche un nombre pour poser ton repère.")
        end

        def buttons
          @buttons ||= (1..12).map { |number| "Poser le repère sur le #{number}" } + ["Reculer d’un trait", "Avancer d’un trait"]
        end

        def observations
          return [] unless position

          ["Repère sur la graduation #{position} depuis le 12"]
        end

        private

        def enabled?(index) = index < 12 ? index.next * 5 % 60 != position : position.present?

        def move(index)
          @position = index < 12 ? index.next * 5 % 60 : (position + (index == 12 ? -1 : 1)) % 60
        end
      end
    end
  end
end
