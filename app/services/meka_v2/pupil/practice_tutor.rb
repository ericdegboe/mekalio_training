# frozen_string_literal: true

module MekaV2
  module Pupil
    # Local, replaceable fallback for the practice screens. Never called
    # to choose a training target. The lab lets the reviewer choose instead.
    class PracticeTutor
      include PilotGuidance

      def initialize(support)
        @support = support
      end

      def choose(answer, result, previous)
        return "keep" if progressing?(result, previous)

        desired = case @support.kind
        when :bundles then bundle_support(answer, previous)
        when :opinion then opinion_support(answer, result, previous)
        else pilot_choice(answer, result, previous) unless @support.notebook_page
        end
        index = @support.alternatives.keys.index(desired)
        index ? @support.options.fetch(index + 1).fetch("ref") : "keep"
      end

      def words(mode, fields = {}, answer: {}, reasons: {})
        return VisualDemonstration.new(@support).steps if mode == "demonstrate"
        return [transmission] if mode == "consolidate"
        return [Tutor::StaticBaseline::FRACTION_HINT] if reasons.value?(:reduce)

        [hint(answer, fields)]
      end

      private

      def progressing?(result, previous)
        gained = result[:fields].any? { |id, value| value == "juste" && previous&.field_verdicts&.dig(id) != "juste" }
        gained || (@support.gestures - Array(previous&.gestures)).any?
      end

      def bundle_support(answer, previous)
        return unless previous && @support.view == :base && @support.draft.empty?

        total = @support.numbers.sum
        last = previous.submitted_answer.fetch("total").to_i
        current = answer.fetch("total").to_i
        return if (total - current).abs < (total - last).abs
        return if current % 10 == total % 10 && last % 10 != total % 10

        :split if current == total - 10 || last == total - 10
      end

      def opinion_support(answer, result, previous)
        # An unused notebook is not a sign of difficulty. Look for the
        # same unresolved question after guidance on a different attempt.
        return unless previous && previous.submitted_answer != answer

        :speakers if result[:fields].any? { |id, value| value == "incorrect" && previous.field_verdicts[id] == "incorrect" }
      end

      def hint(answer, fields)
        page = @support.notebook_page
        return pilot_hint(fields) unless page
        return page.hint(fields, @support.study.errors_count, view: @support.view) if @support.worksheet?

        retrying = @support.study.errors_count > 1
        case @support.kind
        when :graphemes then page.hint(answer, fields, retrying: retrying, marked: @support.gestures.any?)
        when :bundles then page.hint(@support, answer)
        when :opinion then page.hint(answer, @support.view, @support.step.positive?)
        else page.hint(answer, fields, retrying: retrying)
        end
      end

      def transmission
        return pilot_transmission unless @support.notebook_page

        case @support.kind
        when :bundles then "Tu as trouvé le total ! Quand tu formes un paquet de dix, pense à le compter avec les autres paquets."
        when :opinion then "Bravo ! Un fait, c’est ce qu’on peut vérifier. Un avis, c’est ce que quelqu’un pense."
        else @support.notebook_page.transmission
        end
      end
    end
  end
end
