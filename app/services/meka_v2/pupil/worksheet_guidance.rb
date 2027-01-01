# frozen_string_literal: true

module MekaV2
  module Pupil
    # One short cue for the first unresolved part. Earlier successes are
    # evidence of progress. A partial answer is not a diagnosis.
    class WorksheetGuidance
      def initialize(exercise)
        @exercise = exercise
      end

      def targets
        @targets ||= strategies.values.filter_map { |strategy| strategy.dig("representation", "switch_to") }.uniq
      end

      def hint(verdicts, attempt, support: nil)
        id = verdicts.key("incorrect")
        hints = cues_for(id, support)
        cue = hints[attempt - 1] || support_hint(support, attempt) || generic_hint(attempt)
        cue = PrintedDirections.silent_cue(cue) if @exercise.curriculum_unit.subject == "MATH"
        cue = PrintedDirections.choice(cue)
        [("Garde ce que tu as déjà trouvé." if verdicts.value?("juste")), cue].compact.join(" ")
      end

      def transmission
        @exercise.payload.dig("correction", "explanation").presence || "Bravo, tu as trouvé !"
      end

      private

      def strategies
        @strategies ||= errors.to_h { |error| [error.code, error.strategy] }.compact
      end

      def errors = @errors ||= @exercise.possible_errors.to_a

      def cues_for(field, support)
        estimation = Estimation.for(@exercise.payload, nil)
        return estimation.hints(field) if estimation

        error = errors.find { |item| field && Array(item.applies_when).include?(field) }
        code = "missed_#{field}"
        code = error&.code || (strategies.keys.first if strategies.one?) unless strategies.key?(code)
        return week_hints(code) if %w[calendar.week calendar.cycle].include?(support)

        Array(strategies.dig(code, "hints")).grep(String).compact_blank.uniq
      end

      # The list and the wheel both have tappable days. Neither uses a pawn.
      def week_hints(code)
        case code
        when "mix_events" then ["Repère le nom de l’activité.", "Cherche cette activité parmi les jours.", "Touche le jour où tu la vois."]
        when "skip_day" then ["Repère l’activité demandée.", "Touche le jour de cette activité.", "Cherche le jour juste après."]
        when "reverse_week" then ["Repère l’activité demandée.", "Touche le jour de cette activité.", "Cherche le jour juste avant."]
        else []
        end
      end

      def support_hint(support, attempt)
        return unless attempt == 1

        case support
        when :scene then "Quel détail de la scène t’aide à répondre ?"
        when :sort then "Quelle règle dois-tu utiliser pour trier ?"
        when :compare then "Qu’est-ce qui change entre les deux situations ?"
        when :table then "Quelle ligne du tableau peut t’aider ?"
        end
      end

      def generic_hint(attempt)
        ["Que te demande la question ?", "Cherche un indice dans ce qui est donné.",
          "Montre au brouillon comment tu as fait. Quel détail peux-tu vérifier ?"].fetch(attempt - 1)
      end
    end
  end
end
