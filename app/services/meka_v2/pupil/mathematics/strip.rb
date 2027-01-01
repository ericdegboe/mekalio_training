# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Unit strips can be drawn as one scaled bar or split between several
      # wholes. Explicit segment widths preserve unequal proposed divisions.
      class Strip
        attr_reader :name, :widths, :coloured, :symbols, :offset, :length, :limit, :graduations

        def initialize(name, sizes, colours: 0, symbols: {}, offset: 0, length: 1, limit: nil, graduations: nil)
          @name, @symbols, @offset, @length = name, symbols, offset, length
          @widths = sizes.is_a?(Array) ? sizes : Array.new(sizes, 1)
          @coloured = colours.is_a?(Array) ? colours : (0...colours).to_a
          @limit = limit
          @graduations = graduations
        end

        def self.fraction(name, value)
          numerator, denominator = value.to_s.split("/").map(&:to_i)
          equal(name, numerator, denominator || 1)
        end

        def self.equal(name, top, bottom)
          count = [(top.to_f / bottom).ceil, 1].max
          Array.new(count) do |i|
            new(i.zero? ? name : nil, bottom, colours: (top - bottom * i).clamp(0, bottom))
          end
        end
      end
    end
  end
end
