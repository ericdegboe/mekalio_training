# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Translate the requested action to the input available on this sheet.
      # Use the edition's material, including its scale and labels, for every number.
      class Directions
        ADDITIONS = %w[plain_sum single_carry triple_sum].freeze
        SHARING = %w[after_round exact_part pick_part left_out next_round part_left].freeze
        ALTITUDES = %w[choisir_le_trace comparer_les_traces prolonger_le_cote].freeze
        TRANSFORMS = %w[deplacer_tous_les_points retourner_sur_un_axe tourner_autour_du_centre].freeze

        def initialize(task)
          @task = task
          @template = task.exercise.template_payload&.dig("family")
          @support = task.exercise.payload.dig("source", "support") || {}
        end

        def scene(text)
          rows = @support["rows"]
          return text if rows.blank?
          return rows.flatten.join(" + ") if ADDITIONS.include?(@template)
          return "#{rows.first.join(' × ')}. #{text}" if @template == "factors"

          text
        end

        def prompt(text)
          if ALTITUDES.include?(@template)
            surface = columns.first.to_s.start_with?("Côté") ? "Sur papier" : "Sur le quadrillage à l’écran"
            return "#{surface}, #{text.sub(/\A./, &:downcase)} Seules tes réponses sont vérifiées."
          end
          return "#{text} Place tes points sur le quadrillage avant de tracer les trajets." if TRANSFORMS.include?(@template)
          return "Un tour, c’est un objet dans chaque panier. #{text}" if SHARING.include?(@template)
          return scale_notice(text) if columns.first == "Valeur du pas vertical"

          calculation(text)
        end

        def on_paper(steps)
          if ALTITUDES.include?(@template)
            from, to = "Sur le quadrillage à l’écran", "Sur du papier quadrillé"
          elsif TRANSFORMS.include?(@template)
            from, to = "sur le quadrillage", "sur du papier quadrillé"
          else
            return steps
          end

          steps.map do |step|
            next step unless step["prompt"]

            step.merge("prompt" => step["prompt"].sub(from, to))
          end
        end

        # The original letter is submitted, even if the two cards are reordered.
        def card_caption(field, value)
          return unless comparison? && field["id"] == "carte"

          column = columns.index("Carte #{value}")
          return unless column

          number = @support.dig("rows", 0, column)
          "#{value} · #{number.to_s.gsub(/(?<=\d)(?=(?:\d{3})+\z)/, ' ')}" if number.present?
        end

        private

        def columns = @support["type"] == "tableau" ? @support.fetch("columns") : []
        def comparison? = @template == "compare" && @task.fields.many? && columns.include?("Carte A")

        def scale_notice(text)
          "Un pas vertical vaut #{@support.dig('rows', 0, 0)} #{@support.dig('units', 0)}. #{text}"
        end

        def calculation(text)
          return "#{text} La case □ représente le résultat que tu as trouvé." if @template == "proof"
          return text.delete_suffix(" Vérifie dans le tableau.") if @template == "length_unit"
          return text.sub("Quel nombre est le plus grand", "Quelle carte porte le plus grand nombre") if comparison?
          if @template == "ecriture"
            return text.sub("Place les parenthèses autour du groupe A ou B", "Choisis le groupe A ou B à mettre entre parenthèses")
          end
          if %w[cross point].include?(@template) && columns.first(2) == ["Départ", "Taille d’un petit pas"]
            return "#{text} Le premier trait compte pour zéro pas. Seul le nombre écrit est vérifié."
          end

          @task.fields.one? ? adapt_input(text, @task.fields.first) : text
        end

        def adapt_input(text, field)
          case field["type"]
          when "entier"
            text.sub(/\APose le calcul et trouve le résultat\.\z/, "Pose le calcul, puis écris le résultat dans la case.")
          when "ordre"
            return text unless field["options"] == %w[A B C D]

            text.sub(/\ATouche les cartes dans l’ordre,/, "Choisis les lettres des cartes dans l’ordre,")
          when "passage"
            amount = text.include?("trois étiquettes") && @task.selection_count(field) == 3 ? "les trois" : "les"
            text.sub(/\AÉcris ce nombre en lettres(?: ou choisis les trois étiquettes dans l’ordre)?\.\z/,
              "Choisis #{amount} étiquettes dans l’ordre pour écrire ce nombre en lettres.")
          else text
          end
        end
      end
    end
  end
end
