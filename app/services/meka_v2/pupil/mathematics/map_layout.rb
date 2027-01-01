# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      module MapLayout
        FAMILIES = {
          Courtyard => %w[relative_fixed relative_depth relative_side],
          LoopMap => %w[trace_loop locate_point pick_point],
          ArrowRoute => %w[cell_trip node_trip read_trip],
          Location => %w[cells nodes aligned], GridCopy => %w[square_copy rect_copy corner_copy],
          VillageMap => %w[reseau_atteindre reseau_parcours reseau_modifier],
          CoordinateMap => %w[grid_read grid_elbow grid_route]
        }.freeze
        TYPES = FamilyIndex.build(FAMILIES)

        def self.for(page) = TYPES.fetch(page.template)
      end
    end
  end
end
