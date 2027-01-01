# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Scale < Figure
        def partial = "scale"
        def description = "Comparaison entre le plan et le terrain."

        def distance(name)
          i = columns.index(name)
          i ? text(values[i], i) : "?"
        end
      end
    end
  end
end
