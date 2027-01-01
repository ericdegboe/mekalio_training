module MekaV2
  module Pupil
    # Presentation metadata only. Never guess a unit from a heading, a
    # correction or a neighbouring version of a conversion problem.
    module AnswerUnits
      CHECKED = YAML.safe_load_file(Rails.root.join("config/eleve_answer_units.yml"), freeze: true)
      STANDARD_SEEDS = [1, 2, 3].freeze

      module_function

      def unit(code, field)
        return field["unit"] if field["unit"].present?
        return unless %w[entier decimal].include?(field["type"])

        format = annotation(code, field)
        format.is_a?(Hash) ? format.fetch("unit") : format
      end

      def annotation(code, field)
        mapping = CHECKED[code]
        if !mapping && (match = /\A(.+)-V(\d+)\z/.match(code.to_s))
          mapping = CHECKED[match[1]]
          return unless mapping&.fetch("versions", STANDARD_SEEDS)&.include?(match[2].to_i)
        end
        mapping&.[](field["id"])
      end

      def decimal_measure?(code, field)
        format = annotation(code, field)
        field["type"] == "entier" && format.is_a?(Hash) && format["notation"] == "decimal" &&
          unit(code, field) == format.fetch("unit")
      end

      def display(code, field)
        if code.to_s.start_with?("M-CM1-C10-") && field["id"] == "resultat"
          return field.merge("label" => "Résultat", "type" => "fraction", "irreducible" => true)
        end

        target = unit(code, field)
        return field unless target

        field.merge("unit" => target, "type" => decimal_measure?(code, field) ? "decimal" : field["type"])
      end

      # Some editions accept either a whole number or a reduced fraction.
      # Grade the same notation on both sides even if the sealed reference
      # is an integer. A wrong fraction is an attempt, not a format error.
      def for_grading(payload, answer)
        interaction = payload.fetch("interaction")
        fields = interaction.fetch("fields")
        fractions = fields.filter_map do |field|
          next unless field["type"] == "entier" && answer[field["id"]].to_s.include?("/")

          visible = display(payload["code"], field)
          visible if visible["type"] == "fraction"
        end.index_by { |field| field["id"] }
        return payload if fractions.empty?

        correction = payload.fetch("correction")
        controls = correction.fetch("controls").map do |control|
          fractions.key?(control["field"]) ? control.merge("reference" => "#{control.fetch('reference')}/1") : control
        end
        projected = fields.map { |field| fractions.fetch(field["id"], field) }
        payload.merge("interaction" => interaction.merge("fields" => projected),
          "correction" => correction.merge("controls" => controls))
      end

      # A correct field can be shown again on a partial attempt. Keep the
      # pupil's spelling of the number, with the unit only on the badge.
      def for_retry(answer, unit)
        return answer unless unit.present? && answer.is_a?(String)

        match = Meka::Input::NUMBER_WITH_UNIT.match(Grading.correct_unit_case(answer).strip)
        return answer unless match && Meka::Units.canonical(match[2]) == unit

        match[1]
      end

      # For unannotated sealed fields consume at most one verified suffix.
      # Do not convert scales or rates. In particular 30 % is entered as 30.
      # Leave incompatible input intact for the original validation.
      def normalize(code, field, input)
        return input if input.length > 96
        return input if field["unit"].present?

        target = unit(code, field)
        return input unless target

        if target == "°" || target.include?(" ")
          match = /\A(#{Meka::Input::NUMBER})[[:blank:]]*#{Regexp.escape(target)}\z/i.match(input.strip)
          return match ? match[1] : input
        end

        raw, suffix = Meka::Input.parts(input)
        return input unless raw && (!suffix || Meka::Units.canonical(suffix) == target)

        decimal_measure?(code, field) ? raw.sub(/\.0+\z/, "") : raw
      end
    end
  end
end
