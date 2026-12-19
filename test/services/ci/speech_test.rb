require "test_helper"
require_relative "service_support"

class Ci::SpeechTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  setup { @child = child_for_test }

  test "the combined prompt distinguishes an initial hint from a final demonstration" do
    tools = [{ function: { name: "frise_recit", description: "Écoute les passages." } }]
    prompts = [nil, "Aya"].map do |answer|
      request = { messages: [{ content: "Qui dit bonjour ?" }] }
      Ci::CombinedReply.request!(request, tools, demonstration: answer)
      assert_equal %w[outil phrase], request.dig(:format, :required)
      request[:messages].last[:content]
    end
    assert_includes prompts.first, "ne donne pas la réponse"
    refute_includes prompts.first, "Aya"
    assert_includes prompts.last, "réponse exacte « Aya »"
    refute_includes prompts.last, "donne une seule consigne"
  end

  def reply(text)
    Response.new(JSON.generate(message: { content: text }), "200")
  end

  def voice(&block)
    Class.new(Ci::Speech) do
      define_method(:transmit, &block)
      private :transmit
    end
  end

  test "targeted replays isolate memory but send identical choice, speech and gesture requests apart from the model" do
    @child.family.update!(demonstration: true)
    skills = Ci::Catalog.units("maths").flat_map { |u| u[:skills] }.to_h { |skill| [skill[:code], { passed: true }] }
    @child.update!(progress: { maths: { skills: skills } })
    progress = @child.reload.progress.deep_dup
    choice = tutor_with(body: JSON.generate(message: { content: JSON.generate(outil: "boite_dix") }))
    response = reply("Regarde les cases de la boîte.")
    speaker = voice { |_| response }
    traces = { 6 => Ci::Tutor::MODEL, 7 => Ci::GemmaReplay::MODEL }.map do |mode, model|
      path = Ci::Answer.path_class(mode).new(@child, "maths")
      task = path.payload
      assert_equal "M08.1-PRAC-1", task.dig(:item, :code)
      runner = Ci::Answer.new(@child, "maths", replay: mode, tutor: choice)
      result = runner.call(turn: task[:turn], answer: "2", gestures: { "temps_ms" => 500 })
      attempt = @child.attempts.find(result[:id])
      assert_equal "boite_dix", result.dig(:next, :workshop, "name")
      attempt.observe!("boite_dix", "affiche", nil, 0)
      speaker.for_receipt(attempt, 0)
      attempt.observe!("boite_dix", "case_mangue", 0, 1)
      speaker.for_receipt(attempt, 1)
      calls = attempt.exchanges.order(:id)
      assert_equal %w[choice speech speech], calls.pluck(:stage)
      assert_equal progress, @child.reload.progress
      calls.map do |exchange|
        request = JSON.parse(exchange.request_body)
        assert_equal model, request.delete("model")
        assert_ci_contract(request["messages"])
        request
      end
    end
    assert_equal traces.first, traces.last
  end

  test "the spatial workshop still asks for speech after display and after moving the ball" do
    @child.update!(progress: { maths: { active: { unit: "M01", index: 7, role: "FREE" } } })
    card = Ci::Path.new(@child, "maths").payload
    assert card.dig(:item, :scene, :mirror)
    assert_equal %w[centre droite gauche], card.dig(:item, :options).sort
    runner = Ci::Answer.new(@child, "maths", tutor: tutor_with)
    task = runner.call(turn: card[:turn], answer: "gauche").fetch(:next)
    assert_equal card.dig(:item, :scene).as_json, task.dig(:item, :scene).as_json
    attempt = @child.attempts.sole
    assert_equal %w[repere_mobile mots_position], attempt.intervention["offered"]
    assert_equal "path", task.dig(:workshop, "data", "layout")
    assert_empty attempt.exchanges
    response = reply("Touche une place pour le ballon.")
    speaker = voice { |_| response }
    attempt.observe!("repere_mobile", "affiche", nil, 0)
    speech = speaker.for_receipt(attempt, 0)
    assert_equal "meka", speech[:source]
    assert_equal speech, Ci::Path.new(@child.reload, "maths").payload[:speech]
    attempt.observe!("repere_mobile", "placer_ballon", 0, 1)
    speaker.for_receipt(attempt, 1)
    calls = attempt.exchanges.order(:id)
    assert_equal %w[speech speech], calls.pluck(:stage)
    assert_includes assert_ci_contract(JSON.parse(calls.last.request_body)["messages"])["action_observee"], "avant le drapeau"
    assert_equal "assisted", runner.call(turn: task[:turn], answer: "droite")[:outcome]
  end

  test "a close mango answer offers the full choice and the model may choose another workshop" do
    @child.update!(progress: { maths: { active: { unit: "M20", index: 1, role: "FREE" } } })
    card = Ci::Path.new(@child, "maths").payload
    assert_includes card.dig(:item, :prompt), "Lila a 8 mangues"
    tutor = tutor_with(body: JSON.generate(message: { content: JSON.generate(outil: "petit_probleme") }))
    result = Ci::Answer.new(@child, "maths", tutor: tutor).call(turn: card[:turn], answer: "4")
    attempt = @child.attempts.sole
    request = JSON.parse(attempt.exchanges.sole.request_body)
    assert_equal %w[diagramme_barres petit_probleme deux_paniers], request.dig("format", "properties", "outil", "enum")
    assert_equal "ecart_1", assert_ci_contract(request["messages"])["erreur_probable"]
    assert_equal "meka", attempt.intervention["origin"]
    assert_equal "petit_probleme", result.dig(:next, :workshop, "name")
  end

  test "the two adjustable bars retain the model's initial counts and gestures" do
    @child.update!(progress: { maths: { active: { unit: "M20", index: 1, role: "FREE" } } })
    card = Ci::Path.new(@child, "maths").payload
    runner = Ci::Answer.new(@child, "maths", tutor: tutor_with)
    task = runner.call(turn: card[:turn], answer: "74").fetch(:next)
    assert_equal "diagramme_barres", task.dig(:workshop, "name")
    assert_equal({ "separate" => false, "topic" => "M20.2" }, task.dig(:workshop, "data"))
    attempt = @child.attempts.sole
    response = reply("Regarde les deux bandes.")
    speaker = voice { |_| response }
    attempt.observe!("diagramme_barres", "affiche", nil, 0)
    assert_equal "meka", speaker.for_receipt(attempt, 0)[:source]
    attempt.observe!("diagramme_barres", "ajouter", "sur la bande verte", 1)
    speaker.for_receipt(attempt, 1)
    actions = attempt.exchanges.order(:id).map { |c| assert_ci_contract(JSON.parse(c.request_body)["messages"])["action_observee"] }
    assert_includes actions.first, "verte de 3 et une orange de 2"
    assert_includes actions.last, "4 sur la bande verte et 2 sur la bande orange"
    assert_equal "assisted", runner.call(turn: task[:turn], answer: "3")[:outcome]
  end

  test "a story hint names the real passage, rejects fabricated quotes and keeps the question" do
    @child.update!(progress: { lecture: { active: { unit: "L01", index: 0, role: "PRAC" }, skills: { "L01.1" => { cycle: 1 } } } })
    result = answer("Awa")
    a = Ci::Attempt.find(result[:id])
    a.observe!("frise_recit", "affiche", nil, 0)
    response = reply("Écoute encore le passage 2 : « Awa, Awa, Awa ».")
    spoken = voice { |_| response }.for_receipt(a, 0)
    exchange = a.exchanges.sole
    messages = JSON.parse(exchange.request_body).fetch("messages")
    assert_equal "1. Awa s’assoit. 2. Léa dit bonjour à Sami. À qui Léa dit-elle bonjour ?", messages.first["content"]
    assert_includes assert_ci_contract(messages)["objectif_immediat"], "passage 2"
    assert_equal "Citation absente du récit", exchange.rejection
    assert_equal "Réécoute le passage 2. À qui Léa dit-elle bonjour ?", spoken[:text]
    assert_equal "fallback", spoken[:source]
  end

  test "a repairable rejection in ordinary practice goes straight to verified guidance" do
    @child.update!(progress: { maths: { active: { unit: "M15", index: 0, role: "PRAC" } } })
    turn = Ci::Path.new(@child, "maths").current.fetch(:turn)
    Ci::Answer.new(@child, "maths", tutor: tutor_with).call(turn: turn, answer: "95")
    a = @child.attempts.sole
    a.observe!("boite_dix", "affiche", nil, 0)
    response = reply("La boîte est déjà pleine.")
    spoken = voice { |_| response }.for_receipt(a, 0)
    exchange = a.exchanges.sole
    assert_equal "speech", exchange.stage
    assert_equal "Boîte encore ouverte", exchange.rejection
    assert_equal "fallback", spoken[:source]
    assert_includes spoken[:text], "case libre"
  end

  test "partial credit acknowledges the actual object and still requires the proof" do
    @child.update!(progress: { pensee: { active: { unit: "PC01", index: 0, role: "PRAC" }, skills: { "PC01.1" => { cycle: 1 } } } })
    turn = Ci::Path.new(@child, "pensee").current.fetch(:turn)
    Ci::Answer.new(@child, "pensee", tutor: tutor_with).call(turn: turn, answer: "À droite · le support")
    a = @child.attempts.sole
    a.observe!(a.intervention.dig("selected","name"), "affiche", nil, 0)
    response = reply("Oui, c'est bien ce plat-là, garde-le dans ta tête. Maintenant, cherche le petit détail qui te fait dire « l'orange, c'est ici ».")
    spoken = voice { |_| response }.for_receipt(a, 0)
    assert_equal "meka", spoken[:source]
    assert_equal "PARTIEL", assert_ci_contract(JSON.parse(a.exchanges.sole.request_body)["messages"])["statut"]
    state = Ci::LearningState.new(a, Ci::PilotV2.plan("pensee", 1).first[:item], Ci::GestureContext.new(a, 0), 0)
    assert state.issue("Oui, c’est bien ce chapeau-là. Cherche le détail.")
    assert state.issue("Oui, c’est bien ce plat-là à gauche. Cherche le détail.")
    assert state.issue("Oui, c’est bien ce plat-là.")
  end

  def workshop
    chosen = {function: {name: "frise_recit", arguments: {}}}
    native = tutor_with(body: JSON.generate(message: { content: "", tool_calls: [chosen] }))
    answer("Jo", tutor: native)
    @child.attempts.sole
  end

  test "after the last mango only the total remains, even if an obsolete instruction sounds plausible" do
    ["Pour remplir la boîte, combien de mangues faut-il en tout ?",
     "Les 4 mangues du bas et les 6 mangues du haut, ça fait combien ?",
     "Et maintenant, combien font les 10 mangues de la boîte et les 4 mangues en bas en tout ?"].each_with_index do |sentence, i|
      @child.update!(progress: { maths: { active: { unit: "M15", index: 0, role: "PRAC" } } })
      t = Ci::Path.new(@child, "maths").current
      native = tutor_with(body: JSON.generate(message: { content: "", tool_calls: [{function: {name: "boite_dix", arguments: {}}}] }))
      result = Ci::Answer.new(@child, "maths", tutor: native).call(turn: t[:turn], answer: "85")
      a = Ci::Attempt.find(result[:id])
      a.observe!("boite_dix", "affiche", nil, 0)
      a.observe!("boite_dix", "placer_mangue", 0, 1)
      (1..4).each { |n| a.observe!("boite_dix", "compter_mangue", n, n + 1) }
      response = reply(sentence)
      spoken = voice { |_body| response }.for_receipt(a, 5)
      assert_equal(i == 2 ? "meka" : "fallback", spoken[:source])
      assert_includes a.exchanges.find_by!(position: 5).request_body, "10 + 4 = ?"
      assert_includes spoken[:text], i == 2 ? "combien font" : "Écris le total"
      @child = child_for_test
    end
  end

  def families
    @child.family.update!(demonstration: true)
    skills = Ci::Catalog.units("lecture").flat_map { |u| u[:skills] }
    @child.update!(progress: { lecture: { skills: skills.to_h { |s| [s[:code], {passed: true}] } } })
    9.times { |n| @child.family.children.create!(nickname: "Test #{n}") }
  end

  test "a confirmed workshop and its gesture each produce a live response once, including on reload" do
    a = workshop
    assert_empty a.exchanges
    sent = []
    replies = [reply("Quel prénom entends-tu au début ?"), reply("Tu as réécouté le début. Qui parle ?")]
    speaker = voice { |body| sent << JSON.parse(body); replies.shift }
    a.observe!("frise_recit", "affiche", nil, 0)
    first = speaker.for_receipt(a, 0)
    assert_equal "meka", first[:source]
    assert_equal %w[user user], sent.first["messages"].pluck("role")
    assert_includes sent.first["messages"].last["content"], '"reponse_enfant":"Jo"'
    refute sent.first.key?("tools")
    assert_equal first, speaker.for_receipt(a, 0)
    a.observe!("frise_recit", "reecouter_etape", 1, 1, silent: true)
    assert_nil speaker.for_receipt(a, 1)
    a.observe!("frise_recit", "reecouter_etape", 2, 2)
    second = speaker.for_receipt(a, 2)
    assert_equal second, Ci::Path.new(@child.reload, "lecture").payload[:speech]
    assert_equal second[:text], a.reload.feedback
    assert_equal [first[:text], second[:text]], a.exchanges.where(stage: "speech").order(:position).pluck(:delivered_text)
    assert_equal 2, sent.length
    assert_includes sent.first.to_json, "FAUX"
    assert_includes sent.last.to_json, "AIDE_DEMANDEE"
    refute_includes sent.last.to_json, "statut_etape"
    assert_includes sent.last.to_json, first[:text]
    refute_includes sent.to_json, @child.nickname
    assert_equal second, speaker.for_receipt(a, 2)
    assert_equal 2, sent.length
  end

  test "an exploration is not a verdict and a new tool is never executed on the speech turn" do
    a = workshop
    responses = [Response.new(JSON.generate(message: {content: "", tool_calls: [{ function: { name: "other" } }] }), "200"),
      reply("Ce n’est pas encore ça."), reply("La réponse est Aya."), Response.new("x", "503")]
    speaker = voice { |_body| responses.shift }
    4.times do |i|
      a.observe!("frise_recit", i.zero? ? "affiche" : "reecouter_etape", i.zero? ? nil : 1, i)
      assert_equal "fallback", speaker.for_receipt(a, i)[:source]
    end
    assert_equal %w[rejected rejected rejected error], a.exchanges.where(stage: "speech").order(:position).pluck(:status)
    assert_equal "frise_recit", a.intervention.dig("selected", "name")
    assert_equal "x", a.exchanges.find_by(position: 3).response_body
  end

  test "combined mode uses one structured call until a real gesture, then pairs the same error across modes" do
    families
    t = Ci::CombinedReplay.new(@child, "lecture").payload
    assert_equal 3, t[:replay]
    normal = Ci::DialogueReplay.new(@child, "lecture").payload
    refute_equal normal[:turn], t[:turn]
    seen = []
    phrase = "Réécoute le premier passage."
    response = reply(JSON.generate(outil: "frise_recit", phrase: phrase))
    combined = tutor_with { |body| seen << JSON.parse(body); response }
    res = Ci::Answer.new(@child, "lecture", replay: 3, tutor: combined).call(turn: t[:turn], answer: "Jo")
    a = Ci::Attempt.find(res[:id])
    assert_equal phrase, res[:feedback]
    assert_equal "meka", a.intervention["origin"]
    assert_equal a.intervention["offered"], seen.sole.dig("format","properties","outil","enum")
    refute seen.sole.key?("tools")
    a.observe!("frise_recit", "affiche", nil, 0)
    assert_equal phrase, Ci::Speech.for_receipt(a, 0)[:text]
    assert_equal 1, a.exchanges.count
    assert_equal 0, Ci::CombinedReplay.new(@child, "lecture").payload.dig(:speech,:position)
    response = reply("Tu as réécouté un passage. Quel prénom as-tu entendu ?")
    speaker = voice { |_body| response }
    a.observe!("frise_recit", "reecouter_etape", 1, 1)
    assert_equal 1, speaker.for_receipt(a, 1)[:position]
    assert_equal 2, a.exchanges.count
    assert_equal phrase, Ci::Speech.for_receipt(a, 0)[:text]
    assert_equal normal, Ci::DialogueReplay.new(@child.reload, "lecture").payload
    native = tutor_with(body: JSON.generate(message: {content: "", tool_calls: [{function: { name: "frise_recit", arguments: {} }}]}))
    two = Ci::Answer.new(@child, "lecture", replay: 2, tutor: native).call(turn: normal[:turn], answer: "Jo")
    b = Ci::Attempt.find(two[:id])
    b.observe!("frise_recit", "affiche", nil, 0)
    speaker.for_receipt(b, 0)
    stats = Ci::DialogueComparison.new(@child.attempts)
    assert_equal 1, stats.pairs.length
    assert_equal phrase, stats.pairs.first["combined"][:text]
    assert_equal [0,0,0,0], stats.coverage["combined"][:counts]
    assert_equal 0, stats.summary["combined"][:fallbacks]
  end

  test "combined replies cannot inject arbitrary functions, missing words, answers or extra fields" do
    families
    ["{}", '{"outil":"secret","phrase":"Clique ici."}', '{"outil":"frise_recit","phrase":"Choisis Aya."}',
      '{"outil":"frise_recit","phrase":"Attention.","args":{}}'].each do |bad|
      cursor = Ci::CombinedReplay.new(@child, "lecture").current
      fake = tutor_with(body: reply(bad).body)
      result = Ci::Answer.new(@child, "lecture", replay: 3, tutor: fake).call(turn: cursor[:turn], answer: "Jo")
      a = Ci::Attempt.find(result[:id])
      assert_equal "rails", a.intervention["origin"]
      assert_equal "rejected", a.exchanges.sole.status
      a.observe!(a.intervention.dig("selected", "name"), "affiche", nil, 0)
      assert_equal "fallback", Ci::Speech.for_receipt(a, 0)[:source]
      assert_equal 1, a.exchanges.count
    end
    assert_equal [0,0,0,0], Ci::DialogueComparison.new(@child.attempts).coverage["combined"][:counts]
  end

  test "paired turns distinguish the workshop origin from the first spoken phrase" do
    # Both a rejected choice and a valid abstention leave the choice to Rails.
    comparison_turn(1, "rails", "rejected", 50, speech: "accepted")
    comparison_turn(2, "rails", "accepted", 61, speech: "accepted")
    comparison_turn(3, "meka", "accepted", 80, speech: "error")
    comparison_turn(4, "meka", "accepted", 90, speech: "accepted")
    comparison_turn(1, "meka", "accepted", 40)
    comparison_turn(2, "rails", "rejected", 80)
    comparison_turn(3, "meka", "accepted", 100)
    comparison_turn(4, "meka", "accepted", 110)

    stats = Ci::DialogueComparison.new(@child.attempts)
    turns = stats.pairs.sort_by { |row| row[:number] }
    assert_equal %w[rails rails meka meka], turns.map { |row| row["dialogue"][:workshop_origin] }
    assert_equal [false, false, true, false], turns.map { |row| row["dialogue"][:fallback] }
    assert_equal [false, true, false, false], turns.map { |row| row["combined"][:fallback] }
    assert_equal({ median: 170.5, rails_workshops: 2, fallbacks: 1 }, stats.summary["dialogue"])
    assert_equal({ median: 90.0, rails_workshops: 1, fallbacks: 1 }, stats.summary["combined"])
  end

  private

  def comparison_turn(number, origin, status, millis, speech: nil)
    campaign = speech ? Ci::DialogueReplay::CAMPAIGN : Ci::CombinedReplay::CAMPAIGN
    attempt = @child.attempts.create!(subject: "lecture", unit: "L01", skill: "L01.1", item_code: "L01.1-PRAC-1",
      number: number, turn: "#{campaign}-#{number}", kind: "FREE", outcome: number == 4 ? "demonstrated" : "retry",
      campaign: campaign, correct: false, answer: "Jo", observations: [{ action: "affiche" }],
      intervention: { origin: origin, selected: { title: "La frise" } })
    calls = attempt.exchanges.create_with(model: "Test", endpoint: "test", request_body: "{}")
    calls.create!(stage: "choice", status: status, duration_ms: millis, delivered_text: ("Première phrase" unless speech))
    calls.create!(stage: "speech", position: 0, status: speech, duration_ms: 100, delivered_text: "Première phrase") if speech
    calls.create!(stage: "speech", position: 1, status: "error", duration_ms: 999, delivered_text: "Après un geste")
  end
end
