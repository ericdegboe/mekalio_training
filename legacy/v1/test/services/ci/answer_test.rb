require "test_helper"
require_relative "service_support"

class Ci::AnswerTest < ActiveSupport::TestCase
  include Ci::ServiceSupport

  setup { @child = child_for_test }

  test "a submitted activity references the latest version in the exact CI chapter" do
    grade = GradeLevel.create!(code: "CI", name: "CI")
    Subject.create!(code: "lecture", name: "Lecture")
    notion = CiCurriculumImporter.notion_for!(code: "L01", title: "Découvrir le livre", grade: grade)
    versions = [1, 2].map do |n|
      CurriculumUnitVersion.create!(notion: notion, version_number: n, title: notion.name, status: "to_review",
        course: "Cours #{n}", exercises: "Jeux", assessment: "Bilan")
    end
    answer(task[:item][:answer])
    assert_equal versions.last, @child.attempts.sole.curriculum_unit_version
  end

  test "a help request has no answer, logs gestures, and a following success needs autonomy" do
    item = task[:item]
    gestures = { "gestes" => [{ "action" => "listen", "value" => "Jo" }] }
    help = answer("Aya", help: true, gestures: gestures)
    attempt = @child.attempts.sole
    assert_nil attempt.answer
    assert_nil attempt.correct
    assert_equal gestures, attempt.gestures
    assert_equal "retry", help[:outcome]
    assert_equal 2, help.dig(:next, :number)
    assert_equal item[:code], help.dig(:next, :item, :code)
    assert_empty attempt.exchanges
    assert_equal "hint", attempt.activity["intent"]
    assert_empty help.keys.map(&:to_s) & %w[expected answer request_body response_body]
    next_step = answer(item[:answer])
    assert_equal "assisted", next_step[:outcome]
    assert_equal "IND", next_step.dig(:next, :role)
    assert_no_difference ["Ci::Attempt.count", "Ci::Exchange.count"] do
      assert_raises(Ci::Answer::Invalid) { answer(nil, help: true) }
    end
    previous = task
    assert_no_difference "Ci::Exchange.count" do
      result = answer((previous[:item][:options] - [previous[:item][:answer]]).first)
      assert_equal "revisit", result[:outcome]
      assert_equal "PRAC", result.dig(:next, :role)
      assert_equal previous[:skill][:code], task[:skill][:code]
      assert_not_equal item[:code], task[:item][:code]
    end
  end

  test "invalid options, gestures or turns are rejected without advancing" do
    before = task
    assert_no_difference ["Ci::Attempt.count", "Ci::Exchange.count"] do
      assert_raises(Ci::Answer::Invalid) { answer("hors liste") }
      assert_raises(Ci::Answer::Invalid) { answer(before[:item][:answer], gestures: []) }
      assert_raises(Ci::Answer::Invalid) { answer(before[:item][:answer], gestures: { x: "x" * 8193 }) }
      sibling = @child.family.children.create!(nickname: "Autre")
      assert_raises(Ci::Answer::Stale) do
        Ci::Answer.new(sibling, "lecture", tutor: tutor_with).call(turn: before[:turn], answer: "Aya")
      end
    end
    assert_empty @child.reload.progress
    assert_equal before[:turn], task[:turn]
  end

  test "the fourth error demonstrates the answer and an independent attempt follows" do
    first = task[:item]
    wrong = (first[:options] - [first[:answer]]).first
    3.times do
      result = answer(wrong)
      assert_equal "retry", result[:outcome]
      refute_includes result[:feedback], first[:answer]
    end
    assert_equal "retry", answer(nil, help: true)[:outcome]
    result = answer(wrong)
    assert_equal "demonstrated", result[:outcome]
    assert_includes result[:feedback], first[:answer]
    assert_equal "IND", result.dig(:next, :role)
    assert_equal [1, 2, 3, 4, 5], @child.attempts.order(:id).pluck(:number)
  end

  test "assessments give no help, no model exchange and no answer on failure" do
    skills = Ci::Catalog.units("lecture").first[:skills]
    @child.update!(progress: { "lecture" => { "skills" => skills.to_h { |skill| [skill[:code], { "ind" => true }] } } })
    item = task[:item]
    assert_equal "ASMT", task[:role]
    assert_no_difference "Ci::Exchange.count" do
      assert_raises(Ci::Answer::Invalid) { answer(nil, help: true) }
      result = answer((item[:options] - [item[:answer]]).first)
      assert_equal "revisit", result[:outcome]
      refute_includes result[:feedback], item[:answer]
      assert_equal "PRAC", result.dig(:next, :role)
    end
  end
end

# Two independent PostgreSQL connections must see the same committed profile.
class Ci::ConcurrentAnswerTest < ActiveSupport::TestCase
  include Ci::ServiceSupport
  self.use_transactional_tests = false

  test "simultaneous submissions of the same turn advance and log exactly once" do
    child = child_for_test
    initial = Ci::Path.new(child, "lecture").current
    tutor = tutor_with
    gate = Queue.new
    ready = Queue.new
    workers = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          actor = Ci::Child.find(child.id)
          ready << true
          gate.pop
          Ci::Answer.new(actor, "lecture", tutor: tutor).call(turn: initial[:turn], answer: initial[:item][:answer])
          :accepted
        rescue Ci::Answer::Stale
          :stale
        end
      end
    end
    Timeout.timeout(10) { 2.times { ready.pop } }
    2.times { gate << true }
    assert_equal %i[accepted stale], workers.map(&:value).sort
    assert_equal "IND", Ci::Path.new(child.reload, "lecture").current[:role]
    assert_equal "accepted", child.attempts.sole.exchanges.sole.status
  ensure
    gate&.close
    workers&.each(&:join)
    child&.family&.destroy!
  end
end
