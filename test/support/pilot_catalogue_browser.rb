# frozen_string_literal: true

require "capybara"
require "open3"

# Exercise the active signed reader directly. No replacement of data or scripts.
module PilotCatalogueBrowser
  ROUTES = Rails.application.routes.url_helpers
  extend self
  def check!(admin, password, selection, folder)
    raise unless Rails.env.test? && MekaV2::Tutor.new.adapter_name == "static_baseline"

    family = Pupil::Family.create!(email: "cahier-local@example.test", password: password, consented_at: Time.current)
    child = family.profiles.create!(nickname: "Camille", grade: "CI", auto_read: false)
    # A maths witness confirms the unmodified part of the catalogue still renders.
    MekaV2::Importer.new(subject: "MATH", grade: "CE2", lot: "M-CE2-M05").run!
    tasks = selection.merge("M-CE2-M05" => "M-CE2-M05-SECONDES2").map do |uid, code|
      unit = CurriculumUnit.find_by!(code: uid)
      card = unit.exercises.find_by!(code: code)
      child.studies.create!(curriculum_unit: unit, exercise: card, seen_ids: [card.id])
      { code: code, uid: uid, path: ROUTES.admin_record_path("exercises", card),
        course: ROUTES.admin_record_path("units", unit, anchor: "cours"),
        route: MekaV2::SealedReader.exercise_route(card), pupil: ROUTES.practice_eleve_unit_path(unit) }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    input = { port: server.port, email: admin.email, child: family.email, password: password, tasks: tasks, dir: folder.to_s }
    out, err, status = Open3.capture3("node", File.join(__dir__, "pilot_catalogue_browser.cjs"), stdin_data: input.to_json)
    raise err.gsub(password, "[…]").first(1800) unless status.success?
    puts out
  end
end
