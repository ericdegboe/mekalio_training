# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Weights < Instrument
        attr_reader :placed

        def initialize(view, history, masses)
          @masses = masses
          @placed = []
          super(view, history, cue: "Touche un poids pour le poser à droite.")
        end

        def buttons = @buttons ||= @masses.map { |grams| "Poser #{grams} g" }
        def observations = placed.map { |grams| "Poids posé · #{grams} g" }

        private

        def move(index)
          @placed << @masses.fetch(index)
        end
      end
    end
  end
end
