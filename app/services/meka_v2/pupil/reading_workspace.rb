# frozen_string_literal: true

module MekaV2
  module Pupil
    # All positions come from the public passage or from the printed choices.
    # Marks are independent of the form, even when they use the same words.
    class ReadingWorkspace < PencilLayer
      attr_reader :mode, :headings

      def initialize(page, view, history)
        @page, @passage = page, page.passage
        @mode = view == :base ? :counters : view
        @headings = []
        material = case mode
        when :counters then @passage.lines.map(&:split)
        when :aligned_words then comparisons
        when :pieces then pieces
        end
        build_layer(material, history, mode) do |text, line, n|
          location = material.many? ? "ligne #{line}, " : ""
          "#{location}position #{n} « #{text} »"
        end
      end

      def instruction
        return "Annule un geste ou efface le brouillon." if full?

        case mode
        when :counters then "Touche un mot pour poser ou retirer un point."
        when :aligned_words then "Touche les éléments que tu veux comparer."
        when :pieces then "Touche les morceaux dans l’ordre que tu veux."
        end
      end

      def placed = selected.map { |i| tokens.fetch(i) }
      def shows_source? = mode == :counters || (mode == :aligned_words && !@passage.framed?)

      def framed?(line, position) = mode == :counters && line.zero? && position == @passage.frame_index

      def observations
        return super if mode == :aligned_words
        return @selected.sort.map { |i| "Point sous · #{@labels.fetch(i)}" } if mode == :counters

        @selected.map.with_index(1) { |i, n| "Morceau #{n} · #{@labels.fetch(i)}" }
      end

      private

      def tokens = @tokens ||= rows.flatten(1).map(&:last)

      def verb(index)
        case mode
        when :counters then marked?(index) ? "Retirer le point" : "Poser un point"
        when :pieces then marked?(index) ? "Reprendre" : "Placer à la suite"
        else super
        end
      end

      # For a long text and its copy, keep both versions of each sentence
      # together without identifying the difference. In a short task bring
      # the alternatives next to their own model, preserving reading order.
      def comparisons
        lines = @passage.lines
        pairs = @passage.parallel_sentences
        return parallel_rows(lines, pairs) if pairs
        return short_rows(lines) if @passage.compact?

        if @passage.dialogue?
          @headings = [lines.first, lines[-2]]
          return [lines[1...-2], [lines.last]]
        end

        lines.map do |line|
          label, body = line.split(" · ", 2)
          @headings << (label if body)
          (body || line).split(/(?<=[.!?])\s+/)
        end
      end

      def parallel_rows(lines, pairs)
        @headings = lines.values_at(0, 2) * pairs.size
        pairs.flatten.map { |sentence| [sentence] }
      end

      def short_rows(lines)
        if @passage.framed? || @page.numbered?
          return lines.map { |line| line.include?(" · ") ? line.split(" · ") : line.scan(/l[’']|[\p{L}]+/i) }
        end

        @page.fields.map.with_index do |field, i|
          model = @page.pair? && lines.size == 2 ? lines[i] : lines.join(" / ")
          choices = field.fetch("options")
          @headings << (model.split(" · ") == choices ? nil : model)
          choices
        end
      end

      def pieces
        lines = @passage.gap? ? [@page.fields.first.fetch("options")] : @passage.lines.map { |line| line.split(" · ") }
        lines.map do |words|
          # Prefer explicit cuts. Otherwise keep closed monosyllables whole
          # and split only a simple open start followed by another syllable.
          words.flat_map.with_index(1) do |word, i|
            cut = @passage.parameters["split_after_#{i}"] ||
              word[/\A[bcdfghjklmnpqrstvwxyz](?:ou|[aeioué])(?=[bcdfghjklmnpqrstvwxyz][aeioué])/i]&.size
            cut ? [word[0...cut], word[cut..]] : [word]
          end.sort_by { |text| [text.downcase, text] }
        end
      end
    end
  end
end
