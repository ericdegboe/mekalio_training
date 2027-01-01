# frozen_string_literal: true

require "test_helper"

class Ci::CriticalThinkingToolsTest < ActiveSupport::TestCase
  def tasks
    Ci::Catalog.units("pensee").flat_map do |unit|
      unit[:skills].flat_map do |skill|
        skill[:items].map { |item| { unit: unit, skill: skill, item: item, role: "FREE", number: 2 } }
      end
    end
  end

  test "all twelve units have accessible options with no server verdict or delayed outcome" do
    all = tasks
    assert_equal 133, all.size
    assert_equal 12, all.map { |task| task[:unit][:code] }.uniq.size
    names = Set.new
    all.each do |task|
      list = Ci::CriticalThinkingTools.options(task)
      assert_operator list.size, :>=, 2
      assert_equal list.pluck(:name).uniq, list.pluck(:name)
      list.each do |entry|
        assert_equal %i[data description name title], entry.keys.sort
        names << entry[:name]
        assert_match(/\A[a-z]+(?:_[a-z0-9]+)*\z/, entry[:name])
        assert entry[:title].present?
        assert entry[:description].present?
        assert_equal 2, entry[:data][:steps].size
        assert_operator JSON.generate(entry[:data]).bytesize, :<, 1024
        assert_empty entry[:data].keys & %i[answer hint correct expected reveal results result inside stop film]
      end
    end
    assert_empty %w[basculer_camera_vue_entiere afficher_butee_alignement surligner_badges_differences] - names.to_a
    assert_empty Ci::CriticalThinkingTools.options(item: { ui: "lecture" })
  end

  test "the workshops are independent of the answer, hidden observations and submission count" do
    tasks.each do |task|
      item = task[:item]
      altered = item.except(:answer, :hint, :source).merge(
        options: item.fetch(:options).reverse, scene: item[:scene].except(:stop, :result, :results, :inside, :film))
      # Film presence selects an intervention, its contents never do.
      altered[:scene][:film] = "other" if item.dig(:scene, :film)
      assert_equal Ci::CriticalThinkingTools.options(task), Ci::CriticalThinkingTools.options(task.merge(item: altered, number: 4))
    end
  end

  test "truncated objects stay hidden and no workshop has an implicit completed record" do
    tasks.each do |task|
      scene = task.dig(:item, :scene)
      options = Ci::CriticalThinkingTools.options(task)
      if scene[:type] == "align" && scene[:lengths].nil?
        options.each { |tool| assert_nil tool[:data].fetch(:lengths) }
      elsif scene[:type] == "tests"
        book = options.find { |tool| tool[:data][:tests] }
        assert_equal scene[:labels], book[:data][:cards]
        assert_equal scene[:tests], book[:data][:tests]
        assert_equal %i[cards steps tests], book[:data].keys.sort
      end
    end
  end
end
