# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # A selected label is placed by the next tap. Strokes and labels
      # share the same reversible history as the other pencil tools.
      class BandNotes < Marks
        attr_reader :notes, :tags, :picked

        def initialize(view, history, positions, labels)
          @notes = {}
          @tags = labels.each_with_index.to_h { |value, i| [positions.length + i, value] }
          cue = labels.one? ? "Pose la case « ? » ou trace un trait." : "Choisis une étiquette ou trace un trait."
          super(view, history, positions + labels, cue: cue, verb: "Tracer")
        end

        def instruction
          picked && !full? ? "Touche la bande où tu veux poser « #{tags.fetch(picked)} »." : super
        end

        def observations
          list = super + notes.map { |i, value| "#{@labels.fetch(i)} · #{value}" }
          list << "Étiquette choisie · #{tags.fetch(picked)}" if picked
          list
        end

        private

        def verb(index)
          return picked == index ? "Reposer" : "Choisir" if tags.key?(index)
          return "Placer #{tags.fetch(picked)}" if picked
          return "Enlever #{notes.fetch(index)}" if notes.key?(index)

          super
        end

        def toggle(index)
          if tags.key?(index)
            @picked = picked == index ? nil : index
          elsif picked
            selected.delete(index)
            notes[index] = tags.fetch(picked)
            @picked = nil
          elsif notes.key?(index)
            notes.delete(index)
          else
            super
          end
        end
      end
    end
  end
end
