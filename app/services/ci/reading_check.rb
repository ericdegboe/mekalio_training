# frozen_string_literal: true

# In L12.1–2 the word comes from the exercise, never from a model-generated
# transcription. A response can contain the right answer and a wrong reason.
class Ci::ReadingCheck
  NASAL = %w[on ɔ̃ ballon savon salon ombre bombe pompe tombe].freeze
  SOUNDS = {
    "ou" => %w[ou u roue poule joue], "eu" => %w[eu ø feu jeu],
    "au" => %w[o au jaune paume], "on" => NASAL, "om" => NASAL
  }.freeze
  SOUND = /
    \bson(?:\s+entendu)?(?:\s+de\s+\p{L}+\s+est|\s*[:,]?\s*(?:c'est|est))?
    \s+(?:de\s+|d'|du\s+mot\s+)?(#{Regexp.union(SOUNDS.values.flatten.uniq)}|om|[aieéè])(?!\p{L})
  /x
  LETTERS = /(?<!\p{L})\p{L}(?:(?:\s*,\s*|\s+|[-‐‑–])(?:(?:puis|et) )?\p{L}){2,}(?!\p{L})/
  SPLIT_WORD = /(?<!\p{L})\p{L}+(?:[-‐‑–]\p{L}+)+(?!\p{L})/
  FOLLOWING = /
    \b(?:
      (?:après|lettre\s+(?:suivante|qui\s+suit))
      (?:\s+(?:le\s+)?(?:son|groupe|trou|blanc))?(?:\s+(?:on|om|ou|eu|au))?
      \s*[:,]?\s*(?:(?:c'est|est|on\s+(?:voit|lit|trouve)|il\s+y\s+a)\s+)?
      |est\s+suivi\s+(?:d'|de\s+)
    )
    (?:(?:la\s+lettre|un|une)\s+)?([a-zéèê])\b
  /x
  END_OF_WORD = /\b(?:le groupe|le son|le trou)(?: (?:on|om|ou|eu|au))? (?:est|se trouve) (?:en fin|à la fin) (?:du|de) mot\b|pas de lettre après|rien (?:ne suit|après)|suivi d'aucune lettre/
  WRITTEN = /\b(?:on (?:écrit|met|choisit)|s'écrit|complète avec|la réponse est) (?:le groupe |les (?:deux )?lettres )?(?:(?:bien|ici|donc|avec|plutôt|seulement) )*(om|on|ou|au|eu)\b/

  def self.check(text, item)
    pair = item[:answer]
    frame = item.dig(:scene, :text)
    return unless SOUNDS.key?(pair) && frame.is_a?(String) && frame.match?(/\A\p{L}*___\p{L}*\z/)

    before, _, after = frame.downcase.partition("___")
    word = before + pair + after
    line = text.downcase.tr("’", "'").gsub(/[[:space:]]+/, " ")
    # Quoted chunks « pa », « u », « me » and pa-u-me are the same split.
    line = line.gsub(/\s*[»”"]\s*,\s*(?:puis |et )?[«“"]\s*/, "-").delete('«»“”"/').squeeze(" ")

    return "Contraste entre graphies non vérifié" if line.match?(/\bjamais [a-z] ou [a-z] collé\b/)
    return "Deux lettres attendues" if line.match?(/\bsa dernière lettre\b|il manque une (?:seule )?lettre\b/)
    return "Groupe écrit différent de la réponse" if line.match?(/\b#{Regexp.escape(word)} (?:se termine|finit) (?:par|avec) (?!#{pair}\b)(?:om|on|ou|au|eu)\b/)
    line.scan(LETTERS).each do |letters|
      spelling = letters.gsub(/\b(?:puis|et)\b|[^\p{L}]/, "")
      return "Épellation différente du mot affiché" unless spelling == word
    end
    line.scan(SPLIT_WORD).each do |chunk|
      parts = chunk.split(/[-‐‑–]/)
      next unless parts.join == word && parts.any? { |part| part.size > 1 }
      return "Les deux lettres du son sont séparées" if parts.none? { |part| part.include?(pair) }
    end

    line.split(/(?<=[.!?;])/).each do |sentence|
      next if sentence.end_with?("?")
      sentence.scan(SOUND).each do |sound,|
        return "Son contraire au groupe de lettres" unless SOUNDS.fetch(pair).include?(sound)
      end
      # Conditional prompts and general reminders are not assertions about
      # this word: « Regarde si la lettre qui suit est b ou p. »
      next if sentence.match?(/\b(?:si|est-ce|ou bien)\b/)

      sentence.scan(FOLLOWING).each do |letter,|
        return "Lettre après le groupe différente du mot" unless after.start_with?(letter)
      end
      if !after.empty? && sentence.match?(END_OF_WORD)
        return "Le groupe n’est pas en fin de mot"
      end
      next if sentence.match?(/\bdevant (?:un[e]? |la lettre )?[bp] ou [bp]\b/)
      sentence.scan(WRITTEN).each do |spelling,|
        return "Groupe écrit différent de la réponse" unless spelling == pair
      end
    end
    nil
  end
end
