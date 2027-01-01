# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Liquid < Figure
        Set = Data.define(:label, :size, :unit, :ink, :fill)

        def partial = "liquid"
        def description = "Les récipients et leurs niveaux d’eau."
        def transfer? = template == "pour_water"
        def marks(history)
          items = groups.flat_map { |group| (1..group.size).map { |n| "#{group.label} · #{n}" } }
          markings(history, items, cue: "Touche les récipients pour les marquer.", mode: :route)
        end

        def groups
          @groups ||= case template
          when "pour_water" then before_and_after
          when "pour" then [cups(values.first, rows.size, "#{values[2]} L")]
          when "vessels" then rows.map { |name, n, amount| cups(name, n, "#{amount} L") }
          when "half_litre" then [cups("Bidon", values.first, "½ L")]
          when "cups" then pitchers
          else rows.map { |ink, measure, n| cups("Pot #{ink}", n, nil, ink) }
          end
        end

        private

        def cups(name, count, unit, ink = "bleu")
          Set.new(name.capitalize, count, unit, ink, 1)
        end

        def pitchers
          return values.map.with_index { |n, i| cups(%w[A B][i], n, nil) } if values.size == 2

          [cups("Un pichet", values[1], nil)]
        end

        def before_and_after
          levels = { "vide" => 0, "à moitié plein" => 0.5, "plein" => 1 }
          ["Au départ", "À la fin"].flat_map.with_index do |name, i|
            rows.map { |row| Set.new("#{name} · #{row.first}", 1, nil, row.first, levels.fetch(row[i + 1])) }
          end
        end
      end
    end
  end
end
