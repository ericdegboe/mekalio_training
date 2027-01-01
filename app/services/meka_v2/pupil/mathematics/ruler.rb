# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Ruler < Figure
        def partial = "ruler"
        def description = fine? ? "Règle graduée en millimètres." : "Règle graduée en centimètres."
        def fine? = columns.first.end_with?("en mm")
        def drawing? = template == "ruler_draw"
        def ends = @ends ||= values.grep(Integer).first(2)
        def start = ends.first
        def unit = fine? ? 10 : 1
        def count = [((drawing? ? ends.sum : ends.max).to_f / unit).ceil, fine? ? 7 : 12].max
        def item = values.first.is_a?(String) ? values.first.capitalize : "Trait"
        def end_at(marks, stage)
          return ends.last unless drawing?
          return ends.sum if stage > 1

          marks&.selected&.last || start
        end

        def highlighted?(graduation, stage)
          return false if stage.zero?
          return graduation == start if stage == 1

          finish = end_at(nil, stage)
          return graduation == finish if stage == 2

          graduation.between?(start, finish)
        end

        def position(raw) = 100.0 * raw / (count * unit)

        def marks(history)
          labels = (0..count).map { |i| "Graduation #{i} cm" }
          markings(history, labels, cue: "Touche un trait de la règle pour le repérer.")
        end
      end
    end
  end
end
