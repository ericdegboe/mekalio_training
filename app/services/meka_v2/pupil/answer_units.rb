module MekaV2
  module Pupil
    # Presentation metadata only. Never guess a unit from a heading, a
    # correction or a neighbouring version of a conversion problem.
    module AnswerUnits
      CHECKED = YAML.safe_load_file(Rails.root.join("config/eleve_answer_units.yml"), freeze: true)
      STANDARD_SEEDS = [1, 2, 3].freeze
      DECIMAL_MEASURES = {
        "M-CM1-P01-VIRGULE2" => %w[quantite],
        "M-CM1-P02-VIRGULE2" => %w[tout],
        "M-CM1-P05-RUBAN2" => %w[premier second]
      }.freeze

      module_function

      def unit(code, field)
        return field["unit"] if field["unit"].present?
        return unless %w[entier decimal].include?(field["type"])

        mapping = CHECKED[code]
        if !mapping && (match = /\A(.+)-V(\d+)\z/.match(code))
          mapping = CHECKED[match[1]]
          return unless mapping&.fetch("versions", STANDARD_SEEDS)&.include?(match[2].to_i)
        end
        mapping&.[](field["id"])
      end

      def decimal_measure?(code, field)
        field["type"] == "entier" && DECIMAL_MEASURES[code.to_s.sub(/-V\d+\z/, "")]&.include?(field["id"]) &&
          unit(code, field) == "m"
      end

      def display(code, field)
        if code.to_s.start_with?("M-CM1-C10-") && field["id"] == "resultat"
          return field.merge("label" => "Résultat", "type" => "fraction", "irreducible" => true)
        end

        target = unit(code, field)
        return field unless target

        field.merge("unit" => target, "type" => decimal_measure?(code, field) ? "decimal" : field["type"])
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
        if code.to_s.start_with?("M-CM1-C10-") && field["id"] == "resultat" && field["type"] == "entier"
          return input.sub(%r{\A([+−-]?\d+)/1\z}, '\1')
        end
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
