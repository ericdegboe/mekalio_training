# frozen_string_literal: true

# Evaluate only explicit equivalences in the CI range. In particular, the
# number of full tens in 100 is ten, even though its tens digit is zero.
class Ci::PlaceValueCheck
  REASON = "Décomposition du nombre incorrecte"
  WORDS = begin
    names = %w[zéro un deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize] +
      ["dix sept", "dix huit", "dix neuf"]
    words = names.each_with_index.to_h
    { 20 => "vingt", 30 => "trente", 40 => "quarante", 50 => "cinquante",
      60 => "soixante", 80 => "quatre vingt" }.each do |base, prefix|
      words[prefix] = base
      (1...(base >= 60 ? 20 : 10)).each do |rest|
        join = base < 80 && [1, 11].include?(rest) ? " et " : " "
        words[prefix + join + names[rest]] = base + rest
      end
    end
    words.merge("une" => 1, "aucune" => 0, "aucun" => 0, "quatre vingts" => 80, "cent" => 100).freeze
  end
  WORD = /\b#{Regexp.union(WORDS.keys.sort_by { |word| -word.size })}\b/
  PLACE = /centaines?|dizaines?|(?:paquets?|groupes?|fagots?) de 10(?: bâtons?)?|unités?|bâtons?(?: seuls?| isolés?)?/
  TERM = /\d+ (?:#{PLACE})\b/
  VALUE = /\b(?:#{TERM}(?:(?:, ?(?:et )?| (?:et|plus) | ?\+ ?)#{TERM})*|\d+)\b/
  EQUALITY = /\A(?:=|:|,? *(?:c'est|ce sont|vaut|valent|font|fait|ça fait|représente(?:nt)?|correspond(?:ent)? à|se décompose en|est(?: égal à| composé de| formé de)?))\z/

  def self.check(text)
    return unless text.match?(/dizaine|centaine|paquet|groupe|fagot|unité|bâton/i)
    line = text.downcase.tr("’", "'").gsub(/(?<=\p{L})[-‐‑–](?=\p{L})/, " ").gsub(/[[:space:]]+/, " ")
    line = line.gsub(WORD) { |word| WORDS.fetch(word).to_s }
    values = []
    line.scan(VALUE) { values << Regexp.last_match }
    values.each_cons(2) do |left, right|
      next unless left[0].match?(TERM) || right[0].match?(TERM)
      link = line[left.end(0)...right.begin(0)].strip
      # "99 contient neuf dizaines" can be a partial count. Only interpret it
      # as a full breakdown if it also specifies the remaining units.
      breakdown = link.match?(/\A,? *(?:contient|a|il y a|on a|tu as)\z/) &&
        right[0].match?(/(?:dizaine|paquet|groupe|fagot|centaine).*\d+ (?:unité|bâton)/)
      next unless breakdown || link.match?(EQUALITY)
      # Leave plain arithmetic and incomplete expressions to the other checks.
      next if left.pre_match.match?(/(?:[+−×÷-]|\bplus|\bmoins) *\z/)
      next if right.post_match.match?(/\A *(?:[+−×÷-]|plus\b|moins\b|et (?:combien\b|[?….]))/)
      return REASON if total(left[0]) != total(right[0])
    end
    nil
  end

  def self.total(expression)
    return expression.to_i unless expression.match?(TERM)
    expression.scan(/(\d+) (#{PLACE})\b/).sum do |count, place|
      case place
      when /\Acentaine/ then count.to_i * 100
      when /\A(?:unité|bâton)/ then count.to_i
      else count.to_i * 10
      end
    end
  end
  private_class_method :total
end
