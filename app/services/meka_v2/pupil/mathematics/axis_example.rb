# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Only the completed attempt supplies the answer coordinates. A series
      # with blanks and a measured segment have different visual explanations.
      class AxisExample
        attr_reader :stage, :values

        def initialize(figure, stage, example)
          @figure, @values, @stage = figure, figure.values, stage
          @answers = example.answers
        end

        def span
          return NumberSpan.at(*values.first(2)) if @figure.rounding?
          return limits if @figure.estimate?
          return from_ticks(@answers.values.first) if @figure.segment? || @figure.between?
          return from_ticks(@answers.fetch("decimal")) if @figure.decimal_walk?

          case @figure.template
          when "encadrer"
            NumberSpan.new(@answers.fetch("avant"), @answers.fetch("apres"), values.first, values[4])
          when "decimal" then from_ticks(@answers.fetch("nombre"))
          end
        end

        def centuries
          return unless @figure.template == "siecle_date"
          return [NumberSpan.new(1, 100, 1, 1)] if stage == 1

          values.grep(Integer).map do |year|
            first = (year - 1).div(100) * 100 + 1
            NumberSpan.new(first, first + 99, year, 1)
          end
        end

        def jump
          return unless @figure.adjustment? && @answers.key?("resultat")

          from, operator, amount = values
          jump = (amount / 10r).round * 10 * (operator == "+" ? 1 : -1)
          [from, from + jump, @answers.fetch("resultat")]
        end

        def comparison
          return unless @figure.comparison?

          @figure.rows.fetch(stage - 1).first
        end

        private

        def limits
          middle, unit = values
          if stage == 1
            NumberSpan.new(middle - unit, middle, @answers.fetch("minimum"), 2)
          else
            high = @answers.fetch("maximum")
            NumberSpan.new(middle, middle + unit, stage == 2 ? high + 1 : high, 2)
          end
        end

        def from_ticks(point)
          ticks = @figure.ticks
          NumberSpan.new(ticks.first.label, ticks.last.label, point, ticks.size - 1)
        end
      end
    end
  end
end
