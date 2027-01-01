module MekaV2
  module Pupil
    module Grading
      NUMERIC_TYPES = %w[entier decimal fraction].freeze
      UNIT_CASING = %w[kg cm mm km m g dm dam hm mg cg dg ml cl dl].to_h { |unit| [unit.upcase, unit] }.freeze

      module_function

      def grade(payload, answer)
        payload = AnswerUnits.for_grading(payload, answer)
        fields = payload.fetch("interaction").fetch("fields")
        normalised = answer.dup
        fields.each do |field|
          id = field.fetch("id")
          if NUMERIC_TYPES.include?(field["type"]) && answer[id].is_a?(String)
            normalised[id] = AnswerUnits.normalize(payload["code"], field, correct_unit_case(answer[id]))
          end
        end
        result = MekaV2::Grading.grade(payload, normalised)
        return result unless result[:fields]

        decisions = result[:fields]
        if result[:status] != "bloque" && decisions.value?("juste") && decisions.value?("incorrect")
          result[:status] = "partiel"
        end
        reasons = reduction_reasons(payload, fields, normalised, decisions)
        result[:reasons] = reasons if reasons.any?
        result
      end

      def correct_unit_case(input)
        input.sub(/(?<=\d)[[:blank:]]*[[:alpha:]€$%]+[²³]?(?:[[:blank:]]*\/[[:blank:]]*[[:alpha:]€$%]+[²³]?|[[:blank:]]+CFA)?[[:blank:]]*\z/i) do |units|
          labels = units.strip.split(%r{[[:blank:]]*/[[:blank:]]*})
          labels.map! do |label|
            label.match?(/\AF[[:blank:]]*CFA\z/i) ? "FCFA" : UNIT_CASING.fetch(label.upcase, label)
          end
          " #{labels.join('/')}"
        end
      end

      def reduction_reasons(payload, fields, answer, decisions)
        controls = payload.dig("correction", "controls").index_by { |control| control.fetch("field") }
        fields.each_with_object({}) do |field, reasons|
          id = field.fetch("id")
          next unless field["type"] == "fraction" && decisions[id] == "incorrect"
          next unless Meka::Input.read_number(answer[id], field).last == :reduce

          value = Meka::Input.number(answer[id], field.merge("irreducible" => false))
          expected = Meka::Input.number(controls.fetch(id)["reference"], field)
          reasons[id] = :reduce if value && value == expected
        end
      end
    end
  end
end
