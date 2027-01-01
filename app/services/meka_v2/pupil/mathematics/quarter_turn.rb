# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class QuarterTurn < Instrument
        def turn = @history.size % 4
        def buttons = ["Faire tourner la boîte"]
        def observations = @history.empty? ? [] : ["Rotation · #{turn * 90}°"]

        private

        def move(_index) = nil
      end
    end
  end
end
