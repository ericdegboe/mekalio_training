# frozen_string_literal: true

module MekaV2
  module Pupil
    # Four lines are sent as one public gesture, only on submission or a
    # change of support. No expression is executed or used to grade an answer.
    class CalculationDraft
      LABEL = "Écrire le calcul sur quatre lignes de 14 signes, vides si inutilisées"
      SIGNS = /\A[0-9 +−×÷=*\/-]*\z/
      ROWS = 4
      WIDTH = 14
      PARAMETERS = Array.new(ROWS) { |i| { "name" => "line_#{i + 1}", "type" => "string" } }.freeze
      Step = Data.define(:left, :operator, :right, :result) do
        def terms = [left, right].sort
      end
      attr_reader :lines

      def initialize(lines = Array.new(ROWS, ""))
        unless lines.is_a?(Array) && lines.length == ROWS && lines.all? { |line|
          line.is_a?(String) && line.length <= WIDTH && line.match?(self.class::SIGNS)
        }
          raise StudyFlow::Stale
        end
        @lines = lines.map { |line| line.tr("*/-", "×÷−") }
      end

      def empty? = lines.all?(&:blank?)

      def observations
        lines.filter_map.with_index { |line, i| "Brouillon · ligne #{i + 1} · #{line}" if line.present? }
      end

      def hint(numbers, submitted, hints: {})
        steps = operations
        last = steps&.last
        return "Montre-moi comment tu as commencé ton calcul." unless last
        return "Peut-on diviser par zéro ?" if last.operator == "÷" && last.right.zero?
        if last.result && last.result != submitted
          return "Ton calcul et ta réponse donnent deux nombres différents. Lequel voulais-tu écrire ?"
        end
        return chain_hint(steps, numbers) if steps.many?

        addition_hint(last, numbers, hints)
      end

      private

      def chain_hint(steps, numbers)
        fallback = "Relis tes calculs. Quelle ligne veux-tu vérifier ?"
        return fallback unless steps.all? { |step| step.operator == "+" }

        linked = linked_addition?(steps, numbers)
        return fallback unless linked || split_addition?(steps, numbers)

        index = steps.index { |step| step.result && step.left + step.right != step.result }
        return fallback unless index

        step = steps[index]
        lead = linked && index.positive? ? "Tu as bien ajouté #{steps[index - 1].right}. " : ""
        "#{lead}Peux-tu vérifier #{step.left} + #{step.right} ?"
      end

      def linked_addition?(steps, numbers)
        steps.each_cons(2).all? { |first, second| first.result == second.left } &&
          [steps.first.left, steps.sum(&:right)].sort == numbers.sort
      end

      def addition_hint(last, numbers, hints)
        return "Comment as-tu décomposé les nombres de l’histoire ?" unless last.terms == numbers.sort
        return hints.fetch(:wrong_operator, "Relis le problème. La quantité augmente ou diminue ?") unless last.operator == "+"
        return "Combien obtiens-tu en réunissant les unités ?" unless last.result

        difference = last.result - numbers.sum
        if difference == -10 && numbers.sum { |number| number % 10 } >= 10
          return hints.fetch(:missing_ten, "As-tu compté la nouvelle dizaine ?")
        end
        return "Recompte les dizaines. Combien en trouves-tu en tout ?" if (difference % 10).zero?

        "Regarde les chiffres des unités. Combien font-ils ensemble ?"
      end

      def split_addition?(steps, numbers)
        return false unless steps.size == 3

        first, second, total = steps
        return false unless first.result && second.result && total.terms == [first.result, second.result].sort

        tens = numbers.map { |number| number / 10 * 10 }.sort
        ones = numbers.map { |number| number % 10 }.sort
        [first.terms, second.terms].sort == [tens, ones].sort
      end

      # Consume entire lines. An unfinished or unrecognized mark must never
      # be interpreted as a claim about an unrelated line.
      def operations
        rows = lines.map { |line| line.delete(" ") }.reject(&:empty?)
        steps = []
        until rows.empty?
          line = rows.shift
          if line.match?(/\A\d+\z/) && rows.first&.match?(/\A[+−×÷]\d+=?\z/)
            line += rows.shift
            rows.shift if rows.first&.match?(/\A(?:=|−{2,})\z/)
          end
          match = /\A(\d+)([+−×÷])(\d+)(?:=(\d+)?)?\z/.match(line)
          return unless match

          result = match[4]
          result ||= rows.shift.delete_prefix("=") if rows.first&.match?(/\A=?\d+\z/)
          steps << Step.new(match[1].to_i, match[2], match[3].to_i, result&.to_i)
        end
        steps
      end
    end
  end
end
