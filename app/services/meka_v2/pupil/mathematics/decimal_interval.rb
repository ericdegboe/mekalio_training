# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A place-value exercise can also supply a number line. Endpoints are
      # public. The marked decimal is only revealed in the last explanation.
      class DecimalInterval < NumberLine
        def labels
          ticks.each_index.map { |i| "Marquer · Trait #{i + 1}" }
        end

        def labels_for(scale, stage, example)
          labels = scale.map(&:label)
          return labels unless stage == 3

          number = example.answers.fetch("nombre")
          index = (decimal(number) - decimal(values[1])) / decimal(values[3])
          labels[index.to_i] = number if index.denominator == 1 && index.between?(0, labels.size - 1)
          labels
        end

        private

        def decimal(value) = Rational(value.to_s.tr(",", "."))

        def build
          first, last, step, count = values.last(4)
          raise AdaptiveSupport::Unavailable unless count.is_a?(Integer) && count.positive? &&
            decimal(first) + count * decimal(step) == decimal(last)

          Array.new(count + 1) do |i|
            edge = first if i.zero?
            edge = last if i == count
            Tick.new(edge, nil)
          end
        end
      end
    end
  end
end
