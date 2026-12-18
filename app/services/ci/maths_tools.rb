# frozen_string_literal: true

# Matériel des supports de cours M01–M22 (§ 0.6). Les noms, les modes et les
# exemples viennent de ce registre, jamais du texte libre produit par MEKA.
# Le navigateur ne reçoit ni le corrigé ni les seuils d'évaluation par cette voie.
class Ci::MathsTools
  TOOLS = {
    repere_mobile: ["Le ballon voyageur", "Touche un endroit pour y placer le ballon et écouter sa position."],
    mots_position: ["Le mot et la place", "Écoute un mot puis déplace le ballon dans ce petit décor."],
    cartes_formes: ["Le coin des formes", "Change de forme, tourne-la et observe ce qui reste pareil."],
    tri: ["La famille des formes", "Essaie de réunir les cartes qui ont un point commun."],
    rythme: ["Le motif secret", "Touche les images dans l’ordre. Quel petit groupe se répète ?"],
    motif_sonore: ["La suite à écouter", "Écoute la suite puis continue avec une image."],
    collections: ["Les deux rangées", "Ajoute ou enlève des objets. Mets-les face à face pour comparer."],
    duos: ["Un pour chacun", "Donne un fruit à chaque ami en touchant les cases."],
    boite_cinq: ["Boîte de cinq", "Pose une mangue par case. Touche-la de nouveau pour la retirer."],
    boite_dix: ["Boîte de dix", "Touche les cases pour poser ou retirer des mangues."],
    doigts: ["Sur mes doigts", "Touche les doigts pour les lever ou les replier."],
    droite_numerique: ["La piste des nombres", "Choisis la taille du pas. Déplace le pion dans les deux sens."],
    serie_progressive: ["Calculs par petits pas", "Essaie trois autres petits calculs, un par un."],
    deux_paniers: ["Les deux paniers", "Répartis les fruits et déplace-les d’un panier à l’autre."],
    fagots: ["Les paquets de dix", "Ajoute des bâtons, puis échange dix bâtons contre un paquet."],
    tableau_du: ["Dizaines et unités", "Change un chiffre à la fois et observe la place de chaque chiffre."],
    diagramme_barres: ["Les bandes de l’histoire", "Change la longueur des bandes pour représenter les quantités."],
    petit_probleme: ["Une petite histoire", "Essaie d’abord une autre histoire avec de petits nombres."],
    empreintes: ["Les tampons", "Choisis un solide, puis regarde la trace de sa face sur la feuille."],
    quadrillage: ["Le pion sur la grille", "Déplace le pion d’une case par flèche."],
    calque: ["Le dessin à copier", "Repère les cases et reproduis le dessin sur le quadrillage voisin."],
    reglette: ["Le ruban à mesurer", "Pose les bandes l’une après l’autre à partir du bord."],
    balance: ["La balance à deux plateaux", "Pose des poids de chaque côté. Regarde comment les plateaux bougent."],
    verres: ["Les verres témoins", "Remplis les verres avec deux bouteilles. Utilise toujours le même verre."],
    semaine: ["La ronde des jours", "Avance ou recule d’un jour. Écoute le nom de chaque jour."],
    monnaie: ["La petite boutique", "Choisis des pièces pour un autre achat. Tu peux les reprendre."]
  }.freeze

  # Un petit défi guidé complète la manipulation libre lorsque les deux
  # utilisent le même matériel (masses, longueurs, contenances, calendrier).
  EXAMPLES = {
    length: ["Le petit ruban", "Essaie de construire une autre longueur avec des bandes."],
    weight: ["À l’équilibre", "Essaie de placer les deux plateaux à la même hauteur."],
    water: ["À chacun son verre", "Essaie de servir autant d’eau des deux côtés."],
    days: ["Hier et demain", "Trouve le lendemain ou la veille d’un autre jour."],
    money: ["Deux porte-monnaie", "Essaie de faire la même somme avec des pièces différentes."],
    trace: ["Le chemin fléché", "Pars de l’étoile et essaie de suivre un autre trajet."],
    stamp: ["Le solide caché", "Observe la trace et cherche le solide qui la laisse."]
  }.freeze

  # Seuls les opérandes effectivement inscrits sur la carte sont réutilisés.
  # Les autres ateliers démarrent à vide ou sur un exemple indépendant.
  def self.options(task)
    return [] unless task.is_a?(Hash) && task[:item].is_a?(Hash)
    return [] unless %w[PRAC FREE].include?(task[:role])
    unit, skill, item = task.values_at(:unit, :skill, :item)
    return [] unless unit.is_a?(Hash) && skill.is_a?(Hash) && item[:prompt].is_a?(String)
    return [] unless unit[:code].to_s.match?(/\AM(?:0[1-9]|1\d|2[0-2])\z/)
    index = Array(unit[:skills]).index(skill)
    return [] unless index
    level = unit[:code][1..].to_i
    options = new(level, index + 1, item).options
    options.each do |option|
      data = option[:data]
      data[:topic] = "#{unit[:code]}.#{index + 1}"
      card = item[:prompt]
      data[:card] = card if card.length <= 32 && card.include?("?") && card.match?(/\A[0-9? +=−·]+\z/)
    end
  end

  def initialize(level, skill, item)
    @level, @skill = level, skill
    @scene = item[:scene].is_a?(Hash) ? item[:scene] : {}
    @prompt = item.fetch(:prompt)
    @numbers = @prompt.scan(/\b[0-9]{1,3}\b/).map(&:to_i).select { |n| n <= 100 }
    @minus = @prompt.include?("−") || (@level == 19 && @skill == 3)
  end

  def options
    case @level
    when 1
      layout = %w[table shelf height circle queue distance between path sides].fetch(@skill - 1)
      [:repere_mobile, :mots_position].map { |key| tool(key, layout: layout) }
    when 2
      if @skill == 3
        [tool(:rythme), tool(:motif_sonore)]
      else
        [tool(:tri, by: @skill == 1 ? "color" : "shape"), tool(:cartes_formes, family: "flat")]
      end
    when 3
      pairs = [tool(:duos), tool(:collections, count: false)]
      @skill == 1 ? pairs : pairs.reverse
    when 4
      @skill >= 3 ? [track(5), fingers(1), box(5)] : [box(5), fingers(1)]
    when 5
      @skill == 4 ? [track, fingers, box] : [box, fingers, track]
    when 6
      [@skill == 1 ? tool(:collections, count: true) : track, box, fingers]
    when 7
      [baskets, box, fingers]
    when 8
      [box, fingers, baskets]
    when 9, 10, 11
      [box, track, fingers, series]
    when 12
      [baskets, fingers, box]
    when 13
      @skill == 4 ? [baskets, track(20)] : [bundles, columns, track(20)]
    when 14, 16
      [track(20), bundles, series]
    when 15
      [box, track(20), series]
    when 17
      @skill >= 4 ? [track(100), columns, bundles] : [columns, bundles, track(100)]
    when 18
      [columns, track(100), bundles]
    when 19
      [columns, bundles, track(100), series]
    when 20
      [tool(:diagramme_barres, separate: [3, 4].include?(@skill)),
       tool(:petit_probleme, story: @skill), baskets]
    when 21
      geometry
    when 22
      name, mode = [[:reglette, :length], [:reglette, :length], [:balance, :weight],
        [:verres, :water], [:semaine, :days], [:monnaie, :money], [:monnaie, :money]].fetch(@skill - 1)
      [tool(name), challenge(mode)]
    else []
    end
  end

  private

  def tool(name, **data)
    title, description = TOOLS.fetch(name)
    { name: name.to_s, title: title, description: description, data: data }
  end

  def challenge(mode)
    title, description = EXAMPLES.fetch(mode)
    { name: "petit_defi", title: title, description: description, data: { mode: mode.to_s } }
  end

  def fingers(hands = 2)
    tool(:doigts, hands: hands)
  end

  def box(capacity = 10)
    result = tool(capacity == 5 ? :boite_cinq : :boite_dix, capacity: capacity)
    if @level == 15 && @skill <= 3
      a, b = @scene.values_at(:a, :b)
      return result unless [a, b].all? { |v| v.is_a?(Integer) && v.between?(1, 9) } &&
        a + b > 10 && @prompt == "#{a} + #{b} = ?"
      result[:data].merge!(mode: "bridge", a: a, b: b)
      result[:description] = "Touche les mangues orange pour compléter la boîte. Ce qui reste dehors compte aussi."
    elsif @level == 15 && @skill == 4 && (1..9).cover?(@scene[:count])
      result[:data][:start] = @scene[:count]
      result[:description] = "Touche les cases vides une par une et compte les mangues que tu ajoutes."
    elsif @level == 8 && @skill == 3 && @numbers.size == 2 && @numbers.first <= 10
      result[:data][:start] = @numbers.first
    elsif @level == 5 && @skill == 1
      result[:data][:start] = 3
      result[:description] = "Retire les mangues une à une. Que vois-tu quand tu as enlevé la dernière ?"
    elsif @level == 11 && @skill == 3
      result[:data][:start] = @numbers.last
      result[:description] = "Voici ce qui reste. Remets les mangues retirées pour retrouver le départ."
    elsif [9, 10, 11].include?(@level) && !@prompt.start_with?("?") && @numbers.first.to_i <= 10
      result[:data][:start] = @numbers.first.to_i
    end
    result
  end

  def baskets
    tool(:deux_paniers, limit: @level >= 13 ? 20 : 10)
  end

  def track(limit = 10)
    start = if @level == 11 && @skill == 3
      @numbers.last
    elsif @prompt.include?("·") || @prompt.match?(/\A\d+ [+−]/) || @prompt.include?("vient juste")
      @numbers.first
    end
    tool(:droite_numerique, limit: limit, start: start.to_i.clamp(@level == 4 ? 1 : 0, limit))
  end

  def columns
    tool(:tableau_du, limit: @level < 17 ? 20 : 100)
  end

  def bundles
    tool(:fagots, limit: @level < 17 ? 20 : 100)
  end

  def series
    # Les exemples n'empruntent jamais l'opération demandée, même inversée.
    a, b = @numbers
    # Keep the first operand fixed. A child can reuse each solved line by
    # adding or removing exactly one more. Never preload the target fact.
    # In a + ? = c the second visible number is the result, not the addend.
    missing_second = @prompt.match?(/\A\d+ [+−] \? = \d+\z/)
    b = (a - b).abs if missing_second
    if @numbers.length == 2 && b >= (missing_second ? 3 : 4) && (!@minus || a >= b) && !@prompt.start_with?("?")
      examples = (b - 3...b).map { |n| [a, n] }
    else
      starts = if @level == 19 then [30, 20, 40]
        elsif @level >= 14 then @minus ? [12, 13, 14] : [8, 7, 9]
        else @minus ? [5, 6, 7] : [2, 3, 4]
        end
      base = starts.find { |n| !@numbers.include?(n) } || starts.first
      examples = (1..3).map { |n| [base, n] }
    end
    tool(:serie_progressive, sign: @minus ? "−" : "+", pairs: examples)
  end

  def geometry
    case @skill
    when 1, 2
      family = @skill == 1 ? "line" : "flat"
      [tool(:cartes_formes, family: family), tool(:tri, by: family == "line" ? "closed" : "shape")]
    when 3, 4
      [tool(:empreintes), challenge(:stamp)]
    when 5
      [tool(:calque), tool(:quadrillage)]
    when 6
      [tool(:quadrillage), challenge(:trace)]
    end
  end
end
