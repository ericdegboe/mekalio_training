# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class VertexPencil < Marks
        def instruction
          return super if full? || selected.empty?

          "Déplace C en le faisant glisser. Observe les deux longueurs."
        end

        def observations = selected.map { |i| "Point C · #{@labels.fetch(i)}" }

        private

        def toggle(index) = @selected = [index]
        def verb(_index) = "Placer C"
      end
    end
  end
end
