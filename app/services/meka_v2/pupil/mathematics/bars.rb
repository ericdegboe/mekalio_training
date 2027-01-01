# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # The child's marks determine the partitions. Even the labelled view
      # exposes only quantities printed in the story, never a solved ratio.
      class Bars < Figure
        TICKS = 7
        QUANTITY = /\d+(?:[ \u00a0\u202f]\d{3})*(?:[,.\/]\d+)?/

        def partial = "bars"
        def label = labels.many? ? "Placer les nombres" : "Essayer les bandes"

        def description
          return "Bandes avec une case vide à placer." if labels.one?
          return "Bandes et étiquettes à placer librement." if labels.any?
          return "Le dessin de départ et deux bandes à partager par des traits." if original

          "Des bandes à partager par des traits."
        end

        # A reference picture can be the only source of a quantity. If it
        # was itself a set of bands, keep just one interactive drawing.
        def original
          source = page.figure(:base) unless view == :base
          source unless source.is_a?(Bars)
        end

        def names
          groups = columns.filter_map { |text| text[/\bpour ([A-Z])\z/, 1] }
          groups.size > 2 ? groups : %w[A B]
        end

        def labels
          return question.match?(/\bcase vide\b/i) ? ["?"] : [] if view == :base
          return [] unless page.figure(:base).is_a?(Bars)

          @labels ||= scene.scan(QUANTITY).uniq + ["?"]
        end

        def marks(history)
          positions = names.flat_map { |name| (1..TICKS).map { |n| "Bande #{name}, trait #{n}" } }
          return BandNotes.new(view, history, positions, labels) if labels.any?

          markings(history, positions, cue: "Touche une bande pour la partager.", verb: "Tracer")
        end
      end
    end
  end
end
