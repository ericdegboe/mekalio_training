# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class BundleExchange < Marks
        attr_reader :tens, :ones

        def initialize(view, history, tens, ones)
          @tens, @ones = tens, ones
          super(view, history, ["Ouvrir un paquet de dix", "Attacher dix bâtonnets"],
            cue: "Touche un paquet pour le défaire ou dix bâtonnets pour les réunir.")
        end

        def controls
          super.reject { |i, _| i == 0 && tens.zero? || i == 1 && ones < 10 }
        end

        def observations
          @history.map { |action| @labels.fetch(action.split(":").last.to_i) }
        end

        private

        def verb(_index) = "Manipuler"

        def toggle(index)
          @tens += index.zero? ? -1 : 1
          @ones += index.zero? ? 10 : -10
          raise AdaptiveSupport::Unavailable if tens.negative? || ones.negative?
        end
      end
    end
  end
end
