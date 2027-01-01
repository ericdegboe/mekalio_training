# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Choose a set of marks, or a trail in the order in which it was drawn.
      # A move is identified by its position in the current public material.
      class Marks < PencilLayer
        attr_reader :mode

        def initialize(view, history, labels, cue:, verb: "Marquer", mode: :pencil)
          @cue, @verb, @mode = cue, verb, mode
          build_layer([labels], history, "math_#{view}") { |label| label }
        end

        def instruction = full? ? "Annule un geste ou efface tes marques." : @cue
        def paired? = mode == :pairs
        def observations = selected.map { |index| "#{@verb} · #{@labels.fetch(index)}" }

        private

        def verb(index) = marked?(index) ? "Retirer la marque" : @verb
      end
    end
  end
end
