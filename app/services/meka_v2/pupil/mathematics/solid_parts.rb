# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class SolidParts < SolidDrawing
        def description = "Boîte transparente avec des repères orange."
        def cue
          return "Touche la boîte pour la faire tourner." if rotating?

          "Touche les éléments que tu as comptés."
        end

        def marks(history)
          return super unless rotating?

          QuarterTurn.new(view, history, cue: cue)
        end

        def sheets(stage, example, marks)
          return [box(marks.turn)] if rotating? && stage.zero? && marks
          super
        end

        def flat_view = faces? ? "Les faces à plat" : "La boîte retournée"

        def build(stage, _example)
          return unfolded if stage == 2 && faces?

          plot = box(stage == 2 ? 2 : 0)
          return plot if rotating?

          parts.each_with_index { |part, i| plot.mark(part, "Repère #{i + 1}") }
          plot.highlight((0...parts.size).to_a) if stage == 3
          plot
        end

        private

        def rotating? = template == "spot"
        def faces? = columns.last.start_with?("Faces")
        def parts
          return BoxSketch::FACES.values if faces?
          return BoxSketch::EDGES if template == "edges"

          ("A".."H").to_a
        end

        def box(turn)
          plot = BoxSketch.new(*values.take(3), turn: turn)
          highlight(plot)
          plot.target(plot.width / 2, plot.height / 2, "Tourner") if rotating?
          plot
        end

        def highlight(plot)
          tags = values.last
          if faces?
            tags.each_char { |letter| plot.face(BoxSketch::FACES.fetch(letter)) }
          elsif rotating?
            case tags.length
            when 1 then plot.corner(tags)
            when 2 then plot.edge(tags)
            else plot.face(tags)
            end
          elsif template == "edges"
            tags.split.each { |edge| plot.edge(edge) }
          else
            tags.each_char { |letter| plot.corner(letter) }
          end
        end

        def unfolded
          plot = Sketch.new(8, 6)
          { "L" => [0, 2], "F" => [2, 2], "R" => [4, 2], "B" => [6, 2],
            "T" => [2, 0], "D" => [2, 4] }.each do |letter, pos|
            plot.rect(*pos, 2, 2, values.last.include?(letter) ? "paint" : "shape")
          end
          plot
        end
      end
    end
  end
end
