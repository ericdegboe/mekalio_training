require "test_helper"
require_relative "service_support"

class Ci::PlaceValueCheckTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  BAD_HINT = "Regarde l'atelier : 100, c'est 1 paquet de dix et 0 unités, et 99, c'est 9 paquets de dix et 9 unités."

  test "checks each asserted equivalence including the second number and reversed sums" do
    [
      BAD_HINT,
      "100, c’est une dizaine.",
      "Cent est une dizaine et zéro unité.",
      "Cent, ce sont neuf paquets de 10 et aucune unité.",
      "100 = 10 dizaines et 0 unité, et 99, c’est 9 dizaines et 8 unités.",
      "Quatre-vingt-dix-neuf, c’est 9 dizaines + 7 unités.",
      "31 se décompose en 3 dizaines et 2 unités.",
      "Dans 72, il y a 2 paquets de dix et 7 unités.",
      "Une dizaine et zéro unité, ça fait cent.",
      "Une centaine représente une dizaine.",
      "Dix groupes de dix font 10."
    ].each { |text| assert_equal Ci::PlaceValueCheck::REASON, Ci::PlaceValueCheck.check(text), text }
  end

  test "accepts correct alternative representations, partial counts and questions" do
    [
      BAD_HINT.sub("1 paquet", "10 paquets"),
      "Cent = 1 centaine, 0 dizaine et 0 unité = dix dizaines = cent unités.",
      "Une centaine, c’est 10 paquets de 10.",
      "Quatre-vingt-dix-neuf, c'est neuf paquets de dix et neuf unités.",
      "Soixante et onze vaut sept dizaines plus une unité.",
      "8 dizaines et 19 unités font 99.",
      "23 = 2 paquets de dix bâtons et 3 bâtons seuls.",
      "Il y a 9 dizaines dans 99. Le chiffre des dizaines de 100 est 0.",
      "99 contient neuf dizaines. Et combien d’unités ?",
      "99, c’est 9 dizaines et combien d’unités ?",
      "99 = 9 dizaines et … unités.",
      "20 + 3 = 2 dizaines et 3 unités.",
      "Compare les dizaines de 100 et de 99."
    ].each { |text| assert_nil Ci::PlaceValueCheck.check(text), text }
  end

  test "checks all CI numbers including the change to one hundred" do
    (0..100).each do |number|
      tens, ones = number.divmod(10)
      assert_nil Ci::PlaceValueCheck.check("#{number} = #{tens} dizaines et #{ones} unités.")
      assert_equal Ci::PlaceValueCheck::REASON, Ci::PlaceValueCheck.check("#{number} = #{tens + 1} dizaines et #{ones} unités.")
    end
  end

  test "M18 retains the exact rejected model reply and only delivers the fallback in either mode" do
    unit = Ci::Catalog.units("maths").find { |u| u[:code] == "M18" }
    skill = unit[:skills].first
    item = skill[:bank]["RET"].sole
    assert_equal "M18.1-RET-1", item[:code]
    task = { unit: unit, skill: skill, item: item, role: "FREE", errors: 0 }
    [Ci::CombinedReplay::CAMPAIGN, Ci::DialogueReplay::CAMPAIGN].each do |campaign|
      combined = campaign == Ci::CombinedReplay::CAMPAIGN
      attempt = child_for_test.attempts.create!(subject: "maths", unit: unit[:code], skill: skill[:code],
        item_code: item[:code], number: 1, turn: campaign, kind: "FREE", outcome: "retry", campaign: campaign,
        correct: false, answer: "<", expected: item[:answer], feedback: item[:hint])
      message = { outil: "tableau_du", phrase: BAD_HINT }
      raw = JSON.pretty_generate(message: { content: combined ? JSON.generate(message) : BAD_HINT })
      choice = JSON.generate(message: { content: "", tool_calls: [{ function: { name: "tableau_du", arguments: {} } }] })
      tutor_with(body: combined ? raw : choice).new(attempt, task).call
      attempt.observe!(attempt.intervention.dig("selected", "name"), "affiche", nil, 0)
      speaker = Class.new(Ci::Speech) do
        define_method(:transmit) { |_body| Response.new(raw, "200") }
      end
      phrase = speaker.for_receipt(attempt, 0)
      log = attempt.exchanges.find_by!(stage: combined ? "choice" : "speech")
      assert_equal raw, log.response_body
      assert_equal ["rejected", Ci::PlaceValueCheck::REASON], [log.status, log.rejection]
      assert_equal "fallback", phrase[:source]
      assert_equal log.delivered_text, phrase[:text]
      refute_equal BAD_HINT, phrase[:text]
    end
  end
end
