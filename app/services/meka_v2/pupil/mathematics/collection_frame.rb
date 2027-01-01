# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A demonstration can move or annotate the original counters. Their screen
      # indices during practice always belong to the untouched collection.
      class CollectionFrame
        def initialize(figure, stage, example)
          @figure, @stage, @example = figure, stage, example
          @original = figure.groups
        end

        def groups
          @groups ||= if @stage < 2
            @original
          elsif @figure.template == "turn"
            transpose
          elsif @figure.template == "swap_sum"
            @original.zip(@original.reverse).map { |slot, group| group.with(label: slot.label) }
          else
            @original
          end
        end

        def focus?(index)
          return false unless @example

          group = groups.fetch(index)
          return @stage == 2 && group.count.zero? if @figure.stock.kind == "two_sides" && groups.any? { |g| g.count.zero? }
          return index == @stage - 1 if sequential?
          return @stage == 1 if %w[dots basket_story].include?(@figure.stock.kind)

          @example.clue?(group.label, @stage) || @example.clue?(group.count, @stage)
        end

        def running_total(index)
          (@stage >= 2 && @figure.stock.kind == "dots") ? groups.first(index + 1).sum(&:count) : nil
        end

        def removed?(index, position)
          return false unless index.zero? && @stage >= 2

          position >= groups.first.count - @figure.stock.taken
        end

        def pair(position)
          return unless @stage >= 2 && @figure.pairs?

          if @figure.stock.kind == "pairing"
            position / 2 + 1 if position < groups.first.count / 2 * 2
          elsif position < groups.map(&:count).min
            position + 1
          end
        end

        private

        def sequential?
          return false if groups.size < 2 || @figure.pairs?

          %w[addition parallel split double comparison displacement change].include?(@figure.stock.kind)
        end

        def transpose
          Array.new(@original.first.count) do |index|
            @original.first.with(label: "Rangée #{index + 1}", count: @original.size)
          end
        end
      end
    end
  end
end
