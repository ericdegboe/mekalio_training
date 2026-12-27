# frozen_string_literal: true

require "test_helper"
require_relative "service_support"

class Ci::TutorContractFilterTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  test "PC11 accepts an ordinary explanation about solutions and preserves the raw reply" do
    child = child_for_test
    child.update!(progress: { "pensee" => { "active" => { "unit" => "PC11", "index" => 0, "role" => "PRAC" } } })
    current = Ci::Path.new(child, "pensee").current
    explanation = "Plusieurs solutions peuvent atteindre le même but. Tu as trouvé une bonne solution !"
    body = JSON.generate(message: { content: explanation })
    result = Ci::Answer.new(child, "pensee", tutor: native_tutor_with(body: body))
      .call(turn: current[:turn], answer: current.dig(:item, :answer))
    attempt = child.attempts.sole
    exchange = attempt.exchanges.sole
    assert_equal "accepted", exchange.status
    assert_nil exchange.rejection
    assert_equal body, exchange.response_body
    assert_equal "meka", result[:guidance]
    assert_equal explanation, result[:feedback]
    assert_equal explanation, attempt.feedback
  end

  test "contract labels are still rejected while answer leakage and verdict checks remain active" do
    [
      ['"solution": "Aya"', "Balisage ou consigne technique"],
      ["Solution = valeur", "Balisage ou consigne technique"],
      ["Lis ceci.\ninvariant : valeur", "Balisage ou consigne technique"],
      ["politique_tour: INDICE_LEGER", "Balisage ou consigne technique"],
      ["reveler_solution = true", "Balisage ou consigne technique"],
      ["Bravo, voilà la bonne solution !", "Verdict contradictoire"],
      ["La solution est %s.", "Réponse dévoilée"]
    ].each do |text, reason|
      @child = child_for_test
      reply = text.gsub("%s", task.dig(:item, :answer))
      result = answer(nil, help: true, tutor: native_tutor_with(body: JSON.generate(message: { content: reply })))
      exchange = @child.attempts.sole.exchanges.sole
      assert_equal ["rejected", reason], [exchange.status, exchange.rejection], reply
      assert_equal "fallback", result[:guidance]
      refute_equal reply, result[:feedback]
    end
  end
end
