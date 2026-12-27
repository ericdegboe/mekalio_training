require "test_helper"
require_relative "service_support"

class Ci::AdaptiveTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  setup { @child = child_for_test }

  def mount(result)
    attempt = Ci::Attempt.find(result.fetch(:id))
    attempt.observe!(result.dig(:workshop, "name"), "affiche", nil, 0)
    attempt
  end

  def exercise(subject, value, **options)
    turn = Ci::Path.new(@child.reload, subject).current.fetch(:turn)
    Ci::Answer.new(@child, subject, tutor: tutor_with).call(turn: turn, answer: value, **options)
  end

  def activate(subject, unit, index = 0)
    @child.update!(progress: { subject => { active: { unit: unit, index: index, role: "PRAC" } } })
  end

  test "a partial answer belongs to the frame, persists across retries and earns one assisted success" do
    activate("maths", "M15")
    frame = mount(exercise("maths", "95"))
    assert_empty frame.exchanges
    assert_raises(Ci::Answer::Invalid) { frame.observe!("boite_dix", "reponse_reste", 4, 1) }
    assert_equal 1, frame.reload.observations.size
    frame.observe!("boite_dix", "placer_mangue", 0, 1)
    frame.observe!("boite_dix", "reponse_reste", 3, 2)
    assert_equal "FAUX", Ci::GestureContext.new(frame, 2).verified_step[:statut_etape]
    frame.observe!("boite_dix", "reponse_reste", 4, 3)
    assert_equal 4, Ci::GestureContext.new(frame, 3).verified_step[:reste_compte]
    gesture = assert_ci_contract(Ci::Speech.new(frame, 3).send(:dialogue))
    assert_equal "REPONSE_INTERMEDIAIRE", gesture["mode_tour"]
    assert_equal 1, Ci::Path.new(@child, "maths").current[:errors]
    result = exercise("maths", "13")
    assert_equal frame.id, result[:carry]
    current = mount(result)
    assert_equal "Réponse plus proche", current.intervention["decision"]
    assert_equal 4, Ci::GestureContext.new(current, 0).verified_step[:reste_compte]
    wire = Ci::Speech.new(current, 0).send(:dialogue).last[:content]
    assert_includes wire, '"reponse_enfant":"13"'
    assert_includes wire, '"reponses_precedentes":["95"]'
    refute_includes wire, "source_id"
    refute_includes wire, "REPONSE_INTERMEDIAIRE"
    assert_equal "assisted", exercise("maths", "14")[:outcome]
    stat = Ci::Memory.new(@child, "maths").stats.dig("M15.1", "boite_dix")
    assert_equal [1, 1, [1, 1]], stat.values_at(:seen, :used, :immediate)
  end

  test "unhandled display gets one invitation, then a change, then a demonstration without an extra choice" do
    first = mount(answer("Jo"))
    second = mount(answer("Jo"))
    assert_equal first.id, second.intervention["carry"]
    assert_equal "Inviter au premier geste", second.intervention["decision"]
    third = mount(answer("Jo"))
    refute_equal first.intervention.dig("selected", "name"), third.intervention.dig("selected", "name")
    assert_equal [0, 0], Ci::Memory.new(@child, "lecture").stats.dig("L01.1", "frise_recit", :visual)
    fourth = answer("Jo")
    assert_equal third.id, fourth[:carry]
    assert_equal "demonstrated", fourth[:outcome]
    assert_equal "Aya", fourth.dig(:workshop, "answer")
  end

  test "an explicit change uses only the closed enum, while an extra hint keeps the same material" do
    first = mount(answer("Jo"))
    second = mount(answer(nil, help: true))
    assert_equal first.id, second.intervention["carry"]
    fake = tutor_with(body: JSON.generate(message: { content: JSON.generate(outil: "ecoute_lente") }))
    next_turn = mount(answer(nil, tutor: fake, help: true, change: true))
    request = JSON.parse(next_turn.exchanges.sole.request_body)
    assert_ci_contract(request.fetch("messages"))
    refute request.key?("tools")
    assert_equal %w[livre_images ecoute_lente].sort, request.dig("format", "properties", "outil", "enum").sort
    assert_equal "ecoute_lente", next_turn.intervention.dig("selected", "name")
    assert_equal 1, task[:errors]
  end

  test "ambiguous answers request a closed choice and ignore extra fields or unknown names" do
    ["not json", '{"outil":"boite_dix","arguments":{}}', '{"outil":"absent"}'].each do |payload|
      @child = child_for_test
      activate("maths", "M15")
      fake = tutor_with(body: JSON.generate(message: { content: payload }))
      result = Ci::Answer.new(@child, "maths", tutor: fake).call(
        turn: Ci::Path.new(@child, "maths").current.fetch(:turn), answer: "13")
      attempt = @child.attempts.sole
      assert_equal "rejected", attempt.exchanges.sole.status
      assert_equal "rails", attempt.intervention["origin"]
      assert_equal "boite_dix", result.dig(:workshop, "name")
      refute_includes result[:feedback], payload
    end
  end

  test "memory binds a real receipt to a success, keeps private ids out of prompts and spaces reminders" do
    first = mount(answer("Jo"))
    first.observe!("frise_recit", "reecouter_etape", 1, 1)
    success = answer("Aya")
    activate("lecture", "L12", 2)
    result = exercise("lecture", "Mila")
    reminder = mount(result)
    record = reminder.intervention.fetch("recall")
    assert_equal [success[:id], first.id], record.values_at("source_id", "support_id")
    wire = Ci::Speech.new(reminder, 0).send(:dialogue).last[:content]
    assert_includes wire, "l’histoire du bonjour"
    refute_match(/support_id|source_id|Personne privée/, wire)
    assert_nil Ci::Attempt.find(exercise("lecture", "Toto")[:id]).intervention["recall"]
    @child = @child.family.children.create!(nickname: "Autre")
    activate("lecture", "L12", 2)
    assert_nil mount(exercise("lecture", "Mila")).intervention["recall"]
  end

  test "completion can link two concepts without claiming an unseen method" do
    activate("maths", "M15")
    source = exercise("maths", "14")
    activate("maths", "M16")
    result = exercise("maths", "7")
    attempt = Ci::Attempt.find(result[:id])
    recall = attempt.intervention.fetch("recall")
    assert_equal source[:id], recall["source_id"]
    assert_nil recall["atelier"]
    data = assert_ci_contract(JSON.parse(attempt.exchanges.sole.request_body).fetch("messages"))
    assert_equal "JUSTE", data["statut"]
    assert_includes attempt.exchanges.sole.request_body, "9 + 5"
    assert_includes attempt.feedback, "9 + 5"
    assert_equal "Rappel imprécis", attempt.exchanges.sole.rejection
  end

  test "the local pilot keeps the original five items and only appends the missing targets" do
    Ci::PilotReplay::ITEMS.each do |subject, original|
      base = Ci::PilotReplay.plan(subject, [])
      assert_equal original, base.map { |task| task.dig(:item, :code) }
      assert base.none? { |task| task.key?(:target_errors) }
      [[1, 2, 3, 4], [2, 4], [3]].each do |missing|
        plan = Ci::PilotReplay.plan(subject, missing)
        assert_equal base, plan.take(base.size)
        extra = plan.drop(base.size)
        assert_equal missing, extra.map { |task| task.fetch(:target_errors) }
        assert_empty original & extra.map { |task| task.dig(:item, :code) }
      end
    end
  end

  test "the pilot has no ten-player prerequisite and never changes progress" do
    assert_raises(ActiveRecord::RecordNotFound) { Ci::PilotReplay.new(@child, "pensee") }
    @child.family.update!(demonstration: true)
    skills = Ci::Catalog.units("pensee").flat_map { |u| u[:skills] }
    @child.update!(progress: { "pensee" => { "skills" => skills.to_h { |s| [s[:code], { "passed" => true }] } } })
    original = @child.progress.deep_dup
    step = Ci::PilotReplay.new(@child, "pensee")
    assert_equal 5, step.payload[:total]
    assert_nil step.payload[:target_errors]
    result = Ci::Answer.new(@child, "pensee", replay: 4, tutor: tutor_with).call(
      turn: step.current[:turn], answer: step.current.dig(:item, :answer))
    assert_equal 2, result.dig(:next, :index)
    assert_equal original, @child.reload.progress
    assert_equal Ci::PilotReplay::CAMPAIGN, @child.attempts.sole.campaign
  end

  test "filters recognize grammatical forms, wrong compensation and unsupported recollections" do
    assert Ci::LanguageCheck.states_answer?("C’est à l'endroit.", "à l’endroit")
    assert_nil Ci::LanguageCheck.final_math_issue("100 > 99 car 10 dizaines dépassent 9 dizaines.", {scene: {type: "compare", a: 100, b: 99}})
    assert Ci::PlaceValueCheck.check("76, c’est 6 dizaines et 7 unités.")
    assert_equal "Tu te souviens du jeu des détails ?", Ci::Recollection.question("exercice" => "le jeu des détails")
    activate("maths", "M16")
    attempt = mount(exercise("maths", "5"))
    speech = Ci::Speech.new(attempt, 0)
    assert speech.send(:reject_reason, "Enlève 10 puis retire encore 1.")
    assert speech.send(:reject_reason, "Tu te souviens de la dernière fois ?")
    attempt.expected = "1"
    refute speech.send(:disclosed?, "Pose un jeton dans la boîte.", "un")
    assert speech.send(:disclosed?, "Écris un.", "un")
    attempt.subject = "lecture"
    refute speech.send(:disclosed?, "Écoute et regarde.", "et")
    assert speech.send(:disclosed?, "Choisis « et ».", "et")
  end
end
