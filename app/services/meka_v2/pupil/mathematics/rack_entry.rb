# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # One written quantity, with the position of its last whole digit.
      # A demonstration may change the unit or exchange ten counters. It never
      # interprets the child's handwritten draft as the value to demonstrate.
      class RackEntry
        attr_reader :digits, :comma

        def initialize(figure, stage, example)
          @figure, @stage, @answers = figure, stage, example.answers
          @digits = {}
          number, column = figure.metric? ? measurement : [number_at_stage, figure.ranks.index("Unités")]
          write(number, column) if number && column
        end

        private

        delegate :columns, :values, :page, :widths, :scale, to: :@figure

        def write(number, column)
          text = number.to_s.delete("  ")
          return unless text.match?(/\A\d+(?:[,.]\d+)?\z/)

          whole, fraction = text.split(/[,.]/)
          last = widths.take(column + 1).sum - 1
          offset = last + 1 - whole.size
          cells = (whole + fraction.to_s).chars
          return if offset.negative? || offset + cells.length > widths.sum

          @comma = last if fraction
          cells.each_with_index { |digit, index| @digits[offset + index] = digit }
        end

        def measurement
          return scale.quantity if @stage == 1

          readings = metric_answers
          return scale.quantity if readings.empty?
          return readings.first if @stage == 2 && readings.many? && !compound?(readings)

          compound?(readings) ? combined(readings) : readings.last
        end

        def metric_answers
          if @answers.key?("symbole")
            return [[values.last, scale.position(@answers.fetch("symbole"))]]
          end

          page.fields.filter_map do |field|
            position = scale.position(field["unit"])
            [@answers.fetch(field.fetch("id")), position] if position
          end
        end

        # For a mixed result (km and m, or ha, a and ca), the columns form
        # a single number. Subtotals followed by a total are separate values.
        def compound?(readings)
          readings.many? && [%w[km m], %w[ha a ca]].include?(page.fields.pluck("unit"))
        end

        def combined(readings)
          end_column = readings.last.last
          sum = readings.sum { |amount, column| amount * 10**((end_column - column) * scale.width) }
          [sum, end_column]
        end

        def number_at_stage
          return @stage == 1 ? values.first : @answers.fetch("resultat") if @figure.shifting?
          return fraction_digits if columns[1] == "Dénominateur demandé"
          return normalized_amount if page.table["units"]&.first == "milliards"
          return (@stage == 1 ? nil : values.join) if @figure.blocks?
          return @answers.fetch("produit") if @figure.circled_digit && @stage > 1
          return digits_from_ranks if columns.first && columns == @figure.ranks.last(columns.length)
          return values[3] if columns.first == "Carte de partage"
          return ordered_card if columns.last == "Nombre à ranger"
          return values.first if columns.first == "Nombre" || page.fields.first["unit"] == "millions de FCFA"
          return display_answer if display_answer && (@stage == 3 || !numeric_start?)

          values.first
        end

        def fraction_digits
          return values.first if @stage == 1

          whole, decimals = values.first.to_s.split(",")
          precision = values[1].to_s.size - 1
          "#{whole},#{decimals.to_s.ljust(precision, '0')}"
        end

        def normalized_amount
          index = [@stage - 1, values.length - 1].min
          unit = page.table.fetch("units").fetch(index)
          factor = { "milliards" => 10**9, "millions" => 10**6, "milliers" => 1_000, "FCFA" => 1 }.fetch(unit)
          amount = Rational(values[index].to_s.tr(",", ".")) * factor
          amount.numerator if amount.denominator == 1
        end

        def ordered_card
          number = @answers.fetch("ordre").first
          @figure.rows.assoc(number).last
        end

        def numeric_start? = values.first.to_s.delete("  ").match?(/\A\d+(?:[,.]\d+)?\z/)

        def display_answer
          return unless page.fields.one? && %w[entier decimal].include?(page.fields.first.fetch("type"))

          @answers.values.first
        end

        def digits_from_ranks
          values.reduce(0) { |sum, value| sum * 10 + value }
        end
      end
    end
  end
end
