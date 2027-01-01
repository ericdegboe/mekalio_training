require "test_helper"
require_relative "../support/reader_fixture"
require_relative "../support/pupil_browser"
require "capybara"
require "open3"

class EleveSupportsTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilBrowser
  include ReaderFixture

  test "the original reader on unbound cards — the page matches the document and never solves the task at 1280px" do
    password = "Un essai de lecture en classe"
    User.create!(name: "Support de cours", email: "cours@example.test", password: password, role: "admin")
    cases = MekaV2::Pupil::ReadingDocument::CODES.index_with { |code| "#{code}-E01" }
    cases.merge!("R-CP2-T03" => "R-CP2-T03-E06", "M-CI-C05" => "M-CI-C05-DIX1",
      "CT-CM1-O01" => "CM1-CT-ORIGINA", "R-CI-D08" => "R-CI-D08-E05", "M-CE1-M04" => "M-CE1-M04-BALANCE1")
    cases.each_key do |unit|
      prefix, grade = unit.split("-")
      subject = { "M" => "MATH", "CT" => "CT", "R" => "READ" }.fetch(prefix)
      MekaV2::Importer.new(subject: subject, grade: grade, lot: unit).run!
    end
    more = { "M-CI-C05" => "M-CI-C05-DIX2", "R-CP2-T03" => "R-CP2-T03-E01", "M-CE1-M04" => "M-CE1-M04-PESEE2" }
    trials = [cases, more].map.with_index do |rows, n|
      family = Pupil::Family.create!(email: "livre-#{n}@example.test", password: password, consented_at: Time.current)
      child = family.profiles.create!(nickname: "Camille", grade: "CI", auto_read: false)
      units = rows.map do |code, ref|
        unit = CurriculumUnit.find_by!(code: code)
        card = unit.exercises.find_by!(code: ref)
        study = child.studies.create!(curriculum_unit: unit, exercise: card, seen_ids: [card.id])
        if code == "R-CI-D08"
          copy = card.dup
          MekaV2::Resolver.call([copy], ref => { "reference_seed" => 7 })
          study.update!(resolved_variant: copy.attributes.slice(*MekaV2::Pupil::Analogue::DATA))
        end
        unbound_reader_card(card)
        { path: practice_eleve_unit_path(unit), code: code, ref: ref,
          course: (eleve_unit_path(unit) if unit.subject == "READ" && code != "R-CI-D08" && n.zero?) }
      end
      { email: family.email, units: units }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    input = { port: server.port, themes: browser_themes, password: password, trials: trials }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/eleve_supports.cjs").to_s, stdin_data: input.to_json)
    assert result.success?, error.gsub(password, "[…]").first(2500)
    assert_equal 21 * browser_themes.size, JSON.parse(output).fetch("checked")
  end
end
