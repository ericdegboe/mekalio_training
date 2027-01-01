# frozen_string_literal: true

module MekaV2
  module Pupil
    # Adapt instructions only. A button can also be the object of the
    # exercise, a word to recognise or an actual control in an illustration.
    module PrintedDirections
      module_function

      def choice(text)
        return text unless text&.include?("bouton")

        text.sub("Sur quel bouton les gestes sont-ils dans le bon ordre", "Quelle réponse montre les gestes dans le bon ordre")
          .sub("Quel bouton réunit", "Quelle réponse réunit")
          .sub("Quel bouton garde", "Quelle réponse garde")
          .sub("choisis le bouton avec les deux prénoms", "choisis les deux prénoms ensemble")
          .sub(/([Cc]hoisis) deux boutons/, '\1 deux réponses')
          .sub("sortes de boutons", "sortes de réponses")
          .sub(" sur un seul bouton", "")
          .gsub(/(les mots|celui) du bouton/, '\1 de la réponse')
      end

      def silent_cue(text)
        text.sub("Réécoute le côté du départ.", "Repère le côté où tu commences.")
          .sub("Écoute le nom", "Repère le nom")
          .gsub(/\b(?:Réécoute|Écoute)\b/, "Relis").gsub(/\bréécoute\b/, "relis")
      end
    end
  end
end
