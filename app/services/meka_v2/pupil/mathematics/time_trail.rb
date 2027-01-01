# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A freely chosen sequence of time jumps, independent of the target.
      class TimeTrail < Instrument
        SECONDS = { "j" => 86_400, "h" => 3600, "min" => 60, "s" => 1 }.freeze
        attr_reader :points

        def initialize(view, history, scale, start)
          @scale = start.positive? && scale.first == "min" ? ["h", *scale] : scale
          @points = [[nil, format_time(start)]]
          @time = start
          super(view, history, cue: "Avance ou recule sur la ligne du temps.")
        end

        def buttons = @buttons ||= jumps.map(&:first)
        def observations = points.drop(1).map { |text, time| "Saut de #{text} jusqu’à #{time}" }

        private

        def jumps
          @jumps ||= @scale.flat_map do |unit|
            sizes = %w[j h].include?(unit) ? [-1, 1] : [-10, -1, 1, 10]
            sizes.map { |n| ["#{n.negative? ? '−' : '+'} #{n.abs} #{unit}", n * SECONDS.fetch(unit)] }
          end
        end

        def format_time(time)
          @scale.map do |unit|
            value, time = time.divmod(SECONDS.fetch(unit))
            "#{value} #{unit}"
          end.join(" ")
        end

        def enabled?(index) = @time + jumps[index].last >= 0

        def move(index)
          text, change = jumps.fetch(index)
          @time += change
          points << [text, format_time(@time)]
        end
      end
    end
  end
end
