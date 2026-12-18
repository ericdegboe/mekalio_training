# The model selects a capability. Operands, media, disclosure and executable
# behaviour belong exclusively to Rails and the bundled renderers.
class Ci::Harness
  def initialize(attempt, task)
    @attempt, @task = attempt, task
    @child = attempt.child
    @memory = Ci::Memory.new(@child, attempt.subject, campaign: attempt.campaign, before: attempt.id)
    @prior = @child.attempts.where(subject: attempt.subject, campaign: attempt.campaign, item_code: attempt.item_code)
      .where("id < ?", attempt.id).order(id: :desc).limit(attempt.number - 1).reverse
    @tried = @prior.filter_map { |a| a.intervention.dig("selected", "name") if a.observations.any? }
    candidates = if !attempt.correct && %w[FREE PRAC].include?(attempt.kind)
      { "maths" => Ci::MathsTools, "lecture" => Ci::LectureTools, "pensee" => Ci::PenseeTools }
        .fetch(attempt.subject).options(task)
    else
      []
    end
    if diagnosis == "chiffres_inverses"
      candidates = candidates.sort_by { |o| o[:name] == "tableau_du" ? 0 : 1 }
    end
    @options = @memory.rank(candidates, attempt.skill, @tried)
    @profile = @memory.summary(attempt.skill, @options.pluck(:name))
  end

  def workshop_seen?
    @tried.any?
  end

  def tools
    @options.map do |option|
      info = option[:description]
      if %w[mots_position repere_mobile].include?(option[:name])
        places = Ci::GestureContext::POSITIONS.fetch(option.dig(:data, :layout))
        info = option[:name] == "mots_position" ? "Place le ballon #{places.first}." : "Touche une place pour le ballon. Choix possibles : #{places.join(', ')}."
      end
      { type: "function", function: { name: option[:name], description: "Aucun argument. #{info}",
        parameters: { type: "object", properties: {}, required: [], additionalProperties: false } } }
    end
  end

  def observation(prior)
    return if prior.nil? || prior.observations.empty?
    info = prior.intervention.dig("selected", "title")
    actions = prior.observations.drop(1)
    # Never send arbitrary gesture values, text, child or family identifiers.
    gestures = actions.last(5).map { |event| [event["action"], event["value"].is_a?(Integer) ? event["value"] : nil].compact.join(" ") }
    ["Atelier affiché « #{info} »", ("gestes : " + gestures.join(", ") if actions.any?)].compact.join(", ")
  end

  def history
    @prior.flat_map do |a|
      messages = [{ role: "user", content: a.answer || "Aide-moi." }]
      selected = a.intervention["selected"]
      if a.intervention["origin"] == "meka" && a.observations.any? && a.campaign != Ci::CombinedReplay::CAMPAIGN
        messages << { role: "assistant", content: "", tool_calls: [{ function: { name: selected["name"], arguments: {} } }] }
        messages << { role: "tool", tool_name: selected["name"], content: observation(a) }
      end
      messages << { role: "assistant", content: a.feedback }
    end
  end

  def context
    return {} if @attempt.correct && @attempt.number == 1
    { approches_autorisees: @options.pluck(:name), approches_deja_tentees: @tried.uniq,
      action_observee: observation(@prior.last), erreur_probable: diagnosis,
      memoire: { methodes: @profile, seance: @memory.session_summary },
      objectif_immediat: objective }.compact
  end

  def validate(calls)
    return if calls.nil? || calls == []
    return "Un seul outil autorisé" unless calls.is_a?(Array) && calls.size == 1 && calls.first.is_a?(Hash)
    fn = calls.first["function"]
    return "Outil non proposé" unless fn.is_a?(Hash) && @options.any? { |o| o[:name] == fn["name"] }
    return "Paramètres inattendus" unless fn["arguments"] == {}
    @choice = fn["name"]
    nil
  end

  def record!(problem = nil)
    return if @options.empty?
    @choice = nil if problem
    pick = @options.find { |o| o[:name] == @choice }
    # An abstention can still be followed by a grounded spoken turn after
    # Rails has mounted the highest-ranked approved workshop.
    pick ||= @options.first
    reveal = @attempt.outcome == "demonstrated"
    selected = pick&.merge(reveal: reveal)
    selected = selected.merge(answer: @attempt.expected) if selected && reveal
    record = { offered: @options.pluck(:name), tried: @tried, memory: @profile,
      session: @memory.session_summary, diagnosis: diagnosis, selected: selected,
      origin: @choice ? "meka" : (pick ? "rails" : "text"), rejection: problem }.compact
    @attempt.update!(intervention: record)
  end

  private

  def diagnosis
    answer = @attempt.answer
    return if @attempt.correct || answer.nil?
    return "choix_repete" if @prior.any? { |a| a.answer == answer }
    return unless answer.match?(/\A\d+\z/) && @attempt.expected.match?(/\A\d+\z/)
    return "ecart_1" if (answer.to_i - @attempt.expected.to_i).abs == 1
    return "chiffres_inverses" if answer.reverse == @attempt.expected
    "quantite_a_revoir"
  end

  def objective
    return if @options.empty?
    if @attempt.campaign == Ci::CombinedReplay::CAMPAIGN
      return @attempt.outcome == "demonstrated" ? "Choisis un atelier et explique la solution exacte avec les étapes vérifiées." :
        "Choisis un atelier et guide le premier geste sans donner la réponse."
    end
    return "Choisis une seule fonction avec {} pour montrer les étapes. Attends son affichage pour expliquer la solution." if @attempt.outcome == "demonstrated"
    goal = @attempt.number == 1 ? "Donner un indice léger" : "Changer de représentation ou décomposer"
    "#{goal}. Choisis une seule fonction avec {} sans ajouter de paramètre. La première est recommandée. Attends son affichage pour parler."
  end
end
