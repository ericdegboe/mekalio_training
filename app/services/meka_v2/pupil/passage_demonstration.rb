# frozen_string_literal: true

module MekaV2
  module Pupil
    # Use evidence from the *current* sentence of the demonstration. Keep
    # the passage legible if the author paraphrased it instead of quoting it.
    class PassageDemonstration < ReadingSolution
      def positions(field)
        Array(answers.fetch(field.fetch("id"))).map { |value| field.fetch("options").index(value) }
      end

      def evidence(stage)
        @evidence ||= {}
        @evidence[stage] ||= matching_phrases(steps.fetch(stage - 1))
      end

      def pointed_cases(stage)
        steps.fetch(stage - 1).scan(/(?:case|carte)\s+(\d+)/i).flatten.map(&:to_i)
      end

      private

      def matching_phrases(sentence)
        quotes = sentence.scan(/«\s*(.+?)\s*»/).flatten
        fragments = sentence.split(/[.!?·«»]/).map(&:strip).select { |s| s.split.size >= 2 }
        (quotes + fragments).uniq.sort_by { |s| -s.length }.filter_map do |phrase|
          pattern = /(?<!\p{L})#{Regexp.escape(phrase)}(?!\p{L})/i
          pattern if @page.passage.text.match?(pattern)
        end
      end
    end
  end
end
