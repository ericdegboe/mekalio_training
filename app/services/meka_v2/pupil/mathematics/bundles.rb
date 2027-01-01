# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The board starts with exactly what was given. In particular a number
      # to decompose starts loose and a subtraction starts with the original set.
      class Bundles < Figure
        def partial = "bundles"
        def label = "Voir les bâtonnets"
        def description = "Les bâtonnets peuvent être liés ou déliés par dix."
        def marks(history) = BundleExchange.new(view, history, *initial)

        def initial
          case template
          when "place_check", "packet_number" then values
          when "hundred" then [values.first, 0]
          when "packet_digits" then [0, values.first]
          when "split_number" then [0, parameters.fetch("shown")]
          when "make_tens" then [0, squares.size]
          when "open_tens", "read_tens", "exchange_check" then squares.size.divmod(10)
          when "carry_choice", "carry_ones", "add_tens", "add_ones", "changed_digit"
            [values.sum { |n| n / 10 }, values.sum { |n| n % 10 }]
          else values.first.divmod(10)
          end
        end

        def frame(stage)
          tens, ones = initial
          return initial if stage == 1
          return [0, 10 * tens + ones] if %w[open_tens exchange_check].include?(template)
          if template.start_with?("open_")
            return (values.first - values.last).divmod(10) if stage == 3

            return [tens - 1, ones + 10] if tens.positive? && ones < values.last % 10
          end
          (tens * 10 + ones).divmod(10)
        end

        private

        def squares = page.task.exercise.payload.dig("source", "support", "squares")
      end
    end
  end
end
