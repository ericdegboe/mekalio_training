class Ci::ReadingState
  attr_reader :before, :after, :group, :word

  def initialize(item)
    @item = item
    @before, _, @after = item.dig(:scene, :text).to_s.partition("___")
    @group = item[:answer].to_s
    @word = Ci::LanguageCheck.completed_text(item)
  end

  def sound?
    @word.present? && @item[:audio].present? && @group.size <= 2 && @item.dig(:scene, :text).match?(/\A\p{L}*___\p{L}*\z/)
  end

  def target
    @word || (@item.dig(:scene, :order) == "" && @item[:answer])
  end

  def audio_only?
    !!(@item[:audio].present? && target.present? && @item[:audio].downcase.include?(target.downcase))
  end

  def prompt
    location = before.empty? ? "au début" : (after.empty? ? "à la fin" : "au milieu")
    "Trou #{location} du mot. Choisir une étiquette de #{group.size} #{group.size == 1 ? 'lettre' : 'lettres'}."
  end

  def hint
    after.empty? ? "Réécoute le mot. Quel groupe de lettres va tout à la fin ?" :
      "Réécoute le mot et regarde la lettre juste après le trou. Essaie une étiquette."
  end

  def issue(text, reveal)
    return "Mot réservé à l’écoute" if !reveal && audio_only? && Ci::LanguageCheck.includes_text?(text, target)
    return unless sound?
    return "Mauvais emplacement" if after.empty? && text.match?(/au milieu|au début du mot/i)
    return "Mauvais emplacement" if before.empty? && text.match?(/au milieu|à la fin du mot/i)
    return "Autre son proposé" if !reveal && text.match?(/\b(?:au|ou|eu)…/i)
    return "Deux lettres attendues" if group.length == 2 && text.match?(/(?:pose|ajoute|choisis|mets|manque|place|colle).{0,18}\bune (?:autre |seule )?lettre\b/i)
    return "Mauvais emplacement" if after.empty? && text.match?(/(?:pose|place|ajoute|cherche).{0,42}(?:devant|au début)/i)
    return "Mauvais emplacement" if before.empty? && text.match?(/(?:pose|place|ajoute).{0,35}(?:à la fin|derrière)/i)
    return "Fin de mot" if after.empty? && text.match?(/(?:juste après (?:ce|le) (?:son|groupe)|lettre suivante).{0,15}(?:est|vois|lis)/i)
    return "Groupe absent" if reveal && !Ci::LanguageCheck.includes_text?(text, group)
    nil
  end
end
