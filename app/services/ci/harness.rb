# The adaptive path delegates ambiguous choices only. The catalogue remains
# authoritative for operands, media, disclosure and executable behaviour.
class Ci::Harness
  def self.adaptive?(campaign)
    campaign.nil? || [Ci::PilotReplay::CAMPAIGN, Ci::PilotV2::CAMPAIGN, Ci::TargetedReplay::CAMPAIGN, Ci::GemmaReplay::CAMPAIGN].include?(campaign)
  end

  attr_reader :recall

  def adaptive?
    @adaptive
  end

  def direct?
    adaptive? && @options.any? && !@ambiguous
  end

  def initialize(attempt, task, adaptive: self.class.adaptive?(attempt.campaign))
    @adaptive = adaptive
    @attempt, @task = attempt, task
    @child = attempt.child
    @memory = Ci::Memory.new(@child, attempt.subject, campaign: attempt.campaign, before: attempt.id)
    @prior = @child.attempts.where(subject: attempt.subject, campaign: attempt.campaign, item_code: attempt.item_code)
      .where("id < ?", attempt.id).order(id: :desc).limit(attempt.number - 1).reverse
    @tried = @prior.filter_map { |a| a.intervention.dig("selected", "name") if a.observations.any? }
    candidates = if !attempt.correct && %w[FREE PRAC].include?(attempt.kind)
      { "maths" => Ci::MathsTools, "lecture" => Ci::ReadingTools, "pensee" => Ci::CriticalThinkingTools }
        .fetch(attempt.subject).options(task)
    else
      []
    end
    if adaptive? && task[:item][:prompt].match?(/\A\d+ − \d+ = /) && candidates.any? { |o| o[:name] == "droite_numerique" }
      # The bundle counter opens at eight sticks, unrelated to the minuend.
      candidates = candidates.reject { |o| o[:name] == "fagots" }
    end
    if diagnosis == "chiffres_inverses"
      candidates = candidates.sort_by { |o| o[:name] == "tableau_du" ? 0 : 1 }
    end
    @options = @memory.rank(candidates, attempt.skill, @tried)
    @profile = @memory.summary(attempt.skill, @options.pluck(:name))
    return unless adaptive?
    @partial = Ci::LearningDiagnosis.for(attempt, task[:item])
    @recall = Ci::Recollection.new(attempt, task).find unless @partial || attempt.outcome == "demonstrated"
    @knowledge = Ci::KnowledgeGraph.for(task).merge(evidence: Ci::KnowledgeGraph.evidence(attempt))
    if candidates.any?
      decide(candidates)
      @profile = @memory.summary(attempt.skill, @options.pluck(:name))
    end
  end

  private

  def decide(candidates)
    @can_change = candidates.size > 1
    prior = @prior.last
    current = candidates.find { |o| o[:name] == @tried.last } if prior&.observations&.any?
    if @attempt.outcome == "demonstrated" && current.nil?
      @decision = "Démonstration depuis l’énoncé"
      @options = [candidates.first]
      return
    end
    if @partial && @attempt.activity["intent"] != "change" && current.nil?
      @decision = "Reconnaître la partie juste"
      @options = [candidates.first]
      return
    end
    if current && current[:data].as_json == prior.intervention.dig("selected", "data")
      reason = continuity(prior, candidates.size)
      if reason
        if @attempt.outcome == "demonstrated" && %w[permuter_vues montrer_fente_regle_unique serie_progressive petit_probleme petit_defi mots_position repere_mobile].include?(current[:name])
          @decision = "Retour à la question après un exemple différent"
          @options = [candidates.first]
          return
        end
        @carry = prior.id
        @track = Ci::GestureContext.new(prior, prior.observations.size - 1).retained_events unless @attempt.outcome == "demonstrated"
        @decision = reason
        @options = [current]
        return
      end
      @decision = @attempt.activity["intent"] == "change" ? "Autre méthode demandée" : "Blocage après accompagnement"
    end
    matching = @options.find { |option| option[:name] == @recall&.dig(:outil) }
    if matching && !@decision
      @options = [matching] + (@options - [matching])
      @decision = "Reprendre une méthode déjà utilisée avec succès"
      return
    end
    first = @options.first[:name]
    evidence = @profile.dig(first, :acquis)
    learned = evidence && %i[immediate transfer retention].any? { |k| evidence[k][0] >= 2 && evidence[k][0] == evidence[k][1] }
    if @options.one?
      @decision ||= "Un seul atelier possible"
    elsif learned
      @decision ||= "Méthode déjà réussie"
    elsif diagnosis == "chiffres_inverses" && first == "tableau_du"
      @decision ||= "Chiffres inversés"
    elsif !@decision && !%w[ecart_1 choix_repete].include?(diagnosis)
      @decision = "Première approche du parcours"
    else
      @ambiguous = true
      @decision ||= "Plusieurs approches possibles"
    end
  end

  def continuity(prior, count)
    return "Démonstration sur place" if @attempt.outcome == "demonstrated"
    return "Seul atelier disponible" if count == 1
    return if @attempt.activity["intent"] == "change"
    return "Indice sur place" if @attempt.answer.nil?
    actual = @prior.reverse.find(&:answer)&.answer
    if @attempt.subject == "maths" && [actual, @attempt.answer, @attempt.expected].all? { |n| n&.match?(/\A\d+\z/) } &&
        (@attempt.answer.to_i - @attempt.expected.to_i).abs < (actual.to_i - @attempt.expected.to_i).abs
      return "Réponse plus proche"
    end
    if actual && @attempt.subject != "maths"
      # Compare only explicit parts in a structured answer. An exploratory
      # tap or listening to a recording is never sufficient evidence.
      parts = @attempt.expected.split(" · ")
      if parts.length > 1
        matching = ->(answer) { parts.zip(answer.split(" · ")).count { |wanted, submitted| wanted == submitted } }
        return "Une partie de plus est juste" if matching.call(@attempt.answer) > matching.call(actual)
      end
    end
    fresh = prior.observations.drop(1)
    if fresh.any? && Ci::GestureContext.new(prior, fresh.size).verified_step&.dig(:statut_etape) == "JUSTE"
      return "Étape réussie"
    end
    return if prior.intervention["carry"] && !prior.intervention["progress"] && prior.intervention["decision"] != "Indice sur place"
    fresh.empty? ? "Inviter au premier geste" : "Expliquer autrement sur place"
  end

  public

  def last_support
    @prior.last&.intervention&.dig("selected") if @prior.last&.observations&.any?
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
      if !adaptive? && a.intervention["origin"] == "meka" && a.observations.any? && a.campaign != Ci::CombinedReplay::CAMPAIGN
        messages << { role: "assistant", content: "", tool_calls: [{ function: { name: selected["name"], arguments: {} } }] }
        messages << { role: "tool", tool_name: selected["name"], content: observation(a) }
      end
      messages << { role: "assistant", content: a.feedback }
    end
  end

  def context
    if adaptive? && @attempt.correct
      return @recall ? { souvenir: @recall.except(:source_id, :support_id) } : {}
    end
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
    if @options.empty?
      @attempt.update!(intervention: { origin: "text", recall: @recall, knowledge: @knowledge }.compact) if @recall || @knowledge
      return
    end
    @choice = nil if problem
    pick = @options.find { |o| o[:name] == @choice }
    # An abstention can still be followed by a grounded spoken turn after
    # Rails has mounted the highest-ranked approved workshop.
    pick ||= @options.first
    reveal = @attempt.outcome == "demonstrated"
    selected = pick&.merge(reveal: reveal)
    selected = selected.merge(answer: @attempt.expected) if selected && reveal
    if selected && reveal && adaptive?
      selected = selected.merge(plan: Ci::DemonstrationPlan.build(@task, @attempt))
    end
    record = { offered: @options.pluck(:name), tried: @tried, memory: @profile,
      session: @memory.session_summary, diagnosis: diagnosis, selected: selected,
      origin: @choice ? "meka" : (pick ? "rails" : "text"), rejection: problem }.compact
    if adaptive?
      record.merge!({ partial: @partial, knowledge: @knowledge, decision: @decision, progress: ["Étape réussie", "Réponse plus proche", "Une partie de plus est juste"].include?(@decision), carry: @carry, track: @track, recall: @recall,
        answers: @prior.filter_map(&:answer).last(3), vary: (@options.size > 1 || @can_change) }.compact)
    end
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
    return "Choisis uniquement le nom de l’atelier le plus adapté." if adaptive?
    if @attempt.campaign == Ci::CombinedReplay::CAMPAIGN
      return @attempt.outcome == "demonstrated" ? "Choisis un atelier et explique la solution exacte avec les étapes vérifiées." :
        "Choisis un atelier et guide le premier geste sans donner la réponse."
    end
    return "Choisis une seule fonction avec {} pour montrer les étapes. Attends son affichage pour expliquer la solution." if @attempt.outcome == "demonstrated"
    goal = @attempt.number == 1 ? "Donner un indice léger" : "Changer de représentation ou décomposer"
    "#{goal}. Choisis une seule fonction avec {} sans ajouter de paramètre. La première est recommandée. Attends son affichage pour parler."
  end
end
