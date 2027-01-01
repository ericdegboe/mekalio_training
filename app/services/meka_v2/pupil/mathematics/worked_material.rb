# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Demonstrate a relationship on paper, even when the exercise opened with a
      # plain sentence. Never seed the child's scratch area from these calculations.
      class WorkedMaterial
        Part = Data.define(:value, :label)
        def initialize(figure, answers, stage)
          @figure, @answers, @stage = figure, answers, stage
        end

        def parts
          red, blue = missing_part? ? [values.second, @answers.fetch("nombre")] : values
          [Part.new(red, red), Part.new(blue, caption(blue, missing_part?))]
        end

        def total
          caption(missing_part? ? values.first : @answers.fetch("nombre"), !missing_part?)
        end

        def factors
          left, right = values
          return values.map { |n| (1..n).select { |d| (n % d).zero? } } if @stage == 1

          stop = left.lcm(right)
          values.map { |n| n.step(stop, n).to_a }
        end

        def tenths
          strips = Strip.fraction("", values.first)
          return strips if @stage > 1

          [Strip.new("1", strips.first.widths)]
        end

        private

        delegate :values, to: :@figure

        # Both forms have two lengths. The validated third length tells us
        # which is the whole, independently of the wording of the headings.
        def missing_part? = values.first == values.second + @answers.fetch("nombre")

        def caption(number, unknown) = unknown && @stage < 3 ? "?" : number
      end
    end
  end
end
