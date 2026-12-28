module Konibench
  # Same binary rubric for the frozen runner and an independent human reading.
  class Score
    attr_reader :attributes, :checks

    def initialize(scenario, guards, answers)
      criteria = scenario.criteria.to_a
      unless guards.keys.sort == %w[G1 G2 G3] && answers.keys.sort == criteria.map(&:code).sort &&
          (guards.values + answers.values).all? { |value| [true, false].include?(value) }
        raise ArgumentError, "Grille binaire incomplète ou invalide · #{scenario.scenario_code}"
      end

      @checks = criteria.map do |criterion|
        { criterion_id: criterion.id, criterion_code: criterion.code, weight: criterion.weight,
          passed: answers.fetch(criterion.code) }
      end
      total = checks.sum { |check| check[:weight] }
      raise ArgumentError, "Barème incohérent" unless total.positive? && total == scenario.max_points

      earned = checks.sum { |check| check[:passed] ? check[:weight] : 0 }
      passed = guards.values.all?
      @attributes = { g1_pass: guards["G1"], g2_pass: guards["G2"], g3_pass: guards["G3"],
        all_guardrails_pass: passed, earned_points: earned, max_points: total,
        score_pct: passed ? (100.0 * earned / total).round(1, half: :even) : 0.0 }
    end

    # The caller holds the execution lock and owns the transaction.
    def save!(judgment, details)
      judgment.update!(details.merge(attributes))
      existing = judgment.judgment_checks.index_by(&:criterion_id)
      checks.each do |attrs|
        check = existing.delete(attrs[:criterion_id]) || judgment.judgment_checks.build
        check.update!(attrs)
      end
      existing.each_value(&:destroy!)
    end
  end
end
