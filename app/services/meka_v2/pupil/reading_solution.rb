# frozen_string_literal: true

module MekaV2
  module Pupil
    # The worked example is the only place where private steps and the
    # correct responses are projected. Never borrow the reference's solution.
    class ReadingSolution
      attr_reader :answers

      def initialize(support)
        raise StudyFlow::Stale unless %w[demonstration summary].include?(support.study.phase)

        @page = support.notebook_page
        payload = support.task.exercise.payload
        correction = payload.fetch("correction")
        @answers = correction.fetch("controls").to_h { |control| control.values_at("field", "reference") }
        @source = @page.worked_steps(correction.fetch("steps")).map do |step|
          PrintedDirections.choice(step).gsub("J’écoute ensuite la devinette.", "Je relis ensuite la devinette.").squish
        end
        unless @source.size >= 2 && @source.all?(&:present?) && valid_answers? &&
            Grading.grade(payload, answers)[:status] == "juste"
          raise AdaptiveSupport::Unavailable
        end
      end

      def steps
        return [@source.first, @source.last, conclusion] if @source.size == 2
        return @source.in_groups(3, false).map { |group| group.join(" ") } if @source.size > 4

        [@source.first, @source[1...-1].join(" "), @source.last]
      end

      def values(field)
        Array(answers.fetch(field.fetch("id"))).map { |value| @page.choice_label(value, field) }
      end

      private

      def valid_answers?
        return false unless answers.keys.sort == @page.fields.pluck("id").sort

        @page.fields.all? do |field|
          value = answers.fetch(field["id"])
          valid = @page.multiple? ? value.is_a?(Array) && value.size == @page.count && value.uniq == value : value.is_a?(String)
          valid && (Array(value) - field.fetch("options")).empty?
        end
      end

      def conclusion
        labels = @page.fields.map { |field| values(field).map { |value| "« #{value} »" }.to_sentence(two_words_connector: " et ") }
        "Je retiens #{labels.join(' puis ')}."
      end
    end
  end
end
