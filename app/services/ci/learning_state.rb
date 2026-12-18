# One receipt, with a compact projection for the model. Identifiers, previous
# feedback, raw client data and the graph stay on the server.
class Ci::LearningState
  attr_reader :plan, :partial
  def initialize(attempt, item, gesture, position)
    @attempt, @item, @gesture, @position = attempt, item, gesture, position
    @record = attempt.intervention
    @tool = @record.fetch("selected")
    @plan = @tool["plan"]
    @partial = @record["partial"] if position.zero? && !plan
    @reading = Ci::ReadingState.new(item) if attempt.subject == "lecture"
    if @reading && !plan && !@reading.audio_only? && @tool["name"] == "frise_recit"
      @clips = @tool.dig("data", "clips").presence
      target = @clips&.index { |clip| Ci::LanguageCheck.includes_text?(clip, @attempt.expected) }
      @passage = target + 1 if target
    end
    @facts = plan ? {} : gesture.facts
    @track = Ci::TrackState.for(item, @facts)
    if attempt.subject == "pensee" && !plan
      submitted = attempt.answer if position.zero? && @record["carry"]
      @reasoning = Ci::ReasoningState.new(item, @tool, gesture, submitted: submitted)
    end
  end

  def messages(contract, question, cue, repair)
    data = contract.compact
    if plan
      data = data.slice(:statut, :reveler_solution, :solution, :mode_tour, :decoupage_verifie)
      data.merge!(etapes_verifiees: plan.fetch("steps"), objectif_immediat: "Explique ces étapes dans l’ordre et dis la solution. La démonstration est terminée.")
      question = @item[:prompt]
      cue = "Explique-moi avec les étapes affichées."
    else
      data.delete(:memoire) # used to select the workshop, not to describe it
      if @position.positive?
        data.delete(:reponses_precedentes)
        data.delete(:reponse_enfant)
        data.delete(:erreur_probable)
      end
      reasoning_hint = @reasoning&.hint
      if @clips
        story = @clips.each_with_index.map { |clip, i| "#{i + 1}. #{clip}" }.join(" ")
        question = "#{story} #{@item[:prompt]}"
        focus = @passage ? "le passage #{@passage}" : "le récit"
        data[:objectif_immediat] = "Invite à réécouter #{focus} et repose la question, sans citer le récit ni donner la réponse."
      end
      if @reading&.audio_only?
        question = @item[:prompt]
        data[:action_observee] = @reading.sound? ? @reading.prompt : "Mot à écouter."
        data[:methode_cle] = @tool["title"]
        data[:objectif_immediat] = @reading.hint if @reading.sound?
      end
      if @facts[:inside]
        question = "Trouver le total des mangues."
        data[:action_observee] = "Dans la boîte : #{@facts[:inside]}. En bas : #{@facts[:outside]}. Cases libres : #{@facts[:empty]}."
        if (rest = @gesture.verified_step&.dig(:reste_compte))
          data[:methode_cle] = "10 + #{rest} = ?"
          data.delete(:invariant_cle)
        else
          data[:methode_cle] = "Compléter dix puis réunir les deux groupes."
        end
        data[:objectif_immediat] = "Propose de toucher une mangue en bas." if @facts[:empty].positive? && !data[:sous_etape]
      elsif @track
        @track.project(data)
        question = "Guide mon pion."
      elsif @facts[:marker]
        data[:action_observee] = "Le pion est sur #{@facts[:marker]}. Un pas vaut #{@facts[:step]}."
      elsif reasoning_hint
        data[:objectif_immediat] = reasoning_hint
      end
      if !@reading && !reasoning_hint && @record["carry"] && @position.zero? && @record["track"].blank? && !partial && @facts.empty?
        data[:objectif_immediat] = "L’atelier vient de s’ouvrir. Invite à un premier geste concret sur cet écran, sans donner la réponse."
      end
      if partial
        data.delete(:reponses_precedentes)
        data[:action_observee] = "Image correcte. Preuve à chercher." if partial["part"] == "side"
        data[:methode_cle] = "Je choisis l’image, puis le détail." if partial["part"] == "side"
        data.merge!(statut: "PARTIEL", sous_etape: partial.slice("acquis", "suite"),
          objectif_immediat: "Confirme uniquement la partie juste, puis guide la suite. Aucun verdict global.")
      end
    end
    if repair
      data[:objectif_immediat] = plan ? "Redis exactement cette explication vérifiée : #{plan['summary']}" :
        "Dis en une phrase : #{fallback}"
    end
    messages = [{ role: "user", content: question }]
    if !repair && !plan && @position.positive? && @tool["name"] == "frise_recit"
      prior = @attempt.exchanges.where(status: "accepted").where("position < ?", @position).where.not(delivered_text: nil).order(id: :desc).first
      messages << { role: "assistant", content: prior.delivered_text } if prior
    end
    messages << { role: "user", content: "[APP: #{JSON.generate(Ci::AppContract.v12(data))}] #{cue}" }
    messages
  end

  def subtraction?
    @item[:prompt].match?(/\A\d+ [−-] \d+ = /)
  end

  def issue(text)
    problem = @reading&.issue(text, !!plan) || @track&.issue(text) || @reasoning&.issue(text)
    return problem if problem
    if @record["carry"] && @position.zero? && !plan && !@track&.repeatable?(text)
      previous = @attempt.child.attempts.find_by(id: @record["carry"])
      normalize = ->(s) { s.to_s.downcase.scan(/[[:alnum:]]+/).join(" ") }
      return "Conseil répété" if normalize.call(text) == normalize.call(previous&.feedback)
    end
    if @record["recall"] && @position.zero? && @attempt.subject == "maths"
      old = @record["recall"]["exercice"].scan(/\d+/)
      current = @item[:prompt].scan(/\d+/) + @facts.values.map(&:to_s) + %w[1 10]
      return "Nombres du souvenir" if ((old - current) & text.split("?").drop(1).join.scan(/\d+/)).any?
    end
    if @gesture.completed_frame? && text.match?(/pleine de [1-9] /i)
      return "La boîte pleine contient dix mangues"
    end
    if partial && partial["part"] == "side"
      side = @attempt.expected.split(" · ").first.split.last
      return "Autre image" if text.match?(/\b#{side == "droite" ? "gauche" : "droite"}\b/i)
      return "Image juste non reconnue" if text.match?(/agrandie|de la loupe|de la fleur|ce qui est écrit/i)
      explicit = text.match?(/(?:oui|bien|juste).{0,30}(?:panier|plat|image|chapeau) de #{side}/i) && text.match?(/détail|prouv/i)
      object = @item[:prompt][/\bquel(?:le)? (\p{L}+)/i, 1]
      named = text[/\bc[’']est bien (?:ce|cet|cette) (\p{L}+)[-‑ ]là\b/i, 1]
      confirmed = named && ["image", object].include?(named.downcase) && text.match?(/détail|prouv|justifi/i)
      return "Image juste non reconnue" unless confirmed || explicit || text.match?(/(?:bon|juste|correct|repéré|trouvé|choisi).{0,20}(?:image|côté|panier|place|objet|vue)|(?:image|côté|place|vue).{0,18}(?:bon|juste|correct)/i)
    end
    return "Sens de la soustraction" if subtraction? && text.match?(/\bavan[çc]\p{L}*/i)
    return "Boîte encore ouverte" if @facts[:empty].to_i.positive? && text.match?(/boîte (?:est )?(?:déjà )?(pleine|remplie)|plus de case vide/i)
    if @facts[:outside]
      return "Boîte déjà pleine" if @facts[:empty].zero? && text.match?(/cases? (?:libres?|vides?)|remplis la boîte/i)
      return "Comptage non observé" if @facts[:counted].to_i.zero? && !@gesture.verified_step&.key?(:reste_compte) && text.match?(/tu as (?:bien )?compté/i)
      text.scan(/(\d+) mangues? (?:en bas|hors de la boîte)/i).each do |n,|
        return "Quantité restante incorrecte" if n.to_i != @facts[:outside]
      end
    end
    text.scan(/(\d+)\s*([+−-])\s*(\d+)\s*=\s*(\d+)/).each do |a, op, b, result|
      return "Égalité fausse" unless (op == "+" ? a.to_i + b.to_i : a.to_i - b.to_i) == result.to_i
    end
    if plan
      return "Action inventée" if text.match?(/on a écrit|tu as écrit|tu as fini|on a fini le mot/i)
      return "Démonstration à terminer" if text.match?(/à toi|essaie|devine|touche |choisis |combien|à ton tour/i)
      if plan["family"] == "track"
        return "Passage par dix absent" unless text.match?(/\b(?:dix|10)\b/i) && text.include?(plan["points"].first.to_s)
      end
      return "Passage par dix absent" if plan["family"] == "box" && !text.match?(/\b(?:dix|10)\b/i)
    end
    nil
  end

  def fallback
    return plan.fetch("summary") if plan
    if partial&.dig("part") == "side"
      return "Garde la bonne image. Touche le petit dessin qui justifie ton choix." if @record["carry"] && @attempt.number > 2 && @attempt.number.odd?
      return "Tu as choisi la bonne image. #{partial['suite']}"
    end
    return "Tu as réussi #{partial['acquis']}. #{partial['suite']}" if partial
    return @reading.hint if @reading&.sound?
    return "Écoute encore, puis retrouve le mot." if @reading&.audio_only?
    return @track.hint if @track
    hint = @reasoning&.hint
    return hint if hint
    return "Réécoute le passage #{@passage}. #{@item[:prompt]}" if @passage
    return "Réécoute le récit. #{@item[:prompt]}" if @clips
    if @facts[:empty] == 0 && !@gesture.verified_step&.key?(:reponse) && !@gesture.verified_step&.key?(:reste_compte)
      return "La boîte est pleine. Touche une à une les mangues du bas pour les compter."
    end
    return "Touche une mangue du bas pour remplir une case libre." if @facts[:empty].to_i.positive?
    nil
  end

  def repairable?(reason)
    return false unless reason && fallback.present?
    return false if reason == "Conseil répété"
    return false if reason.match?(/Balisage|inadapté|interne|interdit|tronquée|Souvenir/)
    plan || partial || reason.match?(/Quantité|Passage|Sens de la|Boîte|Mot réservé|lettres attendues|emplacement/)
  end
end
