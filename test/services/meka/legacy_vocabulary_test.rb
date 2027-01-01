require "test_helper"

class LegacyVocabularyTest < ActiveSupport::TestCase
  test "read either lesson schema without changing receipts, nested values or field ids" do
    mapping = Meka::LegacyVocabulary::MAP.fetch("lesson")
    old = mapping.to_h { |key, value| [key, { "steps" => [value], "fields" => { key => 1 } }] }
    raw = JSON.generate(old)
    result = Meka::LegacyVocabulary.normalize("lesson", old.freeze)
    assert_equal %w[progressive_steps representations], result.keys.sort
    mapping.each { |key, value| assert_same old.fetch(key), result.fetch(value) }
    assert_equal result, Meka::LegacyVocabulary.normalize("lesson", result)
    assert_equal raw, JSON.generate(old)
    [result.merge(old), old.merge(result)].each do |mixed|
      assert_raises(ArgumentError) { Meka::LegacyVocabulary.normalize("lesson", mixed) }
    end
  end

  test "old card levels and approach export names are still available" do
    map = Meka::LegacyVocabulary::MAP
    assert_equal({ "progression_level" => 4 }, Meka::LegacyVocabulary.normalize("card", map.fetch("card").keys.first => 4))
    map.fetch("approaches").each do |key, name|
      assert_equal map.fetch("legacy_export").fetch(name), Meka::PrimaryAdapter::APPROACH_KEYS.fetch(key)
      assert_equal({ name => 3 }, Meka::LegacyVocabulary.normalize("approaches", key => 3))
    end
  end
end
