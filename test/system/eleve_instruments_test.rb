require "test_helper"
require_relative "../support/reader_fixture"
require_relative "../support/pupil_browser"
require "capybara"
require "open3"
require_relative "../support/pupil_voice_helpers"

class EleveInstrumentsTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilVoiceHelpers
  include PupilBrowser
  include ReaderFixture

  test "the original reader on unbound cards — the child's own manipulations, first estimate and drawing fallback in Chrome" do
    password = "Essai sur papier quadrillé"
    User.create!(name: "Instruments", email: "papier@example.test", password: password, role: "admin")
    refs = %w[M-CE1-M05-TAILLE1 M-CM1-C01-RETOUR1 M-CE2-M05-SECONDES1 M-CE2-N08-VIRGULE1
      M-CM2-N03-CENT1 M-CE1-C09-TOURS1 M-CE2-M01-RANGS1 M-CM2-G06-PLIAGE1
      M-CE2-G02-PARTAGER1 M-CE2-G05-COMPAS1 M-CE2-C04-SEPARER1 M-CM2-N06-DIX1]
    drawings = %w[M-CE1-P02-BOLS1 M-CE2-M08-PAVAGE2 M-CE2-P09-PLEINS2
      M-CM1-M05-GLI1 M-CM1-M07-TOU2 M-CM1-M08-RAN1 M-CM1-M11-REI1
      M-CM2-C03-DIX1 M-CM2-G14-LIMITE1 M-CM2-M05-BASES1 M-CM2-M10-PAVAGE1 M-CM2-M11-CUBE1
      M-CM2-M12-ETAGES1 M-CM2-M13-BASE1 M-CM2-M15-BANDE1 M-CM2-M16-COUCHES1]
    assert_equal MekaV2::Pupil::ReaderPresentation::INLINE_UNITS.sort, drawings.map { |id| id.rpartition("-").first }.sort
    refs.concat(drawings)
    samples = refs.to_h { |code| [code.rpartition("-").first, code] }.merge("CT-CE1-O02" => "CE1-CT-CROSSINGA")
    (samples.keys + %w[R-CI-L01 R-CI-T02]).each do |unit|
      prefix, grade = unit.split("-")
      subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(prefix)
      MekaV2::Importer.new(subject: subject, grade: grade, lot: unit).run!
    end
    trials = (browser_themes + ["nojs"]).map do |mode|
      family = Pupil::Family.create!(email: "papier-#{mode}@example.test", password: password, consented_at: Time.current)
      child = family.profiles.create!(nickname: "Maya", grade: "CI", auto_read: false)
      paths = samples.to_h do |unit, ref|
        card = Exercise.find_by!(code: ref)
        unbound_reader_card(card)
        child.studies.create!(curriculum_unit: card.curriculum_unit, exercise: card, seen_ids: [card.id])
        [unit, practice_eleve_unit_path(card.curriculum_unit)]
      end
      %w[R-CI-L01 R-CI-T02].each do |unit|
        paths[unit] = eleve_unit_path(CurriculumUnit.find_by!(code: unit), exemple: 2)
      end
      { mode: mode, email: family.email, paths: paths }
    end

    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    input = { port: server.port, password: password, trials: trials }
    with_local_text_tts(true) do
      output, error, result = Open3.capture3("node", Rails.root.join("test/system/eleve_instruments.cjs").to_s, stdin_data: input.to_json)
      assert result.success?, error.gsub(password, "[…]").first(2000)
      assert_equal (samples.size + 2) * browser_themes.size + 8, JSON.parse(output).fetch("checked")
    end
  end
end
