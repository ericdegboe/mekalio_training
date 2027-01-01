module MekaV2
  module Pupil
    # The first choice is a committed observation, before the graded turn.
    # Never put the reading in a hidden element, an alt or a client token.
    class Estimation
      OPTIONS = %w[A B].freeze

      def self.for(payload, study)
        table = payload.dig("source", "support")
        return unless table.is_a?(Hash) && table["columns"] == ["Idée A", "Idée B", "Lecture après le choix"]
        return unless payload.dig("interaction", "fields")&.pluck("id") == %w[idee ecart]

        new(table.fetch("rows").sole, study)
      end

      # Once a measurement is public, only the comparison and difference count.
      def hints(field)
        if field == "ecart"
          ["Compare la mesure et l’idée la plus proche dans la même unité.",
            "Pour trouver l’écart, enlève la plus petite valeur de la plus grande.",
            "Vérifie en ajoutant ton écart à la plus petite valeur. Retrouves-tu la plus grande ?"]
        else
          ["Compare chaque idée à la mesure obtenue. Tu peux changer d’avis.",
            "Regarde les unités avant de comparer les nombres.",
            "Cherche l’écart pour chaque idée. Laquelle a le plus petit écart ?"]
        end
      end

      def initialize(row, study)
        @values = OPTIONS.zip(row.take(2)).to_h
        @reading = row.fetch(2)
        @choice = OPTIONS.find { |option| study&.observations&.include?("estimation:#{option}") }
      end

      attr_reader :choice

      def pending? = choice.nil?
      def measurement = pending? ? nil : @reading
      def option(key) = "#{key} · #{@values.fetch(key)}"

      def fields(original)
        return original unless pending?

        [original.first.merge("label" => "Mon estimation")]
      end

      def statement(step)
        return step.merge("prompt" => step.fetch("prompt").split(" Après la mesure, ", 2).first) if pending?

        { "scene" => step.fetch("scene").split(" Choisis ").first,
          "prompt" => "Quelle idée est la plus proche de la mesure ? Trouve l’écart entre cette idée et la mesure." }
      end

      def observations
        return [] if pending?

        ["Mon estimation · #{option(choice)}", "Mesure obtenue · #{measurement}"]
      end
    end
  end
end
