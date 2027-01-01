require "test_helper"
require "open3"
require_relative "../../support/edition_variants"

class PhonemeLayoutTest < ActiveSupport::TestCase
  test "studio material stays locked and each public listening panel owns its slots" do
    User.create!(name: "CI", email: "revue-rc7@example.test", password: SecureRandom.hex(18), role: :admin)
    MekaV2::Importer.new(subject: "READ", grade: "CI").run!
    units = %w[R-CI-D04 R-CI-D05] + (1..10).map { |n| format("R-CI-P%02d", n) }
    locked = Exercise.includes(:lesson, curriculum_unit: :grade_level).select { |e| units.include?(e.curriculum_unit.code) }
    assert_equal 72, locked.size
    original = ENV["MEKA_LOCAL_TEXT_TTS"]
    begin
      %w[0 1].each do |setting|
        ENV["MEKA_LOCAL_TEXT_TTS"] = setting
        assert_empty MekaV2::Pupil::Programme.units.where(code: units).pluck(:code)
        locked.each do |e|
          t = MekaV2::Pupil::Task.new(e)
          assert t.audio_blocked?, e.code
          assert_empty t.clips
          assert_nil t.listening
          assert_nil t.phoneme_layout
        end
      end
    ensure
      ENV["MEKA_LOCAL_TEXT_TTS"] = original
    end
    rows = []
    codes = %w[R-CI-P06-E06 R-CI-P07-E06 R-CI-P08-E05 R-CI-P08-E06 R-CI-P09-E05 R-CI-P09-E04 R-CI-P10-E06]
    items = locked.select { |e| codes.include?(e.code) }.sort_by(&:code)
    assert_equal 7, items.size
    copies = EditionVariants.all(items)
    items.each do |item|
      versions = [item] + copies.filter_map do |(code, _), data|
        item.dup.tap { |ex| ex.assign_attributes(data) } if code == item.code
      end
      assert_equal 4, versions.size
      versions.each_with_index do |e, idx|
        task = MekaV2::Pupil::Task.new(e)
        assert task.audio_blocked?
        assert_nil task.listening
        layout = MekaV2::Pupil::PhonemeLayout.for(e)
        assert_equal task.fields.size, layout.panels.size
        fragment = Eleve::UnitsController.render(partial: "eleve/units/phoneme_fields",
          locals: { task: task, layout: layout, submission: nil, preview: true })
        assert_no_match(/data-stimulus|<audio|<form|stimulus_spec|transcript|data-verdict/, fragment)
        assert_equal (0...MekaV2::Pupil::Voice.bindings(e).size).to_a, fragment.scan(/data-slot="(\d+)"/).flatten.map(&:to_i)
        rows << { code: e.code, seed: idx.zero? ? "référence" : e.template_defaults.fetch("reference_seed"),
          prompt: e.payload.fetch("steps").first.fetch("prompt"), html: fragment }
      end
    end
    assert_equal 28, rows.length
    output, err, status = Open3.capture3("node", "test/system/phoneme_layout.cjs", stdin_data: rows.to_json)
    assert status.success?, err.first(1200)
    puts output
    assert_equal 28, JSON.parse(output).fetch("pages")
  end
end
