# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class BarPencil < Instrument
        attr_reader :heights

        def initialize(view, history, labels, levels)
          @heights = Array.new(labels.size, 0)
          @levels, @names = levels, labels
          super(view, history, cue: "Touche la grille à la hauteur voulue.")
        end

        def observations
          heights.each_index.filter_map { |i| "#{@names[i]} · #{heights[i]} pas" if heights[i].positive? }
        end

        def buttons
          @buttons ||= @names.flat_map { |label| (1..@levels).map { |n| "#{label} · #{n} pas" } }
        end

        private

        def move(index)
          bar, level = index.divmod(@levels)
          heights[bar] = heights[bar] == level + 1 ? 0 : level + 1
        end
      end
    end
  end
end
