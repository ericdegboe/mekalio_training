# frozen_string_literal: true

module MekaV2
  module Pupil
    # A pencil layer stores actions by public position. Marks and their
    # undo history never enter grading. Each support owns its own layer.
    class PencilLayer
      attr_reader :rows, :selected

      def full? = @history.size >= ReaderBoard::MAX_MOVES
      def marked?(index) = @selected.include?(index)
      def observations = @selected.sort.map { |i| "Soulignement · #{@labels.fetch(i)}" }

      def paired? = false

      def number(index)
        position = selected.index(index)
        return unless position

        paired? ? position / 2 + 1 : position + 1
      end

      def controls
        actions = []
        unless full?
          @labels.each_with_index do |label, i|
            actions << [i, "#{verb(i)} · #{label}"]
          end
        end
        actions.concat([[:undo, "Annuler"], [:reset, "Tout effacer"]]) if @history.any?
        actions
      end

      def apply(position) = Array(@other_moves) + edited_history(position)

      private

      def edited_history(position)
        case position
        when :undo then @history[0...-1]
        when :reset then []
        else @history + ["#{@prefix}:#{position}"]
        end
      end

      # Undo and clear affect only the pencil layer currently on screen.
      def build_layer(rows, history, mode, &label)
        active, @other_moves = history.partition { |move| move.start_with?("#{mode}:") }
        build(rows, active, mode.to_s, &label)
      end

      def verb(index) = marked?(index) ? "Retirer le trait" : "Souligner"

      def build(text_rows, history, prefix)
        @history, @prefix = history, prefix
        @labels = []
        @rows = text_rows.map.with_index(1) do |row, line|
          row.map.with_index(1) do |text, number|
            @labels << yield(text, line, number)
            [@labels.size - 1, text]
          end
        end
        @selected = []
        raise AdaptiveSupport::Unavailable if history.size > ReaderBoard::MAX_MOVES
        history.each do |stroke|
          index = Integer(stroke.delete_prefix("#{prefix}:"), exception: false)
          raise AdaptiveSupport::Unavailable unless index && stroke == "#{prefix}:#{index}" && index.between?(0, @labels.size - 1)

          toggle(index)
        end
      end

      def toggle(index)
        position = selected.index(index)
        return selected << index unless position

        # An eraser removes one link. Its neighbours must stay together.
        paired? ? selected.slice!(position - position % 2, 2) : selected.delete_at(position)
      end
    end
  end
end
