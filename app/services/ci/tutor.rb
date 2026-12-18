require "net/http"

# The transport accepts only the fixed local endpoint. Store the exact wire bodies
# separately from any parsing, policy checks and the final child-facing text.
class Ci::Tutor
  ENDPOINT = URI("http://127.0.0.1:11434/api/chat").freeze
  MODEL = "meka-primary2-3:latest"
  POLICIES = %w[INDICE_LEGER CHANGER_REPRESENTATION DECOMPOSITION_GUIDEE DEBLOCAGE_PAS_A_PAS].freeze
  SMALL = %w[zéro un deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize].freeze

  def initialize(attempt, task)
    @attempt, @task = attempt, task
    @model = if attempt.campaign == Ci::GemmaReplay::CAMPAIGN || (Rails.env.development? && attempt.campaign.nil?)
      Ci::GemmaReplay::MODEL
    else
      MODEL
    end
    @item, @skill = task.values_at(:item, :skill)
    @reveal = attempt.correct || attempt.outcome == "demonstrated"
  end

  # Coalesce identical, simultaneous first-time successes within one household.
  # Only the source exchange id is cached. Hints/errors and histories always run live.
  RECENT = ActiveSupport::Cache::MemoryStore.new(size: 1.megabyte, expires_in: 15.seconds)
  LOCKS = Array.new(64) { Mutex.new }.freeze

  def call
    @harness = build_harness
    if @harness.direct?
      @harness.record!
      return @attempt.update!(guidance: "app", feedback: adapted_hint)
    end
    request = { model: @model, stream: false, think: false, options: { temperature: 0, num_predict: 180 },
      messages: messages }
    @combined = @attempt.campaign == Ci::CombinedReplay::CAMPAIGN && @harness.tools.any?
    if @combined
      if @reveal
        completed = Ci::LanguageCheck.completed_text(@item) if @attempt.subject == "lecture"
        demonstration = completed || @attempt.expected
      end
      Ci::CombinedReply.request!(request, @harness.tools, demonstration: demonstration)
    elsif @harness.adaptive? && @harness.tools.any?
      @enum = true
      names = @harness.tools.map { |t| t.dig(:function, :name) }
      request[:format] = { type: "object", required: ["outil"], additionalProperties: false,
        properties: { outil: { type: "string", enum: names } } }
      request[:messages].last[:content] += " Choisis uniquement outil en JSON. " +
        @harness.tools.map { |t| t[:function].values_at(:name, :description).join(" · ") }.join(" / ")
    elsif @harness.tools.any?
      request[:tools] = @harness.tools
    end
    body = JSON.generate(request)
    return infer(body) unless @attempt.correct && @attempt.number == 1 && !@harness.recall

    fingerprint = Digest::SHA256.hexdigest("#{@attempt.child.family_id}/#{body}")
    LOCKS[fingerprint.hex % LOCKS.length].synchronize do
      source = RECENT.read(fingerprint)
      exchange = Ci::Exchange.find_by(id: source, status: "accepted") if source
      if exchange && exchange.request_body == body && exchange.attempt.child.family_id == @attempt.child.family_id
        @attempt.update!(guidance: "shared", feedback: exchange.attempt.feedback,
          activity: @attempt.activity.merge("exchange_id" => exchange.id))
      else
        result = infer(body)
        RECENT.write(fingerprint, result.id) if result.status == "accepted"
      end
    end
  end

  private

  def build_harness
    Ci::Harness.new(@attempt, @task)
  end

  def infer(body)
    exchange = @attempt.exchanges.create!(model: @model, endpoint: ENDPOINT.to_s, request_body: body, status: "pending")
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    begin
      response = transmit(body)
      exchange.update!(response_body: response.body, http_status: response.code.to_i, duration_ms: elapsed(start), status: "received")
      raise IOError, "HTTP #{response.code}" unless response.code.to_i == 200
      payload = JSON.parse(response.body)
      message = payload.is_a?(Hash) && payload["message"]
      raise IOError, "Réponse Ollama invalide" unless message.is_a?(Hash)
      bundle = Ci::CombinedReply.new(message) if @combined
      @joint_tool = bundle&.call&.dig(0, "function", "name")
      reply = bundle ? bundle.text : message["content"].to_s.strip
      calls = bundle ? bundle.call : message["tool_calls"]
      rejection = payload["done_reason"] == "length" ? "Réponse tronquée" : bundle&.problem
      if @enum
        parsed = begin
          JSON.parse(reply)
        rescue JSON::ParserError
          nil
        end
        rejection ||= "Choix hors format" unless parsed.is_a?(Hash) && parsed.keys == ["outil"] && calls.blank?
        calls = [{ "function" => { "name" => parsed["outil"], "arguments" => {} } }] unless rejection
        reply = ""
      end
      rejection ||= @harness.validate(calls)
      # A native function call can be silent. The first spoken turn follows
      # the browser receipt. Combined replies must supply both fields here.
      rejection ||= reject_reason(reply) unless calls.present? && reply.empty?
      @harness.record!(rejection)
      exchange.update!(status: rejection ? "rejected" : "accepted", rejection: rejection)
      if rejection
        @attempt.update!(guidance: "fallback", feedback: adapted_hint)
      else
        @attempt.update!(guidance: reply.empty? ? "app" : "meka", feedback: reply.presence || adapted_hint)
      end
    rescue JSON::ParserError, TypeError, NoMethodError, IOError, Timeout::Error, SystemCallError, SocketError, Net::ProtocolError => e
      @harness.record!("Appel indisponible")
      exchange.update!(status: "error", error: "#{e.class} · #{e.message.truncate(300)}", duration_ms: elapsed(start))
      @attempt.update!(guidance: "fallback", feedback: adapted_hint)
    end
    exchange.update!(delivered_text: @attempt.feedback) if @combined
    exchange
  end

  # A tool-only response needs a sentence for the child. The original hint
  # may refer to an entirely different support (e.g. a box vs a number line).
  def adapted_hint
    selected = @attempt.intervention["selected"]
    return @attempt.feedback unless selected
    if selected["reveal"]
      return selected.dig("plan", "summary") if selected["plan"]
      if @attempt.skill == "PC03.2" && @attempt.expected == "🟥"
        return "Le carré rouge est rouge, mais il n’est pas rond. Il vérifie une seule règle."
      end
      if @attempt.subject == "lecture" && (complete = Ci::LanguageCheck.completed_text(@item))
        return "On complète avec « #{@attempt.expected} ». Lis avec moi « #{complete.delete_suffix('.')} »."
      end
      return subtraction_steps.join(". ") + "." if subtraction_steps
      if mango_box?
        a, b = @item[:scene].values_at(:a, :b)
        return "On prend #{10 - a} pour aller de #{a} à 10. Il reste #{a + b - 10}. Donc 10 + #{a + b - 10} = #{@attempt.expected}."
      end
      return @attempt.feedback
    end
    case selected["name"]
    when "serie_progressive" then "Regarde ce qui change d’une ligne à l’autre. Puis reviens à ton calcul."
    when "droite_numerique"
      if @item[:prompt].match?(/\A\d+ [−+] \d+ = \?\z/)
        @item[:prompt].include?("−") ? "Pars du premier nombre et fais des pas en arrière." : "Pars du premier nombre et fais des pas en avant."
      else
        "Suis la piste dans un sens, puis dans l’autre."
      end
    when "boite_dix", "boite_cinq"
      mango_box? ? "Fais d’abord un groupe de dix. Combien de mangues restent dehors ?" : "Place un objet par case. Regarde les cases occupées et les cases vides."
    when "doigts" then "Lève les doigts un à un. Tu peux aussi les replier."
    when "tableau_du", "fagots" then "Regarde les dizaines et les unités séparément."
    when "deux_paniers" then "Déplace les fruits entre les deux paniers. Le total change-t-il ?"
    when "permuter_vues" then "Touche « Déplacer » et suis le soleil des yeux."
    when "montrer_fente_regle_unique" then "Essaie une carte. La première machine cherche une étoile, la seconde une carte bleue."
    when "ecoute_lente" then "Réécoute doucement. Quel détail as-tu remarqué ?"
    else
      return selected["description"] if @attempt.intervention["carry"]
      @attempt.number > 1 ? "Essayons autrement. Utilise ce nouvel atelier, puis reprends la question." : @attempt.feedback
    end
  end

  def transmit(body)
    http = Net::HTTP.new(ENDPOINT.host, ENDPOINT.port, nil)
    http.open_timeout = 2
    http.read_timeout = @repairing ? 4 : 35
    http.write_timeout = 5
    http.max_retries = 0
    http.post(ENDPOINT.path, body, "Content-Type" => "application/json")
  end

  def elapsed(start)
    ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - start) * 1000).round
  end

  def number_word(n)
    return SMALL[n] if n < 17
    return "dix-#{SMALL[n - 10]}" if n < 20
    return "cent" if n == 100
    base = n >= 80 ? 80 : [n / 10 * 10, 60].min
    word = {20 => "vingt", 30 => "trente", 40 => "quarante", 50 => "cinquante", 60 => "soixante", 80 => "quatre-vingt"}.fetch(base)
    rest = n - base
    return n == 80 ? "quatre-vingts" : word if rest.zero?
    word + (base < 80 && [1, 11].include?(rest) ? "-et-" : "-") + number_word(rest)
  end

  def forbidden
    expected = @attempt.expected
    words = [expected]
    words << number_word(expected.to_i) if expected.match?(/\A\d+\z/) && expected.to_i <= 100
    words
  end

  def context
    a, b = @item.fetch(:scene, {}).values_at(:a, :b)
    bridge = mango_box?
    steps = bridge ? ["#{a} + #{10 - a} = 10", "#{b} = #{10 - a} + #{a+b-10}", "10 + #{a+b-10} = #{a+b}"] :
      [@item[:hint], @item.fetch(:principle, @skill[:principle])]
    status = @attempt.answer.nil? ? "AIDE_DEMANDEE" : (@attempt.correct ? "JUSTE" : "FAUX")
    policy = POLICIES.fetch([@task[:errors], 3].min)
    policy = "RASSURER_ET_RELANCER" if @attempt.answer.nil?
    policy = "VALIDER_ET_TRANSMETTRE" if @attempt.correct
    approaches = bridge ? %w[boite_de_10 decomposer compter] : %w[observer comparer verifier]
    objective = if bridge && @attempt.number == 1
      "Demander combien de mangues il faut ajouter à #{a} pour compléter la boîte de dix."
    elsif bridge
      "Inviter à toucher les mangues du bas pour remplir la boîte de dix."
    else
      "Guider un seul geste pour réessayer la consigne"
    end
    data = { v: "1.1", mode_tour: "REPONSE_FINALE", statut: status, niveau: "CI-CP1",
      competence: "#{@attempt.skill} #{@skill[:title]}", solution: @attempt.expected, etapes_verifiees: steps,
      methode_cle: @skill[:method], invariant_cle: @item.fetch(:principle, @skill[:principle]), tentative: @attempt.number,
      politique_tour: policy, reveler_solution: !!@reveal,
      niveau_transmission: @attempt.correct ? "METHODE_ET_INVARIANT" : nil, sous_etape: nil, erreur_probable: nil,
      approches_autorisees: approaches, approches_deja_tentees: [],
      objectif_immediat: @reveal ? nil : objective,
      interdit_de_dire: @reveal ? [] : forbidden, action_observee: nil, eleve: nil }.merge(@harness.context)
    @harness.adaptive? ? Ci::AppContract.v12(data) : data
  end

  def mango_box?
    @attempt.unit == "M15" && @item[:ui] == "number" && @item.dig(:scene, :a).is_a?(Integer)
  end

  def spatial_target
    scene = @item[:scene]
    return unless scene && scene[:type].to_s == "space" && scene[:layout].to_s != "between"
    index = scene[:labels].index(@attempt.expected)
    scene[:props].fetch(index) if index
  end

  def prediction
    scene = @item[:scene] || {}
    return unless scene[:type].to_s == "track"
    markers = scene.fetch(:markers)
    flag = scene[:flag]
    if flag.nil?
      event = Array(@attempt.gestures["gestes"]).reverse.find { |g| g.is_a?(Hash) && g["action"] == "prévision" }
      flag = markers.index(event["value"]) if event
    end
    fact = "Le drapeau représente une prévision du point d’arrêt."
    fact += " Le drapeau est sur #{markers.fetch(flag)}." if flag
    if @reveal
      fact += scene[:stop] ? " L’arrêt a été observé sur #{markers.fetch(scene[:stop])}." : " L’arrêt n’est pas visible."
    end
    fact
  end

  def messages
    question = [@item[:audio], @item[:prompt]].compact.uniq.join(" ")
    if @attempt.correct && @harness.adaptive?
      support = @harness.last_support
      idea = @item.fetch(:principle, @skill[:principle])
      if mango_box?
        idea = support&.dig("name") == "droite_numerique" ? "Sur la piste, on avance à partir du premier nombre." : "On complète dix puis on ajoute le reste."
        @attempt.feedback = "Bravo ! #{idea}"
      end
      if @attempt.skill == "PC03.2" && @attempt.expected == "🟥"
        idea = "Le carré rouge est rouge et il n’est pas rond. Il vérifie une seule règle."
        @attempt.feedback = "Bravo ! #{idea}"
        question = "Explique en une phrase pourquoi le carré rouge vérifie une seule règle."
      elsif %w[L12.1 L12.2].include?(@attempt.skill)
        complete = Ci::LanguageCheck.completed_text(@item)
        idea = "Dans « #{complete} », on écrit « #{@attempt.answer} »."
        @attempt.feedback = "Bravo ! #{idea}"
        question = "#{idea} Relis simplement le mot complet."
      elsif @attempt.subject == "lecture" && @item.dig(:scene, :text)
        question += " Texte lu « #{@item.dig(:scene, :text)} »."
      end
      memory = @harness.recall&.except(:source_id, :support_id, :outil, :acquis)
      goal = memory ? "Dis « Comme pour #{memory[:exercice]} » puis rappelle le lien indiqué." : "Rappelle juste l’idée clé sans inventer de souvenir."
      @attempt.feedback = "Bravo ! Comme pour #{memory[:exercice]}, #{memory[:lien].sub(/\A./, &:downcase)}" if memory
      facts = { statut: "JUSTE", reponse_enfant: @attempt.answer, invariant_cle: memory&.dig(:lien) || idea,
        atelier: support&.dig("title"), souvenir: memory }.compact
      return [{ role: "user", content: "[APP: #{JSON.generate(Ci::AppContract.v12(facts))}] #{question} Je réponds #{@attempt.answer}. Félicite-moi en une phrase de 15 mots. #{goal}" }]
    end
    if mango_box?
      question += " J’ai #{@item.dig(:scene, :a)} mangues dans la boîte de dix et #{@item.dig(:scene, :b)} mangues en dessous."
    elsif @item[:scene].present?
      question += " #{JSON.generate(@item[:scene])}"
    end
    cards = Ci::LanguageCheck.cards(@item) if @attempt.unit == "PC03"
    question += " Cartes à comparer : #{Ci::LanguageCheck.describe(cards)}." if cards.present?
    question += " #{prediction}" if @attempt.unit == "PC07"
    if @attempt.correct && @attempt.number > 1
      question += " Félicite en une phrase courte sur la question initiale uniquement."
      question += " Le fruit choisi est #{spatial_target}." if spatial_target
      # Once the child solves the task, prior toy examples can refer to
      # different objects. Keep the factual question for the final praise.
      if @harness.workshop_seen?
        return [{ role: "user", content: "[APP: #{JSON.generate(context.except(:action_observee, :memoire, :approches_deja_tentees).compact)}] #{question} Je choisis #{@attempt.answer}." }]
      end
    end
    question += " #{@attempt.answer ? "Je choisis #{@attempt.answer}." : "Aide-moi."}"
    @harness.history + [{ role: "user", content: "[APP: #{JSON.generate(context)}] #{question}" }]
  end

  def subtraction_steps
    match = @item[:prompt].match(/\A(\d+) − (\d+) = \?\z/)
    return unless match && @attempt.unit == "M16"
    a, b = match.captures.map(&:to_i)
    return unless a > 10 && a - b < 10
    ["#{a} − #{a - 10} = 10", "10 − #{b - a + 10} = #{a - b}"]
  end

  def disclosed?(text, word)
    escaped = word.split("-").map { |w| Regexp.escape(w) }.join("[ -]")
    pattern = /(?<![[:alnum:]])#{escaped}(?![[:alnum:]])/i
    return false unless text.match?(pattern)
    return true if text.match?(/(?:«\s*|["“]|choisis |écris |réponds |réponse (?:est |c.est )?|solution est |complète avec |ça fait |il y en a |résultat est |[=]\s*)#{pattern}/i)
    line = text.dup
    if word == "un" && @attempt.expected == "1"
      line.gsub!(/\bun (?:doigt|jeton|pas|mot|fruit|objet|bâton|point|pion|groupe|paquet|peu|autre|à un)\b/i, "")
    elsif @attempt.subject == "lecture" && %w[et le la l on a tu va].include?(word.downcase)
      line.gsub!(/#{pattern}(?=[’']?\s*\p{L})/i, "")
    end
    known = { "doigts" => "deux mains", "duos" => "quatre animaux et quatre cases",
      "boite_dix" => "boîte de dix", "fagots" => "8 bâtons" }[@tool&.dig("name")]
    line.gsub!(/#{Regexp.escape(known)}/i, "") if known
    line.gsub!(/#{Regexp.escape(@item[:prompt].sub(/[.?]\z/, ""))}/i, "") if @item[:prompt].length > word.length + 3
    line.match?(pattern)
  end

  def named_card?(text)
    return false unless @state&.plan&.dig("family") == "rules"
    description = { "🟥" => /carré rouge/i, "🟦🥁" => /tambour.{0,30}carrée?/i,
      "🥣☀️" => /bol.{0,24}soleil.{0,20}(?:sans|aucune) fleur/i,
      "🟨•" => /carré.{0,24}point/i, "🟦☀️" => /carré.{0,24}soleil/i }[@attempt.expected]
    description && !text.match?(/écarte (?:le carré rouge|le bol|le tambour)|[?]/i) && text.match?(description)
  end

  def reject_reason(text)
    if text.match?(/cailloux?/i) && [@item[:audio], @item[:prompt], @item.dig(:scene, :icon)].join(" ").exclude?("caillou")
      return "Cailloux absents de la scène"
    end
    if @item[:prompt].to_s.match?(/\A\d+ [−-] \d+ = /) && text.match?(/\bavan[çc]\p{L}*/i)
      return "Sens de la soustraction"
    end
    if text.match?(/tu (?:te souviens|te rappelles|avais déjà|as déjà réussi)|la dernière fois|comme (?:hier|l.autre fois)/i) && !(@attempt.intervention["recall"] || @harness&.recall)
      return "Souvenir non vérifié"
    end
    return "Balisage ou consigne technique" if text.match?(/\b(?:politique_tour|reveler_solution|reponse_enfant|approches_autorisees|objectif_immediat)\b/i)
    if (memory = @attempt.intervention["recall"] || @harness&.recall&.stringify_keys) && (@attempt.correct || @position == 0)
      title = memory.fetch("exercice").sub(/\A(?:le|les) /, "")
      return "Rappel imprécis" unless Ci::LanguageCheck.includes_text?(text, title)
      if !@reveal && mango_box? && memory["outil"] == "droite_numerique"
        jump = @item.dig(:scene, :b)
        return "Pas de l’ancien calcul" if text.scan(/(?:avance|fais) (?:de )?(\d+) pas/i).any? { |n,| n.to_i != jump }
      end
    end
    return "Accord au singulier" if text.match?(/\b(?:les|des|ces) (?:1|une?) mangues?\b/i)
    return "Félicitation trop longue" if @attempt.correct && Ci::Harness.adaptive?(@attempt.campaign) && text.split.size > 32
    if subtraction_steps && text.match?(/(?:enlève|retire|recule de|moins|−)\s*(?:10|dix).{0,45}(?:enlève|retire|recule|moins|−)/i)
      return "Après avoir trop retiré, il faut ajouter"
    end
    return "Longueur" unless text.length.between?(5, 320)
    return "Balisage ou consigne technique" if text.match?(/[\[\]{}*_]|<[\/!?[:alpha:]]|https?:|@|(?:^\s*|[,;|]\s*|["'])(?:solution|invariant)["']?\s*[:=]|^\s*(assistant|user|system)\b/i)
    if @reveal && @item.dig(:scene, :type) == "tiles" && @item[:prompt].include?("une seule") &&
        text.match?(/(?:donc|alors).{0,12}machine (?:prend|accepte) les /i)
      return "La carte teste une règle sans la prouver"
    end
    language = Ci::LanguageCheck.check(text, @attempt.subject, @item, @tool, recall: memory)
    return language if language
    if @attempt.skill == "PC03.2" && @attempt.expected == "🟥" && @reveal &&
        (!text.match?(/rouge/i) || !text.match?(/(?:pas|ni|sans) (?:un )?rond|une seule règle/i) || text.match?(/aucune carte/i))
      return "La distinction entre les deux règles manque"
    end
    if @attempt.subject == "maths"
      issue = Ci::PlaceValueCheck.check(text)
      return issue if issue
      if @attempt.skill == "M16.2" && text.match?(/paquets? de dix (?:il |qui )?manqu|doigts?|combien de paquets?/i)
        return "L’écart est compté en pas d’une unité"
      end
      if @attempt.skill == "M11.3" && text.match?(/(?:demande|cherche|trouve).{0,35}(?:qu.on enlève|qu.on a (?:enlevé|retiré)|combien (?:on enlève|il faut enlever))|puis (?:enlève|retire|recule)/i)
        return "Le nombre de départ est inconnu"
      end
      issue = Ci::LanguageCheck.final_math_issue(text, @item) if @reveal
      return issue if issue
    end
    if !@reveal && @attempt.subject == "lecture" && text.match?(/étiquette.{0,45}bien placée|garde (?:ton|cette) étiquette/i)
      return "Validation prématurée de l’étiquette"
    end
    if @attempt.correct && %w[L12.1 L12.2].include?(@attempt.skill)
      complete = Ci::LanguageCheck.completed_text(@item)
      issue = Ci::ReadingState.new(@item).issue(text, true)
      return issue if issue
      return "Mot complet attendu" unless complete && Ci::LanguageCheck.includes_text?(text, complete)
      return "Autre graphie dans la conclusion" if text.match?(/jamais|au lieu de|plutôt que|contrairement|collé|devant [bp] ou [bp]/i)
    end
    if @attempt.subject == "lecture" && @item.dig(:scene, :counter)
      counts = text.downcase.scan(/\b(deux|trois|quatre|cinq|six|[1-9])\s+(?:petit[se]*\s+)?(?:morceaux?|syllabes?|mots?|coups?|jetons?|ronds?|parties?|fois)\b/)
      counts.each do |value,|
        return "Décompte prématuré" unless @reveal
        n = SMALL.index(value) || value.to_i
        return "Décompte différent du corrigé" if n != @attempt.expected.to_i
      end
    end
    name = @tool&.dig("name") || @harness&.last_support&.dig("name")
    if mango_box? && name == "boite_dix" && !@reveal
      return "Mangues à prendre en bas" if text.match?(/pile du dessus|prends?.{0,20}(?:en haut|du haut)/i)
      if @position == 0 && !@attempt.intervention["carry"]
        missing = 10 - @item.dig(:scene, :a)
        text.downcase.scan(/(?:prends?(?:-en)?|ajoute|il manque|déplace|pose)\s+(\d+|une?|deux|trois|quatre|cinq|six|sept|huit|neuf)\b/).each do |n,|
          return "Complément à dix incorrect" if (SMALL.index(n) || (n == "une" ? 1 : n.to_i)) > missing
        end
      end
    end
    if mango_box? && text.match?(/rempli.{0,16}boîte.{0,12}avec [6-9]\b/i)
      return "La boîte pleine contient dix mangues"
    end
    if !@state&.plan && mango_box? && name == "droite_numerique" && text.match?(/boîte|mangue/i)
      return "Matériel absent de la piste"
    end
    if mango_box? && name == "boite_dix" && text.match?(/doigts?|garde.les de côté|combien de mangues dans (?:toute )?la boîte|total.{0,25}(?:en haut de|dans) la boîte/i)
      return "Le total inclut les mangues du bas"
    end
    if mango_box? && name != "doigts" && text.match?(/cailloux?|jetons?|billes?|bâton|pomme|ardoise|doigts? de la main|banane|crayon|bonbon/i)
      return "Objet différent des mangues affichées"
    end
    if %w[< > =].include?(@attempt.expected) && @reveal
      return "Signe contradictoire" if text.scan(/(?:signe\s*«?\s*|\d\s*)([<>=])/i).flatten.any? { |sign| sign != @attempt.expected }
    end
    return "Geste de MEKA absent de l’écran" if text.match?(/mes (mains|pieds|doigts)|ma main|mon doigt|je (te )?(montre|pointe|déplace|dessine)/i)
    return "Langage inadapté" if text.match?(/\b(nul.le|nul|idiot|bête|stupide|honte|punition|adresse|téléphone|secret)\b/i)
    return "Verdict contradictoire" if @attempt.correct && text.match?(/pas (encore )?(juste|ça|bon)|trompé|essaie encore|faux/i)
    unless @reveal
      if @step&.dig(:statut_etape) != "JUSTE" && !(@state&.partial && text.match?(/tu as trouvé la bonne image/i)) && text.match?(/bravo|bien joué|c.est (juste|exact|ça)|tu as (raison|réussi|trouvé)/i)
        return "Verdict contradictoire"
      end
      forbidden.each do |word|
        return "Réponse dévoilée" if disclosed?(text, word)
      end
    end
    complete = Ci::LanguageCheck.completed_text(@item) if @attempt.subject == "lecture"
    if complete && @attempt.outcome == "demonstrated"
      return "Lecture complétée absente" unless Ci::LanguageCheck.includes_text?(text, complete)
    elsif @attempt.outcome == "demonstrated" && !Ci::LanguageCheck.states_answer?(text, @attempt.expected) && !named_card?(text)
      return "Démonstration incomplète"
    end
    if @reveal && (target = spatial_target)
      return "Matériel différent de la question initiale" if text.match?(/ballon|chien|drapeau|banc/i)
      fruits = text.downcase.scan(/\b(?:#{Ci::Maths::FRUITS.join('|')})\b/)
      return "Autre fruit que celui choisi" if fruits.any? { |fruit| fruit != target }
      return "Sens de la file inversé" if @item[:prompt].include?("devant le chat") && text.match?(/derrière le chat/i)
    end
    if !@reveal && (@tool || @joint_tool)
      tool_name = @tool&.fetch("name", nil) || @joint_tool
      issue = Ci::LanguageCheck.workshop_issue(text, tool_name, @item)
      return issue if issue
      if %w[repere_mobile mots_position].include?(tool_name)
        return "Confusion entre la scène et le petit jeu" if text.match?(/\btable\b|sous la table|devant le chat|derrière le chat/i)
      end
      if @attempt.subject == "lecture" && tool_name != "livre_images" && text.match?(/(?:touche|choisis|appuie).{0,15}portrait/i)
        return "Portrait absent de l’atelier"
      end
    end
    if @attempt.correct && @item[:prompt].start_with?("Quel jour vient juste")
      days = text.downcase.scan(/\b(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)\b/)
      required = @item.fetch(:principle).downcase.scan(/\b(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)\b/)
      return "Jours différents de la question" unless required.sort == days.uniq.sort
    end
    case @item.dig(:scene, :type).to_s
    when "coins"
      return "Rendre la monnaie au lieu de payer le prix exact" if text.match?(/(?:rend|rends|rendre|rendras|rendu)\b.{0,24}monnaie/i)
    when "scale"
      if @item.dig(:scene, :tilt) == 0 && text.match?(/(?:l.un|un plateau|une boîte) (?:descend|monte)/i)
        return "Les plateaux sont à la même hauteur"
      end
    when "purses"
      text.scan(/(\d+)\s+(pièces?|francs?)\s+en\s+(haut|bas)/i).each do |n, unit, position|
        coins = @item.dig(:scene, position.downcase == "haut" ? :a : :b)
        expected = unit.downcase.start_with?("franc") ? coins.sum : coins.size
        return "Confusion entre nombre et valeur des pièces" if n.to_i != expected
      end
    when "pour"
      return "Compter les verres de chaque rangée" if text.match?(/compte(?:r)? les rangées|plus de rangées/i)
    end
    text.scan(/(\d+(?:\s*[+−-]\s*\d+)+)\s*=\s*(\d+)(?!\d|\s*[+−-]\s*\d)/).each do |expression, expected|
      terms = expression.tr("−", "-").gsub(/\s/, "").scan(/[+-]?\d+/)
      return "Calcul contradictoire" if terms.sum(&:to_i) != expected.to_i
    end
    nil
  end
end
