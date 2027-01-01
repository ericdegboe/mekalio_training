# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Only the child chooses how much of each neighbouring pair to move.
      class PartitionBar < Collection
        def partial = "partition_bar"
        def description = "Les mêmes lots sont représentés par des bandes. La réserve reste à part."
        def sharing? = true
      end
    end
  end
end
