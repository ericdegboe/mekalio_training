# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Highlight only calculations actually present in this step. Never
      # evaluate an expression typed by a pupil or inject an invented example.
      class WorkedExample < WorksheetExample
        NUMBER = /(?:\d{1,3}(?:[ \u202f]\d{3})+|\d+)(?:[,.]\d+)?/
        CALCULATION = /#{NUMBER}(?:\s*[+−×÷=<>≈:\/\-]\s*#{NUMBER})+/

        def initialize(support)
          @figure = support.notebook_page.figure(:base)
          super
        end

        def division = LongDivision.for(@figure)

        def operations(stage)
          steps.fetch(stage - 1).scan(CALCULATION).uniq
        end

        def clue?(value, stage)
          stage.positive? && value.present? && relevant?(value, stage)
        end

        private

        def frame_groups(lines) = @figure.frame_groups(lines) { super }
      end
    end
  end
end
