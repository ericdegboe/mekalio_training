# frozen_string_literal: true

module MekaV2
  module Pupil
    module Workshop
      # Static prompts for the original signed lab sessions only.
      class Guidance < PracticeTutor
        private

        def desired_view(answer, result, previous)
          case @support.kind
          when :places then places_choice(answer, previous)
          when :letters then letters_choice(answer, previous)
          when :directions then directions_choice(answer)
          when :calendar then :strip
          when :ribbons then :aligned
          when :timetable then :cross if @support.view == :base
          when :triangle then :compass if @support.moves.empty?
          when :reasoning then result[:fields]["broken_step"] == "incorrect" ? :fact : :compare
          when :portraits then portraits_choice(answer)
          when :headline then headline_choice(result)
          end
        end

        def hint(_answer, fields)
          case @support.kind
          when :places then places_hint(fields)
          when :letters then letters_hint
          when :directions then directions_hint
          when :calendar then calendar_hint(fields)
          when :ribbons then ribbons_hint
          when :timetable then "Suis la ligne de l’atelier demandé. Où rencontre-t-elle la colonne du jour demandé ?"
          when :triangle then "Observe les longueurs données. Vérifie avec le compas les distances depuis A et depuis B."
          when :reasoning then reasoning_hint(fields)
          when :portraits then "Relis la note. Quels enfants peux-tu garder avec le pronom avant de vérifier l’objet ?"
          when :headline then headline_hint(fields)
          else raise AdaptiveSupport::Unavailable
          end
        end

        def transmission
          case @support.kind
          when :places then "Bien lu ! Pour écrire un nombre, regarde ce que vaut chaque chiffre dans sa colonne."
          when :letters then "Bravo, tu as lu les lettres dans l’ordre. La flèche t’indique par où commencer."
          when :directions then "Bravo ! Pour remettre des gestes dans l’ordre, cherche les mots qui disent quand les faire."
          when :calendar then "Tu as bien compté. Pour une durée, vérifie toujours le premier et le dernier jour à compter."
          when :ribbons then "Bravo ! Pour comparer deux parts, place leur départ au même endroit et regarde jusqu’où va chacune."
          when :timetable then "Tu as trouvé le prénom. Dans un tableau, suis la ligne et la colonne jusqu’à leur rencontre."
          when :triangle then "Tu as bien comparé les longueurs. Un triangle isocèle a au moins deux côtés de même longueur."
          when :reasoning then "Tu as repéré le premier problème et sa raison. Vérifie toujours chaque étape avec ce que tu sais déjà."
          when :portraits then "Tu as croisé les indices. Pour retrouver une personne, vérifie tous les détails de la phrase."
          when :headline then "Ton titre respecte le relevé. Garde toujours la précision, le groupe et la durée de l’observation."
          else raise AdaptiveSupport::Unavailable
          end
        end

        def places_choice(answer, previous)
          if @support.view == :packets && previous&.submitted_answer == answer
            :untie
          elsif @support.view == :base
            answer["number"].to_i == @support.numbers.sum ? :packets : :bars
          end
        end

        def letters_choice(answer, previous)
          left, right = @support.letters.map(&:downcase)
          picked = answer["join"].to_s
          before = previous&.submitted_answer&.fetch("join", nil).to_s
          return nil if before.present? && !before.start_with?(left) && picked.start_with?(left)

          if picked == right + left
            :slide
          elsif picked.start_with?(left)
            :cover
          end
        end

        def directions_choice(answer)
          if @support.view == :base
            actions = answer.fetch("pick").map { |s| s.split(" → ").sort }
            actions.uniq.one? ? :pairs : :path
          end
        end

        def portraits_choice(answer)
          if @support.view == :base
            @support.portraits.any? { |s| s.start_with?("#{answer["response"]},") } ? :track : :profiles
          end
        end

        def headline_choice(result)
          if result[:fields]["quantity_kind"] == "incorrect"
            :pictorial
          elsif result[:fields]["reference_group"] == "incorrect"
            :structured
          else
            @support.view == :structured ? :rule : :structured
          end
        end

        def places_hint(fields)
          if fields["number"] == "juste"
            "Tu as trouvé le nombre. Compare-le au nombre que Rokia a lu."
          elsif @support.view == :untie
            "Compte les bâtonnets du paquet. Combien en vois-tu en dehors du paquet ?"
          else
            "Regarde la colonne de gauche. Que vaut une dizaine ?"
          end
        end

        def letters_hint
          case @support.view
          when :slide then "Suis la flèche avec le repère pour retrouver l’ordre des deux lettres."
          when :cover
            ["Regarde la lettre visible. Compare-la à la dernière lettre de ton choix.",
              "Suis la flèche. Quelle lettre vois-tu à la fin ?",
              "Regarde la lettre visible. Compare-la à la première lettre de ton choix."].fetch(@support.step)
          else "Regarde les deux lettres dans le sens de la flèche. Laquelle vient en premier ?"
          end
        end

        def directions_hint
          @support.view == :pairs ? "Regarde les deux suites de la même ligne. Quel geste vient d’abord ?" :
            "Relis le mot « après » dans la première ligne. Quel geste dois-tu faire d’abord ?"
        end

        def calendar_hint(fields)
          if fields["premier"] == "juste"
            "Tu as trouvé le premier jour. Pointe chaque date depuis ce jour jusqu’à la fête, en la comptant aussi."
          elsif @support.view == :strip && @support.step.zero?
            "Le repère est sur le départ. Avance d’un jour pour chercher le lendemain."
          else
            "Retrouve le jour du départ. Quel jour vient juste après ?"
          end
        end

        def ribbons_hint
          if %w[A B].all? { |label| @support.cut?(label) }
            "Compare une seule part de chaque ruban, en partant du même bord."
          else
            "Découpe les rubans qui sont encore entiers. Compare ensuite une seule part de chacun."
          end
        end

        def reasoning_hint(fields)
          if fields["broken_step"] == "juste"
            "Tu as trouvé l’étape. Compare maintenant ses mots avec ceux du fait pour expliquer ton choix."
          elsif fields["problem"] == "juste"
            "Ton explication est juste. À quelle étape peux-tu la vérifier pour la première fois ?"
          else
            "Commence par le fait. Compare sa phrase à la première étape."
          end
        end

        def headline_hint(fields)
          if fields["quantity_kind"] != "juste"
            "Relis la méthode. Que mesure-t-on et avec quelle précision ?"
          elsif fields["reference_group"] != "juste"
            "Le titre parle de toute l’école. Quel groupe a réellement été suivi ?"
          else
            "Compare la durée annoncée dans le titre avec les dates du relevé. Que peux-tu affirmer ?"
          end
        end
      end
    end
  end
end
