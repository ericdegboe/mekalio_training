# frozen_string_literal: true

module Meka
  # A legacy correction can mix the pupil's explanation with directions to the
  # marker. Project only the learner-facing text and retain the original record.
  class PupilCorrection
    MARKING_NOTE = /\A(?:accepter\b|vérifier la cohérence avec la réponse attendue\b|vérifier si la bande proposée suffit\b)/i

    def initialize(correction)
      @correction = correction
    end

    def display(demonstrated: false)
      explanation = learner_text(@correction.fetch(:explanation))
      view = { solution: learner_text(@correction.fetch(:answer)), explanation: explanation }
      if demonstrated
        steps = @correction.fetch(:steps).map { |line| learner_text(line) }.reject(&:empty?)
        # Some source sentences were split between a full stop and a closing
        # quote. Prefer the intact explanation to a dangling fragment.
        # A sign or a row of dots is a complete CI answer. Only discard
        # punctuation fragments, never the valid steps next to a symbol.
        fragments = steps.reject { |step| step.match?(/[[:alnum:]●○◉<>=≤≥≠]/) }
        if fragments.any?
          steps = explanation.present? ? [explanation] : steps - fragments
        end
        view[:steps] = steps.reject(&:empty?).uniq
      end
      view
    end

    private

    def learner_text(text)
      sentences = text.strip.split(/(?<=[.!?])\s+/)
      return text unless sentences.reject! { |sentence| MARKING_NOTE.match?(sentence) }
      sentences.join(" ")
    end
  end
end
