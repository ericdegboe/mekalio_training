require "test_helper"
require_relative "service_support"

class Ci::LearningStateTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  test "v1.2 uses the target age of each grade, including after a legacy payload" do
    %w[CI CP2 CE1 CE2 CM1 CM2].each_with_index do |level, index|
      data = Ci::AppContract.v12({ niveau: "CI-CP1", age: 0, v: "1.1" }, niveau: level)
      assert_equal ["1.2", level, 6 + index], data.values_at(:v, :niveau, :age)
    end
    assert_raises(KeyError) { Ci::AppContract.v12({}, niveau: "unknown") }
  end

  test "quotes must match the indicated passage and a remembered title is not a quote" do
    tool = { "name" => "frise_recit", "data" => { "clips" => ["Mimi ouvre la porte.", "Lili rit.", "Ayo se lève."] } }
    item = { prompt: "Qui ouvre la porte ?" }
    check = ->(text) { Ci::LanguageCheck.check(text, "lecture", item, tool, recall: { "atelier" => "Les phrases indices" }) }
    assert check.call("Écoute le passage 1 : « Lili ouvre la porte, et le vent souffle. »")
    assert check.call('Écoute le passage 1 : "Lili rit."')
    assert check.call("Écoute le passage 4.")
    assert_nil check.call("Écoute le passage 2 : « Lili rit. »")
    assert_nil check.call("Tu te souviens de « Les phrases indices » ? Écoute le premier passage.")
  end

  test "the two criteria follow each question, not the colour or decorations of an example card" do
    unit = Ci::Catalog.units("pensee").find { |u| u[:code] == "PC03" }
    items = unit[:skills].find { |s| s[:code] == "PC03.2" }[:items]
    assert_equal 5, items.length
    rules = items.to_h do |item|
      pair = Ci::CardRules.new(item[:prompt])
      hint = pair.hint({}, item[:options], nil)
      assert_equal 2, hint.count("?")
      assert_nil pair.issue(hint)
      [item[:code], pair]
    end
    drum = rules.fetch("PC03.2-IND-1")
    assert drum.issue("Regarde bien : la première règle, c'est le rouge ou le bleu, et la deuxième, c'est le tambour ou la carte.")
    assert drum.issue("Est-ce que cette carte a aussi des cartes rondes ?")
    assert_nil drum.issue("Sur la carte bleue, vois-tu un tambour ? Est-elle ronde ?")
    event = { "action" => "noter_observation", "value" => "1_1_1" }
    assert_equal "Regarde encore la carte 1. Est-elle ronde ?", drum.hint(event, ["🔴🥁"], nil)
    assert_includes drum.hint(event, ["🔴🥁"], "🟦🎸"), "🔴🥁. Regarde la carte que tu as choisie 🟦🎸"
    bowl = rules.fetch("PC03.2-RET-1")
    assert bowl.issue("Regarde bien : la règle du bol et la règle du soleil, les deux doivent être vérifiées pour chaque carte.")
    assert_nil bowl.issue("Vois-tu une fleur ? Vois-tu un bol ?")
    assert_nil rules.fetch("PC03.2-PRAC-1").issue("Sur le carré bleu, vérifie la règle du rouge.")
  end

  test "Gemma comparison shares the targeted schedule and adaptive policy with independent memory" do
    assert_equal Ci::GemmaReplay, Ci::Answer.path_class(7)
    assert_equal Ci::TargetedReplay, Ci::Answer.path_class(6)
    assert_not_equal Ci::TargetedReplay::CAMPAIGN, Ci::GemmaReplay::CAMPAIGN
    assert Ci::Harness.adaptive?(Ci::GemmaReplay::CAMPAIGN)
    Ci::Catalog::SUBJECTS.each_key do |subject|
      5.times do |slot|
        assert_equal Ci::TargetedReplay.plan(subject, slot), Ci::GemmaReplay.plan(subject, slot)
      end
    end
    task = Ci::GemmaReplay.plan("maths", 0).first
    { Ci::GemmaReplay::CAMPAIGN => "gemma4:e4b", Ci::TargetedReplay::CAMPAIGN => "meka-primary2-3:latest" }.each do |campaign, name|
      tutor = Ci::Tutor.new(Ci::Attempt.new(campaign: campaign), task)
      assert_equal name, tutor.instance_variable_get(:@model)
    end
  end

  test "every original exercise has a graph anchor and a finite explanation" do
    totals = Hash.new(0)
    Ci::Catalog::SUBJECTS.each_key do |subject|
      Ci::Catalog.units(subject).each do |u|
        Ci::KnowledgeGraph.links(u[:code])
        u[:skills].each do |skill|
          skill[:items].each do |item|
            task = { unit: u, skill: skill, item: item }
            assert Ci::KnowledgeGraph.for(task).fetch(:invariant).present?
            plan = Ci::DemonstrationPlan.build(task, Ci::Attempt.new(subject: subject, expected: item[:answer]))
            assert plan[:steps].all?(&:present?)
            assert plan[:steps].length >= 2
            totals[plan[:family]] += 1
          end
        end
      end
    end
    assert_equal 1008, totals.values.sum
  end

  test "balanced pilot across three subjects has a different transfer on the same skill" do
    Ci::Catalog::SUBJECTS.each_key do |s|
      5.times do |slot|
        tasks = Ci::PilotV2.plan(s, slot)
        assert_equal [1,2,3,4], tasks.filter_map { |t| t[:target_errors] }.sort
        assert_equal tasks[3][:skill], tasks[4][:skill]
        assert_not_equal tasks[3][:item][:code], tasks[4][:item][:code]
        assert tasks[4][:transfer]
      end
    end
  end

  test "a retained demonstration ignores prior marker and a single reformulation gets no rejected prose" do
    child = child_for_test
    task = Ci::PilotV2.plan("maths",0)[3]
    a = child.attempts.create!(campaign: Ci::PilotV2::CAMPAIGN, unit: "M16", skill: "M16.1", subject: "maths",
      kind: "FREE", number: 4, turn: SecureRandom.hex(32), item_code: task[:item][:code], correct: false, answer: "11",
      activity: {errors: 4}, guidance: "app", outcome: "demonstrated", expected: "7", feedback: "Regarde")
    plan = Ci::DemonstrationPlan.build(task,a)
    a.update!(intervention: {selected: {name: "droite_numerique", title: "Piste", description: "Piste", data: {start: 16}, reveal: true, plan: plan},
      carry: a.id, track: [{action: "reculer",value: 1}]})
    a.observe!("droite_numerique", "affiche", nil, 0)
    sent = []
    transport = Class.new(Ci::Speech) do
      define_method(:transmit) do |body|
        sent << body
        text = sent.size == 1 ? "Reste sur quinze et recommence." : "16 − 6 = 10, puis 10 − 3 = 7."
        Ci::ServiceSupport::Response.new(JSON.generate(message: {content: text}), "200")
      end
    end
    reply = transport.for_receipt(a,0)
    assert_equal reply, transport.for_receipt(a,0)
    assert_equal 2, sent.size
    sent.each do |body|
      data = assert_ci_contract(JSON.parse(body).fetch("messages"))
      assert data["reveler_solution"]
      assert_equal plan[:steps], data["etapes_verifiees"]
    end
    refute_match(/quinze|pion est sur 15|Geste non identifié|précision exploitable/,sent.join)
    assert_includes sent.first, "16 − 6 = 10"
    assert_equal %w[speech repair], a.exchanges.order(:id).pluck(:stage)
    assert_equal "meka", reply[:source]
    a.observe!("droite_numerique", "etape_demo", 2, 1)
    assert_nil transport.for_receipt(a,1)
    assert_raises(Ci::Answer::Invalid) { a.observe!("droite_numerique", "etape_demo", 3, 2) }
  end

  test "sound targets have no printed transcript before the solution" do
    item = Ci::PilotV2.plan("lecture",1)[3][:item]
    assert Ci::Catalog.public_item(item, "1")[:audio_only]
    attempt = Ci::Attempt.new(subject: "lecture", expected: item[:answer], intervention: {
      selected: { name: "phrase_a_trous", title: "Les lettres ensemble" }
    })
    state = Ci::LearningState.new(attempt, item, Struct.new(:facts).new({}), 0)
    messages = state.messages({}, item[:audio], "Aide-moi.", false)
    assert_ci_contract(messages)
    refute_match(/ballon/i, messages.to_json)
    assert Ci::ReadingState.new(item).issue("Lis ballon.", false)
    assert_nil Ci::ReadingState.new(item).issue("On écrit on dans ballon.", true)
  end

  test "a track only allows the remaining distance from the actual marker" do
    state = Ci::TrackState.for({prompt: "12 − 5 = ?", answer: "7"}, {marker: 11, step: 1})
    assert state.issue("Le pion est sur 11 et il doit reculer de 5 pas.")
    assert state.issue("Pose ton doigt sur 14 et fais un pas en arrière.")
    assert state.issue("Fais deux pas de 5, puis encore 4 pas en arrière.")
    assert_nil state.issue("Depuis 11, recule d’une case.")
    assert state.repeatable?("Recule d'une seule case depuis 11, et dis-moi quel nombre tu vois.")
    refute state.repeatable?("Recule d’une case depuis 12.")
    refute state.repeatable?("Regarde bien le pion.")
    assert state.issue("Depuis 11, reculer d'une case, c'est passer à 10, puis à 9.")
    assert_nil state.issue("Depuis 11, reculer d’une case, c’est passer à 10.")
    data = {reponses_precedentes: ["17"]}
    state.project(data)
    refute data.key?(:reponses_precedentes)
    assert_includes data[:action_observee], "11"
    refute_includes data.to_json, "7"
  end

  test "the position in a word and the criterion of a card are verifiable" do
    item = Ci::PilotV2.plan("lecture",1)[3][:item]
    assert Ci::ReadingState.new(item).issue("Dans ballon, on écrit « on » au milieu.", true)
    rules = Ci::PilotV2.plan("pensee",0)[3][:item]
    state = Ci::ReasoningState.new(rules, {"name"=>"comparer_deux_regles"}, Struct.new(:retained_events).new([]))
    assert state.issue("La carte vient d’apparaître.")
    assert state.issue("Le rond doit être rouge. Le bâton est là.")
    assert_nil state.issue("Compare les deux règles sur la même carte.")
    assert Ci::LanguageCheck.states_answer?("On compare gauche et droite. À gauche, un dessin montre la feuille.", "À gauche · le dessin")
    refute Ci::LanguageCheck.states_answer?("À droite, le dessin.", "À gauche · le dessin")
  end

  test "a free review goes to a distinct example after four errors even with a hint" do
    child = child_for_test
    child.update!(progress: {"maths"=>{"active"=>{"unit"=>"M16","index"=>0,"role"=>"FREE"}}})
    path = Ci::Path.new(child,"maths")
    first = path.current
    assert_equal "retry", path.advance!(first,nil)
    3.times { assert_equal "retry", path.advance!(path.current,false) }
    assert_equal "demonstrated", path.advance!(path.current,false)
    assert_equal first[:skill],path.current[:skill]
    assert_not_equal first[:item][:code],path.current[:item][:code]
    assert_equal 1,path.current[:number]
  end
end
