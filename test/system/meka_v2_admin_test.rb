require "test_helper"
require "capybara"
require "open3"
require_relative "../support/meka_v2_review_scope"

# Explicit scope only. The Puma thread shares the Rails test transaction.
# Playwright creates a disposable local Chrome profile, with no screenshots
# or persisted source pages. No development credentials or database needed.
class MekaV2AdminTest < ActiveSupport::TestCase
  include MekaV2ReviewScope
  include Rails.application.routes.url_helpers

  setup do
    assert Rails.env.test?
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    @password = SecureRandom.hex(18)
    @user = User.create!(name: "Relecture", email: "desktop-#{SecureRandom.hex(8)}@example.test", password: @password)
  end

  test "desktop review keeps illustrated tables private and text dossiers visible" do
    %w[CT-CI-A01 CT-CE2-A01 R-CI-D07].each do |code|
      MekaV2::Importer.new(subject: code.start_with?("R-") ? "READ" : "CT", lot: code).run!
    end
    records = %w[CI-CT-SEARCH CE2-CT-ACCOUNTSA R-CI-D07-E01].index_with do |code|
      admin_record_path("exercises", Exercise.find_by!(code: code))
    end
    records["CT-CI-A01"] = admin_record_path("units", CurriculumUnit.find_by!(code: "CT-CI-A01"))
    counts = run_chrome(records: records)
    assert_equal [1280, 2, 8, 0], counts.values_at("width", "themes", "records", "errors")
  end

  test "desktop admin shows only this wave in both themes with complete drawings and internal sources" do
    import_matching
    assert_equal CODES, CurriculumUnit.joins(:lessons).order(:code).pluck(:code)
    units = CurriculumUnit.where(code: CODES).includes(:exercises, :lessons).order(:code).map do |unit|
      pages = MekaV2::ReviewSources.index.pages(unit, lessons: unit.lessons)
      { code: unit.code, path: admin_record_path("units", unit, anchor: "cours"),
        pages: pages.map { |page| admin_source_page_path(page[:sha], page[:page]) },
        tasks: unit.exercises.sort_by(&:code).map do |exercise|
          { path: admin_record_path("exercises", exercise), code: exercise.code,
            family: exercise.template_payload.fetch("family"),
            prompt: exercise.payload.dig("steps", 0, "prompt") }
        end }
    end
    assert_equal [6] * CODES.size, units.map { |u| u.fetch(:tasks).size }
    lists = { light: admin_catalogue_path(grade: "CI", subject: "MATH", q: "01"),
      dark: admin_class_path("CI", subject: "MATH", q: "01") }
    counts = run_chrome(units: units, lists: lists)
    drawings = 2 * (CODES.size * (1 + 5 + 2 + 6) + 24)
    assert_equal [1280, 2, 8, 48, drawings, 48, 21, 0], counts.values_at(
      "width", "themes", "courses", "tasks", "drawings", "tabs", "distinctPages", "errors")
  end

  private

  def run_chrome(**data)
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data.merge!(port: server.port, scope: SCOPE, email: @user.email, password: @password)
    out, error, result = Open3.capture3("node", Rails.root.join("script/check_meka_admin.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(@password, "[…]").first(1400)
    puts "Chrome · #{out}"
    JSON.parse(out)
  end
end if MekaV2ReviewScope::MATCHING
