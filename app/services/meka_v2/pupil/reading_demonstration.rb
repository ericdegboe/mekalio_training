# frozen_string_literal: true

module MekaV2
  module Pupil
    class ReadingDemonstration < ReadingSolution
      # On the last frame put a letter, a word ending or another short
      # fragment back into the actual word the pupil was reading.
      def word_for(field)
        value = answers.fetch(field["id"])
        return unless value.is_a?(String) && value.match?(/\A\p{L}{1,4}\z/)

        row = @page.passage.lines[@page.fields.index(field)] || @page.passage.lines.first
        if @page.passage.gap?
          return if value.downcase.start_with?(row.delete_suffix("□").downcase)
          return row.sub("□", row == row.upcase ? value.upcase : value)
        end

        words = row.split(" · ").select { |word| word.match?(/\A\p{L}+\z/) && word.size > value.size }
        if words.one? && !row.include?(" · ") && words.first.downcase.include?(value.downcase)
          return words.first
        end
        matches = words.select { |word| terms.include?(word) && word.downcase.end_with?(value.downcase) }
        matches.first if matches.one? && !words.include?(value)
      end

      # The middle frame follows the actual explanation. For two versions
      # of a text show the affected sentences together in reading order.
      def evidence
        return @page.passage.lines.values_at(-3, -1) if @page.passage.dialogue?
        return changed_sentences if changed_sentences
        return @page.passage.lines if @page.passage.framed?
        return segments if segments.any?
        return @page.passage.lines if rereading?

        split = word_split
        split ? [split] : context_for(current_terms)
      end

      def caption(index)
        return @page.passage.lines.fetch(index * 2) if changed_sentences
        @page.passage.lines.values_at(0, -2).fetch(index) if @page.passage.dialogue?
      end

      def highlights(line)
        # A later question can concern other words in the same sentences.
        focus = (@page.passage.dialogue? || changed_sentences || rereading?) ? current_terms : terms
        matches = focus.reject { |term| term.casecmp?(line) }
        if @page.passage.framed? || line.include?(" ")
          matches = matches.filter_map do |term|
            next unless line.match?(/(?<!\p{L})#{Regexp.escape(term)}(?!\p{L})/i)
            /(?<!\p{L})#{Regexp.escape(term)}(?!\p{L})/i
          end
          return matches
        end
        matches.select! { |term| line.downcase.include?(term.downcase) }
        matches.sort_by { |term| -term.size }
      end

      private

      # Keep the pieces in reading order, including a repeated syllable.
      def word_split
        return unless @page.passage.split? && answers.one?

        word = answers.values.first
        index = @page.passage.lines.last.split(/\s*·\s*/).index(word)
        return unless index

        cut = @page.passage.parameters.fetch("split_after_#{index + 1}")
        "#{word[0...cut]} · #{word[cut..]}"
      end

      def context_for(fragments)
        notes = @page.passage.lines.select { |line| fragments.any? { |part| line.start_with?("#{part}…") } }
        return notes if notes.present?

        # Show a short spelling inside its word, not as an unrelated third
        # item under the word. Keep the order of the teacher's explanation.
        focus = fragments.presence || terms
        words = focus.reject { |part| focus.any? { |word| word.size > part.size && word.downcase.include?(part.downcase) } }
        words.presence || @page.passage.lines
      end

      def changed_sentences = @page.passage.parallel_sentences&.find { |left, right| left != right }
      def quotes(text) = text.scan(/«\s*(.+?)\s*»/).flatten.uniq
      def current_terms = @current_terms ||= quotes(steps[1])
      def terms = @terms ||= quotes(@source.join(" "))

      # The child needs the sentence and the spaces between words. Never
      # borrow the answer from the final frame to illustrate a reread.
      def rereading? = current_terms.empty? && @page.passage.lines.any? { |line| line.include?(" ") }
      def segments = @segments ||= steps[1].scan(/\p{L}+(?: · \p{L}+)+/).uniq
    end
  end
end
