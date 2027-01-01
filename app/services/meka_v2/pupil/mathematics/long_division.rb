# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # One column for each quotient digit, including zeros inside or at the end.
      # Built only when the written work is being shown to the child.
      class LongDivision
        INTEGER_TEMPLATES = %w[whole_rounds step_left long_share zero_end zero_mid zero_chain
          frame_two frame_long essai potence intercalaire].freeze
        Column = Data.define(:amount, :digit, :product, :remainder, :places)
        attr_reader :dividend, :divisor, :columns

        def self.for(figure)
          return unless INTEGER_TEMPLATES.include?(figure.template)

          dividend, divisor = figure.values
          new(dividend, divisor) if dividend.is_a?(Integer) && dividend >= 0 && divisor.is_a?(Integer) && divisor.positive?
        end

        def initialize(dividend, divisor)
          @dividend, @divisor = dividend, divisor
          @columns = []
          divide
        end

        def visible(stage)
          count = [stage, columns.size * stage / 3].max
          columns.take(count)
        end

        private

        def divide
          rest = 0
          digits = dividend.digits
          digits.reverse_each.with_index do |digit, i|
            rest = rest * 10 + digit
            remaining = digits.size - 1 - i
            next if columns.empty? && rest < divisor && remaining.positive?

            partial = rest
            q, rest = partial.divmod(divisor)
            columns << Column.new(partial, q, q * divisor, rest, remaining)
          end
        end
      end
    end
  end
end
