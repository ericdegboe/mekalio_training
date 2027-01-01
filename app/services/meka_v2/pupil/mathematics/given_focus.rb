# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Emphasis is a projection of the active operands, never extra information
      # added to the pupil's first screen. A span addresses ordinary visible text.
      class GivenFocus
        def initialize(figure, example, stage)
          @figure, @example, @stage = figure, example, stage
        end

        def emphasized?(index)
          return false if span(index)

          case @figure.template
          when "purpose", "choose_model", "both_tests" then index == @stage - 1 && values[index].present?
          when "bags" then columns.first == "Billes" ? index == 2 - @stage : mentioned?(index)
          when "one_more"
            columns.last == "Points par groupe à la fin" ? index == (@stage == 1 ? 2 : 3) : mentioned?(index)
          when "reste_c", "reste_m", "reste_d" then @stage == 1 ? index < 2 : index == 2
          else mentioned?(index)
          end
        end

        def span(index)
          raw = values[index].to_s
          case @figure.template
          when "total" then equation(raw)
          when "both_tests" then (raw.size - 1)..(raw.size - 1) if index.zero? && @stage == 1
          when "compare_tens", "compare_ones", "compare", "bags" then comparison(raw, index)
          when "add_tens", "add_ones", "changed_digit" then addition(raw, index)
          end
        end

        private

        delegate :columns, :values, to: :@figure

        def mentioned?(index) = @example.clue?(values[index], @stage)

        def equation(raw)
          return unless raw.include?("□") && raw.match?(/\d/)

          @stage == 1 ? raw.index(/\d/)..raw.rindex(/\d/) : raw.index("□")..raw.index("□")
        end

        def addition(raw, index)
          return unless raw.match?(/\A\d+\z/) && @stage < 3

          place = values.second.to_i % 10 == 0 ? 1 : 0
          place = 1 - place if @stage == 2
          digit = raw.size - 1 - place
          digit..digit if digit >= 0 && (index.zero? || @stage == 1)
        end

        def comparison(raw, index)
          return unless index < 2 && raw.match?(/\A\d+\z/) && @stage < 3
          return if @figure.template == "compare_tens" && @stage > 1

          case columns.first
          when "Sac A" then (raw.size - 1)..(raw.size - 1) if @stage == 1
          when "Panier A" then tens_and_ones(raw)
          when "Carte A" then thousands(raw) if raw.size > 3
          end
        end

        def tens_and_ones(raw)
          units = raw.size - 1
          return units..units if @stage == 2

          0..(units - 1) if units.positive?
        end

        def thousands(raw)
          same = values.first(2).map { |n| n.to_i / 1_000 }.uniq.one?
          return (raw.size - 3)..(raw.size - 1) if @stage == 2 && same
          return if @stage == 2

          0..(raw.size - 4)
        end
      end
    end
  end
end
