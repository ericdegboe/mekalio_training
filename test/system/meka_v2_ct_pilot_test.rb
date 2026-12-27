require "test_helper"
require "capybara"
require "open3"
require_relative "../../script/ct_ci_pilot_check"

# The two tests are opt-in and share no development records or authentication.
class MekaV2CtPilotTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  Pilot = MekaV2::CtCiPilotCheck

  setup do
    assert Rails.env.test?
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    @password = SecureRandom.hex(18)
    @user = User.create!(name: "Relecture", email: "ct-ci-#{SecureRandom.hex(8)}@example.test", password: @password)
  end

  test "scoped importer and finite-domain resolver" do
    assert_raises(ArgumentError) { MekaV2::Importer.new(subject: "CT", grade: "CP2", lot: Pilot::SCOPE).run! }
    assert_raises(ArgumentError) { MekaV2::Importer.new(subject: "MATH", grade: "CI", lot: Pilot::SCOPE).run! }
    assert_raises(ArgumentError) { MekaV2::Importer.new(subject: "CT", lot: Pilot::SCOPE).run! }
    Pilot.importer.run!
    assert_equal Pilot::CODES, CurriculumUnit.joins(:lessons).order(:code).pluck(:code)
    assert_equal 2, ImportBatch.where(subject: "CT", manifest_sha256: MekaV2::Sources::CT_PILOT_SHA).count
    assert_equal [12, 36], Pilot.verify!.values_at(:references, :variants)
    assert_no_difference ["Lesson.count", "Exercise.count", "ImportBatch.count"] do
      assert_empty Pilot.importer.run!
    end
    record = Pilot.rows.first.exercises.first
    assert_raises(ArgumentError) { MekaV2::Resolver.call([record], record.code => { "reference_seed" => -1 }) }
    assert_equal 2, record.reload.version_number
  end

  test "Chrome desktop matches local CI in light and dark" do
    Pilot.importer.run!
    units = Pilot.rows.map do |unit|
      pages = MekaV2::ReviewSources.index.pages(unit, lessons: unit.lessons)
      { code: unit.code, path: admin_record_path("units", unit), title: unit.title,
        pages: pages.map { |page| admin_source_page_path(page[:sha], page[:page]) },
        tasks: unit.exercises.order(:id).map do |exercise|
          { path: admin_record_path("exercises", exercise), code: exercise.code }
        end }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { scope: Pilot::SCOPE, port: server.port, email: @user.email, password: @password, units: units }
    out, error, status = Open3.capture3("node", Rails.root.join("script/check_ct_pilot.cjs").to_s, stdin_data: data.to_json)
    assert status.success?, error.gsub(@password, "[…]").first(1700)
    info = JSON.parse(out)
    puts "Chrome · #{info.to_json}"
    assert_equal [1280, 2, 4, 24, 24, 32, 18, 9, 0],
      info.values_at("width", "themes", "courses", "listTasks", "tasks", "courseStages", "tabs", "distinctPages", "errors")
  end
end if ENV["MEKA_CT_SCOPE"] == "ci-v2-pilote"
