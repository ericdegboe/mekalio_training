require "test_helper"
require "capybara"
require "open3"

class CiCatalogueTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers

  test "CI exercises and their PDF sources render in both desktop themes" do
    assert Rails.env.test?
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    password = SecureRandom.hex(18)
    user = User.create!(name: "Relecture", email: "desktop-#{SecureRandom.hex(8)}@example.test", password: password)
    MekaV2::Importer.new(grade: "CI").run!
    codes = %w[M-CI-M01-COMPARERIBBONS1 M-CI-C05-GAIN1 R-CI-D01-E02 R-CI-C02-E01 R-CI-L01-E01
      R-CI-C03-E01 R-CI-P01-E01 R-CI-T05-E01 M-CI-N02-LIGNE M-CI-G02-CROSSCHECK1 M-CI-G04-PICKPOINT1 M-CI-G05-SOLIDORFLAT1 M-CI-G08-CHARTMORE1
      M-CI-C02-VIDE1 M-CI-C05-DIX1 M-CI-C05-DIX2 M-CI-C04-PARTS1 M-CI-C07-ORDRE1
      M-CI-N03-BOITES M-CI-N05-PISTE M-CI-N06-BOURSE M-CI-N08-TRACE M-CI-P03-BASKET1 M-CI-P04-FRUIT1
      M-CI-P05-EQUALIZE1 M-CI-M03-COUNTCUPS1 M-CI-M05-FINDWEEKDAY1 M-CI-G03-RELATIVESIDE1 M-CI-G06-NODETRIP1
      CI-CT-TWIN CI-CT-DISCS CI-CT-REQUEST CI-CT-SPOTDISC R-CI-F02-E01 R-CI-D10-E01 R-CI-D11-E01
      M-CI-N06-PANIERS M-CI-N04-TRAIN M-CI-M02-WEIGHPARCELS1 M-CI-C01-PLUS1 R-CI-T02-E04 R-CI-T02-E06]
    %w[CT-CI-O01 CT-CI-C02 CT-CI-L01 CT-CI-A01 CT-CI-I01 R-CI-D01 R-CI-D12 R-CI-D13 R-CI-P10].each do |code|
      list = CurriculumUnit.find_by!(code: code).exercises.order(MekaV2::Classroom::EXERCISE_ORDER).to_a
      pattern = { "R-CI-D12" => /rabot/i, "R-CI-D13" => /awalé/i }[code]
      record = pattern ? list.find { |e| e.payload.except("correction").to_json.match?(pattern) } : list.first
      codes << record.code
    end
    numbered = {}
    Exercise.where(template_engine: "read_material").order(:code).each do |exercise|
      options = exercise.payload.dig("interaction", "fields").pluck("options").select { |list| list.include?("Case 4") }
      next if options.empty?
      numbered[exercise.code] = options
    end
    assert_equal 16, numbered.keys.map { |code| code.rpartition("-").first }.uniq.size
    codes |= numbered.keys
    records = codes.index_with { |code| admin_record_path("exercises", Exercise.find_by!(code: code)) }
    order = {}
    CurriculumUnit.includes(:exercises).order(:code).each do |unit|
      order[unit.code] = unit.exercises.sort_by { |ex| [ex.payload.dig("source", "origin", "page").to_i, ex.id] }.map(&:code)
      records[unit.code] = admin_record_path("units", unit, anchor: "exercices")
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    config = { port: server.port, email: user.email, password: password, records: records, order: order, numbered: numbered,
      graph: admin_knowledge_path, library: admin_svg_library_path }
    output, error, status = Open3.capture3("node", "script/check_ci_catalogue.cjs", stdin_data: config.to_json)
    puts output
    assert status.success?, error.gsub(password, "[…]").first(2000)
    assert_equal records.size * 2, JSON.parse(output.lines.last).fetch("checked")
  end
end
