require "test_helper"
require_relative "../support/pupil_browser"
require "capybara"
require "open3"
require_relative "../support/pupil_voice_helpers"

class EleveNavigationTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilBrowser
  include PupilVoiceHelpers

  test "the primary school path keeps grades, category art, progress and retries readable in Chrome" do
    password = SecureRandom.hex(18)
    User.create!(name: "Test du parcours", email: "parcours-admin@example.test", password: password, role: "admin")
    family = Pupil::Family.create!(email: "parcours-eleve@example.test", password: password, consented_at: Time.current)
    @child = family.profiles.create!(nickname: "Aminata", grade: "CI", auto_read: false)
    family.profiles.create!(nickname: "Idriss", grade: "CP2", auto_read: false)
    demo = Pupil::Family.create!(email: "parcours-classes@example.test", password: password, consented_at: Time.current)
    MekaV2::Pupil::Navigation::GRADES.each_key.reverse_each do |grade|
      demo.profiles.create!(nickname: "Démo #{grade}", grade: grade)
    end
    MekaV2::Importer.new.run!
    with_local_text_tts(true) do
      active = MekaV2::Pupil::Programme.units.pluck(:code)
      assert_equal 536, active.size
      assert_empty active & PHONEME_UNITS
      %w[M-CI-N01 M-CI-N04 M-CI-C01 M-CI-C02 R-CI-D01 R-CI-D02 CT-CI-O01].each do |code|
        study(code, 6, phase: "mastered")
      end
      study("M-CI-N05", 2, phase: "review")
      retry_unit = study("R-CI-T03", 1, retry_card: true)
      course = study("M-CI-N02", 1)
      recent = study("M-CI-N03", 3)

      Capybara.server = :puma, { Silent: true }
      server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
      input = { port: server.port, themes: browser_themes, email: family.email, demo: demo.email, password: password,
        resume: practice_eleve_unit_path(recent), course: eleve_unit_path(course),
        exercise: practice_eleve_unit_path(course), retry: practice_eleve_unit_path(retry_unit),
        artworks: MekaV2::Pupil::Navigation::ARTWORK.map do |domain, slug|
          { domain: domain, title: Admin::CatalogueHelper::DOMAIN_LABELS.fetch(domain), url: eleve_artwork_path(slug) }
        end }
      output, error, status = Open3.capture3("node", Rails.root.join("test/system/eleve_navigation.cjs").to_s, stdin_data: input.to_json)
      assert status.success?, error.gsub(password, "[…]").first(3000)
      results = JSON.parse(output)
      assert_equal 16, results.fetch("illustrations")
      assert_equal 13 * browser_themes.size * 3, results.fetch("views")
      assert_empty results.fetch("errors")
    end
  end

  private

  def study(code, done, phase: "exercise", retry_card: false)
    unit = CurriculumUnit.find_by!(code: code)
    exercises = MekaV2::Pupil::Programme.exercises(unit).where.not(MekaV2::Pupil::Voice.blocked_sql).to_a
    exercise = exercises[done] || exercises.last
    variant = MekaV2::Pupil::Analogue.resolve(exercise) if retry_card
    assert variant if retry_card
    @child.studies.create!(curriculum_unit: unit, exercise: exercise, phase: phase,
      completed_ids: exercises.take(done).map(&:id), seen_ids: exercises.take(done + 1).map(&:id),
      analogue: retry_card, resolved_variant: variant)
    unit
  end
end
