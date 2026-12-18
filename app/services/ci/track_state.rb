# Distances are always in units, regardless of the selected button size.
class Ci::TrackState
  def self.for(item, facts)
    operation = item[:prompt].to_s.match(/\A(\d+) ([+−]) (\d+) = \?\z/)
    return unless operation && facts[:marker] && item[:answer].to_s.match?(/\A\d+\z/)
    new(operation[1].to_i, item[:answer].to_i, facts[:marker], facts[:step])
  end

  def initialize(start, target, marker, step)
    @start, @target, @marker, @step = start, target, marker, step
    @delta = target - marker
  end

  def hint
    return "Le pion est arrivé. Lis le nombre sous le pion et écris-le." if @delta.zero?
    return "Le pion est allé trop loin. Reviens d’une case vers le départ." if overshot? && @step == 1
    return "Choisis « Pas de 1 » pour reculer case par case." if @step != 1 && @delta < 0
    return "Choisis « Pas de 1 » pour compter case par case." if @step != 1
    verb = @delta.negative? ? "Recule" : "Avance"
    "#{verb} d’une case depuis #{@marker}. Quel nombre vois-tu maintenant ?"
  end

  def project(data)
    data[:action_observee] = @delta.zero? ? "Pion arrivé à destination." : "Pion sur #{@marker}, pas de #{@step}."
    data[:methode_cle] = "Un déplacement à la fois."
    data[:objectif_immediat] = "Guide ce geste uniquement. #{hint}"
    data.delete(:reponses_precedentes) if @start != @marker
  end

  def overshot?
    (@target - @start) * @delta < 0
  end

  ONE_STEP = /\b(?:une?|1)(?: seul(?:e)?)? (?:case|pas)\b/i

  # A repeated submission is not a move. The same one-step instruction
  # remains valid if it explicitly starts at the current marker.
  def repeatable?(text)
    return false unless @step == 1 && !@delta.zero? && text.match?(ONE_STEP)
    direction = @delta.negative? ? /\brecule(?:r)?\b/i : /\bavance(?:r)?\b/i
    text.match?(direction) && text.match?(/\b(?:depuis|à partir de|pars de|sur) #{@marker}\b/i)
  end

  def issue(text)
    if @step == 1 && text.match?(ONE_STEP)
      destination = @marker + (@delta <=> 0)
      stops = text.scan(/\b(?:passer?|arriver?|tomber?|atterris|puis|ensuite) (?:à|sur) (\d+)\b/i).flatten
      return "Destination incorrecte pour un pas" if stops.any? { |n| n.to_i != destination }
    end
    return "Mauvais point de départ" if text.scan(/(?:pion (?:est |se trouve )?(?:déjà )?(?:posé )?sur|pose ton doigt sur|pars de|à partir de|depuis)\s*(\d+)/i).any? { |n,| n.to_i != @marker }
    return "Pas déjà effectués" if text.scan(/(?:recul|avanc|retir|enlèv)\p{L}*(?: (?:encore|de))?\s*(\d+)\s*(?:pas|cases?)/i).any? { |n,| n.to_i > @delta.abs }
    return "Pas déjà effectués" if @start != @marker && text.match?(/(?:deux|trois|\d+) pas de \d+|puis encore \d+ pas/i)
    return "Sens de la piste" if @delta.positive? && text.match?(/\brecul(?:e|er)\b|en arrière|revenir à/i)
    return "Pion arrivé" if @delta.zero? && text.match?(/avance|recule|fais.*pas/i)
  end
end
