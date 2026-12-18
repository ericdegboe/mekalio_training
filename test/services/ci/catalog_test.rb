require "test_helper"

class Ci::CatalogTest < ActiveSupport::TestCase
  test "46 ordered units have distinct exercises, two assessments, and valid answers" do
    units = Ci::Catalog::SUBJECTS.keys.flat_map { |subject| Ci::Catalog.units(subject) }
    assert_equal 46, units.length
    assert_equal CiCurriculumImporter::UNITS.pluck(:code).sort, units.pluck(:code).sort
    codes = Set.new
    units.each do |unit|
      assert_operator unit[:skills].size, :>=, 2, unit[:code]
      unit[:skills].each do |skill|
        assert skill.values_at(:title, :method, :principle).all?(&:present?), skill[:code]
        assert_equal %w[ASMT IND PRAC RET], skill[:bank].keys.sort
        assert_operator skill[:bank]["ASMT"].length, :>=, 2
        skill[:items].each do |item|
          id = item.fetch(:code)
          assert codes.add?(id), id
          assert item.values_at(:prompt, :answer, :hint).all?(&:present?), id
          if item[:options]
            assert_equal item[:options].uniq, item[:options], id
            assert_operator item[:options].size, :>=, 2, id
            assert_includes item[:options], item[:answer], id
          else
            assert_match(/\A\d{1,3}\z/, item[:answer], id)
          end
          public_item = Ci::Catalog.public_item(item, "beef")
          assert_empty public_item.keys & %i[answer expected hint source principle solution], id
          assert_equal public_item, Ci::Catalog.public_item(item, "beef"), id
          assert_equal item[:options].sort, public_item[:options].sort if item[:options]
        end
      end
    end
  end

  test "the listening and silent reading tasks expose only the intended modality" do
    units = Ci::Catalog.units("lecture")
    first = units.first[:skills].first[:items].first
    assert first[:audio].include?(first[:prompt])
    assert first.dig(:scene, :people)
    refute_includes first[:prompt], first[:answer]
    units.flat_map { |unit| unit[:skills] }.flat_map { |skill| skill[:items] }.each do |item|
      scene = item.fetch(:scene)
      if scene.key?(:order)
        group = item[:answer].split(scene[:order])
        assert_equal group.permutation.map { |p| p.join(scene[:order]) }.uniq.sort, item[:options].sort
        assert item[:audio].present?
      elsif scene[:pictures]
        assert_equal item[:options].sort, scene[:pictures].map(&:first).sort
        assert scene[:pictures].all? { |name, icon| name.present? && icon.present? }
      elsif scene[:text] && !scene[:text].include?("___")
        assert_nil item[:audio], item[:code]
      elsif scene[:counter]
        assert_equal %w[1 2 3 4 5], item[:options].sort
      elsif scene[:line]
        assert_equal item[:options].sort, scene[:line].sort
      end
    end
  end
end
