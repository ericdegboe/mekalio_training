require "test_helper"
require_relative "../support/pupil_browser"
require "capybara"
require "open3"
require_relative "../support/pupil_voice_helpers"

class EleveVoiceTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilBrowser
  include PupilVoiceHelpers

  test "French listening cards and their retries keep each satin picture, choice and audio control usable in Chrome" do
    password = "Cahier audio de test 2026"
    User.create!(name: "Test de lecture", email: "lecture-admin@example.test", password: password, role: "admin")
    family = Pupil::Family.create!(email: "lecture-eleve@example.test", password: password, consented_at: Time.current)
    profiles = (1..12).map { |n| family.profiles.create!(nickname: "Ada #{n}", grade: "CI", auto_read: false) }
    playback = File.executable?(MekaV2::Pupil::Voice::SAY)
    with_local_text_tts(true) do
      units = TEXT_UNITS.map do |code|
        MekaV2::Importer.new(subject: "READ", grade: code.split("-")[1], lot: code).run!
        unit = CurriculumUnit.find_by!(code: code)
        exercises = unit.exercises.order(:code).to_a
        originals, retries = profiles.each_slice(exercises.size).to_a
        cards = exercises.zip(originals, retries).map do |exercise, original, second|
          variant = MekaV2::Pupil::Analogue.resolve(exercise)
          [listening_card(original, exercise), (listening_card(second, exercise, variant) if variant)]
        end
        { path: practice_eleve_unit_path(unit), cards: cards.transpose.flatten }
      end

      Capybara.server = :puma, { Silent: true }
      server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
      input = { port: server.port, themes: browser_themes, email: family.email, password: password, playback: playback,
        profiles: profiles.map(&:nickname), units: units }
      output, error, status = Open3.capture3("node", Rails.root.join("test/system/eleve_voice.cjs").to_s, stdin_data: input.to_json)
      assert status.success?, error.gsub(password, "[…]").first(3000)
      checks = JSON.parse(output)
      # All 72 listening exercises now have a safe retry, including the
      # 14 non-CI references whose prescribed seed was absent.
      cards = units.flat_map { |unit| unit.fetch(:cards) }.compact
      assert_equal 144, cards.size
      pictures = cards.flat_map { |card| card.fetch(:pictures) }
      assert_equal 336, pictures.size
      assert_equal 598, cards.sum { |card| card.fetch(:slots) }
      expected = [cards.size * 4, pictures.size, 598, pictures.count { |picture| picture[:direction] }]
      assert_equal expected.map { |n| n * browser_themes.size }, checks.values_at("views", "pictures", "slots", "arrows")
    end
  end

  private

  def listening_card(profile, exercise, variant = nil)
    study = profile.studies.create!(curriculum_unit: exercise.curriculum_unit, exercise: exercise,
      seen_ids: [exercise.id], analogue: variant.present?, resolved_variant: variant)
    task = MekaV2::Pupil::Task.new(study.presented_exercise)
    pictures = task.fields.flat_map do |field|
      material = task.tiles(field)
      next [] unless material

      tiles = material.fetch("tiles").reject { |tile| tile.fetch("kind") == "audio" }
      pictures = tiles.map { |tile| MekaV2::SatinLibrary.open.reading_ci(material.fetch("bank"), tile) }
      next tiles.map { |tile| { drawing: tile } } unless pictures.all?

      tiles.zip(pictures).map do |tile, art|
        entry = art.fetch(:entry)
        if tile["action"] == "dort"
          expected = { "jardin" => "dort-jardin", "terrasse" => "dort-terrasse" }.fetch(tile["setting"], "dort-natte")
          assert_equal expected, entry.fetch("id"), exercise.code
        end
        { src: eleve_artwork_path(entry.fetch("id")), direction: art[:direction],
          presentation: entry.fetch("presentation", "cutout") }
      end
    end
    { code: exercise.code, retry: study.analogue?, slots: task.clips.size,
      choices: task.fields.sum { |field| field.fetch("options").size }, pictures: pictures }
  end
end
