require "test_helper"
require_relative "service_support"

class Ci::SceneFeedbackTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  def submit_at(unit, index, text, wrong: false)
    child = child_for_test
    child.update!(progress: { "maths" => { "active" => { "unit" => unit, "index" => index, "role" => "PRAC" } } })
    t = Ci::Path.new(child, "maths").current
    fake = native_tutor_with(body: JSON.generate(message: { content: text }))
    Ci::Answer.new(child, "maths", tutor: fake).call(turn: t[:turn], answer: wrong ? "85" : t.dig(:item, :answer))
    child.attempts.sole.exchanges.sole
  end

  test "the workshop props and alternative fruit never replace the correct spatial target" do
    assert_equal "rejected", submit_at("M01", 5, "Bravo, c’est la mangue qui est loin.").status
    assert_equal "accepted", submit_at("M01", 5, "Bravo, c’est l’orange qui est le plus loin de la maison !").status
    assert_equal "rejected", submit_at("M01", 4, "Bravo, le ballon est bien derrière le chien !").status
  end

  test "a count of sounds cannot be invented even when it differs from the expected number" do
    child = child_for_test
    child.update!(progress: { "lecture" => { "active" => { "unit" => "L02", "index" => 0, "role" => "PRAC" } } })
    t = Ci::Path.new(child, "lecture").current
    fake = native_tutor_with(body: JSON.generate(message: { content: "Ça fait deux petits morceaux." }))
    Ci::Answer.new(child, "lecture", tutor: fake).call(turn: t[:turn], answer: "4")
    assert_equal "Décompte prématuré", child.attempts.sole.exchanges.sole.rejection
  end

  test "educational comparison symbols are not HTML" do
    assert_equal "accepted", submit_at("M06", 0, "Bravo, c’est bien le signe < !").status
    assert_equal "rejected", submit_at("M06", 0, "Bravo, c’est bien le signe > !").status
    assert_equal "rejected", submit_at("M06", 0, "<b>Très bien !</b>").status
  end

  test "the mango scene and its immediate objective are explicit and unrelated objects trigger a fallback" do
    reply = "Pose les cailloux sur la table."
    exchange = submit_at("M15", 0, reply, wrong: true)
    assert_equal "rejected", exchange.status
    assert_includes exchange.request_body, "9 mangues"
    assert_includes exchange.request_body, "5 mangues"
    assert_equal reply, JSON.parse(exchange.response_body).dig("message", "content")
    refute_equal reply, exchange.attempt.feedback
  end

  test "an exact payment cannot be turned into a change-making exercise" do
    exchange = submit_at("M22", 5, "Je te donne 10 francs, et tu me rends la monnaie avec les pièces.")
    assert_equal "rejected", exchange.status
    assert_includes exchange.rejection, "prix exact"
    assert_equal "accepted", submit_at("M22", 5, "Choisis les pièces pour avoir la somme exacte.").status
  end

  test "a gap counts individual steps" do
    assert_equal "rejected", submit_at("M16", 1, "Combien de paquets de dix manque-t-il ?").status
    assert_equal "accepted", submit_at("M16", 1, "On compte les pas à partir du premier nombre.").status
  end

  test "the feedback references the two days just compared" do
    child = child_for_test
    child.update!(progress: { "maths" => { "active" => { "unit" => "M22", "index" => 4, "role" => "FREE" } } })
    cursor = Ci::Path.new(child, "maths").current
    assert_equal "mardi", cursor.dig(:item, :answer)
    reply = Ci::Answer.new(child, "maths", tutor: native_tutor_with).call(turn: cursor[:turn], answer: "lundi")
    result = Ci::Answer.new(child, "maths", tutor: native_tutor_with).call(turn: reply.dig(:next, :turn), answer: "mardi")
    assert_includes result[:feedback], "Mardi vient juste avant mercredi."
  end

  test "a sum of three terms is checked as a whole and values differ from coin counts" do
    assert_equal "accepted", submit_at("M22", 6, "En bas, 1 + 1 + 1 = 3 francs. Tu as 5 francs en haut.").status
    assert_equal "Calcul contradictoire", submit_at("M22", 6, "En bas, 1 + 1 + 1 = 2 francs.").rejection
    assert_equal "Confusion entre nombre et valeur des pièces", submit_at("M22", 6, "Il y a 5 pièces en haut.").rejection
    assert_equal "rejected", submit_at("M22", 3, "On compte les rangées, plus de rangées, plus d’eau.").status
    assert_equal "rejected", submit_at("M06", 0, "Bravo, c’est le signe « > » !").status
  end
end
