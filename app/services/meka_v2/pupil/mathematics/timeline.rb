# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class Timeline < NumberLine
        def label = "Voir la frise"
        def show_data? = true

        def ticks
          @ticks ||= points.map { |n| Tick.new(n, values.include?(n) ? "•" : nil) }
        end

        def ticks_at(stage)
          return ticks if stage.zero? || template == "siecle_date"

          years = [values.second, units.first].include?("millénaires") ? 1_000 : 100
          blocks = units.first == "ans" ? values.first / years : values.first
          count = stage == 1 ? 1 : blocks
          (0..count).map { |i| Tick.new(i * years, i.to_s) }
        end

        private

        def points
          if template == "siecle_date"
            first, last = values.grep(Integer).minmax
            ((first - 2)..(last + 2)).to_a
          else
            amount = values.first
            step = [1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000].find do |n|
              n * 10 >= amount && (amount % n).zero?
            end
            (0..amount).step(step || amount).to_a
          end
        end
      end
    end
  end
end
