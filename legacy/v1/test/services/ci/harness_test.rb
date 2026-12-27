require "test_helper"
require_relative "service_support"

class Ci::HarnessTest < ActiveSupport::TestCase
  include Ci::ServiceSupport
  setup { @child = child_for_test }

  def native(name: nil, args: {}, count: 1, text: "")
    native_tutor_with do |raw|
      request = JSON.parse(raw)
      fn = { name: name || request.dig("tools", 0, "function", "name"), arguments: args }
      Response.new(JSON.generate(message: { content: text, tool_calls: Array.new(count) { { function: fn } } }), "200")
    end
  end

  def acknowledge(attempt, gesture: true)
    name = attempt.intervention.fetch("selected").fetch("name")
    attempt.observe!(name, "affiche", nil, 0)
    attempt.observe!(name, "affiche", nil, 0)
    attempt.observe!(name, "reecouter_etape", 1, 1) if gesture
  end

  test "observations arrive only after a real receipt, feed the next turn and survive refresh" do
    wrong = "Jo"
    result = answer(wrong, tutor: native)
    first = @child.attempts.sole
    offer = first.intervention
    assert_equal "meka", offer["origin"]
    assert_includes offer["offered"], result.dig(:workshop, "name")
    refute result[:workshop].key?("answer")
    assert_equal result[:workshop], Ci::Path.new(@child.reload, "lecture").payload[:workshop]
    assert_empty Ci::Memory.new(@child, "lecture").stats
    assert_raises(Ci::Answer::Invalid) { first.observe!("inconnu", "affiche", nil, 0) }
    acknowledge(first)
    assert_equal 2, first.observations.size
    assert_raises(Ci::Answer::Stale) { first.observe!(result[:workshop]["name"], "faux", 1, 3) }
    second = answer(wrong, tutor: native)
    refute_equal result[:workshop]["name"], second[:workshop]["name"]
    current = @child.attempts.order(:id).last
    wire = JSON.parse(current.exchanges.sole.request_body)
    assert_includes wire.fetch("messages").pluck("role"), "tool"
    assert_includes wire.fetch("messages").last["content"], "reecouter_etape 1"
    assert_equal "choix_repete", current.intervention["diagnosis"]
    assert_equal [0, 1], Ci::Memory.new(@child, "lecture").stats.dig(first.skill, result[:workshop]["name"], :immediate)
  end

  test "unknown tool, arguments, unsafe text, multiple calls cannot run even during a demonstration" do
    invalid = [native(name: "lancer_code"), native(args: { secret: "xx" }), native(count: 2), native(name: "inconnu")]
    invalid.each_with_index do |fake, i|
      result = answer("Jo", tutor: fake)
      a = Ci::Attempt.find(result[:id])
      assert_equal "rejected", a.exchanges.sole.status
      assert_equal "rails", a.intervention["origin"]
      assert_includes a.intervention["offered"], result[:workshop]["name"]
      assert_equal i == 3, result[:workshop].key?("answer")
      refute_includes result[:workshop].to_json, "secret"
    end
    assert_equal "IND", task[:role]
    assert_nil answer(task[:item][:answer])[:workshop]
  end

  test "asking for help does not consume one of four mistakes" do
    answer(nil, help: true, tutor: native)
    3.times { assert_equal "retry", answer("Jo", tutor: native)[:outcome] }
    assert_equal "demonstrated", answer("Jo", tutor: native)[:outcome]
    assert_equal [0, 1, 2, 3, 4], @child.attempts.order(:id).map { |a| a.activity["errors"] }
  end

  test "memory credits a handled aid once and keeps autonomous transfer and a later recall distinct" do
    answer("Jo", tutor: native)
    first = @child.attempts.sole
    acknowledge(first)
    chosen = first.intervention.dig("selected", "name")
    answer(task[:item][:answer])
    answer(task[:item][:answer])
    other = @child.family.children.create!(nickname: "Autre")
    assert_empty Ci::Memory.new(other, "lecture").stats
    assert_empty Ci::Memory.new(@child, "lecture", campaign: Ci::Replay::CAMPAIGN).stats
    assert_empty Ci::Memory.new(@child, "pensee").stats
    skill = first.skill
    stats = Ci::Memory.new(@child, "lecture").stats.dig(skill, chosen)
    assert_equal [1, 1], stats[:immediate]
    assert_equal [1, 1], stats[:transfer]
    assert_equal [0, 0], stats[:retention]
    assert_equal chosen, Ci::Memory.new(@child, "lecture").rank([{ name: "unseen" }, { name: chosen }], skill, []).first[:name]
    travel 4.days do
      @child.attempts.create!(subject: "lecture", item_code: "#{skill}-RET-1", skill: skill, unit: first.unit,
        turn: SecureRandom.hex, number: 1, kind: "RET", correct: false, outcome: "revisit")
      memory = Ci::Memory.new(@child, "lecture")
      assert_equal [0, 1], memory.stats.dig(skill, chosen, :retention)
      assert_equal 1, memory.session_summary[:essais]
      assert_equal "unseen", memory.rank([{ name: "unseen" }, { name: chosen }], skill, []).first[:name]
      assert_equal "unseen", memory.rank([{ name: "unseen" }, { name: chosen }], skill, [chosen]).first[:name]
    end
  end

  test "an empty native reply about a series never asks the child to look at an absent box" do
    @child.update!(progress: { "maths" => { "active" => { "unit" => "M15", "role" => "PRAC", "index" => 0 } } })
    task = Ci::Path.new(@child, "maths").current
    result = Ci::Answer.new(@child, "maths", tutor: native(name: "serie_progressive")).call(turn: task[:turn], answer: "85")
    assert_equal [[9, 2], [9, 3], [9, 4]], result.dig(:workshop, "data", "pairs")
    refute_match(/boîte|14/, result[:feedback])
    assert_match(/ligne/, result[:feedback])
    assert_equal "app", result[:guidance]
    assert_equal "meka", @child.attempts.sole.intervention["origin"]
  end

  test "all 1008 variants have several distinct guided workshops" do
    count = 0
    { "maths" => Ci::MathsTools, "lecture" => Ci::LectureTools, "pensee" => Ci::PenseeTools }.each do |subject, klass|
      Ci::Catalog.units(subject).each do |unit|
        unit[:skills].each do |skill|
          skill[:items].each do |item|
            tools = klass.options(unit: unit, skill: skill, item: item, role: "FREE")
            assert_operator tools.pluck(:name).uniq.size, :>=, 2, item[:code]
            assert_equal tools.size, tools.pluck(:name).uniq.size
            count += 1
          end
        end
      end
    end
    assert_equal 1008, count
  end

  test "replay is scoped to completed demonstration profiles, independent from progress and mastery" do
    assert_raises(ActiveRecord::RecordNotFound) { Ci::Replay.new(@child, "lecture") }
    @child.family.update!(demonstration: true)
    assert_raises(Ci::Answer::Invalid) { Ci::Replay.new(@child, "lecture") }
    skills = Ci::Catalog.units("lecture").flat_map { |u| u[:skills] }
    @child.update!(progress: { "lecture" => { "skills" => skills.to_h { |s| [s[:code], { "passed" => true }] } } })
    before = @child.progress.deep_dup
    task = Ci::Replay.new(@child, "lecture").current
    service = Ci::Answer.new(@child, "lecture", replay: true, tutor: native)
    result = service.call(turn: task[:turn], answer: "Jo")
    first = @child.attempts.sole
    acknowledge(first)
    assert_equal task[:item][:code], result.dig(:next, :item, :code)
    assert_raises(Ci::Answer::Stale) { service.call(turn: task[:turn], answer: "Jo") }
    after = service.call(turn: result.dig(:next, :turn), answer: task[:item][:answer])
    refute_equal task[:item][:code], after.dig(:next, :item, :code)
    following = Ci::Replay.new(@child, "lecture").current.fetch(:item)
    service.call(turn: after.dig(:next, :turn), answer: (following[:options] - [following[:answer]]).first)
    demo = Ci::Memory.new(@child, "lecture", campaign: Ci::Replay::CAMPAIGN)
    chosen = first.intervention.dig("selected", "name")
    assert_equal [1, 1], demo.stats.dig(first.skill, chosen, :immediate)
    assert_equal [0, 0], demo.stats.dig(first.skill, chosen, :transfer)
    assert_equal before, @child.reload.progress
    assert_equal [Ci::Replay::CAMPAIGN], @child.attempts.distinct.pluck(:campaign)
  end
end
