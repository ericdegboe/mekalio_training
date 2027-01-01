# frozen_string_literal: true

module MekaV2
  module Pupil
    # The two spelling families share the same six arrangements. Material,
    # card order and the clue always come from the currently presented edition.
    class GraphemePage < PrintedReadingPage
      VIEWS = { base: "Lire les groupes de lettres" }.freeze
      FORMATS = {
        "unit" => ["Un seul son", %w[group]],
        "word" => ["Le bon mot", %w[word]],
        "peer" => ["Les mêmes lettres", %w[peer]],
        "gap" => ["Le mot à compléter", %w[missing]],
        "set" => ["Deux mots à trouver", %w[matches]],
        "pair" => ["Deux lignes à lire", %w[above below]]
      }.freeze
      TEMPLATE = %w[vowel nasal].product(FORMATS.keys).map { |pair| pair.join("_") }.freeze
      UNIT_ARTWORK = { "R-CI-D10" => "book.png", "R-CI-D11" => "book.png" }.freeze
      PATTERNS = { "vowel" => /eau|ou|au/, "nasal" => /om(?=[bp])|on(?![naeiouyéèê])/ }.freeze
      QUOTED = /\A«\s*(\p{L}{2,3})\s*»\z/
      ROW = /\A«\s*(\p{L}{2,3})\s*»\s+(.+)\z/

      def family = template.split("_").first
      def layout = template.split("_").last
      def title = FORMATS.fetch(layout).first
      def pair? = layout == "pair"
      def multiple? = layout == "set"
      def nasal? = family == "nasal"
      def gap? = layout == "gap"
      def word = lines.first

      # The instruction is a written riddle here, never an audio stimulus.
      def scene
        return super unless gap?

        @task.reading_cues.first.to_s[/\A.+?[.!?](?=\s|\z)/]
      end

      def model(row = 0)
        return lines.fetch(row)[ROW, 1] if pair?
        return word[QUOTED, 1] if multiple? || layout == "word"

        word
      end

      def field_label(field)
        return super unless pair?

        "#{super} · « #{model(fields.index(field))} »"
      end

      def valid_material?
        return false unless TEMPLATE.include?(template) && valid_fields?(FORMATS.fetch(layout).last)
        return false unless fields.all? { |field| field["options"].size == 4 }
        return false unless lines.size == (%w[word set pair].include?(layout) ? 2 : 1)
        return false unless multiple? || fields.all? { |f| f["options"].all? { |opt| letters?(opt) } }

        case layout
        when "unit", "peer" then letters?(word) && group_in(word).present?
        when "gap"
          word.match?(/\A\p{L}*□\p{L}*\z/) && word.length > 1 && scene.present? && missing_letters.present?
        when "word", "set"
          valid_model?(model) && tiles.all? { |tile| letters?(tile) } &&
            (multiple? ? valid_tiles? && count == 2 : tiles == fields.first.fetch("options"))
        when "pair"
          fields.each_with_index.all? do |field, i|
            valid_model?(model(i)) && lines[i][ROW, 2].split(/\s*·\s*/, -1) == field["options"]
          end
        end
      end

      def missing_message = pair? ? "Choisis un mot sur chaque ligne." : (multiple? ? count_instruction : "Choisis une réponse.")

      def workspace(_view, moves)
        ReadingMarks.new(self, moves) if mark_rows.any?
      end

      def controls(support) = support.workspace&.controls || []

      def description
        return "Deux lignes avec un modèle à gauche de chaque liste de mots." if pair?
        return "Une devinette et un mot avec une seule place vide." if gap?
        return "Un modèle et quatre mots à lire dans l’ordre." if multiple? || layout == "word"

        "Un mot à lire en entier."
      end

      # Only the four source layouts mapped to document.mark have a draft.
      # Never split a word into correct units before the demonstration.
      def mark_rows
        @mark_rows ||= if nasal?
          []
        else
          case layout
          when "word", "pair" then fields.map { |field| field.fetch("options") }
          when "peer" then [word.chars]
          when "gap" then [scene.split]
          else []
          end
        end
      end

      def mark_instruction
        return if mark_rows.empty?
        return "Souligne les lettres de ton choix." if layout == "peer"
        return "Touche un indice pour le souligner." if gap?

        "Touche pour souligner."
      end

      def hint(_answer, verdicts, retrying:, marked:)
        return pair_hint(verdicts, retrying) if pair?
        return mark_hint if marked && !retrying

        case layout
        when "unit" then unit_hint(retrying)
        when "word" then word_hint(retrying)
        when "peer" then peer_hint(retrying)
        when "gap" then gap_hint(retrying)
        when "set" then set_hint(retrying)
        end
      end

      def transmission
        return "Bien lu ! Pour distinguer « on » et « om », regarde la lettre qui suit le o." if nasal?

        "Bien lu ! Garde ensemble toutes les lettres qui font le son."
      end

      # Used to construct the worked example. Read the longest spelling
      # first so the end of 'eau' cannot become a separate occurrence of 'au'.
      def group_in(text)
        groups = text.downcase.scan(PATTERNS.fetch(family))
        groups.first if groups.one?
      end

      def group(row = 0)
        case layout
        when "unit", "peer" then group_in(word)
        when "gap" then missing_letters
        else model(row).downcase
        end
      end

      def restored_word
        word.sub("□", word == word.upcase ? group.upcase : group)
      end

      def solution
        fields.each_with_index.to_h do |field, i|
          value = group(i)
          values = field.fetch("options")
          matches = case layout
          when "unit", "gap" then values.select { |option| option.downcase == value }
          when "set" then values.select.with_index { |_, j| group_in(tiles[j]) == value }
          else values.select { |candidate| group_in(candidate) == value }
          end
          raise AdaptiveSupport::Unavailable unless matches.size == (multiple? ? count : 1)

          [field.fetch("id"), multiple? ? matches : matches.first]
        end
      end

      private

      def pair_hint(verdicts, retrying)
        if verdicts["above"] == "juste"
          return retrying ? "Garde le mot du haut. Cherche le modèle du bas même au milieu des mots." :
            "Garde le mot du haut. Quel mot contient les lettres du modèle du bas ?"
        end
        if verdicts["below"] == "juste"
          return retrying ? "Garde le mot du bas. En haut, compare les lettres une par une." :
            "Garde le mot du bas. Regarde le modèle du haut et relis la première ligne."
        end
        return retrying ? "Relis chaque ligne avec son propre modèle. Les lettres doivent se suivre." :
          "Commence par le modèle du haut. Cherche ses lettres dans un seul mot."
      end

      def mark_hint
        return "Relis ton indice. Quel mot irait avec la devinette et les lettres déjà écrites ?" if gap?
        return "Regarde ton trait. Quelles lettres se lisent ensemble dans ce mot ?" if layout == "peer"

        return "Relis ce que tu as souligné. Retrouves-tu les lettres du modèle dans le même ordre ?"
      end

      def unit_hint(retrying)
        return "Suis le mot du doigt. Quelles lettres font un seul son ?" unless retrying
        nasal? ? "Regarde la lettre juste après le o. Lis ces deux lettres ensemble." :
          "Lis le mot en entier. As-tu gardé toutes les lettres du son ?"
      end

      def word_hint(retrying)
        retrying ? "Compare les lettres du modèle une à une. Elles doivent se suivre." :
          "Regarde le modèle, puis lis chaque mot jusqu’au bout."
      end

      def peer_hint(retrying)
        return "Lis le mot du haut. Quel morceau cherches-tu dans les autres mots ?" unless retrying
        nasal? ? "Regarde la lettre après le o. Cherche la même dans un autre mot." :
          "Repère les lettres qui font un seul son. Cherche exactement ces lettres dans un autre mot."
      end

      def gap_hint(retrying)
        return "Relis la devinette. À quel mot penses-tu ?" unless retrying
        nasal? ? "Regarde juste après la case vide. Y a-t-il une autre lettre ? Laquelle ?" :
          "Essaie chaque morceau dans le trou. Quel mot va avec la devinette ?"
      end

      def set_hint(retrying)
        retrying ? "Vérifie tes deux mots séparément. Toutes les lettres du modèle se suivent-elles ?" :
          "Garde le modèle sous les yeux. Cherche les mêmes lettres dans chaque mot."
      end

      def letters?(value) = value.match?(/\A\p{L}+\z/)
      def valid_model?(value) = (nasal? ? %w[on om] : %w[ou au eau]).include?(value&.downcase)

      # A riddle cannot be solved from a spelling pattern alone. The sealed
      # edition specifies the word. Keep it out of the screen and tutor input.
      def missing_letters
        full = @task.exercise.template_defaults.dig("reference_inputs", "case")
        return unless full.is_a?(String)

        before, after = word.downcase.split("□", -1)
        middle = full.downcase[/\A#{Regexp.escape(before)}(\p{L}+)#{Regexp.escape(after)}\z/, 1]
        middle if valid_model?(middle) && group_in(full) == middle
      end
    end
  end
end
