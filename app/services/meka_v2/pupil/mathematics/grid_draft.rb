# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Decimal and fractional calculations on the general-purpose grid.
      # The versioned workshop continues to use its integer-only alphabet.
      class GridDraft < CalculationDraft
        SIGNS = /\A[0-9 +−×÷=*\/,.()%-]*\z/
      end
    end
  end
end
