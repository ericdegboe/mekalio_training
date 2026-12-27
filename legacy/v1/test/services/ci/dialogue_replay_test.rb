require "test_helper"
require_relative "service_support"

class Ci::DialogueReplayTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  # Exercise a complete queue through Answer with two authentic catalogue items.
  class ShortReplay < Ci::DialogueReplay
    def self.plan(...) = super.first(2)
  end

  class ShortAnswer < Ci::Answer
    def self.path_class(_replay) = ShortReplay
  end

  test "each item has four distinct profiles with one target each and paired neighbours stay together" do
    Ci::Catalog::SUBJECTS.each_key do |subject|
      expected = Ci::Catalog.units(subject).flat_map { |unit| unit[:skills].flat_map { |s| s[:items].pluck(:code) } }
      plans = 10.times.map do |slot|
        Ci::DialogueReplay.plan(subject, slot).to_h { |entry| [entry[:item][:code], entry[:target_errors]] }
      end
      assert_equal expected.sort, plans.flat_map(&:keys).uniq.sort
      expected.each_slice(2).with_index do |pair, i|
        first = plans.map { |plan| plan[pair.first] }
        assert_equal [1, 2, 3, 4], first.compact.sort
        assert first.each_index.all? { |slot| first[slot].nil? || slot / 5 == i % 2 }
        assert_equal first, plans.map { |plan| plan[pair.last] } if pair.size == 2
      end
      assert_equal [1, 2, 3, 4, nil], plans.first(5).map { |plan| plan[expected[0]] }
      assert_equal [nil, 1, 2, 3, 4], plans.first(5).map { |plan| plan[expected[4]] }
    end
  end

  test "only the first ten demonstration profiles after completing the subject can enter" do
    child = child_for_test
    assert_raises(ActiveRecord::RecordNotFound) { Ci::DialogueReplay.new(child, "lecture") }
    child.family.update!(demonstration: true)
    child.update!(progress: progress)
    assert_raises(Ci::Answer::Invalid) { Ci::DialogueReplay.new(child, "lecture") }
    others = 10.times.map { |i| child.family.children.create!(nickname: "Profil #{i}") }
    assert Ci::DialogueReplay.new(child, "lecture").current
    assert_raises(Ci::Answer::Invalid) { Ci::DialogueReplay.new(others.first, "lecture") }
    others.last.update!(progress: progress)
    assert_raises(Ci::Answer::Invalid) { Ci::DialogueReplay.new(others.last, "lecture") }
    assert_raises(Ci::Answer::Invalid) { Ci::DialogueReplay.new(child, "lecture").review!("L01") }
  end

  test "the four targets leave the real verdicts, curriculum and other campaigns intact" do
    profiles.first(4).each_with_index do |child, i|
      target = i + 1
      cursor = Ci::DialogueReplay.new(child, "lecture")
      original = cursor.payload
      assert_equal [2, target, 1], original.values_at(:replay, :target_errors, :number)
      assert_equal "L01.1-PRAC-1 · objectif #{target} erreur#{'s' if target > 1}", original[:label]
      assert_not original[:item].key?(:answer)
      service = Ci::Answer.new(child, "lecture", replay: 2, tutor: tutor_with)
      target.times do |n|
        payload = Ci::DialogueReplay.new(child, "lecture").payload
        assert_equal n + 1, payload[:number]
        result = service.call(turn: payload[:turn], answer: "Jo")
        assert_equal n == 3 ? "demonstrated" : "retry", result[:outcome]
        assert_equal result[:next][:turn], Ci::DialogueReplay.new(child, "lecture").payload[:turn]
      end
      if target < 4
        result = service.call(turn: Ci::DialogueReplay.new(child, "lecture").payload[:turn], answer: "Aya")
        assert_equal "assisted", result[:outcome]
      end
      assert_equal 2, Ci::DialogueReplay.new(child, "lecture").payload[:index]
      assert_raises(Ci::Answer::Stale) { service.call(turn: original[:turn], answer: "Aya") }
      child.attempts.each do |attempt|
        assert_equal Ci::DialogueReplay::CAMPAIGN, attempt.campaign
        assert_equal target, attempt.activity.fetch("target_errors")
        attempt.exchanges.each { |e| refute_match(/target_errors|objectif [1-4] erreur/, e.request_body) }
      end
      assert_equal progress, child.reload.progress
      assert_equal 1, Ci::Replay.new(child, "lecture").payload[:index]
    end
  end

  test "first-try success and extra errors are preserved and requeued in completion order" do
    child = profiles.first
    service = ShortAnswer.new(child, "lecture", replay: 2, tutor: tutor_with)
    cursor = -> { ShortReplay.new(child, "lecture").payload }
    submit = ->(answer) { service.call(turn: cursor.call.fetch(:turn), answer: answer) }
    original = cursor.call
    assert_equal "correct", submit.call("Aya")[:outcome]
    assert_equal [2, 3], cursor.call.values_at(:index, :total)
    2.times { assert_equal "retry", submit.call("Léa")[:outcome] }
    assert_equal "assisted", submit.call("Sami")[:outcome]
    again = cursor.call
    assert_equal [3, 4, 1], again.values_at(:index, :total, :number)
    assert_equal original[:item][:code], again[:item][:code]
    assert_not_equal original[:turn], again[:turn]
    assert_not again.key?(:workshop)
    assert_equal "retry", submit.call("Binta")[:outcome]
    assert_equal "assisted", submit.call("Aya")[:outcome]
    assert_equal [4, 4, 1], cursor.call.values_at(:index, :total, :number)
    assert_equal "retry", submit.call("Awa")[:outcome]
    assert_equal "assisted", submit.call("Sami")[:outcome]
    assert cursor.call[:finished]
    assert_equal %w[Aya Léa Léa Sami Binta Aya Awa Sami], child.attempts.order(:id).pluck(:answer)
    assert_equal [1, 1, 2, 3, 1, 2, 1, 2], child.attempts.order(:id).pluck(:number)
    assert_equal progress, child.reload.progress
  end

  test "a request for help is not an incorrect answer" do
    child = profiles.first
    service = ShortAnswer.new(child, "lecture", replay: 2, tutor: tutor_with)
    cursor = -> { ShortReplay.new(child, "lecture").current }
    service.call(turn: cursor.call[:turn], answer: nil, help: true)
    assert_equal [2, 0], cursor.call.values_at(:number, :errors)
    service.call(turn: cursor.call[:turn], answer: "Jo")
    assert_equal [3, 1], cursor.call.values_at(:number, :errors)
    result = service.call(turn: cursor.call[:turn], answer: "Aya")
    assert_equal [2, 2], result[:next].values_at(:index, :total)
  end

  private

  def progress
    skills = Ci::Catalog.units("lecture").flat_map { |unit| unit[:skills] }
    { "lecture" => { "skills" => skills.to_h { |s| [s[:code], { "passed" => true }] } } }
  end

  def profiles
    child = child_for_test
    child.family.update!(demonstration: true)
    child.update!(progress: progress)
    [child] + 9.times.map { |i| child.family.children.create!(nickname: "Profil #{i}", progress: progress) }
  end
end
