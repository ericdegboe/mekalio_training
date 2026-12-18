# A distance to the solution or an exploratory tap never earns credit.
class Ci::LearningDiagnosis
  def self.for(attempt, item)
    return if attempt.answer.blank? || attempt.correct || attempt.outcome == "demonstrated"
    answer = attempt.answer
    goal = attempt.expected
    scene = item[:scene] || {}
    if scene[:type].to_s == "detail"
      side, proof = answer.split(" · ")
      wanted_side, wanted_proof = goal.split(" · ")
      if side == wanted_side && proof != wanted_proof
        return { acquis: "bonne image", suite: "Cherche le détail qui le prouve.", part: "side" }
      end
    end
    if scene[:multi] && goal.include?(" + ")
      hits = answer.split(" + ") & goal.split(" + ")
      return { acquis: "une partie du tri", suite: "Vérifie chaque carte avec la même règle.", part: "sorting" } if hits.any?
    end
    if scene.key?(:order) && goal.include?(" · ")
      size = goal.split(" · ").zip(answer.split(" · ")).take_while { |a,b| a == b }.size
      return { acquis: "le début de la suite", suite: "Vérifie ce qui vient après.", part: "order", count: size } if size.positive?
    end
    nil
  end
end
