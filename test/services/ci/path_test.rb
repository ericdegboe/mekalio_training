require "test_helper"

class Ci::PathTest < ActiveSupport::TestCase
  # Keep these transition tests in memory. Persistence and locks are exercised
  # by AnswerTest on PostgreSQL, with the same real catalog.
  Profile = Struct.new(:id, :progress, :nickname, :avatar) do
    def update!(progress:)
      self.progress = progress.deep_dup
    end
  end

  setup do
    @profile = Profile.new(1, {}, "Lili", 0)
    @today = Date.current
  end

  def path(subject = "lecture", date: @today)
    Ci::Path.new(@profile, subject, today: date)
  end

  def step(role, success = true)
    cursor = path
    current = cursor.current
    assert_equal role, current[:role]
    cursor.advance!(current, success)
  end

  def prepare_bilan
    path.units.first[:skills].each do
      step("PRAC")
      step("IND")
    end
  end

  test "the last essential skill gates each of the 46 levels and a completed subject ends" do
    Ci::Catalog::SUBJECTS.each_key do |subject|
      skills = {}
      units = path(subject).units
      units.each_with_index do |unit, index|
        unit[:skills].each { |skill| skills[skill[:code]] = { "passed" => true } }
        last = unit[:skills].last[:code]
        skills[last] = { "ind" => true }
        @profile.progress[subject] = { "skills" => skills.deep_dup }
        cursor = path(subject)
        assert_equal index, cursor.first_open
        assert_equal [unit[:code], "ASMT", last], [cursor.payload[:unit], cursor.current[:role], cursor.current[:skill][:code]]
        assert cursor.summary[:levels][index + 1][:locked] if index + 1 < units.size
        cursor.advance!(cursor.current, true)
        assert_equal index + 1, path(subject).summary[:completed]
        skills[last] = { "passed" => true }
      end
      assert_equal({ finished: true }, path(subject).payload)
    end
    assert_nil Ci::Path.overview(@profile)[:recommended]
  end

  test "a failed assessment reopens only that skill and uses a different form after practice" do
    assert_raises(ArgumentError) { path.review!("L01") }
    prepare_bilan
    step("ASMT")
    failed = path.current
    assert_equal "revisit", step("ASMT", false)
    assert_equal failed[:skill][:code], path.current[:skill][:code]
    assert path.mastered?(path.units.first[:skills].first)
    refute path.mastered?(failed[:skill])
    step("PRAC")
    step("IND")
    assert_equal "ASMT", path.current[:role]
    assert_not_equal failed[:item][:code], path.current[:item][:code]
    assert_equal 0, path.summary[:completed]
    path.units.first[:skills].drop(1).each { step("ASMT") }
    assert_equal "L02", path.payload[:unit]
    assert_equal "M01", path("maths").payload[:unit]
    assert_equal "PC01", path("pensee").payload[:unit]
  end

  test "a recall interrupts neither active practice nor the following autonomous step" do
    prepare_bilan
    path.units.first[:skills].size.times { step("ASMT") }
    assert_equal 0, path(date: @today + 2).summary[:due]
    step("PRAC", false)
    @today += 3
    assert_equal path.units.first[:skills].size, path.summary[:due]
    assert_equal "L02", path.payload[:unit]
    step("PRAC")
    step("IND")
    assert_equal "L01", path.payload[:unit]
    assert_raises(ArgumentError) { path.review!("L01") }
    first = path.current[:skill]
    step("RET")
    assert path.status(first)["confirmed"]
    assert_nil path.status(first)["due"]
    second = path.current[:skill]
    assert_equal "revisit", step("RET", false)
    assert_equal second[:code], path.current[:skill][:code]
    assert_equal "PRAC", path.payload[:role]
    refute path.mastered?(second)
    assert path.mastered?(first)
    refute path.summary[:levels][1][:locked]
  end

  test "free practice of an unlocked level leaves its assessment and recall date unchanged" do
    prepare_bilan
    path.units.first[:skills].size.times { step("ASMT") }
    before = path.state.fetch("skills").deep_dup
    path.review!("L01")
    assert_raises(ArgumentError) { path.review!("L01") }
    path.units.first[:skills].size.times { step("FREE") }
    assert_equal before, path.state.fetch("skills")
    assert_equal "L02", path.payload[:unit]
  end

  test "successive reviews rotate the practice items without using an assessment or changing mastery" do
    prepare_bilan
    path.units.first[:skills].size.times { step("ASMT") }
    before = path.state.fetch("skills").deep_dup
    items = 4.times.map do
      path.review!("L01")
      codes = path.units.first[:skills].map do
        code = path.current[:item][:code]
        step("FREE")
        code
      end
      assert_equal before, path.state.fetch("skills")
      codes.first
    end
    assert_equal 4, items.uniq.length
    assert items.all? { |id| id.match?(/-(IND|PRAC)-/) }
    assert_equal "L02", path.payload[:unit]
  end
end
