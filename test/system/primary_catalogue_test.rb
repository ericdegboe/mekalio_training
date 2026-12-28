require "test_helper"
require "capybara"
require "open3"
require "tmpdir"

class PrimaryCatalogueTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers

  WITNESSES = {
    "CI" => %w[M-CI-C01 R-CI-T02 CT-CI-A01],
    "CP2" => %w[M-CP2-N01 R-CP2-F04 CT-CP2-A01],
    "CE1" => %w[M-CE1-C01 R-CE1-F02 CT-CE1-A01],
    "CE2" => %w[M-CE2-C01 R-CE2-C01 CT-CE2-A01],
    "CM1" => %w[M-CM1-C01 R-CM1-C01 CT-CM1-A01],
    "CM2" => %w[M-CM2-C01 R-CM2-D01 CT-CM2-A01]
  }.freeze

  test "primary review shows the original local readers and PDF previews in both desktop themes" do
    password = SecureRandom.hex(18)
    user = User.create!(name: "Relecture primaire", email: "primary-#{SecureRandom.hex(8)}@example.test", password: password)
    MekaV2::Importer.new.run!
    if ENV["MEKA_PRIMARY_WITNESSES"].present?
      codes = ENV.fetch("MEKA_PRIMARY_WITNESSES").split(",")
    else
      codes = WITNESSES.values.flatten + %w[R-CM2-T08 M-CM2-G12]
    end
    records = codes.map do |code|
      unit = CurriculumUnit.find_by!(code: code)
      lesson = unit.lessons.sole
      exercises = unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).to_a
      exercise = exercises.first
      { code: code, unit: admin_record_path("units", unit), exercise: admin_record_path("exercises", exercise),
        exerciseCode: exercise.code, order: exercises.pluck(:code), optional: unit.optional?,
        hold: code == "R-CP2-F04", course: MekaV2::SealedReader.course_routes(lesson)&.values&.first,
        route: MekaV2::SealedReader.exercise_route(exercise), drawing: MekaV2::SealedReader.reading_svg(exercise).present?,
        capture: %w[M-CP2-N01 M-CE2-C01 R-CP2-F04 R-CE1-F02 CT-CM2-A01].include?(code) }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    pages = { "Catalogue" => admin_catalogue_path, "Synthèse" => admin_catalogue_overview_path,
      "Validations" => admin_catalogue_validations_path,
      "Brouillons" => admin_catalogue_path(kind: "exercises", status: "draft"),
      "Justificatif" => admin_record_path("exercises", Exercise.find_by!(code: "R-CM2-C07-E06"), validation: 1, anchor: "validation"),
      "Graphe 2D" => admin_knowledge_path(vue: "2d"), "Graphe 3D" => admin_knowledge_path(vue: "3d"),
      "Bibliothèque SVG" => "/admin/svg" }
    MekaV2::Sources::GRADES.each do |grade|
      pages["Classe #{grade}"] = admin_class_path(grade)
      MekaV2::Sources::NAMES.each_key do |subject|
        pages["#{grade} · #{subject}"] = admin_class_path(grade, subject: subject)
      end
    end
    config = { port: server.port, email: user.email, password: password, records: records, pages: pages,
      screenshots: ENV["MEKA_PRIMARY_SCREENSHOTS"] }
    output, error, status = Open3.capture3("node", "script/check_primary_catalogue.cjs", stdin_data: config.to_json)
    puts output
    assert status.success?, error.gsub(password, "[…]").first(3000)
    assert_equal 2 * (pages.size + records.size * 2), JSON.parse(output.lines.last).fetch("passed")
  end
end
