# frozen_string_literal: true

# The two columns are ordered as in the question. A card may also have
# incidental properties (e.g. the blue background of a drum).
class Ci::CardRules
  QUESTIONS = {
    "les ronds" => "Est-elle ronde ?", "les rouges" => "Est-elle rouge ?",
    "les tambours" => "Vois-tu un tambour ?", "les cartes rondes" => "Est-elle ronde ?",
    "les bols" => "Vois-tu un bol ?", "les cartes à fleur" => "Vois-tu une fleur ?",
    "les cartes à point" => "Vois-tu un point ?", "les carrés" => "Est-elle carrée ?",
    "les cartes à étoile" => "Vois-tu une étoile ?"
  }.freeze

  def self.criteria(prompt)
    prompt[/\bprend ([^.]+)\./i, 1].to_s.split(" ou ")
  end

  def initialize(prompt)
    @criteria = self.class.criteria(prompt)
  end

  def hint(event, cards, submitted)
    tests = @criteria.map { |criterion| QUESTIONS[criterion] }
    return "Vérifie la première règle, puis la seconde, pour chaque carte." unless tests.size == 2 && tests.all?
    if event["action"] == "noter_observation" && (match = event["value"].to_s.match(/\A([1-9])_([12])_([012])\z/))
      card = cards[match[1].to_i - 1]
      if card && submitted.present? && submitted != card
        return "Tu as touché la grille pour #{card}. Regarde la carte que tu as choisie #{submitted}. #{tests.join(' ')}"
      end
      column = match[2].to_i - 1
      column = 1 - column unless match[3] == "0"
      return "Regarde encore la carte #{match[1]}. #{tests[column]}"
    end
    "Pour chaque carte, vérifie les deux règles. #{tests.join(' ')}"
  end

  def issue(text)
    return unless @criteria.size == 2
    return "La carte ne contient pas de cartes" if text.match?(/\b(?:carte|elle) (?:a|montre|contient) (?:aussi )?(?:des|une|les) cartes?\b/i)
    allowed = properties(@criteria.join(" "))
    text.split(/[.!?]/).each do |sentence|
      # A description such as "Sur le carré bleu, …" identifies the card.
      claim = sentence.sub(/\A\s*(?:sur|pour|regarde|prends) (?:la |le |cette |ce )?[^,:]+,/i, "")
      claim = claim.gsub(/\b(?:ce|cette) (?:carré|rond|carte) (?:bleu|rouge|jaune|vert|orange)e?\b/i, "cette carte")
      next unless claim.match?(/\brègles?|\bcritères?|machine (?:prend|accepte)|doit être|vérifie|est[- ](?:elle|ce)|vois-tu|cherche|y a-t-il/i)
      return "Critère absent de la consigne" if (properties(claim) - allowed).any?
    end
    nil
  end

  private

  def properties(text)
    text.downcase.scan(/\b(rouge|bleu|vert|jaune|orange|rond|cercle|carré|tambour|guitare|bol|tasse|soleil|fleur|étoile|point|trait|bâton)e?s?\b/).flatten.map do |word|
      word == "cercle" ? "rond" : word
    end
  end
end
