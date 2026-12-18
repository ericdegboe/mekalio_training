# frozen_string_literal: true

# Only a validated receipt from the browser starts this second turn. No
# client-supplied text is used, and the model cannot invoke a second tool.
class Ci::Speech < Ci::Tutor
  RECEIPT_LOCKS = Array.new(127) { Mutex.new }.freeze
  WAIT = 55.seconds

  def self.for_receipt(attempt, position)
    receipt = attempt.observations.fetch(position)
    return if receipt["silent"]
    if position.zero? && attempt.campaign == Ci::CombinedReplay::CAMPAIGN
      return attempt.exchanges.find_by!(stage: "choice").speech
    end
    RECEIPT_LOCKS[[attempt.id, position].hash % RECEIPT_LOCKS.size].synchronize do
      attempt.reload
      prior = attempt.exchanges.where(stage: %w[speech repair], position: position).order(id: :desc).first
      return prior.speech if prior&.delivered_text
      raise Ci::Answer::Stale if attempt.observations.size != position + 1 ||
        attempt.child.attempts.where(subject: attempt.subject, campaign: attempt.campaign).where("id > ?", attempt.id).exists?
      if prior
        # A process may have stopped after sending the request. Do not
        # silently overwrite the original request or generate a second one.
        raise Ci::Answer::Stale if prior.created_at > WAIT.ago
        if prior.status == "rejected"
          prior.update!(delivered_text: attempt.feedback)
        else
          prior.update!(status: "error", error: "Dialogue interrompu", delivered_text: attempt.feedback)
        end
        return prior.speech
      end
      new(attempt, position).call
    end
  rescue ActiveRecord::RecordNotUnique
    attempt.exchanges.where(stage: %w[speech repair], position: position).order(id: :desc).first!.speech || raise(Ci::Answer::Stale)
  end

  def initialize(attempt, position)
    unit = Ci::Catalog.units(attempt.subject).find { |u| u[:code] == attempt.unit }
    skill = unit&.dig(:skills)&.find { |s| s[:code] == attempt.skill }
    item = skill&.dig(:items)&.find { |i| i[:code] == attempt.item_code }
    raise Ci::Answer::Invalid unless item && attempt.intervention["selected"]
    super(attempt, unit: unit, skill: skill, item: item)
    @tool = attempt.intervention.fetch("selected")
    @position = position
    @gesture = Ci::GestureContext.new(attempt, position)
    @step = @gesture.verified_step if position.positive?
    @state = Ci::LearningState.new(attempt, item, @gesture, position) if Ci::Harness.adaptive?(attempt.campaign)
  end

  def call
    generate(repair: false)
  end

  private

  def generate(repair:)
    @repairing = repair
    request = JSON.generate(model: @model, stream: false, think: false, messages: dialogue,
      options: { temperature: 0, num_predict: 110 })
    log = @attempt.exchanges.create!(stage: repair ? "repair" : "speech", position: @position, model: @model,
      endpoint: ENDPOINT.to_s, status: "pending", request_body: request)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    begin
      response = repair ? Timeout.timeout(5) { transmit(request) } : transmit(request)
      log.update!(response_body: response.body, http_status: response.code.to_i, duration_ms: elapsed(started), status: "received")
      raise IOError, "HTTP #{response.code}" unless response.code.to_i == 200
      payload = JSON.parse(response.body)
      msg = payload.is_a?(Hash) && payload["message"]
      raise IOError, "Parole Ollama invalide" unless msg.is_a?(Hash) && msg["content"].is_a?(String)
      reply = msg["content"].strip
      rejection = if msg["tool_calls"].present?
        "Nouvel outil interdit pendant la parole"
      elsif payload["done_reason"] == "length"
        "Réponse tronquée"
      elsif reply.match?(/(?:<\|?|\b)(?:tool_call|function_call|approches_autorisees|action_observee|reveler_solution|objectif_immediat)\b/i)
        "Consigne interne"
      elsif @position.positive? && @step&.dig(:statut_etape) != "FAUX" && reply.match?(/ce n.est (?:encore )?pas|pas (?:encore|tout à fait|juste|bon)|essaie (?:encore|à nouveau)|tu t.es trompé|c.est faux|mauvaise réponse|ce n.est pas ça/i)
        "Verdict sur un geste exploratoire"
      elsif reply.match?(/(?:fais[- ]?le |fais[- ]?la |faire )?gliss(?:e|er)|déplace.+en gardant/i)
        "Atelier manipulable par touches"
      elsif @position.positive? && reply == @attempt.feedback
        "Répétition après geste"
      elsif @gesture.contradicts_side?(reply)
        "Côté contraire au geste observé"
      elsif @step&.key?(:reste_compte) && !asks_total?(reply, @step[:reste_compte])
        "Le comptage est terminé, seul le total reste à saisir"
      elsif @gesture.completed_frame? && reply.match?(/cases? vides?|manque|remplir|reste-t-il|restent/i)
        "La question porte sur les mangues ajoutées"
      elsif @position.positive? && reply.match?(/tu (?:as|viens de) (?:bien )?(?:nommé|dit|prononcé|prononcer|dire|nommer)\b/i)
        "Parole attribuée à un geste tactile"
      elsif @gesture.end_of_text? && reply.match?(/(?:ligne|phrase|texte) continue|mot (?:qui (?:vient |est )?(?:juste )?apr[eè]s|suivant|d.après)|(?:viens|vient) (?:juste )?après|avance (?:encore|d.un mot)|ligne suivante/i)
        "Le dernier mot est déjà atteint"
      else
        reject_reason(reply) || @state&.issue(reply)
      end
      if !repair && [Ci::PilotV2::CAMPAIGN, Ci::TargetedReplay::CAMPAIGN, Ci::GemmaReplay::CAMPAIGN].include?(@attempt.campaign) && @state&.repairable?(rejection)
        log.update!(status: "rejected", rejection: rejection)
        return generate(repair: true)
      end
      finish(log, rejection ? nil : reply, status: rejection ? "rejected" : "accepted", rejection: rejection)
    rescue JSON::ParserError, TypeError, IOError, Timeout::Error, SystemCallError, SocketError, Net::ProtocolError => e
      finish(log, nil, status: "error", error: "#{e.class} · #{e.message.truncate(300)}", duration_ms: elapsed(started))
    end
  end

  def asks_total?(text, rest)
    return false if text.match?(/rempli[rs]|compl[ée]te|manqu|reste-t-il|cases? vide|touche/i)
    return false unless text.match?(/total|en tout|ensemble|somme|ça fait|écris|combien font/i)
    text.downcase.scan(/\b(\d+|une?|deux|trois|quatre|cinq|six|sept|huit|neuf|dix)\b(?: mangues?)?(?: (?:du|en) (haut|bas)| dans la (boîte))?/) do |value, side, box|
      next if value.start_with?("un") && !side && !box
      n = value == "une" ? 1 : SMALL.index(value) || value.to_i
      return false unless [10, rest].include?(n)
      return false if side == "bas" && n != rest
      return false if (box || side == "haut") && n != 10
    end
    true
  end

  def finish(log, reply, **attrs)
    text = reply || @state&.fallback || if !@reveal && (rest = @gesture.verified_step&.dig(:reste_compte))
      "Il y a 10 mangues dans la boîte et #{rest} en bas. Écris le total."
    elsif @step&.dig(:statut_etape) == "FAUX"
      @step[:reponse] ? "Recompte seulement les mangues du bas." : "Reprends ce petit calcul, un pas à la fois."
    elsif @gesture.completed_frame?
      "La boîte est pleine. Combien de mangues as-tu ajoutées pour faire dix ?"
    elsif @tool["name"] == "montrer_fente_regle_unique" && !@reveal
      "Une machine cherche une étoile et l’autre du bleu. Regarde les deux signes."
    elsif @position.zero? || @reveal
      adapted_hint
    else
      "Regarde ce qui a changé. Que peux-tu essayer maintenant ?"
    end
    if !reply && @position.zero? && !@reveal && (memory = @attempt.intervention["recall"])
      text = "#{Ci::Recollection.question(memory)} #{text}"
    end
    log.transaction do
      log.update!(**attrs, delivered_text: text)
      # Do not replace the last answer if a new gesture has overtaken us.
      @attempt.with_lock do
        if @attempt.observations.length == @position + 1
          @attempt.update!(feedback: text, guidance: reply ? "meka" : "fallback")
        end
      end
    end
    log.speech
  end

  def dialogue
    observation = @gesture.description
    gesture = @position.positive?
    task = if @reveal
      "Explique en mots simples le raisonnement et donne la réponse exacte « #{@attempt.expected} »."
    else
      "Donne un seul indice concret. Ne dis pas la solution et ne valide pas la réponse."
    end
    goal = gesture ? "Décris le changement à l’écran, sans juger le geste. L’enfant a touché l’écran sans parler." : "Guide le premier geste sur cet atelier."
    goal += " Le dernier côté touché est à #{@gesture.side}." if @gesture.side
    if @attempt.subject == "lecture" && @item.dig(:scene, :counter)
      goal += " Laisse l’enfant compter seul, ne propose aucun nombre."
    end
    goal += " Observe uniquement les formes, couleurs et motifs." if @attempt.unit == "PC03"
    goal += " Propose de lever ou de replier un doigt sur la main affichée." if @tool["name"] == "doigts"
    goal = "Le doigt est arrivé à la fin du texte. Invite à relire la consigne." if @gesture.end_of_text?
    goal = "Demande combien de mangues ont été ajoutées depuis le début." if @gesture.completed_frame?
    goal = "Explique la question de départ avec les étapes vérifiées, sans faire manipuler." if @reveal
    goal += " Utilise la consigne exacte du petit jeu." if !@reveal && @tool["name"] == "mots_position"
    goal += " Reste sur les objets réels de la question initiale." if @reveal
    if (delta = Ci::LanguageCheck.step(@item[:prompt]))
      goal += " Pour cette suite, il faut #{delta.negative? ? 'reculer' : 'avancer'} de #{delta.abs} à chaque fois."
      if @tool["name"] == "tableau_du" && !@reveal
        goal += " Observe ce qui change entre les nombres voisins sans inventer de matériel."
      end
    end
    if @attempt.skill == "M11.3"
      removed, left = @item[:prompt].scan(/\d+/)
      goal += " On cherche le départ. Il reste #{left}. Ajoute les #{removed} retirés pour retrouver le départ."
    end
    if @attempt.skill == "M16.2"
      goal += " On cherche un nombre de pas de un, en passant par dix."
    end
    goal += " Garde le mot enregistré et ne cite aucun autre exemple." if @item[:prompt].match?(/son entendu|syllabe entendue/i)
    goal += " Le mot affiché est complet. Cherche son image sans ajouter de lettres." if @item[:prompt] == "Quelle image va avec ce mot ?"
    goal += " Dans « un ami », le mot ami se termine par i. Dans « une amie », amie se termine par e." if @reveal && @attempt.skill == "L10.1"
    if @step
      goal = @step[:suite]
      task = "Réagis seulement à cette sous-étape. Ne donne pas la réponse finale."
    end
    contract = {
      v: "1.1", mode_tour: @step ? "REPONSE_INTERMEDIAIRE" : "REPONSE_FINALE", niveau: "CI-CP1",
      statut: @step ? @step[:statut_etape] : "AIDE_DEMANDEE", competence: @skill[:title],
      tentative: @attempt.number, politique_tour: gesture ? "DECOMPOSITION_GUIDEE" : POLICIES.fetch((@attempt.activity["errors"].to_i - 1).clamp(0, 3)),
      sous_etape: @step,
      reveler_solution: !!@reveal, action_observee: observation, objectif_immediat: "#{goal} #{task}",
      methode_cle: @reveal ? @skill[:method] : @tool.fetch("description"), erreur_probable: (gesture ? nil : @attempt.intervention["diagnosis"])
    }
    if %w[L10.2 L11.1].include?(@attempt.skill)
      contract[:competence] = "Les lettres du mot #{@item.dig(:scene, :text)}"
    end
    if @step
      contract[:methode_cle] = @skill[:method]
      contract[:invariant_cle] = @skill[:principle]
      contract[:interdit_de_dire] = forbidden
      if (rest = @step[:reste_compte])
        contract[:competence] = "Additionner dix et les unités restantes"
        contract[:methode_cle] = "Calcul final : 10 + #{rest} = ?"
        contract[:invariant_cle] = "Les 10 mangues en haut et les #{rest} en bas comptent toutes."
      end
    end
    if !@reveal && @tool["name"] == "serie_progressive"
      contract[:methode_cle] = "Suis les opérations affichées, un calcul à la fois."
      contract[:invariant_cle] = "Le premier nombre ne change pas. Le deuxième augmente de un à chaque ligne."
      contract[:competence] = "Calculer par petits pas"
    end
    if @reveal
      if @attempt.subject == "lecture" && (complete = Ci::LanguageCheck.completed_text(@item))
        contract[:lecture_complete] = complete
        contract[:objectif_immediat] += " Lis exactement « #{complete} » en entier."
      end
      if @item.dig(:scene, :counter) == "syllabe"
        word = @item[:audio].scan(/\p{L}+/u).last.downcase
        beats = Ci::LectureTools::SYLLABLES[word]
        contract[:decoupage_verifie] = beats.join("-") if beats
      end
      contract[:solution] = @attempt.expected
      contract[:etapes_verifiees] = [@item[:hint], @item.fetch(:principle, @skill[:principle]), adapted_hint].compact
      if %w[L12.1 L12.2].include?(@attempt.skill)
        suffix = @item.dig(:scene, :text).partition("___").last
        position = suffix.empty? ? "Le groupe est en fin de mot." : "La lettre qui suit le groupe est « #{suffix.first} »."
        sound = { "ou" => "de roue", "au" => "o", "eu" => "de feu", "om" => "on", "on" => "on" }.fetch(@attempt.expected)
        contract[:etapes_verifiees] = ["Le groupe « #{@attempt.expected} » fait le son #{sound}.", position, complete]
        contract[:objectif_immediat] += " #{position} Lis le mot sans l'épeler ni le découper."
      end
      if @attempt.subject == "pensee"
        # The teaching aid may show a different example. Only the original
        # exercise scene supports the explanation of the final answer.
        contract[:scene_de_la_question] = @item[:scene]
        if @item.dig(:scene, :type) == "hidden"
          places = @item.dig(:scene, :cells).map { |c| { "🔒" => "fermée", "∅" => "ouverte et vide" }.fetch(c, "objet visible") }
          contract[:etapes_verifiees] = ["À gauche : #{places.first}. À droite : #{places.last}."]
        end
      end
    end
    question = [@item[:audio], @item[:prompt]].compact.uniq.join(" ")
    if @attempt.subject == "lecture" && @item.dig(:scene, :text).present?
      question += " Texte affiché : « #{@item.dig(:scene, :text).gsub('___', '…')} »."
    end
    question += " #{prediction}" if @attempt.unit == "PC07"
    if @attempt.subject == "maths" && (scene = Ci::LanguageCheck.math_scene(@item))
      question += " #{scene}"
    end
    if !@reveal && @attempt.unit == "PC03" && @tool.dig("data", "cards")
      question += " Cartes à comparer : #{Ci::LanguageCheck.describe(@tool.dig("data", "cards"))}."
    end
    if @attempt.skill == "PC03.2" && @attempt.expected == "🟥" && @reveal
      contract[:etapes_verifiees] = ["Le rond rouge satisfait les deux règles.", "Le carré bleu n’en satisfait aucune.", "Le carré rouge est rouge et n’est pas rond."]
      contract[:objectif_immediat] = "Explique pourquoi le carré rouge 🟥 vérifie une seule règle. Cite le symbole 🟥."
    end
    if @reveal && spatial_target
      question += " Le fruit à expliquer est #{spatial_target} (#{@attempt.expected})."
    end
    if !@reveal && %w[rythme motif_sonore repere_mobile permuter_vues petit_defi petit_probleme rythme_temoin mots_position separer_photo_et_bulles rejouer_film_3_temps surligner_point_arret].include?(@tool["name"])
      question = "C'est un petit jeu différent de la question initiale."
    end
    if !@reveal && Ci::LanguageCheck.picture_order?(@item)
      question = "J’ai entendu « #{@item[:audio]} ». Guide ma réécoute sans raconter l’histoire ou nommer les objets."
    end
    if !@reveal && @tool["name"] == "doigts"
      question = "Aide-moi à compter sur les doigts de l’écran. Chaque doigt se touche pour le lever ou le replier."
    end
    question = "J’ai fini de compter. Combien font 10 + #{rest} ?" if rest
    if Ci::Harness.adaptive?(@attempt.campaign)
      record = @attempt.intervention
      contract[:reponse_enfant] = @attempt.answer
      contract[:statut] = "FAUX" if !gesture && @attempt.correct == false && !@reveal
      if @attempt.subject == "lecture" && @tool.dig("data", "frame")
        contract[:objectif_immediat] += " Une étiquette posée est un essai. Invite à vérifier sa lecture sans la valider."
      end
      contract[:reponses_precedentes] = record["answers"] if record["answers"].present?
      contract[:aide_demandee] = @attempt.activity["intent"] if @attempt.answer.nil?
      contract[:memoire] = record.dig("memory", @tool["name"])
      if !gesture && !@reveal && record["carry"]
        contract[:politique_tour] = "DECOMPOSITION_GUIDEE"
        contract[:objectif_immediat] = "#{record['decision']}. Aide autrement à partir de son état actuel. #{task}"
        if @gesture.verified_step&.key?(:reste_compte)
          contract[:objectif_immediat] = @gesture.verified_step[:suite]
        end
      end
      if !gesture && !@reveal && record["recall"]
        contract[:souvenir] = record["recall"].except("source_id", "support_id", "outil", "acquis")
        contract[:objectif_immediat] += " Le souvenir rappelle seulement la méthode. Utilise les nombres et objets de la question actuelle."
      end
      if !@reveal && @tool["name"] == "montrer_fente_regle_unique"
        contract[:objectif_immediat] = "Aide à tester les deux critères, étoile puis fond bleu. Utilise uniquement l’exemple affiché."
        contract[:competence] = "Tester les étoiles et les cartes bleues"
        contract[:methode_cle] = "La première machine prend les étoiles, la seconde les cartes bleues."
        question = "Deux machines différentes. Une pour les étoiles et une pour les cartes bleues. Cartes disponibles : étoile sur bleu, étoile sur rouge, lune sur rouge."
      elsif !@reveal && @tool["name"] == "ecoute_lente"
        question = "Les boutons relisent uniquement « #{@tool.dig('data', 'speech')} ». Ne prétends pas que la réponse est prononcée."
      end
      if @reveal && (steps = subtraction_steps)
        contract[:etapes_verifiees] = steps
        contract[:objectif_immediat] = "Redis ces deux calculs exacts, dans l’ordre, avec le résultat."
      end
    end
    if !@reveal && @tool.dig("data", "mode") == "bridge" && !gesture && !@attempt.intervention["carry"]
      contract[:objectif_immediat] = "Invite à toucher une seule mangue orange du bas pour commencer à remplir la boîte."
    end
    if !@reveal && @tool["name"] == "permuter_vues"
      contract[:objectif_immediat] = "Propose de suivre le soleil en touchant le bouton Déplacer."
    end
    if !@reveal && (total = @gesture.verified_step&.dig(:reste_compte))
      contract[:objectif_immediat] = "Demande simplement combien font 10 et #{total} ensemble, sans dire le résultat."
      question = "Les dix mangues de la boîte et #{total == 1 ? 'la mangue en bas' : "les #{total} mangues en bas"} comptent toutes."
    end
    user = "Aide-moi avec cet atelier."
    messages = [{ role: "user", content: "#{question} #{user}" }]
    if !@state && @attempt.intervention["origin"] == "meka" && !@reveal && @attempt.campaign != Ci::CombinedReplay::CAMPAIGN
      messages << { role: "assistant", content: "", tool_calls: [{ function: { name: @tool.fetch("name"), arguments: {} } }] }
      messages << { role: "tool", tool_name: @tool.fetch("name"), content: observation }
    else
      messages.first[:content] += " L’application a affiché « #{@tool.fetch("title")} »." unless @reveal
    end
    # A previous instruction can describe a different side or an obsolete
    # count. The current observation already contains the accumulated moves.
    if !@state && gesture && !@gesture.side && @attempt.subject != "maths" && @tool["name"] != "montrer_fente_regle_unique"
      previous = @attempt.exchanges.where.not(delivered_text: nil).order(id: :desc).first
      messages << { role: "assistant", content: previous.delivered_text } if previous
    end
    cue = if contract[:souvenir]
      "Redis exactement « #{Ci::Recollection.question(contract[:souvenir])} » puis propose un seul geste ici. Aucun résultat."
    elsif gesture && !@step
      "Décris ce geste sans le juger. Une phrase courte."
    else
      "Parle-moi en une phrase courte."
    end
    return @state.messages(contract, question, cue, @repairing) if @state
    messages << { role: "user", content: "[APP: #{JSON.generate(contract.compact)}] #{observation} #{cue}" }
    messages
  end
end
