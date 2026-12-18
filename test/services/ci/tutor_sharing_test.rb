# frozen_string_literal: true

require "test_helper"
require_relative "service_support"

class Ci::TutorSharingTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  setup do
    raise "Tests CI réservés à la base de test" unless Rails.env.test?
    @child = child_for_test
    @requests = []
    @tutor = tutor_with do |raw|
      @requests << raw
      Response.new(JSON.generate(message: { content: "Observe chaque détail de l’image." }), "200")
    end
  end

  test "identical first successes share the accepted exchange for less than fifteen seconds from the source" do
    start = Time.current.change(usec: 0)
    travel_to start
    source = submit(@child, gestures: { "temps_ms" => 4200 })
    exchange = source.exchanges.sole
    assert_equal "accepted", exchange.status
    assert_equal "meka", source.guidance

    travel_to start + 14.seconds
    sibling = @child.family.children.create!(nickname: "Sam")
    reused = submit(sibling, gestures: { "temps_ms" => 7600 })
    assert_equal [exchange.request_body], @requests
    assert_equal "shared", reused.guidance
    assert_equal exchange.id, reused.activity["exchange_id"]
    assert_equal source.feedback, reused.feedback
    assert_empty reused.exchanges
    assert_not_equal source.turn, reused.turn
    assert_equal [4200, 7600], [source, reused].map { |attempt| attempt.gestures.fetch("temps_ms") }
    assert_equal "IND", Ci::Path.new(sibling.reload, "maths").current[:role]

    # The cache lifetime must not be extended by the sibling's hit.
    travel_to start + 15.seconds
    expired = submit(@child.family.children.create!(nickname: "Noa"))
    assert_equal "meka", expired.guidance
    assert_not_equal exchange.id, expired.exchanges.sole.id
    assert_equal [exchange.request_body, exchange.request_body], @requests
  end

  test "the same request in two families makes two calls and never borrows the other family’s feedback" do
    first = submit(@child)
    other = child_for_test
    second = submit(other)
    assert_equal 2, @requests.size
    assert_equal @requests.first, @requests.last
    assert_equal ["meka", "meka"], [first.guidance, second.guidance]
    refute_equal first.exchanges.sole.id, second.exchanges.sole.id
    [first, second].each do |source|
      sibling = source.child.family.children.create!(nickname: "Sam")
      assert_equal source.exchanges.sole.id, submit(sibling).activity.fetch("exchange_id")
    end
    assert_equal 2, @requests.size
  end

  test "a stale cache entry pointing outside the family must not authorize feedback reuse" do
    other = submit(child_for_test)
    foreign = other.exchanges.sole
    key = Digest::SHA256.hexdigest("#{@child.family_id}/#{foreign.request_body}")
    Ci::Tutor::RECENT.write(key, foreign.id)
    local = submit(@child)
    assert_equal [foreign.request_body, foreign.request_body], @requests
    assert_equal "meka", local.guidance
    assert_nil local.activity["exchange_id"]
    refute_equal foreign.id, local.exchanges.sole.id
  ensure
    Ci::Tutor::RECENT.delete(key) if key
  end

  test "hints, mistakes and successes with identical prior history stay individual" do
    sibling = @child.family.children.create!(nickname: "Sam")
    attempts = [@child, sibling].map do |child|
      [submit(child, help: true), submit(child, wrong: true), submit(child)]
    end
    assert_equal 6, @requests.size
    assert_equal @requests.first(3), @requests.last(3)
    assert_equal %w[retry retry assisted], attempts.first.map(&:outcome)
    assert_equal 6, attempts.flatten.map { |attempt| attempt.exchanges.sole.id }.uniq.size
    assert_equal ["meka"], attempts.flatten.map(&:guidance).uniq
  end

  test "an invented demonstration is kept in the audit trail, never shown or shared" do
    text = "Je te montre la table avec mes mains."
    raw = JSON.generate(message: { content: text })
    rejected = submit(@child, tutor: tutor_with(body: raw))
    exchange = rejected.exchanges.sole
    assert_equal raw, exchange.response_body
    assert_equal "rejected", exchange.status
    assert_equal "Geste de MEKA absent de l’écran", exchange.rejection
    assert_equal "fallback", rejected.guidance
    refute_includes rejected.feedback, text

    sibling = @child.family.children.create!(nickname: "Sam")
    allowed = "Touche le fruit avec ton doigt."
    next_attempt = submit(sibling, tutor: tutor_with(body: JSON.generate(message: { content: allowed })))
    assert_equal "meka", next_attempt.guidance
    assert_equal allowed, next_attempt.feedback
    assert_equal exchange.request_body, next_attempt.exchanges.sole.request_body
  end

  test "a failed transport leaves the next sibling free to retry the identical request" do
    failed = submit(@child, tutor: tutor_with { raise Timeout::Error })
    assert_equal "error", failed.exchanges.sole.status
    assert_equal "fallback", failed.guidance
    retry_attempt = submit(@child.family.children.create!(nickname: "Sam"))
    assert_equal "meka", retry_attempt.guidance
    assert_equal [failed.exchanges.sole.request_body], @requests
  end

  private

  def submit(child, tutor: @tutor, gestures: {}, help: false, wrong: false)
    task = Ci::Path.new(child, "maths").current
    item = task.fetch(:item)
    value = wrong ? (item.fetch(:options) - [item.fetch(:answer)]).first : item.fetch(:answer)
    result = Ci::Answer.new(child, "maths", tutor: tutor).call(
      turn: task[:turn], answer: help ? nil : value, gestures: gestures, help: help)
    child.attempts.find(result[:id])
  end
end

# The second connection needs to see the first child's committed attempt while
# the model response is still in flight. Only this test opts out of rollback.
class Ci::ConcurrentTutorSharingTest < ActiveSupport::TestCase
  include Ci::ServiceSupport
  self.use_transactional_tests = false

  test "two simultaneous sibling successes wait for one accepted exchange" do
    raise "Tests CI réservés à la base de test" unless Rails.env.test?
    first = child_for_test
    sibling = first.family.children.create!(nickname: "Awa")
    calls, release = Queue.new, Queue.new
    workers = []
    tutor = tutor_with do |raw|
      calls << raw
      release.pop
      Response.new(JSON.generate(message: { content: "Bravo, tu as bien regardé." }), "200")
    end
    run = lambda do |child|
      workers << Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          current = Ci::Path.new(child, "maths").current
          Ci::Answer.new(child, "maths", tutor: tutor).call(turn: current[:turn], answer: current.dig(:item, :answer))
        end
      end
    end

    Timeout.timeout(10) do
      run.call(first)
      request = calls.pop
      run.call(sibling)
      # Wait for both records, not a fixed delay or an assumption about thread scheduling.
      Ci::Attempt.uncached do
        sleep 0.01 until first.family.attempts.where(guidance: "pending").count == 2
      end
      release.close
      source, copy = workers.map(&:value)
      assert_equal ["meka", "shared"], [source[:guidance], copy[:guidance]]
      assert_empty calls
      exchange = first.attempts.sole.exchanges.sole
      assert_equal request, exchange.request_body
      assert_equal exchange.id, sibling.attempts.sole.activity.fetch("exchange_id")
    end
  ensure
    release&.close
    workers&.each(&:join)
    first&.family&.destroy!
  end
end
