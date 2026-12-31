# frozen_string_literal: true

module MekaV2
  module Pupil
    # Local, replaceable fallback for the practice screens. Never called
    # to choose a training target. The lab lets the reviewer choose instead.
    class PracticeTutor
      def initialize(support)
        @support = support
      end

      def choose(answer, result, previous)
        gained = result[:fields].any? { |id, value| value == "juste" && previous&.field_verdicts&.dig(id) != "juste" }
        moved = (@support.gestures - Array(previous&.gestures)).any?
        return "garder" if gained || moved

        # Only suggest a different way to look. A distractor is not a diagnosis.
        desired = case @support.kind
        when :places
          if @support.view == :packets && previous&.submitted_answer == answer
            :untie
          elsif @support.view == :base
            answer["number"].to_i == @support.numbers.sum ? :packets : :bars
          end
        when :letters
          left, right = @support.letters.map(&:downcase)
          picked = answer["join"].to_s
          before = previous&.submitted_answer&.fetch("join", nil).to_s
          return "garder" if before.present? && !before.start_with?(left) && picked.start_with?(left)

          if picked == right + left
            :slide
          elsif picked.start_with?(left)
            :cover
          end
        when :bundles
          a, b = @support.numbers
          :split if answer["total"].to_i == a + b - 10
        when :directions
          if @support.view == :base
            actions = answer.fetch("pick").map { |s| s.split(" → ").sort }
            actions.uniq.one? ? :pairs : :path
          end
        when :calendar then :strip
        when :opinion then :speakers
        when :ribbons then :aligned
        when :timetable then :cross if @support.view == :base
        when :triangle
          :compass if @support.moves.empty?
        when :reasoning
          result[:fields]["broken_step"] == "incorrect" ? :fact : :compare
        when :portraits
          if @support.view == :base
            @support.portraits.any? { |s| s.start_with?("#{answer["response"]},") } ? :track : :profiles
          end
        when :headline
          if result[:fields]["quantity_kind"] == "incorrect"
            :pictorial
          elsif result[:fields]["reference_group"] == "incorrect"
            :structured
          else
            @support.view == :structured ? :rule : :structured
          end
        end
        index = @support.alternatives.keys.index(desired)
        index ? @support.options.fetch(index + 1).fetch("ref") : "garder"
      end

      def words(mode, fields = {})
        return VisualDemonstration.new(@support).steps if mode == "DEMONTRER"
        return [transmission] if mode == "TRANSMETTRE"

        text = case @support.kind
        when :places
          if fields["number"] == "juste"
            "Tu as trouvé le nombre. Compare-le au nombre que Rokia a lu."
          elsif @support.view == :untie
            "Compte les bâtonnets du paquet. Combien en vois-tu en dehors du paquet ?"
          else
            "Regarde la colonne de gauche. Que vaut une dizaine ?"
          end
        when :letters
          case @support.view
          when :slide then "Suis la flèche avec le repère pour retrouver l’ordre des deux lettres."
          when :cover
            ["Regarde la lettre visible. Compare-la à la dernière lettre de ton choix.",
              "Suis la flèche. Quelle lettre vois-tu à la fin ?",
              "Regarde la lettre visible. Compare-la à la première lettre de ton choix."].fetch(@support.step)
          else "Regarde les deux lettres dans le sens de la flèche. Laquelle vient en premier ?"
          end
        when :bundles
          ["Commence par réunir les bâtonnets qui ne sont pas attachés.",
            "Cherche si tu peux faire un paquet de dix avec les bâtonnets seuls.",
            "Regarde le nouveau paquet. Compte-le avec les autres paquets."].fetch(@support.observations.size)
        when :directions
          @support.view == :pairs ? "Regarde les deux suites de la même ligne. Quel geste vient d’abord ?" :
            "Relis le mot « après » dans la première ligne. Quel geste dois-tu faire d’abord ?"
        when :calendar
          if fields["premier"] == "juste"
            "Tu as trouvé le premier jour. Pointe chaque date depuis ce jour jusqu’à la fête, en la comptant aussi."
          elsif @support.view == :strip && @support.step.zero?
            "Le repère est sur le départ. Avance d’un jour pour chercher le lendemain."
          else
            "Retrouve le jour du départ. Quel jour vient juste après ?"
          end
        when :opinion
          if fields["judgement"] == "juste"
            fields["owner"] == "juste" ? "Quelle phrase raconte un geste que tu pourrais vérifier ?" :
              "Tu as trouvé l’avis. Quel prénom est écrit à côté de ce message ?"
          else
            "Relis les deux messages. Quel mot donne une impression personnelle ?"
          end
        when :ribbons
          if %w[A B].all? { |label| @support.cut?(label) }
            "Compare une seule part de chaque ruban, en partant du même bord."
          else
            "Découpe les rubans qui sont encore entiers. Compare ensuite une seule part de chacun."
          end
        when :timetable
          "Suis la ligne de l’atelier demandé. Où rencontre-t-elle la colonne du jour demandé ?"
        when :triangle
          "Observe les longueurs données. Vérifie avec le compas les distances depuis A et depuis B."
        when :reasoning
          if fields["broken_step"] == "juste"
            "Tu as trouvé l’étape. Compare maintenant ses mots avec ceux du fait pour expliquer ton choix."
          elsif fields["problem"] == "juste"
            "Ton explication est juste. À quelle étape peux-tu la vérifier pour la première fois ?"
          else
            "Commence par le fait. Compare sa phrase à la première étape."
          end
        when :portraits
          "Relis la note. Quels enfants peux-tu garder avec le pronom avant de vérifier l’objet ?"
        when :headline
          if fields["quantity_kind"] != "juste"
            "Relis la méthode. Que mesure-t-on et avec quelle précision ?"
          elsif fields["reference_group"] != "juste"
            "Le titre parle de toute l’école. Quel groupe a réellement été suivi ?"
          else
            "Compare la durée annoncée dans le titre avec les dates du relevé. Que peux-tu affirmer ?"
          end
        end
        [text]
      end

      private

      def transmission
        case @support.kind
        when :places then "Bien lu ! Pour écrire un nombre, regarde ce que vaut chaque chiffre dans sa colonne."
        when :letters then "Bravo, tu as lu les lettres dans l’ordre. La flèche t’indique par où commencer."
        when :bundles then "Tu as trouvé le total ! Quand tu formes un paquet de dix, pense à le compter avec les autres paquets."
        when :directions then "Bravo ! Pour remettre des gestes dans l’ordre, cherche les mots qui disent quand les faire."
        when :calendar then "Tu as bien compté. Pour une durée, vérifie toujours le premier et le dernier jour à compter."
        when :opinion then "Tu as distingué le récit et l’avis. Pour retrouver qui parle, relie les mots à leur auteur."
        when :ribbons then "Bravo ! Pour comparer deux parts, place leur départ au même endroit et regarde jusqu’où va chacune."
        when :timetable then "Tu as trouvé le prénom. Dans un tableau, suis la ligne et la colonne jusqu’à leur rencontre."
        when :triangle then "Tu as bien comparé les longueurs. Un triangle isocèle a au moins deux côtés de même longueur."
        when :reasoning then "Tu as repéré le premier problème et sa raison. Vérifie toujours chaque étape avec ce que tu sais déjà."
        when :portraits then "Tu as croisé les indices. Pour retrouver une personne, vérifie tous les détails de la phrase."
        when :headline then "Ton titre respecte le relevé. Garde toujours la précision, le groupe et la durée de l’observation."
        end
      end
    end
  end
end
