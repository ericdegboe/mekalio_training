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

      # Used only by the older read-only board. Match unit rules and
      # material shapes so renaming a card cannot change its instructions.
      UNIT_GUIDES = FamilyIndex.build({
        Guide.new(CALCULATION, :table) => %w[M-CE1-C10],
        Guide.new(nil, :statement) => %w[M-CE2-C05],
        Guide.new(WORK, :statement) => %w[M-CE1-C01 M-CE1-C07 M-CE1-C09 M-CE2-C04 M-CM2-C01 M-CM2-C02],
        Guide.new(CONVERSION, :statement) => %w[M-CE2-M01 M-CE2-M02 M-CE2-M03 M-CM1-M01 M-CM1-M02 M-CM1-M03 M-CM2-M01],
        Guide.new(CALCULATION, :statement) => %w[M-CM2-C08],
        Guide.new(ROUNDING, :board) => %w[M-CM2-N06],
        Guide.new(WORK, :board) => %w[M-CE2-C06 M-CE2-C07 M-CM1-C02],
        Guide.new(CALCULATION, :board) => %w[M-CE2-C08 M-CE2-C10 M-CE2-P03 M-CM2-C03 M-CM2-C05
          M-CM2-C07 M-CM2-C09 M-CM2-M03 M-CM2-M14 M-CM2-P04 M-CM2-P05 M-CM2-P08 M-CM2-P10]
      }).freeze

      def self.for(exercise)
        table = exercise.payload.dig("source", "support")
        return unless table&.dig("type") == "tableau" && exercise.curriculum_unit.subject == "MATH"

        unit = exercise.curriculum_unit.code
        family = exercise.template_payload&.dig("family")
        case unit
        when "M-CE2-C01" then Guide.new(nil, family == "inverse" ? :table : :statement)
        when "M-CM1-C05" then rounding(table)
        when "M-CM2-N01"
          ordered = exercise.payload.dig("interaction", "fields").any? { |field| field["type"] == "ordre" }
          ordered ? Guide.new(CALCULATION, :table) : Guide.new(PLACE_VALUE, :statement)
        when "M-CE2-N03" then Guide.new(ROUNDING, :board) if %w[nearest distance].include?(family)
        else template_guide(family, table) || UNIT_GUIDES[unit]
        end
      end

      def self.rounding(table)
        convention = table.dig("rows", 0, 3)
        return Guide.new(WORK, :table) unless convention == "Unité la plus proche, vers le haut à partir de 5 dixièmes"

        Guide.new("À partir de 5 dixièmes, arrondis à l’unité supérieure. #{WORK}", :statement)
      end

      def self.template_guide(family, table)
        columns = table.fetch("columns")
        case family
        when "length_unit"
          Guide.new("Vérifie avec un tableau de conversion dans ton cahier ou sur ton ardoise.", :statement)
        when "cube_rangs" then Guide.new(CONVERSION, :statement)
        when "read_classes", "classes", "millions", "decomposer", "zeros", "numerateur", "virgule"
          Guide.new(PLACE_VALUE, :statement)
        when "large_words" then Guide.new(PLACE_VALUE, :statement) if columns.include?("À ajouter")
        when "bound" then Guide.new(ROUNDING, :board)
        else board_guide(family, columns)
        end
      end

      def self.board_guide(family, columns)
        case family
        when "controler_le_milieu", "placer_les_sommets", "verifier_le_partage", "garder_un_facteur",
             "transformer_les_details", "placer_le_sommet"
          return if family == "placer_le_sommet" && !columns.include?("CD en carreaux")

          Guide.new("Fais la construction dans ton cahier.", :board)
        when "grow_twice", "budget_pay", "fourchette", "neuf", "ecarter_le_cas_plat",
             "deal_zero", "budget_sum"
          return if family == "deal_zero" && !columns.first.start_with?("Nombre de ")
          return if family == "budget_sum" && !columns.include?("Jours travaillés")

          Guide.new(CALCULATION, :board)
        end
      end
      private_class_method :rounding, :template_guide, :board_guide
    end
  end
end
