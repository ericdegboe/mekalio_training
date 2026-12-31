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
        return unless exercise.code.to_s.match?(/\AM-CM1-C01-RETOUR[12]\z/)

        table = exercise.payload.dig("source", "support")
        return unless table&.dig("columns")&.last(2) == ["Calcul A", "Calcul B"]

        %w[A B].zip(table.fetch("rows").sole.last(2)).to_h
      end

      def for(exercise, attempted: false)
        support = exercise.payload.dig("source", "support")
        return unless support&.dig("type") == "tableau"

        row = support.fetch("rows").first
        case exercise.code
        when /\AM-CE1-C09-/
          { kind: :sharing, title: "Partager par étapes", total: row[0], parts: row[1] }
        when /\AM-CE2-C04-/
          { kind: :split, title: "Décomposer #{row[1]} en deux parties", total: row[1], factor: row[0] }
        when /\AM-CP2-C12-/
          { kind: :steps, title: "Essaie un pas à la fois", start: row.first, bundle: exercise.code.include?("-DIX") }
        when /\AM-CE2-N08-VIRGULE[12]\z/
          { kind: :tenths, title: "Une bande entière vaut une unité" }
        when /\AM-CE1-N05-COULEUR[12]\z/
          { kind: :colour, title: "Complète la bande", size: row[0], fixed: row[1] }
        when /\AM-CM2-N03-CENT[12]\z/
          { kind: :grid, title: "Colorie les cases de ton choix", size: 100 }
        when /\AM-CM2-N03-LIEN[12]\z/
          { kind: :disk, title: "Colorie le disque", size: Integer(row.first.split("/").last) }
        when /\AM-CM2-N03-PART[12]\z/
          { kind: :compare, title: "Compare les deux jardins", size: Integer(row.first.split("/").last) }
        when /\AM-CE2-M05-/
          { kind: :clock, title: "Déplace les aiguilles", labels: support["columns"], values: row,
            dial_only: !attempted && exercise.code.match?(/-INSTANT[12]\z/) }
        when /\AM-CM1-C01-RETOUR[12]\z/
          calculator if calculator_choices(exercise)
        when /\ACM1-CT-BOUNDS[A-F]\z/
          words = %w[Zéro Un Deux Trois Quatre Cinq Six Sept Huit Neuf Dix Onze Douze]
          votes = support["rows"].to_h.values_at("Matin", "Soir", "Absents").map { |word| words.index(word) }
          return if votes.any?(&:nil?)

          { kind: :votes, title: "Essaie de répartir les voix des absents", votes: votes, supplementary: true }
        end
      end
    end
  end
end
