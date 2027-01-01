# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Replay only movements that were legal at each point. A button has a
      # stable position in the instrument; the public references are regenerated
      # by AdaptiveSupport for the current state, including undo and reset.
      class Instrument < Marks
        def initialize(view, history, cue:)
          super(view, history, buttons, cue: cue)
        end

        def controls
          super.filter_map do |index, text|
            next [index, text] unless index.is_a?(Integer)
            next unless enabled?(index)

            [index, buttons.fetch(index)]
          end
        end

        def observations = @history.map { |entry| @labels.fetch(entry.split(":").last.to_i) }

        private

        def enabled?(_index) = true

        def toggle(index)
          raise AdaptiveSupport::Unavailable unless enabled?(index)

          move(index)
        end
      end
    end
  end
end
