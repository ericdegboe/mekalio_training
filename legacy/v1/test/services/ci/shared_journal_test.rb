# frozen_string_literal: true

require "test_helper"
require_relative "service_support"

class Ci::SharedJournalTest < ActionDispatch::IntegrationTest
  include Ci::ServiceSupport

  setup do
    raise "Tests CI réservés à la base de test" unless Rails.env.test?
    child = child_for_test
    sibling = child.family.children.create!(nickname: "Awa")
    @source = success(child, "Bravo, tu as bien regardé la table.")
    @shared = success(sibling, "Cette demande devait être regroupée.")
    assert_equal @source.exchanges.sole.id, @shared.activity.fetch("exchange_id")
    post ci_connexion_path, params: { email: child.family.email, password: "un-mot-de-passe-test" }
    assert_redirected_to ci_root_path
  end

  test "the source and sibling show the same exact request and response but count a single call" do
    exchange = @source.exchanges.sole
    get ci_journal_path
    assert_response :success
    assert_equal %w[2 0 0 1], css_select(".cj-counts strong").map(&:text)
    assert_select ".cj-attempt", count: 2
    [@source, @shared].each do |attempt|
      assert_equal [exchange.request_body, exchange.response_body],
        css_select("#tentative-#{attempt.id} .cj-call pre").map(&:text)
    end
    assert_select "#tentative-#{@shared.id} .cj-meta", text: /compté une seule fois/
    assert_select "#tentative-#{@shared.id} .cj-result", text: /réponse partagée/

    get ci_journal_path, params: { child_id: @shared.child_id }
    assert_response :success
    assert_equal %w[1 0 0 0], css_select(".cj-counts strong").map(&:text)
    assert_select "#tentative-#{@source.id}", count: 0
    assert_equal [exchange.request_body, exchange.response_body], css_select(".cj-call pre").map(&:text)
  end

  test "another family’s shared references and raw payloads stay private even with a stale reference" do
    outsider = child_for_test
    foreign = success(outsider, "Bravo pour ton observation du panier.")
    foreign_copy = success(outsider.family.children.create!(nickname: "Tala"), "Demande identique.")
    foreign_call = foreign.exchanges.sole
    assert_equal foreign_call.id, foreign_copy.activity.fetch("exchange_id")

    get ci_journal_path, params: { child_id: foreign_copy.child_id }
    assert_response :success
    assert_select ".cj-attempt", count: 0
    assert_select ".cj-call", count: 0
    refute_includes response.body, foreign.feedback

    # A stale link in persisted data must still be scoped to the signed-in family.
    @shared.update!(activity: @shared.activity.merge("exchange_id" => foreign_call.id))
    get ci_journal_path, params: { child_id: @shared.child_id }
    assert_response :success
    assert_select "#tentative-#{@shared.id}", count: 1
    assert_select ".cj-call", count: 0
    refute_includes response.body, foreign.feedback
    refute_includes response.body, foreign_copy.child.nickname
  end

  private

  def success(child, reply)
    current = Ci::Path.new(child, "maths").current
    double = tutor_with(body: JSON.generate(message: { content: reply }))
    result = Ci::Answer.new(child, "maths", tutor: double).call(
      turn: current[:turn], answer: current.dig(:item, :answer))
    child.attempts.find(result[:id])
  end
end
