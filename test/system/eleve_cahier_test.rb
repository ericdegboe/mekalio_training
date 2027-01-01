require "test_helper"
require_relative "../support/reader_fixture"
require_relative "../support/pupil_browser"
require "capybara"
require "open3"

class EleveCahierTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilBrowser
  include ReaderFixture

  test "the original reader on unbound cards — the pupil keeps one response, a legible layout and clean speech" do
    password = "Essai cahier responsive 2026"
    User.create!(name: "Validation du cahier", email: "admin-cahier-systeme@example.test", password: password, role: "admin")
    family = Pupil::Family.create!(email: "cahier-systeme@example.test", password: password, consented_at: Time.current)
    child = family.profiles.create!(nickname: "Camille", grade: "CI", auto_read: true)
    cases = {
      "M-CI-N03" => "M-CI-N03-BOL", "M-CI-C05" => "M-CI-C05-PERTE2",
      "M-CI-G03" => "M-CI-G03-RELATIVESIDE1",
      "M-CI-C07" => "M-CI-C07-APRES1",
      "M-CI-M03" => "M-CI-M03-COUNTCUPS2",
      "R-CI-D02" => "R-CI-D02-E04", "R-CI-T02" => "R-CI-T02-E06",
      "CT-CE1-C02" => "CE1-CT-MISPLACEDA", "M-CE1-C07" => "M-CE1-C07-COLONNES1",
      "M-CE1-M07" => "M-CE1-M07-HEURE1", "M-CP2-G02" => "M-CP2-G02-REGLE1",
      "M-CM1-N03" => "M-CM1-N03-PLI1", "M-CM1-N07" => "M-CM1-N07-POINT1",
      "M-CM2-G05" => "M-CM2-G05-RECOIN1",
      "CT-CI-O01" => "CI-CT-LINEBLOCK", "R-CI-D13" => "R-CI-D13-E01",
      "R-CE1-T04" => "R-CE1-T04-E01", "R-CM1-T05" => "R-CM1-T05-E01",
      "R-CM1-T09" => "R-CM1-T09-E05",
      "CT-CE1-A01" => "CE1-CT-DOCUMENTF", "CT-CE1-O01" => "CE1-CT-RECORDA", "CT-CE2-O01" => "CE2-CT-ROUTED",
      "M-CE1-M05" => "M-CE1-M05-TAILLE1", "M-CE2-N08" => "M-CE2-N08-POINT1", "M-CM1-M01" => "M-CM1-M01-FIL1",
      "M-CP2-M03" => "M-CP2-M03-VERSER1", "M-CP2-C06" => "M-CP2-C06-REPETER1",
      "M-CP2-N01" => "M-CP2-N01-LIRE1", "M-CE1-N05" => "M-CE1-N05-FRACTION1",
      "M-CM2-G06" => "M-CM2-G06-PLIAGE1", "M-CE2-G02" => "M-CE2-G02-PARTAGER1",
      "M-CE2-G04" => "M-CE2-G04-SOMMET1", "M-CE2-G05" => "M-CE2-G05-COMPAS1",
      "M-CE2-G06" => "M-CE2-G06-PLIER1", "M-CM1-G01" => "M-CM1-G01-GLI1",
      "M-CM1-G03" => "M-CM1-G03-ARC1", "M-CM1-G05" => "M-CM1-G05-TRA1",
      "M-CM1-G06" => "M-CM1-G06-NET1", "M-CM1-G07" => "M-CM1-G07-BAR1",
      "M-CM2-G01" => "M-CM2-G01-PIED1", "M-CM2-G03" => "M-CM2-G03-SEGMENT1",
      "M-CM2-G12" => "M-CM2-G12-TABLEAU1", "M-CM2-G13" => "M-CM2-G13-ISSUE1"
    }
    courses = %w[M-CP2-M03 M-CP2-C06 M-CP2-N01 CT-CE1-O01 CT-CE2-O01 M-CE2-G04 M-CM2-G03 M-CM2-G12 M-CM2-G13]
    units = cases.map do |code, exercise_code|
      prefix, grade = code.split("-")
      subject = { "M" => "MATH", "CT" => "CT", "R" => "READ" }.fetch(prefix)
      MekaV2::Importer.new(subject: subject, grade: grade, lot: code).run!
      unit = CurriculumUnit.find_by!(code: code)
      exercise = unit.exercises.find_by!(code: exercise_code)
      unbound_reader_card(exercise)
      child.studies.create!(curriculum_unit: unit, exercise: exercise, seen_ids: [exercise.id])
      unit
    end

    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    input = { port: server.port, themes: browser_themes, email: family.email, password: password,
      units: units.map do |unit|
        { path: practice_eleve_unit_path(unit), subject: unit.subject, code: unit.code,
          course: (eleve_unit_path(unit) if courses.include?(unit.code)) }
      end }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/eleve_cahier.cjs").to_s, stdin_data: input.to_json)
    assert result.success?, error.gsub(password, "[…]").first(3000)
    assert_equal (units.size + courses.size) * browser_themes.size * 3, JSON.parse(output).fetch("checked")
  end
end
