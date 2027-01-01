# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Money < Figure
        def partial = "money"
        def label = "Voir les pièces"
        def description = "Les pièces et les billets sont en francs CFA."
        def given? = %w[wallet complete_price].include?(template)

        def show_table?
          return false if template == "wallet"
          return true unless given? && rows.map(&:first).uniq.one?

          !scene.match?(/(?<!\d)#{Regexp.escape(values.first.to_s)}[[:space:]]*(?:F|francs?)\b/i)
        end

        def coins
          case template
          when "wallet", "complete_price" then rows.map(&:last)
          when "exchange" then [values[1]]
          when "pay_exact" then [values.last]
          else [5, 10, 25, 50, 100, 200, 250, 500, 1_000]
          end
        end

        def marks(history)
          labels = coins.map.with_index(1) { |n, i| "Pièce #{i} · #{n} F" }
          return markings(history, labels, cue: "Touche les pièces que tu as comptées.") if given?

          Purse.new(view, history, labels, cue: "Touche une pièce pour la mettre de côté.", verb: "Mettre de côté")
        end

        class Purse < Marks
          def marked?(_index) = false

          private

          def toggle(index) = @selected << index
        end
      end
    end
  end
end
