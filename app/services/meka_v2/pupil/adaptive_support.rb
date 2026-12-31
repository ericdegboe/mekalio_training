# frozen_string_literal: true

module MekaV2
  module Pupil
    # This is the inventory of *implemented* views. A catalogue suggestion
    # alone never enables an action. Their names stay on the Rails side.
    class AdaptiveSupport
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
        bundles: { base: "Retrouver la planche des bâtonnets", split: "Séparer les paquets et les bâtonnets seuls, pas à pas" },
        directions: { base: "Relire les consignes ensemble", path: "Suivre les mots du temps, ligne par ligne",
          pairs: "Comparer les deux ordres possibles pour chaque ligne" },
        calendar: { base: "Revenir au calendrier du mois", strip: "Avancer sur une bande, un jour à la fois" },
        opinion: { base: "Revenir aux paroles des deux enfants", speakers: "Aligner les messages avec le nom de chaque enfant" },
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
      class Unavailable < StandardError; end

      attr_reader :task, :study, :kind, :view, :step, :theme, :pilot

      def self.for(task, study, theme: "light")
        return unless Rails.env.local?

        id = PILOTS.find { |_id, entry| entry.first == task.exercise.code }&.first
        return unless id && !study.resolved_variant && TrainingPolicy.proposal["exercises"][task.exercise.code] == task.exercise.revision

        new(task, study, id, theme)
      rescue ReviewEvidence::Invalid
        nil
      end

      def initialize(task, study, pilot, theme)
        @task, @study, @theme, @pilot = task, study, theme, pilot
        @kind = PILOTS.fetch(pilot).last
        state = study.observations.grep(Hash).last || {}
        @view = VIEWS.fetch(kind).keys.find { |v| v.to_s == state["vue"] } || :base
        @step = state.fetch("pas", 0)
        @retained_moves = state.fetch("conserves", 0)
      end

      def moves = study.observations.grep(String)
      def numbers = task.support.fetch("rows").first
      def rows = task.support.fetch("rows")
      def letters = task.support.fetch("text").split("→").map(&:strip)
      def masked? = view == :cover && step != 1 && %w[exercise proof].include?(study.phase)
      def visible_letters
        letters.map.with_index { |letter, i| masked? && step == i * 2 ? "□" : letter }
      end
      def physical? = %i[bundles triangle ribbons].include?(kind)
      def lines = task.support.fetch("text").lines(chomp: true)
      def portraits = lines.fetch(1).split(/(?<=\.) /)
      # The signed ribbon board has one cut control per ribbon, A then B.
      # Cutting disables its control. Undo restores it, even if the UI is renamed.
      def cut?(label)
        cuts = board.fetch("controls").each_index.reject { |i| board.dig("controls", i, "history") }
        raise Unavailable unless cuts.size == 2

        board.fetch("moves").fetch(cuts.fetch(%w[A B].index(label))).nil?
      end

      # These two lookups are only for the solved frames. Neither depends
      # on the order of the options or the location of a cell in the grid.
      def ordered_directions
        raise Unavailable unless study.phase == "demonstration"
        correct = task.exercise.payload.dig("correction", "controls").sole.fetch("reference")
        lines.map do |line|
          correct.find { |sequence| line.include?(sequence.split.last) } || raise(Unavailable)
        end
      end

      def workshop_target
        raise Unavailable unless study.phase == "demonstration"
        question = task.fields.first.fetch("label")
        row = rows.index { |values| question.include?(values.first) }
        col = task.support.fetch("columns").index { |day| question.include?(day) }
        raise Unavailable unless row && col && col.positive?
        [row, col]
      end

      # A row and a column are independent marks. Zero means no mark.
      def cursor = step.divmod(task.support.fetch("columns").size)

      def pointed
        case view
        when :cross
          row, col = cursor
          [("ligne #{rows[row - 1].first}" if row.positive?), ("colonne #{task.support["columns"][col]}" if col.positive?)].compact
        when :strip then ["#{numbers[2] + step} #{numbers[1]}"]
        when :untie then [step.zero? ? "Paquet attaché" : "Paquet délié"]
        else step.positive? ? [targets.fetch(step - 1)] : []
        end
      end

      def board
        return ReaderBoard::EMPTY unless physical?
        @board ||= task.board(theme: theme, moves: moves)
        raise Unavailable, "La planche est indisponible." if @board.fetch("drawings").empty?
        @board
      end

      def observations
        return board.fetch("observed_moves", []) if physical?
        return [] if step.zero?

        case view
        when :slide then [step == 1 ? "Repère placé à gauche" : "Repère déplacé vers la droite"]
        when :cover then [step == 1 ? "Les deux lettres ont été découvertes" : "La lettre de droite a été masquée"]
        when :untie then pointed
        when :fact, :compare then ["Étape #{step} affichée pour la comparaison"]
        else pointed.map { |label| "Repère · #{label}" }
        end
      end

      # Keep the marks on the board across a switch. Only attribute actions
      # carried out on this view to the pupil on this view.
      def gestures = physical? ? observations.drop(@retained_moves) : observations

      def description
        return "Bilan de l’exercice." if study.phase == "summary"

        case view
        when :slide then ["La flèche relie les deux lettres.", "Le repère est sous la lettre de gauche.", "Le repère est sous la lettre de droite."].fetch(step)
        when :cover
          return "Les deux lettres sont visibles." unless masked?

          step.zero? ? "La première lettre est cachée. La seconde reste visible." : "La seconde lettre est cachée. La première reste visible."
        when :split then "Les paquets de dix sont séparés des bâtonnets seuls. " + bundle_state
        when :compass then "La construction est guidée, un arc à la fois. #{compass_state} #{compass_steps.find(&:last).first}."
        when :fact then "Le fait est isolé au-dessus des deux étapes. La règle reste visible.#{focus_text}"
        when :compare then "Les étapes sont placées en regard du fait et de la règle.#{focus_text}"
        when :packets then marked("Paquets de dix et bâtonnets seuls dans les deux colonnes.")
        when :bars then marked("Barres de dix cases et cases seules dans les deux colonnes.")
        when :untie then "Le paquet peut être défait et refait. #{pointed.first}."
        when :path then marked("Deux lignes à suivre avec les repères « D’abord » et « Ensuite ».")
        when :pairs then marked("Les deux ordres possibles sont rapprochés de chaque phrase.")
        when :strip then marked("Bande des jours du #{numbers[2]} au #{numbers[4]} #{numbers[1]}.")
        when :speakers then marked("Tableau des messages, des prénoms et des paroles.")
        when :aligned then ribbon_state("Les rubans partent du même bord. La première part de chaque ruban découpé est mise en évidence.")
        when :cross then marked("Deux repères indépendants pour suivre une ligne et une colonne.")
        when :days then marked("Une fiche par jour avec les ateliers et les responsables.")
        when :track then marked("Le texte et la note restent ensemble. On peut suivre une phrase.")
        when :profiles then marked("Une fiche par enfant montre ses objets. La note reste visible.")
        when :pictorial then marked("Le titre proposé accompagne des cartes illustrées du relevé.")
        when :structured then marked("Les indications du relevé sont rangées en tableau.")
        when :rule then marked("Trois questions sur la mesure, le groupe et la durée accompagnent le relevé.")
        else
          case kind
          when :places then marked("Tableau des dizaines et des unités.")
          when :letters then "Deux lettres reliées par une flèche."
          when :bundles then "Planche des bâtonnets. " + bundle_state
          when :directions then marked("Deux consignes écrites, une par ligne.")
          when :calendar then marked("Calendrier de #{numbers[1]} #{numbers[0]}. Le départ et la fête sont indiqués.")
          when :opinion then marked("Deux enfants prennent la parole, chacun dans une bulle.")
          when :ribbons then ribbon_state("Les deux rubans sont sur la planche de découpe.")
          when :timetable then marked("Tableau des responsables par atelier et par jour.")
          when :triangle then "Planche du triangle. " + compass_state
          when :reasoning then "Un tableau présente le fait, la règle puis les deux étapes."
          when :portraits then marked("Un texte présente trois enfants et une note sur les objets.")
          when :headline then marked("Page du carnet avec le titre proposé et les données du relevé.")
          end
        end
      end

      def bundle_state
        ["Les deux quantités de départ sont visibles.", "Les bâtonnets seuls sont réunis.",
          "Un nouveau paquet de dix est formé."].fetch(observations.size)
      end

      def compass_labels = board.fetch("visual_data").first.fetch("labels").map(&:last)

      def aperture
        # The first length label is AB. The second, when present, is the
        # actual opening shown on the reader, even if the two happen to match.
        compass_labels.grep(/\A\d+ cm\z/)[1]
      end

      def arcs
        compass_labels.filter_map do |label|
          match = /\A([AB]) · (\d+ cm)\z/.match(label)
          [match[1], match[2]] if match
        end.to_h
      end

      def graduation(index)
        board.dig("controls", index, "short").to_s[/\A(\d+) cm\z/, 1] if kind == :triangle
      end

      def linked?
        compass_labels.include?("C") && controls.none? { |position, _| graduation(position) }
      end

      def compass_state
        marks = arcs.map { |point, radius| "Arc de rayon #{radius} depuis #{point}" }
        marks << "Aucun arc tracé" if marks.empty?
        marks << "Sommet C placé" if compass_labels.include?("C")
        marks << "Côtés reliés" if linked?
        tool = aperture ? "Compas ouvert à #{aperture}" : "Compas fermé"
        (["Base AB de #{numbers[0]} cm", tool] + marks).join(". ") + "."
      end

      def compass_steps
        active = if arcs["A"] != "#{numbers[1]} cm"
          0
        elsif arcs["B"] != "#{numbers[2]} cm"
          1
        else
          2
        end
        last = linked? ? "Compare les trois côtés" : "Relie les points"
        ["Reporte AC depuis A", "Reporte BC depuis B", last].map.with_index { |name, i| [name, i == active] }
      end

      def focus_text
        step.positive? ? " L’étape #{step} est mise en évidence." : ""
      end

      def alternatives
        views = VIEWS.fetch(kind)
        if kind == :headline
          # Two independent paths reach the last two supports before the QCM threshold.
          next_views = { base: %i[pictorial structured], pictorial: [:structured], structured: [:rule], rule: [] }
          return views.slice(*next_views.fetch(view))
        end
        return views.except(:base, :untie) if kind == :places && view == :base
        return views.slice(:base, :packets) if view == :bars || view == :untie

        views.except(view)
      end

      def options
        return [] if alternatives.empty?

        [{ "ref" => "garder", "description" => "Conserver le support actuel" }] +
          alternatives.values.map.with_index { |description, i| { "ref" => "s#{i + 1}", "description" => description } }
      end

      def choose!(reference)
        return if reference == "garder"
        i = options.drop(1).index { |option| option["ref"] == reference }
        raise StudyFlow::Stale unless i
        board if physical?
        @view = alternatives.keys.fetch(i)
        @retained_moves = moves.size if physical?
        @step = 0
        save_state
      end

      # Object returned to the pupil is derived from exactly the same
      # enabled controls as the offline adapter, including undo / restart.
      def controls
        if physical?
          return board.fetch("moves").each_with_index.filter_map do |label, i|
            detail = board.dig("controls", i) || {}
            next if label.blank? || detail["current"]
            next if moves.size >= ReaderBoard::MAX_MOVES && !%w[undo restart].include?(detail["history"])
            raise Unavailable if detail["inputs"].present?
            [i, label]
          end
        end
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
        when :strip
          actions = []
          actions << [step - 1, "Reculer d’un jour"] if step.positive?
          actions << [step + 1, "Avancer d’un jour"] if step < numbers[4] - numbers[2]
          actions << [0, "Revenir au départ"] if step > 1
          actions
        when :cross
          row, col = cursor
          columns = task.support.fetch("columns")
          horizontal = rows.map.with_index(1) { |r, n| [n * columns.size + col, "Ligne #{r.first}"] }
          vertical = columns.drop(1).map.with_index(1) { |label, n| [row * columns.size + n, "Colonne #{label}"] }
          choices_with_reset(horizontal + vertical)
        else
          choices_with_reset(targets.map.with_index(1) { |label, n| [n, "Pointer · #{label}"] })
        end
      end

      def actions
        available = controls
        stamp = Meka::Exercise.digest([task.exercise.revision, study.phase, study.errors_count, view.to_s, step, moves, available])[0, 12]
        available.map.with_index do |(_, label), i|
          { "ref" => "a#{i + 1}-#{stamp}", "description" => label, "parametres" => [] }
        end
      end

      def act!(reference, values: [])
        i = actions.index { |a| a.fetch("ref") == reference }
        raise StudyFlow::Stale unless i && values == [] && %w[exercise proof].include?(study.phase)
        position = controls.fetch(i).first
        if physical?
          updated, @board, = BoardGesture.apply(task.exercise, theme: theme, moves: moves,
            board: board, position: position, values: values)
          save_state(updated)
        else
          @step = position
          save_state
        end
      end

      # Short labels and the current, non-clickable mark are rendered only
      # in the UI. A disabled graduation must never be offered as an action.
      def action_groups
        scale, rest = [], []
        controls.zip(actions).each do |(position, _), action|
          if (cm = graduation(position))
            scale << action.merge("cm" => cm)
          else
            rest << action
          end
        end
        if scale.any? && aperture
          scale << { "cm" => aperture.to_i.to_s }
          scale.sort_by! { |item| item["cm"].to_i }
        end
        { true => scale, false => rest }.reject { |_, group| group.empty? }
      end

      def tools
        scale, rest = action_groups.values_at(true, false)
        labels = Array(rest).pluck("description")
        if scale
          values = scale.pluck("cm").map(&:to_i)
          if values == (values.first..values.last).to_a
            labels.unshift("Ouvrir le compas de #{values.first} à #{values.last} cm")
          else
            labels = scale.filter_map { |item| item["description"] } + labels
          end
        end
        labels << "Observer la planche" if physical?
        labels
      end

      private

      def marked(text)
        pointed.empty? ? text : "#{text} Repère sur #{pointed.join(" et ")}."
      end

      def ribbon_state(text)
        cut = %w[A B].select { |label| cut?(label) }
        cut.empty? ? "#{text} Aucune découpe." : "#{text} Découpe effectuée sur #{cut.join(" et ")}."
      end

      def targets
        case kind
        when :places then task.support.fetch("columns")
        when :directions then ["Ligne 1", "Ligne 2"]
        when :calendar then ["Départ", "Fête"]
        when :opinion then rows.map(&:second)
        when :timetable then view == :days ? task.support.fetch("columns").drop(1) : rows.map(&:first)
        when :portraits then portraits.map { |sentence| sentence.split(",").first }
        when :headline then ["Mesure", "Groupe", "Durée"]
        else []
        end
      end

      def choices_with_reset(choices)
        return [] if choices.empty?
        choices << [0, "Effacer le repère"] if step.positive?
        choices.reject { |n, _| n == step }
      end

      def save_state(positions = moves)
        # A view is not a gesture. Keep it out of the signed reader's move log.
        @retained_moves = [@retained_moves, positions.size].min
        state = view == :base && step.zero? && @retained_moves.zero? ? [] : [{ "vue" => view.to_s, "pas" => step, "conserves" => @retained_moves }]
        study.observations = positions + state
      end
    end
  end
end
