# frozen_string_literal: true

require "test_helper"

class Meka::CiAdapterTest < ActiveSupport::TestCase
  test "the full CI catalogue round-trips to the same browser items without changing bank roles" do
    native = {}
    Ci::Catalog::SUBJECTS.each_key do |subject|
      Ci::Catalog.units(subject).each do |unit|
        unit[:skills].each do |skill|
          skill[:items].each do |item|
            native[item[:code]] = [unit[:code], skill[:code], item]
          end
        end
      end
    end

    count = 0
    units = Set.new
    Meka::CiAdapter.each do |exercise|
      unit_code, skill_code, item = native.delete(exercise.code)
      assert item, "Unknown or duplicate CI variant"
      assert_equal "CI-#{unit_code}", exercise.unit
      assert_equal skill_code, exercise.source[:skill_code]
      assert_equal item[:kind], exercise.role
      assert exercise.correction[:answer] == item[:answer], "Lost answer during CI projection"
      assert Meka::CiAdapter.browser_item(exercise, "beef") == Ci::Catalog.public_item(item, "beef"),
        "The projected CI item differs from the native renderer input"
      restored = Meka::Exercise.from_record(JSON.parse(JSON.generate(exercise.record)))
      assert exercise.record == restored.record, "CI record changed after serialization"
      assert exercise.revision == restored.revision, "CI revision changed after serialization"
      assert Meka::CiAdapter.browser_item(restored, "beef") == Ci::Catalog.public_item(item, "beef"),
        "The restored CI item differs from the native renderer input"
      public_data = exercise.public_step
      assert_empty public_data.keys & %i[source correction renderer pedagogy answer]
      assert_empty public_data.fetch(:visual, {}).keys & %i[answer stop inside film result results moved]
      assert_equal item[:options].present?, public_data.dig(:interaction, :fields, 0).key?(:options)
      units << exercise.unit
      count += 1
    end
    assert_equal 0, native.size
    assert_equal 46, units.size
    assert_equal 1_008, count
  end

  test "future observations remain private and affect the revision" do
    synthetic = { type: "track", markers: %w[A B], stop: "future", inside: "secret", result: "hidden",
                  answer: "forbidden", extra: "not an observable field" }
    original = build("pensee", "PC01", scene: synthetic)
    changed = build("pensee", "PC01", scene: synthetic.merge(stop: "changed"))
    assert_not_equal original.revision, changed.revision
    assert_equal({ type: "track", markers: %w[A B] }, original.public_step[:visual])
    browser = Meka::CiAdapter.browser_item(original, "beef")
    assert_equal "future", browser.dig(:scene, :stop)
    browser[:scene][:markers].clear
    assert_equal %w[A B], original.public_step.dig(:visual, :markers)
    assert_equal %w[A B], synthetic[:markers]
    assert_equal %w[A B], Meka::CiAdapter.browser_item(original, "beef").dig(:scene, :markers)
    assert_equal({ type: "pour" }, build("maths", "M01", scene: { type: :pour, a: 4, b: 2 }).public_step[:visual])
  end

  test "a word to hear is not transcribed in the visible scene or in the public audio field" do
    item = build("lecture", "L01", scene: { text: "ba___se" }, audio: "Écoute le mot balise.",
                 options: %w[li le la], answer: "li")
    assert_equal "ba___se", item.public_step[:scene]
    assert_nil item.public_step[:audio]
    assert item.public_step.dig(:interaction, :fields, 0, :audio_only)
    assert_not_includes item.public_step.to_json, "balise"
    assert Meka::CiAdapter.browser_item(item, "beef")[:audio_only]
  end

  test "a moving detail is represented by the initial observation alone" do
    scene = { type: "detail", objects: %w[bol tasse], marks: ["", "★"], moved: true }
    item = build("pensee", "PC01", scene: scene, prompt: "La place change.")
    visible = item.public_step
    assert_equal ["★", ""], visible.dig(:visual, :marks)
    refute visible[:visual].key?(:moved)
    refute_includes visible[:prompt], "change"
    restored = Meka::Exercise.from_record(JSON.parse(JSON.generate(item.record)))
    native = Meka::CiAdapter.browser_item(restored, "beef")
    assert_equal scene, native[:scene]
    assert_equal "La place change.", native[:prompt]
  end

  test "the public option set is independent of the answer and hides assembled words" do
    item = build("lecture", "L01", scene: {}, options: %w[Jo Aya Binta], answer: "Jo")
    variant = build("lecture", "L01", scene: {}, options: %w[Binta Jo Aya], answer: "Binta")
    assert_equal %w[Aya Binta Jo], item.public_step.dig(:interaction, :fields, 0, :options)
    assert_equal item.public_step[:interaction], variant.public_step[:interaction]
    spelling = build("lecture", "L01", scene: { order: "" }, options: %w[sac sca acs asc cas csa],
      answer: "sac", audio: "Écoute bien le mot sac.")
    assert_equal %w[a c s], spelling.public_step.dig(:interaction, :fields, 0, :options)
    refute_includes spelling.public_step.to_json, "sac"
    assert_equal 6, Meka::CiAdapter.browser_item(spelling, "beef")[:options].size
  end

  private

  def build(subject, unit, **attrs)
    skill = { code: "#{unit}.1", title: "Observer", method: "Comparer", principle: "Regarder" }
    item = { code: "#{skill[:code]}-PRAC-1", kind: "PRAC", ui: subject, prompt: "Observe.",
             hint: "Regarde encore.", options: %w[A B], answer: "A" }.merge(attrs)
    Meka::CiAdapter.build(subject, { code: unit }, skill, item)
  end
end
