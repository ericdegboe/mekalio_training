# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A path with two ends and a closed path do not have the same
      # number of posts. When the spacing is unknown, keep the metre
      # graduations and only group them during the demonstration.
      class IntervalLine < NumberLine
        def description
          return super unless loop?

          "Une boucle fermée avec #{ticks.size} intervalles."
        end

        def marks(history)
          return super unless loop?

          labels = Array.new(ticks.size) { |i| "Point #{i + 1} du tour" }
          markings(history, labels, cue: "Touche un point pour le marquer.", mode: :pencil)
        end

        def ticks = @ticks ||= build_ticks(0)
        def ticks_at(stage) = stage.positive? ? build_ticks(stage) : ticks
        def loop?(stage = 0) = closed? && (!measured? || stage.positive?)

        private

        def measured? = template == "espacer"
        def closed? = values.size == (measured? ? 3 : 2)

        def build_ticks(stage)
          unit = measured? && stage.positive? ? values[1] : 1
          count = values.first / unit
          posts = 0
          Array.new(loop?(stage) ? count : count + 1) do |index|
            label = index * unit if measured? && !loop?(stage)
            label = "Départ" if !measured? && !closed? && index.zero?
            label = "Arrivée" if !measured? && !closed? && index == count
            post = (posts += 1) if occupied?(index, count, stage)
            Tick.new(label, post)
          end
        end

        def occupied?(index, count, stage)
          return false if stage < 2
          return true if closed? || index.between?(1, count - 1)
          return false if stage < 3

          !values[index.zero? ? -2 : -1].start_with?("sans ")
        end
      end
    end
  end
end
