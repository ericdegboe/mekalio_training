require "test_helper"
require_relative "service_support"

class Ci::TutorTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  setup { @child = child_for_test }

  test "the exact request exists before transport and the raw reply is preserved alongside the feedback" do
    raw_reply = JSON.pretty_generate(message: { content: "  Écoute le début de la phrase.  " }, done: true)
    transmitted = nil
    fake = native_tutor_with do |raw|
      transmitted = raw
      pending = @child.attempts.sole.exchanges.sole
      assert_equal "pending", pending.status
      assert_equal raw, pending.request_body
      assert_nil pending.response_body
      Response.new(raw_reply, "200")
    end
    first = task[:item]
    result = answer("Jo", tutor: fake)
    attempt = @child.attempts.reload.sole
    exchange = attempt.exchanges.sole
    assert_equal [200, "accepted", "meka"], [exchange.http_status, exchange.status, result[:guidance]]
    assert_equal raw_reply, exchange.response_body
    assert_equal transmitted, exchange.request_body
    assert_equal Ci::Tutor::ENDPOINT.to_s, exchange.endpoint
    assert_operator exchange.duration_ms, :>=, 0
    assert_equal "Écoute le début de la phrase.", result[:feedback]
    assert_equal result[:feedback], attempt.feedback
    assert_equal first[:source], attempt.activity["source"]
    body = JSON.parse(transmitted)
    assert_equal "meka-primary2-3:latest", body["model"]
    assert_equal false, body["stream"]
    assert_includes body["messages"].sole["content"], first[:audio]
    refute_includes transmitted, @child.nickname
    refute_includes transmitted, @child.family.email
    answer(first[:answer], tutor: native_tutor_with)
    history = JSON.parse(@child.attempts.order(:id).last.exchanges.sole.request_body)["messages"]
    assert_equal %w[user assistant user], history.pluck("role")
    assert_equal ["Jo", attempt.feedback], history.first(2).pluck("content")
  end

  test "answer leaks, false praise and truncated text are stored but never displayed" do
    initial = task[:item]
    [
      ["Choisis #{initial[:answer]}.", "stop", "Réponse dévoilée"],
      ["Bravo, tu as raison !", "stop", "Verdict contradictoire"],
      ["Rejoue l’enregistrement et", "length", "Réponse tronquée"]
    ].each do |reply, reason, rejection|
      raw = JSON.generate(message: { content: reply }, done_reason: reason)
      result = answer("Jo", tutor: native_tutor_with(body: raw))
      exchange = Ci::Attempt.find(result[:id]).exchanges.sole
      assert_equal raw, exchange.response_body
      assert_equal ["rejected", rejection], [exchange.status, exchange.rejection]
      assert_equal "fallback", result[:guidance]
      assert_not_equal reply, result[:feedback]
      refute_includes result[:feedback], initial[:answer]
    end
  end

  test "the bridge through ten keeps the verified steps private, including number words" do
    @child.update!(progress: { "maths" => { "active" => { "unit" => "M15", "index" => 0, "role" => "PRAC" } } })
    ["Écris 14.", "Écris quatorze.", "Essaie avec 9 + 1 = 11."].each do |feedback|
      fake = native_tutor_with(body: JSON.generate(message: { content: feedback }))
      cursor = Ci::Path.new(@child, "maths")
      result = Ci::Answer.new(@child, "maths", tutor: fake).call(turn: cursor.current[:turn], answer: "85")
      exchange = Ci::Attempt.find(result[:id]).exchanges.sole
      assert_equal "rejected", exchange.status
      assert_includes exchange.request_body, "9 + 1 = 10"
      assert_includes exchange.request_body, "10 + 4 = 14"
      assert_equal "fallback", result[:guidance]
      refute_match(/14|quatorze/i, result[:feedback])
      assert_empty result.dig(:next, :item).keys.map(&:to_s) & %w[solution answer etapes_verifiees]
    end
  end

  test "HTTP, JSON and network failures all retain the exact payload and advance safely" do
    cases = [
      [503, '{"error":"indisponible"}', /HTTP 503/],
      [200, 'non JSON', /JSON::ParserError/],
      [nil, nil, /Timeout::Error/]
    ]
    cases.each do |status, raw, error|
      fake = status ? native_tutor_with(code: status, body: raw) : native_tutor_with { raise Timeout::Error }
      result = answer("Jo", tutor: fake)
      exchange = Ci::Attempt.find(result[:id]).exchanges.sole
      assert_equal "error", exchange.status
      assert_match error, exchange.error
      assert JSON.parse(exchange.request_body).key?("messages")
      if status
        assert_equal [status, raw], [exchange.http_status, exchange.response_body]
      else
        assert_nil exchange.response_body
        assert_nil exchange.http_status
      end
      assert_equal "fallback", result[:guidance]
      assert result[:feedback].present?
      assert_equal "retry", result[:outcome]
    end
  end
end
