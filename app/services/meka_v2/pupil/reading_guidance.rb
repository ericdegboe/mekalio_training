# frozen_string_literal: true

module MekaV2
  module Pupil
    # Cues come from the strategy attached to the *presented* distractor.
    # They suggest something to check without asserting why the pupil erred.
    class ReadingGuidance
      def initialize(exercise, listening: false)
        @listening = listening
        @exercise = exercise
        @variant = exercise.payload["code"] != exercise.code
        @route = exercise.provenance["reading_route"]
        recover_route if @variant && !@route
      end

      def targets
        @targets ||= strategies.values.filter_map { |strategy| strategy.dig("representation", "switch_to") }.uniq
      end

      def hint(answer, verdicts, retrying:, order:)
        name = order.find { |id| verdicts[id] == "incorrect" }
        code = family_for(name, answer[name])
        focus = strategies[code] || strategies.values.first
        cues = Array(focus&.fetch("hints", nil)).compact_blank
        cue = retrying ? cues.drop(1).join(" ").presence : cues.first
        cue ||= fallback(retrying)
        kept = order.index { |id| verdicts[id] == "juste" }
        reminder = kept && (kept.zero? ? "Garde ta première réponse." : "Garde ta deuxième réponse.")
        [reminder, printed(cue)].compact.join(" ")
      end

      def transmission
        printed(@exercise.payload.dig("correction", "explanation").presence || "Bravo, tu as trouvé !")
      end

      private

      # An exercise started before route data was added may still be open.
      # Only reuse a route from the exact same sealed revision, in memory.
      def recover_route
        original = @exercise.curriculum_unit.exercises.find_by(code: @exercise.code)
        return unless original

        edition = SealedVariant.new(original).resolve(@exercise.template_defaults["reference_seed"])
        return unless edition && edition["revision"] == @exercise.revision

        @exercise = @exercise.dup
        @exercise.provenance = edition.fetch("provenance")
        @route = @exercise.provenance["reading_route"]
      end

      def strategies
        return {} if @variant && !@route

        @strategies ||= active_errors.to_h { |family| [family.code, family.strategy] }.compact
      end

      # A manual edit preserves the provenance of the original card. Its
      # probes, however, describe the choices that are actually on screen.
      def active_errors
        return @exercise.possible_errors unless NotebookRegistry.edited?(@exercise)

        ids = @exercise.probes.pluck("error_family_id").compact.uniq
        @exercise.curriculum_unit.error_families.in_order_of(:code, ids)
      end

      def family_for(name, value)
        return unless name && value.present?

        if @variant
          return Array(value).filter_map { |item| @route&.dig(name, item) }.first
        end

        Array(@exercise.probes).find do |probe|
          probe["error_family_id"] && Array(probe.dig("fields", name)).sort == Array(value).sort
        end&.fetch("error_family_id")
      end

      def fallback(retrying)
        if @listening
          retrying ? "Compare chaque choix avec ce que tu as entendu." : "Réécoute le message."
        else
          retrying ? "Compare chaque possibilité avec ce que tu as lu." : "Relis la consigne et le texte."
        end
      end

      def printed(text)
        return text if @listening

        PrintedDirections.choice(text).gsub(/\b(?:Réécoute|Écoute)(?= (?:bien la devinette|la devinette|encore))/, "Relis")
      end
    end
  end
end
