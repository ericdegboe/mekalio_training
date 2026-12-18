class Ci::ReasoningState
  def initialize(item, tool, gesture, submitted: nil)
    @item, @tool, @gesture = item, tool, gesture
    @submitted = submitted
    @rules = Ci::CardRules.new(item[:prompt]) if tool["name"] == "comparer_deux_regles"
    @kind = item.dig(:scene, :type)
    @event = gesture.retained_events.last || {}
  end

  def hint
    case @kind
    when "detail"
      return "Regarde l’image de #{@gesture.side} dans la loupe. Quel détail y vois-tu ?" if @gesture.side
      return "Agrandis les deux images. Compare les petits dessins." if @tool["name"] == "afficher_cadre_comparaison"
    when "tiles"
      @rules&.hint(@event, Array(@tool.dig("data", "cards")), @submitted)
    when "align"
      "Aligne les deux départs, puis compare les autres bouts."
    else
      if @item.dig(:scene, :widths)
        @item[:prompt].include?("dessin") ? "Compare seulement les dessins. Sont-ils pareils ?" :
          "Regarde la largeur des deux objets en cachant le dessin."
      end
    end
  end

  def issue(text)
    if @kind == "detail"
      opposite = @item[:answer].start_with?("À gauche") ? "droite" : "gauche"
      return "Détail du mauvais côté" if text.match?(/#{opposite}.{0,36}(?:sur (?:le fruit|la feuille|le jeton)|on voit|se trouve|c.est le bon)/i)
      return "Détail absent à tort" if text.match?(/n.est pas sur cet écran|n.est pas visible|il n.y a (?:ni|aucun)/i)
      return "Autre image après le zoom" if @gesture.side && text.match?(/(?:changé|change) dans l.image de #{@gesture.side == "droite" ? "gauche" : "droite"}/i)
    end
    if @item[:prompt].include?("Compare le dessin") && text.match?(/cache le dessin|regarde (?:la|sa) taille/i)
      return "Mauvais critère de comparaison"
    end
    return unless @tool["name"] == "comparer_deux_regles"
    return "Carte immobile" if text.match?(/carte.{0,30}(?:passée|vient d.apparaître|est en haut|est en bas|a bougé)|nouvelle carte/i)
    return "Propriété absente des cartes" if text.match?(/bâton|carte plate/i)
    @rules.issue(text)
  end
end
