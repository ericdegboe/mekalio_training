require "test_helper"

class Ci::PrimaryProgrammeTest < ActiveSupport::TestCase
  setup do
    family = Ci::Family.create!(email: "progress@example.invalid", password: "valid-pass-123", consented_at: Time.current)
    @child = family.children.create!(nickname: "Awa", progress: { primary: { start: "CI", unlocked: "CI" } })
    @programme = Ci::PrimaryProgramme.new(@child)
  end

  test "the final CI assessment opens CP and a missed recall cannot take it away" do
    Ci::Catalog::SUBJECTS.each_key do |subject|
      path = Ci::Path.new(@child, subject)
      path.state["skills"] = path.units.flat_map { |u| u[:skills] }.to_h { |skill| [skill[:code], { "passed" => true }] }
      if subject == "pensee"
        last = path.units.last[:skills].last
        path.state["skills"][last[:code]] = { "ind" => true }
      end
      path.bump!
    end
    assert_equal "CI", @programme.highest
    path = Ci::Path.new(@child, "pensee")
    assert_equal "ASMT", path.current[:role]
    path.advance!(path.current, true)
    assert_equal "CP2", @programme.highest
    path = Ci::Path.new(@child, "pensee", today: Date.current + 4)
    assert_equal "RET", path.current[:role]
    path.advance!(path.current, false)
    assert_equal "CP2", @programme.highest
    assert_equal %w[CI CP2], @programme.catalogue.reject { |g| g[:locked] }.pluck(:key)
  end

  test "each unlocked grade needs every subject and CM2 ends the primary programme" do
    @child.update!(progress: { primary: { start: "CP2", unlocked: "CP2" } })
    Ci::PrimaryProgramme.grades.drop(1).each_with_index do |grade, index|
      ids = grade[:subjects].values.flatten.pluck("id")
      last = ids.pop
      @child.update!(progress: { primary: { unlocked: grade[:key], passed: @programme.passed + ids } })
      assert_equal grade[:key], @programme.highest
      choices = Ci::PrimaryProgramme.checks.fetch(last)[:choices]
      assert_not @programme.answer(last, choices.last)[:correct]
      assert_equal grade[:key], @programme.highest
      result = @programme.answer(last, choices.first)
      expected = Ci::PrimaryProgramme::GRADES.keys[index + 2]
      expected ? assert_equal(expected, result[:unlocked]) : assert_nil(result[:unlocked])
      assert_equal expected || "CM2", @programme.highest
    end
    assert_equal 282, @programme.passed.size
  end
end
