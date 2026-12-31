# frozen_string_literal: true

module MekaV2
  module Pupil
    # The classroom and the offline replay both act on the enabled controls
    # of the actual reader. Replaying an undo removes its observed effect.
    module BoardGesture
      module_function

      def apply(exercise, theme:, moves:, position:, values: [], board: nil)
        raise StudyFlow::Stale unless position&.between?(0, 63)
        board ||= ReaderBoard.new(exercise, theme: theme, moves: moves).call
        raise StudyFlow::Stale unless board.fetch("moves")[position] && !board.dig("controls", position, "current")
        inputs = board.dig("controls", position, "inputs") || []
        raise StudyFlow::Stale unless values.is_a?(Array) && values.size == inputs.size

        coordinates = inputs.each_with_index.map do |(_, maximum, minimum), i|
          number = Integer(values[i].to_s, 10, exception: false)
          raise StudyFlow::Stale unless number&.between?(minimum || 0, maximum)
          number
        end
        updated = case board.dig("controls", position, "history")
        when "restart" then []
        when "undo" then moves[0...-1]
        else
          raise StudyFlow::Stale if moves.size >= ReaderBoard::MAX_MOVES

          moves + [["p2", position, *coordinates].join(":")]
        end
        result = ReaderBoard.new(exercise, theme: theme, moves: updated).call
        raise StudyFlow::Stale if result == ReaderBoard::EMPTY
        unchanged = inputs.any? && result["drawings"] == board["drawings"] && result["controls"] == board["controls"]
        [unchanged ? moves : updated, result, unchanged]
      end
    end
  end
end
