# frozen_string_literal: true

module MekaV2
  module Pupil
    # Interpret submitted form references using the order of the signed choices.
    # No scratch marks, hints or drawing measurements are submitted as answers.
    class AnswerDecoder
      def initialize(task)
        @task = task
      end

      def decode(values)
        @task.fields.to_h do |field|
          id = field.fetch("id")
          [id, decode_field(field, values[id])]
        end
      end

      private

      def decode_field(field, raw)
        options = field.fetch("options")
        case field["type"]
        when "ordre", "selection_multiple", "passage"
          Array(raw).take(options.length).filter_map { |entry| option_value(field, entry) }
        when "pliage_cube"
          Array(raw).take(2).filter_map { |entry| number(entry) }
        when "fraction"
          fraction_value(field, raw)
        else
          return option_value(field, raw) if options.present?

          raw.first(180) if raw.is_a?(String)
        end
      end

      def fraction_value(field, input)
        if input.is_a?(String)
          value = input.first(180)
          return "#{value.strip}/1" if @task.whole_number_fraction?(field) && integer_text?(value.strip)
          return value
        end
        return unless input.is_a?(Hash)

        numerator, denominator = input.values_at("numerator", "denominator")
        return unless numerator.is_a?(String) && numerator.present? && denominator.is_a?(String)

        numerator = numerator.strip
        denominator = denominator.strip
        denominator = "1" if denominator.empty? && @task.whole_number_fraction?(field) && integer_text?(numerator)
        return if denominator.empty?

        value = "#{numerator}/#{denominator.sub(/\A0+(?=\d)/, '')}"
        value if value.size <= 96
      end

      def integer_text?(text) = text.match?(/\A[+−-]?\d+\z/)

      def number(value)
        Integer(value, 10, exception: false) if value.is_a?(String) && value.length <= 4
      end

      def option_value(field, value)
        options = field.fetch("options")
        index = number(value)
        return unless index&.between?(0, options.length - 1)

        field["indexing"] == "position_zero" ? index : options[index]
      end
    end
  end
end
