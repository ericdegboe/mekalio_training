module MekaV2
  module Pupil
    # Blank writing grids from the reader must not return as static pictures.
    # :statement keeps the givens in the question, :table preserves extra data,
    # :board leaves all drawing and gesture decisions to the usual reader.
    module PaperWork
      Guide = Data.define(:note, :support)
      WORK = "Utilise ton cahier ou ton ardoise."
      CALCULATION = "Si besoin, fais tes calculs dans ton cahier ou sur ton ardoise."
      CONVERSION = "Tu peux tracer un tableau de conversion dans ton cahier ou sur ton ardoise."
      PLACE_VALUE = "Tu peux tracer un tableau de numération dans ton cahier ou sur ton ardoise."
      ROUNDING = "Tu peux noter les deux valeurs voisines dans ton cahier ou sur ton ardoise."

      # Change only the exact pupil-facing reminders, never the lesson,
      # the stored hints or a word occurring in a reading passage.
      HINTS = {
        "Entoure le chiffre des milliers sur ton brouillon." =>
          "Recopie le nombre dans ton cahier ou sur ton ardoise. Entoure le chiffre des milliers.",
        "Commence par la gauche et garde le premier résultat au brouillon." =>
          "Commence par la gauche et garde le premier résultat en tête.",
        "Remplace la lettre par une case sur ton brouillon. Que contient-elle ?" =>
          "Dans ton cahier ou sur ton ardoise, remplace la lettre par une case. Que contient-elle ?"
      }.freeze

      def self.for(exercise)
        return unless exercise.code.start_with?("M-") && exercise.payload.dig("source", "support", "type") == "tableau"

        # The reference code stays the same on a new trial.
        case exercise.code
        when /\AM-CE1-C10-/
          # Keep both expressions, with their original parentheses, instead
          # of the reader's uneditable intermediate-result boxes.
          Guide.new(CALCULATION, :table)
        when /\AM-CE2-C01-/
          # The statement already asks for a slate. Keep the checks A and B.
          Guide.new(nil, exercise.code.include?("-CONTROLE") ? :table : :statement)
        when /\AM-CE2-C05-/
          Guide.new(nil, :statement) # The statement already positions the factors on the slate.
        when /\AM-CM1-C05-/
          # Keep the rounding convention from the otherwise redundant table.
          rule = exercise.payload.dig("source", "support", "rows", 0, 3)
          return Guide.new(WORK, :table) unless rule == "Unité la plus proche, vers le haut à partir de 5 dixièmes"

          Guide.new("À partir de 5 dixièmes, arrondis à l’unité supérieure. #{WORK}", :statement)
        when /\AM-(CE1-C0[179]|CE2-C04|CM2-C0[12])-/
          Guide.new(WORK, :statement)
        when /\AM-CE2-M01-SYMBOLE/
          Guide.new("Vérifie avec un tableau de conversion dans ton cahier ou sur ton ardoise.", :statement)
        when /\AM-((CE2|CM1)-M0[123]-|CM1-M08-MIL|CM2-M01-)/
          Guide.new(CONVERSION, :statement)
        when "M-CM2-N01-BUDGET2"
          Guide.new(CALCULATION, :table)
        when /\AM-(CE2-N01-(LIRE|ECRIRE2)|CM1-N01-(LIRE|RANG)|CM1-N07-(PLACE|ZERO)|CM1-N09-(CENT|LIRE)|CM2-N01-)/
          Guide.new(PLACE_VALUE, :statement)
        when /\AM-CM2-C08-/
          Guide.new(CALCULATION, :statement)
        when /\AM-(CE2-N02-ENCADRER|CE2-N03-(PROCHE|ECART)|CM2-N06-)/
          Guide.new(ROUNDING, :board)
        when /\AM-(CE2-C0[67]|CM1-C02)-/
          Guide.new(WORK, :board)
        when /\AM-CM2-G(02-(CROIX|PARALLELES2)|04-(CERCLE|REGLAGE)|05-(COPIE|RECOIN))/
          Guide.new("Fais la construction dans ton cahier.", :board)
        when /\AM-CE2-(C08-|C10-|P03-|P04-DOUBLE|P06-EQUILIBRE2|P08-(REGROUPER1|SALAIRE))/,
             /\AM-CM1-C01-(REPERE|NEUF)/,
             /\AM-CM2-(C0[3579]-|G14-LIMITE|M03-|M14-|P0[458]-|P10-)/
          Guide.new(CALCULATION, :board)
        end
      end
    end
  end
end
