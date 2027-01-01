# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # For an unknown mass only the tilt is observable. Never put the initial
      # counts of a solved scale into HTML, descriptions or pupil actions.
      class Balance < Figure
        Pan = Data.define(:name, :box, :weights)
        Beam = Data.define(:left, :right, :tilt) do
          def description
            state = case tilt
            when -1 then "Plateau gauche plus bas."
            when 1 then "Plateau droit plus bas."
            else "Les deux plateaux sont au même niveau."
            end
            "À gauche, #{left.name}. #{right_description} #{state}"
          end

          def right_description
            return "À droite, #{right.name}." if right.name && right.name != "Vide"

            "Poids en grammes, #{right.weights.any? ? right.weights.join(", ") : "aucun"}."
          end
        end

        def label = "Marquer les plateaux"
        def partial = "balance"
        def state(marks) = beams(marks, 0).map(&:description).join(" ")
        def description = state(nil)
        def weighing? = page.task.weighing?
        def adding? = template == "complete_kg"
        def parcels? = columns.first == "Paquet"

        def marks(history)
          return Weights.new(view, history, weights) if weighing? || adding?

          labels = beams(nil, 0).flat_map.with_index(1) do |beam, n|
            ["Balance #{n} · gauche · #{beam.left.name}", "Balance #{n} · droite · #{beam.right.name}"]
          end
          markings(history, labels, cue: "Touche un plateau pour le marquer.")
        end

        def beams(marks, stage)
          return [balance(marks, stage)] if weighing? || adding?
          return [boxes] if parcels?

          rows.map do |left, low, right, high|
            Beam.new(Pan.new(left, nil, []), Pan.new(right, nil, []), high <=> low)
          end
        end

        private

        def source = page.task.exercise.payload.dig("source", "support")

        def weights
          return [500, 250, 100, 50] if adding?

          source.fetch("columns").map { |label| Integer(label[/\d+/]) }
        end

        def box(row) = Pan.new(row.first.capitalize, row[1], [])

        def boxes
          order = ["en haut", "à niveau", "en bas"]
          a, b = rows
          tilt = order.index(b.last) <=> order.index(a.last)
          Beam.new(box(a), box(b), tilt)
        end

        def solution
          counts = source.fetch("rows").first
          return counts.grep(Integer) if adding?

          weights.zip(counts).flat_map { |mass, count| Array.new(count, mass) }
        end

        def balance(marks, stage)
          target = adding? ? 1000 : solution.sum
          placed = adding? ? solution : []
          placed = placed + Array(marks&.placed)
          if stage > 1
            placed = adding? ? placed + [target - placed.sum] : solution
          end
          left = Pan.new(adding? ? "1 kg" : "Sachet", "petit", [])
          right = Pan.new(placed.empty? ? "Vide" : nil, nil, placed)
          Beam.new(left, right, placed.sum <=> target)
        end
      end
    end
  end
end
