# frozen_string_literal: true

# Translate an acknowledged workshop receipt, never a proposed answer. Only the
# server's workshop configuration and bounded indices enter the description.
class Ci::GestureContext
  def facts
    description
    @facts || {}
  end

  def retained_events
    @events.map { |e| e.slice("action", "value") }
  end

  def initialize(attempt, position)
    @subject = attempt.subject
    @tool = attempt.intervention["selected"] || {}
    @data = @tool["data"] || {}
    @mode = @data["mode"]
    @name = @tool["name"]
    @name = Ci::WorkshopEvents::CHALLENGES[@mode] if @name == "petit_defi"
    @events = []
    return unless position.is_a?(Integer) && position.between?(0, 64)
    @events = attempt.observations.take(position + 1)
    return unless @events.length == position + 1
    @action, @value = @events.last.values_at("action", "value")
    if !@tool["reveal"] && (prior = attempt.intervention["track"]).present?
      @events = prior + @events.drop(1)
      @action, @value = @events.last.values_at("action", "value")
    end
    # A resumed page renders the original scene again before the first gesture.
    @events = @events.drop(@events.rindex { |e| e["resume"] == true } || 0)
    @events = @events.drop((@events.rindex { |e| e["action"] == "recommencer" } || -1) + 1)
    @events = @events.drop(1) if @events.first&.fetch("action") == "affiche"
  end

  def description
    @description ||= describe
  end

  # Only a completed, verifiable subproblem has a verdict. Touching an
  # arbitrary object, exploring a representation or undoing a move does not.
  def verified_step
    description
    @verified_step unless @tool["reveal"]
  end

  def completed_frame?
    description
    @completed_frame && !@tool["reveal"]
  end

  def describe
    return "Aucun geste confirmé." unless @name && @action
    title = @tool["title"]
    if @action == "affiche" || @action == "recommencer"
      label = @action == "affiche" ? "affiché" : "remis à zéro"
      return "Atelier « #{title} » #{label}. #{scene}"
    end
    return "Geste non identifié." unless Ci::WorkshopEvents.allowed?(@subject, @tool, @action)
    detail = case @subject
    when "maths" then maths
    when "lecture" then reading
    when "pensee" then critical_thinking
    end
    "Dans « #{title} », #{detail || 'un geste a été signalé sans précision exploitable'}."
  end

  def end_of_text?
    return false unless @name == "suivre_ligne" && @action == "toucher_mot_preuve"
    line, word = word_position
    !!line && line == @data["lines"].length && word == @data["lines"].last.length
  end

  def side
    return if @action == "agrandir_vue" && !number?(@value, 1..2)
    return unless %w[agrandir_vue supposer_cachette observer_cachette placer_fanion].include?(@action)
    option(%w[gauche droite], 1) { |label| label }
  end

  def contradicts_side?(text)
    return false unless side
    # Only compare the side attributed to a completed action, not a new
    # suggestion to explore the opposite side in the next sentence.
    statements = text.scan(/(?:tu (?:as|viens de)|(?:objet|bille|fanion|drapeau|image) (?:est|se trouve))[^.!?;:]{0,80}?\b(gauche|droite)\b/i)
    statements.any? { |label,| label.downcase != side }
  end

  private

  def word_position
    line, word = coordinates(/\A([1-9]\d?)\.([1-9]\d?)\z/)
    return [] unless line && @data.dig("lines", line - 1, word - 1)
    [line, word]
  end

  POSITIONS = {
    "table" => ["sur le banc", "sous le banc", "à côté du banc"],
    "shelf" => ["au-dessus de la planche", "sur la planche", "au-dessous de la planche"],
    "height" => ["en haut", "au milieu", "en bas"],
    "circle" => ["dans le cercle", "sur le trait", "hors du cercle"],
    "queue" => ["derrière le chien", "devant le chien"],
    "distance" => ["près de la maison", "loin de la maison"],
    "between" => ["à gauche des arbres", "entre les arbres", "à droite des arbres"],
    "path" => ["avant le drapeau", "après le drapeau"],
    "sides" => ["à gauche du chat", "à droite du chat"]
  }.freeze

  PHOTO_LABELS = { "🌳" => "l’arbre", "💦" => "l’eau", "🏠" => "la maison", "🥛" => "le verre",
    "🪑" => "le siège", "👒" => "le chapeau", "🎒" => "le sac", "🔵" => "la bille",
    "🧣" => "le foulard", "🚗" => "la voiture", "🪮" => "le peigne" }.freeze

  def photo
    @data["shot"].to_s.split.map { |icon| PHOTO_LABELS.fetch(icon, icon) }
  end

  def scene
    return "Le modèle de la démonstration est visible." if @tool["reveal"]
    if @mode == "bridge"
      @facts = { inside: @data["a"], outside: @data["b"], empty: 10 - @data["a"] }
    elsif @name == "droite_numerique"
      @facts = { marker: @data["start"], step: 1 }
    end
    case @name
    when "mots_position" then "La consigne exacte de ce petit jeu est « Place le ballon #{POSITIONS.fetch(@data["layout"]).first}. »"
    when "repere_mobile" then "Le ballon peut être placé #{POSITIONS.fetch(@data["layout"]).join(' ou ')}."
    when "livre_images"
      @data["names"] ? "L’écran montre #{@data["names"].length} portraits à écouter." : @tool["description"]
    when "boite_cinq", "boite_dix"
      if @mode == "bridge"
        "La boîte de dix contient #{amount(@data['a'], 'mangue')}. Il y en a #{@data['b']} en bas."
      else
        "La boîte a #{@data['capacity']} cases et contient #{amount(@data.fetch('start', 0), 'mangue')}."
      end
    when "doigts" then "#{@data['hands'] == 1 ? 'Une main' : 'Deux mains'} à l’écran, tous les doigts repliés."
    when "droite_numerique" then "Le pion est sur #{@data['start']}, le pas vaut 1."
    when "serie_progressive" then "Trois petits calculs sont proposés, en commençant par #{expression(0)}."
    when "deux_paniers" then "Chacun des deux paniers contient 3 mangues."
    when "fagots" then "Il y a 8 bâtons et aucun paquet."
    when "tableau_du" then "Dizaines et unités sont à zéro."
    when "diagramme_barres" then "Une bande verte de 3 et une orange de 2 sont #{@data['separate'] ? 'séparées' : 'bout à bout'}."
    when "collections" then "Deux rangées de 3 jetons sont espacées différemment."
    when "balance" then "Les plateaux portent 1 poids à gauche et #{@mode == 'weight' ? 3 : 1} à droite."
    when "duos" then "Il y a quatre animaux et quatre cases vides pour leurs fruits."
    when "rythme", "motif_sonore" then "Une suite de soleils et de lunes est à poursuivre."
    when "bande_syllabes" then "Une bande vide permet de marquer les #{@data['unit'] == 'mot' ? 'mots' : 'syllabes'}."
    when "frise_recit" then @data["clips"] ? "Le récit est découpé en #{@data['clips'].length} passages à réécouter." : "Les phrases peuvent être lues séparément."
    when "ecoute_lente" then "Les deux vitesses lisent uniquement « #{@data['speech']} »."
    when "montrer_fente_regle_unique" then "Exemple différent. Une machine accepte les étoiles, l’autre les cartes bleues."
    when "rail_fusion" then @mode == "dictee" ? "Des lettres séparées peuvent être posées sur un rail." : "Des syllabes peuvent être séparées et réunies."
    when "trier_par_famille" then "Des cartes peuvent être déplacées entre la table et deux paniers."
    when "encadrer_fait_visible" then "Sur la photo, on peut toucher #{photo.join(', ')}."
    when "separer_photo_et_bulles" then "Deux histoires pour une même photo du livre sur la chaise."
    when "surligner_point_arret" then "Autre trajet. Une voiture passe par le palmier puis la maison. Touche Un pas pour avancer."
    when "rejouer_film_3_temps" then "On peut revoir le livre au sol, la main qui le soulève puis le livre sur la chaise."
    when "surligner_indice_decision", "surligner_but_1_et_2", "noter_mes_essais", "comparer_deux_regles"
      "La grille des observations est vierge. Chaque case peut être marquée oui ou non."
    else
      # These instructions are fixed by the server, never generated by MEKA.
      "Consigne à l’écran « #{@tool['description']} »."
    end
  end

  def amount(count, word)
    "#{count} #{word}#{'s' if count > 1}"
  end

  def number?(v, range)
    v.is_a?(Integer) && range.include?(v)
  end

  def option(choices, base = 0)
    return unless number?(@value, base...(base + choices.length))
    yield choices[@value - base]
  end

  def maths
    case @name
    when "boite_cinq", "boite_dix" then box
    when "doigts", "duos", "calque" then switches
    when "droite_numerique" then track
    when "serie_progressive" then series
    when "deux_paniers" then baskets
    when "tableau_du", "fagots" then columns
    when "diagramme_barres", "collections", "balance", "reglette" then counters
    else maths_action
    end
  end

  def box
    capacity = @data.fetch("capacity")
    if @mode == "bridge"
      fixed, loose = @data.values_at("a", "b")
      moved = @tool["reveal"] ? (0...(capacity - fixed)).to_a : []
      counted = []
      @events.each do |event|
        action, i = event.values_at("action", "value")
        if action == "placer_mangue"
          return unless number?(i, 0...loose) && !moved.include?(i) && fixed + moved.size < capacity
          moved << i
        elsif action == "compter_mangue"
          return unless fixed + moved.length == capacity && number?(i, 0...loose) &&
            !moved.include?(i) && !counted.include?(i)
          counted << i
        elsif action == "reponse_reste"
          return unless fixed + moved.length == capacity && number?(i, 0..9)
        elsif action == "case_mangue" && number?(i, fixed...capacity)
          counted.clear
          if i == fixed + moved.size
            moved << (0...loose).find { |n| !moved.include?(n) }
          elsif i < fixed + moved.size
            moved.delete_at(i - fixed)
          else
            return
          end
        else
          return
        end
      end
      @facts = { inside: fixed + moved.size, outside: loose - moved.size, empty: capacity - fixed - moved.size, counted: counted.size }
      if @action == "reponse_reste"
        rest = loose - moved.length
        ok = @value == rest
        @verified_step = { attendu: rest.to_s, reponse: @value, statut_etape: ok ? "JUSTE" : "FAUX",
          suite: ok ? "Le reste est juste. Demande combien font dix et #{rest} ensemble." :
            "Invite à recompter les fruits restés en bas, sans dire leur nombre." }
        @verified_step[:reste_compte] = rest if ok
        return "pour les mangues en bas, l’enfant propose #{@value}. La boîte contient dix mangues"
      end
      if counted.any?
        if counted.size + moved.size == loose
          @verified_step = { attendu: counted.size.to_s, statut_etape: "JUSTE", reste_compte: counted.size,
            suite: "Le comptage est terminé. Demande le total de 10 + #{counted.size} à écrire au clavier." }
        end
        return "la boîte est pleine avec 10 mangues en haut. L’enfant a compté #{amount(counted.size, 'mangue')} en bas. Il en reste #{loose - moved.size - counted.size} à toucher"
      end
      step = @action == "placer_mangue" ? "une mangue du bas a rejoint la boîte" : "la case #{@value + 1} a été touchée"
      if fixed + moved.size == capacity
        @verified_step = { attendu: moved.size.to_s, statut_etape: "JUSTE",
          suite: "La boîte de dix est pleine. Invite à toucher une à une les mangues restées en bas pour les compter." }
      end
      "#{step}. Il y a #{amount(fixed + moved.size, 'mangue')} dans la boîte et #{loose - moved.size} en bas"
    else
      filled = toggled(capacity, @data.fetch("start", 0))
      return unless filled
      if @data["topic"] == "M15.4" && filled.size == capacity
        @completed_frame = true
        return "la boîte est pleine. Elle contenait #{@data['start']} mangues au début et en contient maintenant dix. L’enfant cherche combien il en a ajouté"
      end
      "une mangue a été #{filled.include?(@value) ? 'posée' : 'retirée'} en case #{@value + 1}. La boîte contient #{amount(filled.size, 'mangue')} pour #{capacity} cases"
    end
  end

  def toggled(size, start = 0)
    active = (0...start).to_a
    @events.each do |event|
      i = event["value"]
      return unless number?(i, 0...size)
      active.include?(i) ? active.delete(i) : active << i
    end
    active
  end

  def switches
    size = @name == "doigts" ? 5 * @data.fetch("hands") : (@name == "duos" ? 4 : 9)
    active = toggled(size)
    return unless active
    on = active.include?(@value)
    case @name
    when "doigts"
      "un doigt a été #{on ? 'levé' : 'replié'}. On voit #{amount(active.size, 'doigt')} #{active.size > 1 ? 'levés' : 'levé'} sur #{size}"
    when "duos"
      "la case de l’animal #{@value + 1} a été touchée. On voit #{amount(active.size, 'fruit')} pour 4 animaux"
    when "calque"
      "le point de la ligne #{@value / 3 + 1}, colonne #{@value % 3 + 1} a été #{on ? 'placé' : 'effacé'}"
    end
  end

  def track
    current, limit = @data.values_at("start", "limit")
    step = 1
    options = limit == 100 ? [1, 2, 5, 10] : (limit == 20 ? [1, 2, 5] : [1])
    @events.each do |event|
      case event["action"]
      when "taille_pas"
        step = event["value"]
        return unless options.include?(step)
      when "avancer" then current += step
      when "reculer" then current -= step
      else return
      end
      return unless current.between?(limit == 5 ? 1 : 0, limit)
    end
    @facts = { marker: current, step: step }
    verb = { "taille_pas" => "le pas choisi est", "avancer" => "le pion a avancé de", "reculer" => "le pion a reculé de" }
    "#{verb[@action]} #{step}. Le pion est sur #{current}"
  end

  def expression(index)
    @data.fetch("pairs").fetch(index).join(" #{@data['sign']} ")
  end

  def series
    index = 0
    line = nil
    total = nil
    @events.each do |event|
      pair = @data.fetch("pairs")[index]
      return unless pair
      line = expression(index)
      total = @data["sign"] == "+" ? pair.sum : pair.first - pair.last
      first = [0, total - (index + 1) % 3].max
      return unless number?(event["value"], first..(first + 2))
      index += 1 if event["value"] == total
    end
    next_line = @data["pairs"][index]
    context = next_line ? "Le calcul visible est #{expression(index)}" : "Les trois lignes sont maintenant affichées"
    solved = @value == total
    next_step = if !solved then "Propose de recompter pour le petit calcul #{line}."
                elsif next_line then "Observe le changement et propose le petit calcul #{expression(index)}."
                else "Les trois petits calculs sont terminés. Reviens au calcul de départ."
                end
    @verified_step = { attendu: total.to_s, statut_etape: solved ? "JUSTE" : "FAUX", suite: next_step }
    "l’enfant a choisi #{@value} pour le mini-calcul #{line}. #{context}"
  end

  def baskets
    left = 3
    total = 6
    @events.each do |event|
      case event["action"]
      when "changer_panier"
        return unless [0, 1].include?(event["value"])
        left += event["value"].zero? ? -1 : 1
      when "ajouter" then total += 1
      when "retirer"
        total -= 1
        left = [left, total].min
      else return
      end
      return unless total.between?(1, @data["limit"]) && left.between?(0, total)
    end
    verb = { "changer_panier" => "déplacée", "ajouter" => "ajoutée", "retirer" => "retirée" }
    "une mangue a été #{verb[@action]}. Il y en a #{left} à gauche et #{total - left} à droite"
  end

  def columns
    tens, ones = 0, @name == "fagots" ? 8 : 0
    action = nil
    @events.each do |event|
      if event["action"] == "grouper" && @name == "fagots"
        if ones == 10
          tens, ones, action = tens + 1, 0, "un paquet a été formé"
        elsif ones.zero? && tens > 0
          tens, ones, action = tens - 1, 10, "un paquet a été ouvert"
        else
          return
        end
      else
        change = { "ajouter" => 1, "retirer" => -1 }[event["action"]]
        label = { "une dizaine" => "une dizaine", "une unité" => "une unité" }[event["value"]]
        return unless change && label
        label == "une dizaine" ? tens += change : ones += change
        action = "#{label} a été #{change == 1 ? 'ajoutée' : 'retirée'}"
      end
      return unless tens >= 0 && ones.between?(0, @name == "fagots" ? 10 : 9) && 10 * tens + ones <= @data["limit"]
    end
    if @action == "grouper" && ones.zero?
      @verified_step = { attendu: "10", statut_etape: "JUSTE", suite: "Invite à comparer le paquet obtenu et les dix bâtons." }
    end
    "#{action}. On voit #{amount(tens, 'dizaine')} et #{amount(ones, 'unité')}"
  end

  def counters
    return "l’espacement des jetons du bas a changé" if @action == "espacer"
    labels, values, bounds, context = case @name
    when "balance"
      [["à gauche", "à droite"], [1, @mode == "weight" ? 3 : 1], 0..5, "On compte les poids"]
    when "diagramme_barres"
      [["sur la bande verte", "sur la bande orange"], [3, 2], 1..20, "Les bandes indiquent"]
    when "collections"
      [["en haut", "en bas"], [3, 3], 0..5, "On compte les jetons"]
    when "reglette"
      [["bandes"], [0], 0..10, "On voit"]
    end
    @events.each do |event|
      next if event["action"] == "espacer"
      index = @name == "reglette" ? 0 : labels.index(event["value"])
      return unless index && %w[ajouter retirer].include?(event["action"])
      values[index] += event["action"] == "ajouter" ? 1 : -1
      return unless bounds.include?(values[index])
    end
    detail = labels.size == 1 ? amount(values.first, "bande") : values.zip(labels).map { |n, label| "#{n} #{label}" }.join(" et ")
    "l’enfant a touché le bouton #{@action == 'ajouter' ? 'plus' : 'moins'}. #{context} #{detail}"
  end

  def maths_action
    case @action
    when "placer_ballon"
      places = POSITIONS.fetch(@data["layout"])
      option(places) do |place|
        fact = "le ballon a été placé #{place}"
        next fact unless @name == "mots_position"
        target = 0
        @events.each do |event|
          target = (target + 1) % places.length if event["action"] == "placer_ballon" && event["value"] == target
        end
        "#{fact}. La consigne affichée maintenant est « Place le ballon #{places[target]} »"
      end
    when "rotation" then "la figure a tourné de 45 degrés"
    when "autre_forme" then "l’enfant a demandé une autre figure"
    when "classer" then "l’enfant a choisi la carte #{@value} à comparer au modèle" if number?(@value, 1..3)
    when "ecouter_motif" then "l’enfant a demandé à entendre la suite"
    when "poursuivre"
      { "soleil" => "l’enfant propose le soleil", "lune" => "l’enfant propose la lune" }[@value]
    when "ecouter_histoire" then "l’enfant a lancé la lecture de la petite histoire"
    when "choix_histoire" then "l’enfant a choisi la proposition #{@value + 1} pour la petite histoire" if number?(@value, 0..2)
    when "solide" then option(["le cylindre", "le cube", "le pavé"]) { |solid| "l’enfant a touché #{solid}" }
    when "fleche"
      direction = { -1 => "la gauche", 1 => "la droite", -4 => "le haut", 4 => "le bas" }[@value]
      "l’enfant a touché la flèche vers #{direction}" if direction
    when "verser" then option(%w[rouge bleue]) { |color| "l’enfant a versé un verre de la bouteille #{color}" }
    when "jour" then { -1 => "l’enfant a choisi la veille", 1 => "l’enfant a choisi le lendemain" }[@value]
    when "ecouter_jour" then "l’enfant a demandé le nom du jour affiché"
    # Two or more coins can bear the same value. This receipt cannot tell
    # whether the child added a coin or took it back.
    when "piece" then "l’enfant a touché une pièce de #{@value} F" if [1, 5, 10].include?(@value)
    end
  end

  def reading
    case @action
    when "reecouter"
      source = { "lent" => "la lecture lente", "normal" => "la lecture à vitesse normale",
        "exemple" => "l’exemple", "consigne" => "la consigne", "question" => "la question" }[@value]
      "l’enfant a demandé à réécouter #{source || 'un nom'}"
    when "orienter_livre" then "la couverture a été tournée, angle actuel de #{@value} degrés" if [0, 90, 180, 270].include?(@value)
    when "suivre_sens_ligne" then "le point est sur la case #{@value} de la ligne" if number?(@value, 1..@data["size"].to_i)
    when "reecouter_etape" then "l’enfant a relancé le passage #{@value} du récit" if number?(@value, 1..Array(@data["clips"]).size)
    when "toucher_phrase_preuve" then "l’enfant a isolé la phrase #{@value}" if number?(@value, 1..Array(@data["sentences"]).size)
    when "suivre_exemple" then "l’enfant a suivi le repère #{@value} de l’exemple" if number?(@value, 1..Array(@data["parts"]).size)
    when "poser_barrette_mot", "poser_jeton_syllabe", "retirer_marque"
      unit = @data["unit"] == "mot" ? "barre" : "rond"
      "l’enfant a #{@action == 'retirer_marque' ? 'enlevé' : 'ajouté'} un repère. On voit #{amount(@value, unit)}" if number?(@value, 0..5)
    when "toucher_mot_preuve"
      line, word = word_position
      return unless line
      fact = "l’enfant a pointé le mot #{word} de la ligne #{line}"
      return "#{fact}. C’est le dernier mot du texte" if end_of_text?
      return "#{fact}. La suite est sur la ligne suivante" if word == @data["lines"][line - 1].length
      fact
    when "placer_image" then "l’enfant a posé une image sur la frise"
    when "ordonner_etiquettes" then "l’enfant a ajouté un mot au brouillon"
    when "poser_lettre" then "l’enfant a placé une lettre sur le rail"
    when "retirer_carte" then "l’enfant a retiré la dernière carte"
    when "placer_etiquette"
      label = Array(@data["choices"]).find { |choice| choice == @value }
      label ? "l’enfant essaie l’étiquette « #{label} » sans valider" : "l’enfant a essayé une étiquette dans la place vide"
    when "observer_lettre" then "l’enfant a agrandi la lettre numéro #{@value}" if number?(@value, 1..@data["word"].to_s.length)
    when "masquer_lettre" then option(%w[réaffichée cachée]) { |state| "la lettre a été #{state}" }
    when "comparer_casse" then "l’enfant a rapproché une lettre du modèle"
    when "observer_carte" then "l’enfant a isolé une carte pour regarder ses lettres"
    when "choisir_syllabe" then "l’enfant a choisi une syllabe et ses lettres apparaissent séparées"
    when "fusionner" then option(%w[séparés réunis]) { |state| "les morceaux ont été #{state}" }
    when "suivre_modele" then "l’enfant a avancé dans le modèle de la démonstration"
    end
  end

  # A structured client string is never quoted. Only the bounded indices of
  # the expected tuple are extracted, then each is rendered by the server.
  def coordinates(pattern)
    return [] unless @value.is_a?(String)
    @value.match(pattern)&.captures&.map(&:to_i) || []
  end

  def critical_thinking
    case @action
    when "reecouter_consigne" then "l’enfant a relancé la consigne de l’atelier"
    when "revoir_solution" then "l’enfant a demandé à réécouter un élément de la démonstration"
    when "expliquer_solution" then "l’enfant a demandé pourquoi"
    when "agrandir_vue" then option(%w[gauche droite], 1) { |side| "l’image de #{side} a été agrandie" }
    when "voir_instant" then option(["du début", "après changement"]) { |time| "l’enfant a affiché la scène #{time}" }
    when "deplacer_signe" then option(%w[gauche droite], 1) { |side| "le soleil est passé dans le panier de #{side}" }
    when "choisir_vue"
      views = if @name == "afficher_cadre_comparaison" then ["le dessin", "la largeur"]
              else [@data["widths"] ? "les motifs" : "le milieu", "la vue entière"]
              end
      option(views) { |view| "l’enfant a choisi #{view}" }
    when "aligner_bande"
      index, = coordinates(/\A([12])_(?:trait|depart)\z/)
      "la bande #{index} est #{@value.end_with?('_trait') ? 'sur le trait' : 'revenue à son départ'}" if index
    when "reprendre_alignement" then "les bandes ont retrouvé leurs positions initiales"
    when "ranger_carte"
      card, place = coordinates(/\A([1-9])_([012])\z/)
      "la carte #{card} a été posée #{['sur la table', 'dans le panier lune', 'dans le panier soleil'][place]}" if card
    when "rapprocher_carte" then "l’enfant a mis la carte #{@value} dans la zone de comparaison" if number?(@value, 1..9)
    when "idee_initiale"
      size = Array(@data["cards"]).size
      return "l’enfant a choisi le point d’interrogation" if @value == size + 1
      "l’enfant prévoit la carte #{@value} avant l’essai" if number?(@value, 1..size)
    when "ecouter_critere" then "l’enfant a demandé à entendre un critère de la grille"
    when "noter_observation"
      card, test, state = coordinates(/\A([1-9])_([12])_([012])\z/)
      "l’enfant a marqué « #{['à vérifier', 'oui', 'non'][state]} » pour la carte #{card}, critère #{test}" if card
    when "essayer_machine"
      option(["étoile sur bleu, acceptée par les deux machines", "étoile sur rouge, acceptée seulement par la machine des étoiles",
        "lune sur rouge, refusée par les deux machines"], 1) { |result| "carte testée, #{result}" }
    when "encadrer_detail" then option(photo, 1) { |detail| "l’enfant a touché #{detail} sur la photo" }
    when "instant_film" then option(["l’avant", "l’action", "l’après"], 1) { |time| "l’enfant a choisi #{time} dans le film" }
    when "histoire" then option(["la première histoire", "la seconde histoire", "la photo"], 1) { |part| "l’enfant a choisi #{part}" }
    when "supposer_cachette" then "l’enfant a posé l’objet à #{side} dans le jeu. C’est une hypothèse" if side
    when "observer_cachette" then option(%w[gauche droite], 1) { |side| "l’enfant a touché la case de #{side}" }
    when "observer_vue" then option(["le gros plan", "le panier découvert"]) { |view| "l’enfant a choisi #{view}" }
    when "suivre_regard" then option(%w[gauche droite], 1) { |side| "le trajet du regard de #{side} est éclairé" }
    when "deplacer_mur" then option(["à gauche", "à droite", "absent"]) { |where| "le mur est maintenant #{where}" }
    when "placer_fanion" then option(%w[gauche droite], 1) { |side| "l’enfant a placé son drapeau à #{side}" }
    when "indiquer_arret" then option(["à gauche", "à droite", "inconnu"], 1) { |side| "l’enfant indique un arrêt #{side}" }
    when "suivre_trajet" then option(["au départ", "devant le palmier", "devant la maison"]) { |place| "la voiture est #{place}" }
    when "marquer_changement"
      pair, line, icon = coordinates(/\A([12])_([12])_([1-9])\z/)
      "l’enfant a touché le signe #{icon} de l’essai #{line} dans la paire #{pair}" if pair
    when "choisir_paire" then option(%w[étoile lune], 1) { |pair| "l’enfant a affiché la paire #{pair}" }
    when "badge_condition"
      badge, mark = coordinates(/\A([123])_([012])\z/)
      "l’enfant a marqué « #{['à vérifier', 'pareil', 'changé'][mark]} » sur la comparaison #{badge}" if badge
    when "mon_idee" then option(%w[oui non]) { |idea| "l’enfant propose « #{idea} » avant l’essai du vent" }
    when "essayer_vent"
      objects = @name == "afficher_cadre_portee" ? ["la feuille", "le caillou"] : ["le caillou"]
      option(objects, 1) { |object| "l’enfant a essayé de souffler sur #{object}" }
    when "revision_idee" then option(%w[garder changer]) { |verb| "l’enfant propose de #{verb} son idée" }
    when "distinguer_gout" then option(["l’écoute du choix de Lila", "le test des formes"], 1) { |choice| "l’enfant a choisi #{choice}" }
    when "choisir_personne" then "l’enfant a sélectionné le visage #{@value}" if number?(@value, 1..2)
    when "attribuer_gout"
      person, card = coordinates(/\A([12])_([1-9])\z/)
      "l’enfant a associé la carte #{card} au visage #{person}" if person
    when "attacher_carte"
      card, fixed = coordinates(/\A([123])_([01])\z/)
      "la carte #{card} a été #{fixed == 1 ? 'attachée' : 'libérée'}" if card
    when "tester_attaches"
      "l’enfant a lancé le vent avec #{amount(@value.count('1'), 'attache')}" if @value.is_a?(String) && @value.match?(/\A[01]{3}\z/)
    when "placer_pot", "verifier_place"
      option(["en haut à gauche", "en haut à droite", "en bas à gauche", "en bas à droite"], 1) do |place|
        "l’enfant a #{@action == 'placer_pot' ? 'posé' : 'testé'} le pot #{place}"
      end
    end
  end
end
