# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Evidence < Figure
        def partial = "evidence"
        def description = "Les indices du problème sont sur la feuille."

        def clues
          @clues ||= rows.flat_map.with_index do |row, i|
            row.map.with_index do |value, j|
              name = columns[j].to_s
              [("Ligne #{i + 1}" if rows.many?), name, text(value, j)].compact_blank.join(" · ")
            end
          end
        end

        def marks(history)
          markings(history, clues, cue: "Souligne les données que tu veux garder.", verb: "Souligner")
        end
      end
    end
  end
end
