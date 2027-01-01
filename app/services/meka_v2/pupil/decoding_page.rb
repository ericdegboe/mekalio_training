# frozen_string_literal: true

module MekaV2
  module Pupil
    # Direct reading of consonant-vowel pairs. Neither a moving marker nor
    # an extra board is necessary to follow the printed arrow.
    class DecodingPage < PrintedReadingPage
      VIEWS = { base: "Lire de gauche à droite" }.freeze
      FORMATS = {
        "assemble_cv" => ["Les deux lettres", %w[join]],
        "start_cv" => ["Le début du mot", %w[start]],
        "word_cv" => ["Le bon mot", %w[word]],
        "many_cv" => ["La même syllabe", %w[spots]],
        "end_cv" => ["La fin du mot", %w[end]],
        "pair_cv" => ["La syllabe et le mot", %w[join word]]
      }.freeze
      TEMPLATE = FORMATS.keys.freeze
      UNIT_ARTWORK = { "R-CI-D06" => "book.png" }.freeze

      HINTS = {
        first: ["Pose ton doigt au début du mot. Que lis-tu en premier ?",
          "Compare les deux premières lettres du mot à celles de ton choix."],
        last: ["Suis le mot du doigt jusqu’au bout. Quelle syllabe entends-tu à la fin ?",
          "Lis les deux dernières lettres ensemble. Les retrouves-tu dans ton choix ?"],
        bottom: ["Garde la syllabe du haut. Quel mot commence comme la syllabe du bas ?",
          "Garde la syllabe du haut. Compare les lettres du bas au début de chaque mot."],
        top: ["Garde le mot du bas. Dans quel sens lis-tu les lettres du haut ?",
          "Garde le mot du bas. En haut, pars de la gauche et lis les deux lettres ensemble."],
        both: ["Commence par la flèche du haut. Lis les deux lettres sans t’arrêter.",
          "Lis chaque flèche de gauche à droite. Pour celle du bas, cherche le début du mot."],
        multiple: ["Lis chaque case dans l’ordre. Une lettre peut être petite ou grande.",
          "Compare les deux lettres avec la flèche. Relis aussi les cases qui se ressemblent."],
        word_start: ["Lis les deux lettres ensemble. Compare-les au début de chaque mot.",
          "Lis seulement les deux premières lettres de chaque mot. Lesquelles suivent la flèche ?"],
        second_letter: ["Garde la première lettre. Quelle lettre vois-tu à droite de la flèche ?",
          "Regarde la fin de ta syllabe. Est-ce la lettre au bout de la flèche ?"],
        first_letter: ["Suis la flèche du doigt. Quelle lettre lis-tu en premier ?",
          "Compare la première lettre de ton choix à celle de gauche. Est-ce la même ?"]
      }.freeze

      def title = FORMATS.fetch(template).first
      def word? = %w[start_cv end_cv].include?(template)
      def pair? = template == "pair_cv"
      def multiple? = template == "many_cv"
      def word = lines.first
      def part_index = template == "start_cv" ? 0 : 1
      def parts = word.scan(/../)
      def arrows = @arrows ||= lines.first(pair? ? 2 : 1).map { |line| line.split(/\s*→\s*/, -1) }

      def valid_material?
        return false unless valid_fields?(FORMATS[template]&.last)
        return false unless lines.size == (pair? || multiple? ? 2 : 1)
        return word.match?(/\A\p{L}{4}\z/) if word?
        return false unless arrows.all? { |row| row.size == 2 && row.all? { |letter| letter.match?(/\A\p{L}\z/) } }
        return true unless multiple?

        tiles.all? { |tile| tile.match?(/\A\p{L}{2}\z/) } && valid_tiles?
      end

      def missing_message = multiple? ? count_instruction : (pair? ? "Choisis une réponse pour chaque flèche." : "Choisis une réponse.")

      def description
        return "Un mot à lire de gauche à droite." if word?
        return "Deux flèches, une pour chaque question." if pair?
        return "Une flèche et des cases à choisir, de gauche à droite puis de haut en bas." if multiple?

        "Deux lettres reliées par une flèche."
      end

      def hint(answer, verdicts, retrying:)
        HINTS.fetch(focus(answer, verdicts)).fetch(retrying ? 1 : 0)
      end

      def transmission
        return "Bien lu ! Pour repérer une syllabe, lis le mot du début à la fin." if word?
        return "Bravo ! Les lettres peuvent être grandes ou petites. La syllabe se lit de la même façon." if multiple?

        "Bien lu ! Lis les lettres de gauche à droite pour former la syllabe."
      end

      # Derive the visual explanation from the active material, never from
      # an option's position. VisualDemonstration checks it against the key.
      def solution
        return { fields.first.fetch("id") => parts.fetch(part_index).downcase } if word?

        first = arrows.first.join.downcase
        if multiple?
          matches = fields.first.fetch("options").select.with_index { |_, i| tiles[i].downcase == first }
          return { "spots" => matches }
        end
        result = {}
        result["join"] = first if fields.first["id"] == "join"
        if fields.last["id"] == "word"
          start = arrows.last.join.downcase
          matches = fields.last.fetch("options").select { |value| value.downcase.start_with?(start) }
          raise AdaptiveSupport::Unavailable unless matches.one?
          result["word"] = matches.first
        end
        result
      end

      private

      def focus(answer, verdicts)
        return part_index.zero? ? :first : :last if word?
        return unfinished_row(verdicts) if pair?
        return :multiple if multiple?
        return :word_start if template == "word_cv"

        answer["join"].to_s.downcase.start_with?(arrows.first.first.downcase) ? :second_letter : :first_letter
      end

      def unfinished_row(verdicts)
        return :bottom if verdicts["join"] == "juste"
        return :top if verdicts["word"] == "juste"

        :both
      end
    end
  end
end
