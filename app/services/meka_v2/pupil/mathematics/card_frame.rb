# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The order comes from this edition. Some hands are increasing, others
      # decreasing. An ordered answer can contain the names or the faces.
      class CardFrame
        def initialize(figure, stage, example)
          @figure, @stage, @example = figure, stage, example
          @original = figure.sets
        end

        def sets
          return @original if @stage.zero?
          return [sorted_hand] if order && @stage == 3
          return [aligned_hand] if order && @stage == 2 && decimal?
          return [completed_pattern] if sequence? && @stage == 3

          @original
        end

        def selected?(row, index)
          return false unless @example
          return reference?(row, index) if @figure.pattern?
          return @stage == 2 if order && !decimal?

          card = @original.fetch(row).fetch(index)
          @example.clue?(card.face, @stage) || @example.clue?(card.name, @stage)
        end

        def divider?(index)
          @stage.positive? && sequence? && index.positive? && (index % period).zero?
        end

        private

        def hand = @original.first
        def sequence? = @figure.pattern? && @original.one?
        def decimal? = hand.any? { |card| card.face.to_s.include?(",") }

        def order
          return unless @figure.display == "cards.order" && !@figure.rank?

          @example.answers.values.find { |value| value.is_a?(Array) }
        end

        def sorted_hand
          key = hand.map { |c| c.name.to_s }.sort == order.map(&:to_s).sort ? :name : :face
          by_name = hand.index_by { |card| card.public_send(key).to_s }
          order.map { |name| by_name.fetch(name.to_s) }
        end

        def aligned_hand
          parts = hand.map { |card| card.face.to_s.partition(",") }
          width = parts.map { |_, _, right| right.size }.max
          hand.zip(parts).map { |card, (a, _, b)| card.with(face: "#{a},#{b.ljust(width, '0')}") }
        end

        def reference?(row, index)
          unless sequence?
            return row.zero? if @stage == 1

            return @original.first[index].face != @original.last[index].face
          end

          return index < period if @stage == 1

          position = hand.index { |c| c.face == "?" }
          return index % period == hand.size % period unless position

          neighbor = position >= period ? position - period : position + period
          index == position || index == neighbor
        end

        def period
          @period ||= (1..hand.size).find do |step|
            hand.each_with_index.group_by { |_, i| i % step }.values.all? do |members|
              members.map { |card, _| card.face }.excluding("?").uniq.size <= 1
            end
          end
        end

        def completed_pattern
          if (answer = @example.answers["motif"])
            hand.map { |card| card.face == "?" ? card.with(face: answer) : card }
          elsif (next_shapes = @example.answers["next_shapes"] || @example.answers["next_shape"])
            hand + next_shapes.split(", ").map { |shape| hand.first.with(face: shape) }
          else
            hand
          end
        end
      end
    end
  end
end
