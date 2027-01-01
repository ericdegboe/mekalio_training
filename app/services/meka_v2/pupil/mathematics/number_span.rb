# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A zoomed, non-interactive part of the line for a worked example.
      # Decimal positions are fractions. Rounding to pixels happens in CSS only.
      class NumberSpan
        def self.at(number, step)
          n, unit = decimal(number), decimal(step)
          low = (n / unit).floor * unit
          places = step.to_s.partition(",").last.length
          endpoints = [low, low + unit].map do |edge|
            digits = (edge * (10**places)).to_i.to_s.rjust(places + 1, "0")
            places.zero? ? digits : digits.insert(-places - 1, ",")
          end
          new(*endpoints, number, 10)
        end

        def self.decimal(value) = Rational(value.to_s.tr(",", "."))

        attr_reader :left, :right, :point, :divisions

        def initialize(left, right, point, divisions)
          @left, @right, @point, @divisions = left, right, point, divisions
          raise AdaptiveSupport::Unavailable unless offset.between?(0, 1)
        end

        def offset
          from, to, value = [left, right, point].map { |v| NumberSpan.decimal(v) }
          (value - from) / (to - from)
        end

        def percent = (offset * 100).to_f.round(5)
      end
    end
  end
end
