module MekaV2
  module Pupil
    # Free trials use public givens only. No target, correction, saved
    # answer or executable catalogue markup is sent to the work surface.
    module LocalTool
      module_function

      def calculator
        { kind: :calculator, title: "Calculatrice" }
      end

      # Put the two public expressions on the choices themselves. This
      # replaces the reader's inert calculator even without JavaScript.
      def calculator_choices(exercise)
        return unless exercise.template_payload&.dig("family") == "retour"

        table = exercise.payload.dig("source", "support")
        return unless table.is_a?(Hash) && table["type"] == "tableau"
        return unless table&.dig("columns")&.last(2) == ["Calcul A", "Calcul B"]

        %w[A B].zip(table.fetch("rows").sole.last(2)).to_h
      end

      def for(exercise, attempted: false)
        support = exercise.payload.dig("source", "support")
        return unless support&.dig("type") == "tableau"

        return calculator if calculator_choices(exercise)

        family = exercise.template_payload&.dig("family")
        row = support.fetch("rows").first
        case family
        when "whole_rounds", "step_left", "long_share"
          { kind: :sharing, title: "Partager par étapes", total: row[0], parts: row[1] }
        when "split_small", "split_large", "split_friendly"
          { kind: :split, title: "Décomposer #{row[1]} en deux parties", total: row[1], factor: row[0] }
        when "make_ten", "jump_tens", "tens_goal"
          { kind: :steps, title: "Essaie un pas à la fois", start: row.first, bundle: family == "make_ten" }
        when "elapsed", "elapsed_seconds", "find_time"
          { kind: :clock, title: "Déplace les aiguilles", labels: support["columns"], values: row,
            dial_only: !attempted && family == "find_time" }
        when "bounds" then ballot(support)
        else fraction_tool(family, row)
        end
      end

      def fraction_tool(family, row)
        case family
        when "tenths" then { kind: :tenths, title: "Une bande entière vaut une unité" }
        when "complete_strip" then { kind: :colour, title: "Complète la bande", size: row[0], fixed: row[1] }
        when "part_sur_cent" then { kind: :grid, title: "Colorie les cases de ton choix", size: 100 }
        when "fraction_decimale" then { kind: :disk, title: "Colorie le disque", size: Integer(row.first.split("/").last) }
        when "comparer_parts" then { kind: :compare, title: "Compare les deux jardins", size: Integer(row.first.split("/").last) }
        end
      end

      def ballot(support)
        words = %w[Zéro Un Deux Trois Quatre Cinq Six Sept Huit Neuf Dix Onze Douze]
        votes = support["rows"].to_h.values_at("Matin", "Soir", "Absents").map { |word| words.index(word) }
        return if votes.any?(&:nil?)

        { kind: :votes, title: "Essaie de répartir les voix des absents", votes: votes, supplementary: true }
      end
    end
  end
end
