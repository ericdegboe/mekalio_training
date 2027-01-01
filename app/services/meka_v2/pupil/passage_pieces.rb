# frozen_string_literal: true

module MekaV2
  module Pupil
    # Only the printed text determines where the pencil may land. Keep the
    # punctuation, paragraph breaks and speakers in their original order.
    class PassagePieces
      def initialize(lines)
        @lines = lines
      end

      def words(compact: true)
        @lines.map do |line|
          words = word_groups(line)
          compact ? join_short_words(words) : words
        end
      end

      def sentences = @lines.map { |line| line.split(/(?<=[.!?])\s+(?![»”])/u) }

      def comparisons
        groups = sentences
        return groups if groups.flatten.many?

        parts = @lines.join(" ").split(/(?<=[,;:])\s+|\s+·\s+/)
        return [parts] if parts.many?

        [word_groups(@lines.join(" "))]
      end

      def cards(fields)
        options = fields.flat_map { |field| field.fetch("options") }
        if options.all? { |option| option.include?(" → ") }
          return [options.flat_map { |option| option.split(" → ") }.uniq.sort]
        end

        sentences.map { |row| row.flat_map { |s| s.split(/\s+(?=puis\b)/i) } }
      end

      def timeline(elisions: true)
        sentences.map do |row|
          steps = row.flat_map { |s| s.split(/\s+(?=puis\b|avant de\b|après avoir\b)|(?<=,)\s+(?=\p{Ll})/i) }
          elisions ? steps.flat_map { |s| s.split(/\s+(?=avant d[’'])/i) } : steps
        end
      end

      private

      # Keep names and pronouns available for linking. Short connecting
      # words belong with their phrase rather than a separate square.
      def join_short_words(groups)
        groups.each_with_object([]) do |word, phrases|
          if phrases.last&.match?(/\A(?:a|à|au|aux|en|et|est|ou|où|par|sur|ne|pas|que|qui|se|si|ce|ces|son|sa|ses)\z/i) &&
              !word.match?(/\A(?:\p{Lu}|il\b|elle\b|ils\b|elles\b|lui\b)/)
            phrases.last << " " << word
          else
            phrases << word
          end
        end
      end

      def word_groups(line)
        groups = []
        line.split.each do |word|
          if groups.any? && (word.match?(/\A[·:!?;,»”]/) || groups.last.match?(/(?:\A|\s)(?:«|“|[Ll]es?|[Ll]a|[Dd]es?|[Uu]ne?|du)\z/))
            groups.last << " " << word
          else
            groups << word
          end
        end
        groups
      end
    end
  end
end
