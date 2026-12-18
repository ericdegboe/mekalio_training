require "test_helper"

class Ci::LectureToolsTest < ActiveSupport::TestCase
  def tasks
    Ci::Catalog.units("lecture").flat_map do |unit|
      unit[:skills].flat_map do |skill|
        skill[:items].map do |item|
          { unit: unit, skill: skill, item: item, role: "FREE", number: 2, turn: "abcdef" }
        end
      end
    end
  end

  test "each reading activity offers independent safe choices for the harness" do
    names = Set.new
    all = tasks
    assert_equal 259, all.size
    all.each do |task|
      item = task.fetch(:item)
      list = Ci::LectureTools.options(task)
      assert_operator list.length, :>=, 2, item[:code]
      assert_equal list.pluck(:name).uniq, list.pluck(:name)
      # The source catalog can place the right option first. This must not
      # change what appears in the workshop or disclose the correction.
      altered = item.except(:answer, :hint, :source).merge(options: item[:options].reverse)
      assert_equal list, Ci::LectureTools.options(task.merge(item: altered, number: 4))
      list.each do |entry|
        names << entry[:name]
        assert_match(/\A[a-z]+(?:_[a-z]+)*\z/, entry[:name])
        assert_equal %i[data description name title], entry.keys.sort
        assert entry[:title].present? && entry[:description].present?
        data = entry[:data]
        assert_empty data.keys & %i[answer expected solution correct reveal hint]
        assert_operator JSON.generate(data).bytesize, :<, 1024
      end
    end
    assert_empty %w[livre_images frise_recit bande_syllabes cartes_lettres_sons rail_fusion phrase_a_trous] - names.to_a
    assert_empty Ci::LectureTools.options(item: { ui: "maths" })
  end

  test "listening may be slowed down but a printed passage is never read aloud" do
    tasks.each do |task|
      item = task.fetch(:item)
      options = Ci::LectureTools.options(task)
      listen = options.find { |o| o[:name] == "ecoute_lente" }
      assert_equal item[:audio] || item[:prompt], listen.dig(:data, :speech)
      if item.dig(:scene, :text) && !item[:audio]
        options.each do |tool|
          assert_nil tool[:data][:clips]
          assert_equal item[:prompt], tool[:data][:speech] if tool[:data][:speech]
        end
      end
      clips = options.filter_map { |tool| tool.dig(:data, :clips) }.first
      next unless clips
      assert_operator clips.length, :>=, 2
      assert clips.all? { |part| item[:audio].include?(part) && !part.include?(item[:prompt]) }
    end
  end

  test "assembly includes all repeated tiles without a completed sequence" do
    tasks.each do |task|
      item = task.fetch(:item)
      separator = item.dig(:scene, :order)
      next if separator.nil?
      tools = Ci::LectureTools.options(task)
      board = tools.find { |t| %w[rail_fusion phrase_a_trous ordonner_images].include?(t[:name]) }.fetch(:data)
      parts = board[:parts] || board[:pictures].map(&:first)
      assert_equal item[:answer].split(separator).sort, parts
      assert_nil board[:text]
      assert_nil board[:choices]
    end
  end

  test "visual syllable groupings preserve the written word and rhythm marks distinguish words from syllables" do
    tasks.each do |task|
      scene = task[:item][:scene]
      options = Ci::LectureTools.options(task)
      grouping = options.find { |entry| entry[:name] == "surligner_syllabes" }
      if grouping
        assert_equal scene[:text].split.last, grouping.dig(:data, :parts).join
      end
      next unless scene[:counter]
      band = options.find { |entry| entry[:name] == "bande_syllabes" }
      assert_equal scene[:counter], band.dig(:data, :unit)
      assert_equal %i[speech unit], band[:data].keys.sort
      example = options.find { |entry| entry[:name] == "rythme_temoin" }
      refute_includes task[:item][:audio], example.dig(:data, :parts).join(scene[:counter] == "mot" ? " " : "")
    end
  end
end
