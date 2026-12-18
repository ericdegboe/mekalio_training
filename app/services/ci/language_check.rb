# frozen_string_literal: true

# A spelling or breakdown in a tutoring sentence needs a word in the
# approved exercise or a displayed example to back it up.
class Ci::LanguageCheck
  SHAPES = { "🔴" => "rond rouge", "🔵" => "rond bleu", "🟠" => "rond orange", "🟢" => "rond vert",
    "🟥" => "carré rouge", "🟦" => "carré bleu", "🟨" => "carré jaune", "🟩" => "carré vert" }.freeze

  def self.cards(item)
    scene = item[:scene] || {}
    return [] unless scene[:type].to_s == "tiles"
    scene[:labels] || Array(item[:options])
  end

  def self.describe(cards)
    cards.map { |card| SHAPES.fetch(card, card) }.join(", ")
  end

  def self.picture_order?(item)
    item.dig(:scene, :order).present? && item.dig(:scene, :pictures).present?
  end

  def self.completed_text(item)
    printed = item.dig(:scene, :text)
    return unless printed.is_a?(String) && printed.include?("___") && item[:answer].present?
    printed.sub("___", item[:answer]).gsub("l’ ", "l’")
  end

  def self.includes_text?(sentence, phrase)
    normalize = ->(s) { s.downcase.tr("’", "'").gsub(/[«»“”"]/, "").gsub(/\s+/, " ").strip.delete_suffix(".") }
    normalize.call(sentence).match?(/(?<![[:alnum:]])#{Regexp.escape(normalize.call(phrase))}(?![[:alnum:]])/)
  end

  def self.spelling_issue(text, item)
    printed = item.dig(:scene, :text).to_s
    return if printed.empty?
    if printed.include?("___")
      return "Aucune image dans cette phrase" if text.match?(/(?:montre|vois|regarde).{0,15}les objets/i)
      if item[:answer] == "ami" && text.match?(/\bami\b[»”"\s,]*(?:avec|se termine|finit|prend|a ).{0,20}\bun [«"“]?e\b/i)
        return "Lettre finale contraire au mot ami"
      end
    elsif item.dig(:scene, :pictures)
      word = printed.split.last
      if text.match?(/\b#{Regexp.escape(word)}\b[^.!?]{0,55}\bon ajoute\b/i)
        return "Ajout à un mot déjà complet"
      end
    end
    nil
  end

  def self.states_answer?(text, expected)
    # The caption separator between a side and a detail is visual punctuation.
    # In a spoken explanation a preposition may replace that separator.
    if (parts = expected.match(/\AÀ (gauche|droite) · le (dessin|support)\z/i))
      side, detail = parts.captures
      evidence = text.split(/[.!?]/).last.to_s
      return true if evidence.match?(/(?:à|de) #{side}\b.{0,22}(?:le |un )?dessin/i) && detail == "dessin" &&
        !evidence.match?(/ne |n.est|pas |aucun|#{side == "droite" ? "gauche" : "droite"}/i)
      return false if text.match?(/\b#{side == "droite" ? "gauche" : "droite"}\b/i)
      return false if text.match?(/(?:pas|ni|sans) (?:sur )?(?:le |de )?#{detail}\b/i)
      return text.match?(/\bà #{side}\s*[,·:]?\s*(?:(?:sur|dans) )?le #{detail}\b/i) || text.match?(/\b(?:de|à) #{side}\b.{0,38}\ble #{detail}\b/i)
    end
    if expected.match?(/\A[\p{L}\d]+\z/)
      return text.match?(/(?<![[:alnum:]])#{Regexp.escape(expected)}(?![[:alnum:]])/i)
    end
    text.downcase.tr("’", "'").include?(expected.downcase.tr("’", "'"))
  end

  def self.math_scene(item)
    scene = item[:scene] || {}
    case scene[:type].to_s
    when "compare"
      description = "Compare #{scene[:a]} à gauche et #{scene[:b]} à droite."
      description += " Cent, c'est dix dizaines entières et aucune unité restante." if scene.values_at(:a, :b).include?(100)
      description
    when "bond" then "Tout : #{scene[:total]}. Parties : #{scene[:parts].join(' et ')}."
    when "hidden" then "On voit #{scene[:shown]} fruits, les autres sont cachés."
    when "frame" then "La boîte de la question contient #{scene[:count]} fruits pour #{scene[:capacity]} places."
    when "order" then "Cartes à ranger : #{scene[:cards].join(', ')}."
    when "fill" then "La boîte de la question a #{scene[:capacity]} places."
    when "bundles" then "Sur la fiche, on voit #{scene[:tens]} paquet(s) de dix et #{scene[:ones]} bâton(s) seuls."
    end
  end

  def self.final_math_issue(text, item)
    scene = item[:scene] || {}
    case scene[:type].to_s
    when "compare"
      quantities = scene.values_at(:a, :b)
      comparison = text.gsub(/\b(\d+) (dizaines?|unités?|centaines?)\b/i) do |part|
        n, label = Regexp.last_match.captures
        divisor = label.downcase.start_with?("cent") ? 100 : (label.downcase.start_with?("diz") ? 10 : 1)
        quantities.any? { |q| [q / divisor, q / divisor % 10].include?(n.to_i) } ? "" : part
      end
      if comparison.scan(/\b\d+\b/).any? { |n| !quantities.include?(n.to_i) }
        return "Quantité différente de la comparaison"
      end
      if quantities.first != quantities.last && text.match?(/la même quantité|autant (?:à|de)|sont égaux/i)
        return "Égalité contraire aux quantités"
      end
    when "fill"
      if item[:answer].to_i < scene[:capacity] && text.match?(/boîte (?:est |bien |toute )*pleine|toutes les cases sont remplies/i)
        return "La boîte contient encore des cases vides"
      end
    end
    nil
  end

  def self.step(prompt)
    parts = prompt.to_s.split("·").map(&:strip)
    return unless parts.size >= 3 && parts.count("?") == 1 && parts.all? { |p| p == "?" || p.match?(/\A\d+\z/) }
    pair = parts.each_cons(2).find { |a, b| a != "?" && b != "?" }
    pair.last.to_i - pair.first.to_i if pair
  end

  def self.workshop_issue(text, name, item)
    if name == "doigts" && text.match?(/caillou|jeton|ardoise|crayon|b[âa]ton|doigt (?:de |avec |à )?(?:l.étoile|une étoile)|doigt étoilé/i)
      return "Matériel absent de la main affichée"
    end
    if %w[droite_numerique tableau_du fagots].include?(name) && (delta = step(item[:prompt]))
      contrary = delta.negative? ? /\bavance(?:r|z)?\b|en avant/i : /\brecule(?:r|z)?\b|en arrière/i
      return "Sens contraire à la suite" if text.match?(contrary)
      if name == "tableau_du" && text.match?(/bâton|jeton|bille|crayon/i)
        return "Objet absent du tableau des nombres"
      end
      text.scan(/\b(?:avance|recule|pas|bond) de (\d+)\b/i).each do |size,|
        return "Pas différent de la suite" if size.to_i != delta.abs
      end
    end
    if name == "encadrer_fait_visible" && text.match?(/chat|ballon|on ne touche rien|ne touche (?:pas|rien)/i)
      return "Consigne incompatible avec la photo"
    end
    if picture_order?(item)
      return "Personnage absent du récit" if text.match?(/animal|maison|lapin/i) && !item[:audio].to_s.match?(/animal|maison|lapin/i)
      if item.dig(:scene, :pictures).any? { |word, _| text.match?(/\b#{Regexp.escape(word)}\b/i) }
        return "Objet nommé avant la remise en ordre"
      end
    end
    nil
  end

  BREAKS = /(?<!\p{L})(?:\p{L}{1,6}[-‐‑–])+(?:\p{L}{1,7})(?!\p{L})/u
  QUOTED_SEQUENCE = /[«"“]\s*\p{L}{1,6}\s*[»"”](?:\s*,?\s*puis\s+[«"“]\s*\p{L}{1,6}\s*[»"”])+/iu
  ORDINARY = /\A(?:[\p{L}]+-(?:tu|t-il|il|elle|ils|elles|toi|le|la|les|moi|nous|vous|on|y|en|ce|ci|là|t-on|t-elle)|peut-être|au-dessus|au-dessous|après-midi|tout-petit|est-ce|vas-y|côte-à-côte|bien-être)\z/
  def self.story_issue(text, item, tool, recall)
    clips = tool.dig("data", "clips")
    if clips && text.match?(/image a changé|changé à l.écran|ce que tu vois/i)
      return "Réécoute sans changement d’image"
    end
    passages = clips || tool.dig("data", "sentences")
    return if passages.blank?
    text.scan(/\b(?:passage|phrase)\s*(\d+)\b/i).each do |n,|
      return "Passage inexistant" unless n.to_i.between?(1, passages.size)
    end
    text.scan(/[«“"]([^»”"]+)[»”"]/) do |quote,|
      n = Regexp.last_match.pre_match[/\b(?:passage|phrase)\s*(\d+)\s*[:;,–-]?\s*\z/i, 1]
      next if !n && [tool["title"], recall&.dig("atelier"), recall&.dig("exercice")].include?(quote.strip)
      sources = n ? [passages[n.to_i - 1]] : passages + [item[:prompt]]
      return "Citation absente du récit" unless sources.compact.any? { |source| includes_text?(source, quote) }
    end
    nil
  end

  def self.check(text, subject, item, tool, recall: nil)
    return "Geste hors écran" if text.match?(/ardoise|(?:prends|pose) (?:un|ton|le) crayon|raconter avec tes mains|dessine les deux images|souffle (?:dessus|sur)|cache.{0,24}avec (?:la|ta) main/i)
    if tool&.dig("name") == "frise_recit"
      problem = story_issue(text, item, tool, recall)
      return problem if problem
    end
    if tool&.dig("name") == "montrer_fente_regle_unique" && !tool["reveal"] && text.match?(/\b(?:rond[es]*|cercle|carré|forme)\b|pas les étoiles|la machine (?:attend|a refusé|a accepté)|machine.{0,25}(?:accepte|prend).{0,15}rouge/i)
      return "Règle étrangère aux deux machines affichées"
    end
    if tool&.dig("name") == "ecoute_lente" && !tool["reveal"] &&
        (quote = text.match(/(?:tu (?:vas )?entend|écoute|réécoute).{0,25}«([^»]+)»/i)) &&
        !includes_text?(tool.dig("data", "speech").to_s, quote[1])
      return "Extrait absent de l’enregistrement"
    end
    if subject == "pensee" && item[:answer] == "🟥" && item[:prompt].include?("les ronds ou les rouges") &&
        text.match?(/carré rouge.{0,28}(?:(?<!n’)est rond|deux règles|aucune règle)|rond rouge.{0,30}(?:une seule|aucune) règle/i)
      return "Propriétés de la carte incorrectes"
    end
    if subject == "pensee"
      if item.dig(:scene, :type) == "track" && text.match?(/drapeau (?:de départ|(?:est|montre|marque|indique|représente|sert de) [^.!?]{0,22}départ)/i)
        return "Le drapeau est une prévision"
      end
      if item.dig(:scene, :type) == "hidden" && item.dig(:scene, :cells).exclude?("∅") && text.match?(/rond barré|(?:case|cachette|boîte) (?:est )?(?:entièrement )?vide/i)
        return "Aucune case vide observée"
      end
      return "Consigne de lecture dans un atelier de raisonnement" if text.match?(/syllabe|[ée]pell|lettre du mot|même son|commence(?:nt)? par [«“"]|fini(?:t|ssent) par [«“"]|(?:carte|celle) qui dit [«“"]/i)
      shapes = cards(item).filter_map { |card| SHAPES[card] }
      if shapes.uniq.length > 1
        text.scan(/\bsont (?:tous|toutes)(?: des)? (rond|carré|bleu|rouge|vert|jaune|orange)e?s?\b/i).each do |property,|
          return "Propriété absente de certaines cartes" unless shapes.all? { |shape| shape.include?(property.downcase) }
        end
      end
    elsif subject == "lecture"
      issue = Ci::ReadingCheck.check(text, item)
      return issue if issue
      issue = spelling_issue(text, item)
      return issue if issue
      return "Accord du verbe redire" if text.match?(/\bon (?:la |le |les )?redis\b/i)
      if item[:prompt] == "Quel petit mot va devant ?"
        noun = item.dig(:scene, :text).to_s.split.last
        return "Nom différent de la question" if text.downcase.scan(/\b(?:bol|polo|moto|télé|table|épi|ami|dé)\b/).any? { |n| n != noun }
        return "Genre déduit de la consonne" if text.match?(/devant (?:un[e]? |la lettre )?[«"“]?\p{L}[»"”]?[,]? on (?:dit|met|écrit)/i)
      end
      return "Lettres attendues dans la dictée" if item.dig(:scene, :order) == "" && text.match?(/objets? réels?/i)
      if item[:prompt].to_s.match?(/son entendu|syllabe entendue/i)
        words = item[:audio].to_s.downcase.scan(/\p{L}+/)
        text.scan(/comme (?:dans )?(?:le mot |une? )?[«"“]?\s*([\p{L}]+)/i).each do |word,|
          return "Exemple sonore hors de la fiche" unless words.include?(word.downcase)
        end
      end
      return unless text.match?(/[-‐‑–]|\bpuis\b/i)
      source = [item[:prompt], item[:audio], item[:scene]&.values, item[:options], tool&.dig("data", "parts")].flatten.compact
      words = source.flat_map { |s| s.to_s.downcase.scan(/\p{L}+/u) }
      if item[:prompt].to_s.match?(/son entendu|syllabe entendue|Écris ce que tu entends/i) || item.dig(:scene, :counter) == "syllabe"
        text.downcase.scan(QUOTED_SEQUENCE).each do |parts|
          term = parts.scan(/[«"“]\s*(\p{L}+)/).flatten.join
          return "Suite de sons étrangère à la fiche" unless words.include?(term)
        end
      end
      text.downcase.scan(BREAKS).each do |part|
        next if ORDINARY.match?(part)
        term = part.gsub(/[-‐‑–]/, "")
        return "Découpage étranger aux mots de l’exercice" unless words.include?(term)
        split = Ci::LectureTools::SYLLABLES[term]
        next unless split && item.dig(:scene, :counter) == "syllabe"
        return "Découpage différent de la fiche" if split != part.split(/[-‐‑–]/)
      end
    end
    nil
  end
end
