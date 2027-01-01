# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Render the same drawing surface either with a pencil or as a sequence
      # of explanatory frames. A teacher frame has no interactive controls.
      class Diagram < Figure
        def partial = "diagram"
        def label = "Dessiner sur la figure"
        def description = "Le dessin de l’énoncé."
        def cue = "Touche le dessin pour poser tes repères."
        def show_data? = false
        def show_data_on_stage?(stage) = show_data?
        def initial = @initial ||= build(0, nil)
        def drawing(stage, example) = stage.zero? ? initial : build(stage, example)

        def marks(history)
          return if material.paper?

          markings(history, initial.targets.map(&:label), mode: initial.join ? :route : :pencil, cue: cue)
        end

        def sheets(stage, example, marks)
          plot = drawing(stage, example).dup
          annotate(plot, marks) if marks && stage.zero?
          [plot]
        end

        def annotate(plot, marks) = plot.highlight(marks.selected)
      end
    end
  end
end
