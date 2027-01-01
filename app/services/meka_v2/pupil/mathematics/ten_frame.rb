# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class TenFrame < Figure
        def partial = "ten_frame"
        def description = "Une boîte de dix cases et des jetons."
        def start = values.first
        def backwards? = start > 10
        def spare = backwards? ? start - 10 : (stock ? values[2] : 0)

        def marks(history)
          labels = (1..10).map { |n| "Case #{n}" } + (1..spare).map { |n| "Jeton à côté #{n}" }
          markings(history, labels, cue: "Touche une case ou un jeton pour l’ajouter ou l’enlever.")
        end

        def present?(index, stage, marks)
          initial = index >= 10 || index < start
          return initial ^ marks.marked?(index) if marks
          return initial if stage < 2
          return index < 10 if stage == 2

          index < (backwards? ? start - values[2] : start + (stock ? spare : 10 - start))
        end

        def size(stage)
          return 10 + spare if stage < 2
          return 10 if backwards? || stage == 2

          10 + [start + spare - 10, 0].max
        end
      end
    end
  end
end
