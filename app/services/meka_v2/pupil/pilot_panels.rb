# frozen_string_literal: true

module MekaV2
  module Pupil
    # Archived support choices and captions used by the signed pilot
    # revisions. A current edition is selected through NotebookRegistry.
    module PilotPanels
      PILOTS = {
        "P03" => ["M-CI-N07-COLONNES", "Dizaines et unités", :places],
        "P06" => ["R-CI-D06-E01", "Deux lettres dans l’ordre", :letters],
        "P11" => ["M-CP2-C02-SOMME1", "Les bâtonnets d’Aïssatou", :bundles],
        "P18" => ["R-CP2-T02-E05", "Deux consignes", :directions],
        "P22" => ["M-CE1-M06-JOURS1", "Les jours de mars", :calendar],
        "P29" => ["CE1-CT-OPINIONA", "Après la danse", :opinion],
        "P35" => ["M-CE2-N07-COMPARER1", "Les deux rubans", :ribbons],
        "P38" => ["R-CE2-T02-E02", "Jour et atelier", :timetable],
        "P44" => ["M-CM1-G03-ARC2", "Le triangle au compas", :triangle],
        "P50" => ["CM1-CT-REASONA", "Le sac et la règle", :reasoning],
        "P57" => ["R-CM2-L05-E03", "Les trois enfants", :portraits],
        "P60" => ["CM2-CT-HEADLINEB", "Un titre fidèle", :headline]
      }.freeze
      VIEWS = {
        places: { base: "Relire les deux colonnes", packets: "Voir les paquets et les bâtonnets seuls",
          bars: "Comparer une barre de dix cases et des cases seules", untie: "Défaire un paquet pour compter son contenu" },
        letters: { base: "Voir les deux lettres ensemble", slide: "Suivre la flèche avec un repère mobile",
          cover: "Masquer puis découvrir une lettre à la fois" },
        directions: { base: "Relire les consignes ensemble", path: "Suivre les mots du temps, ligne par ligne",
          pairs: "Comparer les deux ordres possibles pour chaque ligne" },
        calendar: { base: "Revenir au calendrier du mois", strip: "Avancer sur une bande, un jour à la fois" },
        ribbons: { base: "Revenir aux rubans entiers et à leurs découpes", aligned: "Aligner le départ des parts découpées" },
        timetable: { base: "Retrouver le tableau simple", cross: "Suivre une ligne et une colonne avec deux repères",
          days: "Comparer les ateliers jour par jour" },
        triangle: { base: "Retrouver la planche du compas", compass: "Reporter les longueurs avec le compas, un arc à la fois" },
        reasoning: { base: "Relire le tableau entier", fact: "Revenir au fait et aux deux étapes",
          compare: "Comparer chaque étape avec le fait ou la règle" },
        portraits: { base: "Retrouver le texte entier", track: "Suivre les indices dans le texte",
          profiles: "Comparer les objets des trois enfants" },
        headline: { base: "Relire le relevé original", pictorial: "Séparer les indices sur des cartes illustrées",
          structured: "Ranger les indications du relevé dans un tableau", rule: "Vérifier le titre avec trois questions" }
      }.freeze
      PILOT_IDS = PILOTS.to_h { |id, (code, *)| [code, id] }.freeze

      def letters = task.support.fetch("text").split("→").map(&:strip)
      def masked? = view == :cover && step != 1 && study.answering?
      def visible_letters
        letters.map.with_index { |letter, i| masked? && step == i * 2 ? "□" : letter }
      end
      def lines = task.support.fetch("text").lines(chomp: true)
      def portraits = lines.fetch(1).split(/(?<=\.) /)

      def ordered_directions
        raise AdaptiveSupport::Unavailable unless study.phase == "demonstration"
        correct = task.exercise.payload.dig("correction", "controls").sole.fetch("reference")
        lines.map do |line|
          correct.find { |sequence| line.include?(sequence.split.last) } || raise(Unavailable)
        end
      end

      def workshop_target
        raise AdaptiveSupport::Unavailable unless study.phase == "demonstration"
        question = task.fields.first.fetch("label")
        row = rows.index { |values| question.include?(values.first) }
        col = task.support.fetch("columns").index { |day| question.include?(day) }
        raise AdaptiveSupport::Unavailable unless row && col && col.positive?
        [row, col]
      end

      # A row and a column are independent marks. Zero means no mark.
      def cursor = step.divmod(task.support.fetch("columns").size)

      private

      def pilot_choices(views)
        if kind == :headline
          # Two independent paths reach the last two supports before the QCM threshold.
          next_views = { base: %i[pictorial structured], pictorial: [:structured], structured: [:rule], rule: [] }
          return views.slice(*next_views.fetch(view))
        end
        return views.except(:base, :untie) if kind == :places && view == :base
        return views.slice(:base, :packets) if view == :bars || view == :untie

        views.except(view)
      end

      def pilot_controls
        case view
        when :slide
          [[(step + 1) % 3, ["Placer le repère à gauche", "Suivre la flèche", "Recommencer"].fetch(step)]]
        when :cover
          step == 1 ? [[0, "Cacher la première lettre"], [2, "Cacher la deuxième lettre"]] :
            [[1, step.zero? ? "Découvrir la première lettre" : "Découvrir la deuxième lettre"]]
        when :fact, :compare
          [1, 2].reject { |n| step == n }.map { |n| [n, "Observer l’étape #{n}"] }
        when :untie
          step.zero? ? [[1, "Délier le paquet"]] : [[0, "Refaire le paquet"]]
        when :strip then day_controls
        when :cross then cross_controls
        else point_controls
        end
      end

      def day_controls
        actions = []
        actions << [step - 1, "Reculer d’un jour"] if step.positive?
        actions << [step + 1, "Avancer d’un jour"] if step < numbers[4] - numbers[2]
        actions << [0, "Revenir au départ"] if step > 1
        actions
      end

      def cross_controls
        row, col = cursor
        columns = task.support.fetch("columns")
        horizontal = rows.map.with_index(1) { |r, n| [n * columns.size + col, "Ligne #{r.first}"] }
        vertical = columns.drop(1).map.with_index(1) { |label, n| [row * columns.size + n, "Colonne #{label}"] }
        choices_with_reset(horizontal + vertical)
      end

      def pilot_description
        case view
        when :slide then ["La flèche relie les deux lettres.", "Le repère est sous la lettre de gauche.", "Le repère est sous la lettre de droite."].fetch(step)
        when :cover
          return "Les deux lettres sont visibles." unless masked?

          step.zero? ? "La première lettre est cachée. La seconde reste visible." : "La seconde lettre est cachée. La première reste visible."
        when :compass then "La construction est guidée, un arc à la fois. #{compass_state} #{compass_steps.find(&:last).first}."
        when :fact then "Le fait est isolé au-dessus des deux étapes. La règle reste visible.#{focus_text}"
        when :compare then "Les étapes sont placées en regard du fait et de la règle.#{focus_text}"
        when :packets then marked("Paquets de dix et bâtonnets seuls dans les deux colonnes.")
        when :bars then marked("Barres de dix cases et cases seules dans les deux colonnes.")
        when :untie then "Le paquet peut être défait et refait. #{pointed.first}."
        when :path then marked("Deux lignes à suivre avec les repères « D’abord » et « Ensuite ».")
        when :pairs then marked("Les deux ordres possibles sont rapprochés de chaque phrase.")
        when :strip then marked("Bande des jours du #{numbers[2]} au #{numbers[4]} #{numbers[1]}.")
        when :aligned then ribbon_state("Les rubans partent du même bord. La première part de chaque ruban découpé est mise en évidence.")
        when :cross then marked("Deux repères indépendants pour suivre une ligne et une colonne.")
        when :days then marked("Une fiche par jour avec les ateliers et les responsables.")
        when :track then marked("Le texte et la note restent ensemble. On peut suivre une phrase.")
        when :profiles then marked("Une fiche par enfant montre ses objets. La note reste visible.")
        when :pictorial then marked("Le titre proposé accompagne des cartes illustrées du relevé.")
        when :structured then marked("Les indications du relevé sont rangées en tableau.")
        when :rule then marked("Trois questions sur la mesure, le groupe et la durée accompagnent le relevé.")
        else initial_caption
        end
      end

      def initial_caption
        case kind
        when :places then marked("Tableau des dizaines et des unités.")
        when :letters then "Deux lettres reliées par une flèche."
        when :directions then marked("Deux consignes écrites, une par ligne.")
        when :calendar then marked("Calendrier de #{numbers[1]} #{numbers[0]}. Le départ et la fête sont indiqués.")
        when :ribbons then ribbon_state("Les deux rubans sont sur la planche de découpe.")
        when :timetable then marked("Tableau des responsables par atelier et par jour.")
        when :triangle then "Planche du triangle. " + compass_state
        when :reasoning then "Un tableau présente le fait, la règle puis les deux étapes."
        when :portraits then marked("Un texte présente trois enfants et une note sur les objets.")
        when :headline then marked("Page du carnet avec le titre proposé et les données du relevé.")
        end
      end

      def focus_text
        step.positive? ? " L’étape #{step} est mise en évidence." : ""
      end

      def pilot_targets
        case kind
        when :places then task.support.fetch("columns")
        when :directions then ["Ligne 1", "Ligne 2"]
        when :calendar then ["Départ", "Fête"]
        when :timetable then view == :days ? task.support.fetch("columns").drop(1) : rows.map(&:first)
        when :portraits then portraits.map { |sentence| sentence.split(",").first }
        when :headline then ["Mesure", "Groupe", "Durée"]
        else []
        end
      end
    end
  end
end
