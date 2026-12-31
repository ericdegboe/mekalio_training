require "test_helper"
require_relative "../../support/edition_variants"

class CiAnalogueTest < ActiveSupport::TestCase
  test "CI uses the three signed retries without exposing phonemic exercises" do
    User.create!(name: "CI", email: "ci-rc7@example.test", password: SecureRandom.hex(18), role: :admin)
    MekaV2::Importer.new.run!
    units = CurriculumUnit.includes(:grade_level).select { |u| u.grade_level.code == "CI" }
    items = Exercise.includes(:lesson, curriculum_unit: :grade_level).where(curriculum_unit: units).to_a
    assert_predicate items, :any?
    sealed = EditionVariants.all(items)
    assert_equal 3 * items.size, sealed.size
    items.each do |ex|
      data = MekaV2::Pupil::Analogue.resolve(ex)
      if MekaV2::Pupil::Voice.bindings(ex).any? { |clip| !MekaV2::Pupil::Voice.playable?(clip) }
        assert_nil data, ex.code
      else
        assert data, ex.code
        assert_equal sealed.fetch([ex.code, data.dig("template_defaults", "reference_seed")]), data, ex.code
        refute_equal ex.payload, data["payload"], ex.code
      end
    end
    changed = units.select { |u| MekaV2::CatalogueEditions.for_unit(u.code).any? { |v| v.edition == "coeur_609_d" } }
    assert_equal 53, changed.size if MekaV2::CatalogueEditions.index.key?("M-CI-G02")
    puts "CI · #{units.size} unités, #{items.size} références, #{sealed.size} variantes scellées, #{changed.size} unités D"
  end
end
