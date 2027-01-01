# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Bag < Table
        def partial = "bag"
        def inspect_colour?(index, stage)
          return false unless template == "decrire_un_tirage" && stage >= 2

          named = columns.map { |name| question.include?(name.split.last.delete_suffix("s")) }
          named.count(true) == 1 ? named[index] : !named[index]
        end

        def description = "Le contenu du sac et le tableau de ses quantités."
      end
    end
  end
end
