require "test_helper"
require "capybara"
require "open3"
require_relative "../support/konibench_setup"

class KonibenchDesktopTest < ActiveSupport::TestCase
  include KonibenchSetup

  test "the private explorer is readable and filterable at 1280 pixels in both themes" do
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    grades = MekaV2::Bootstrap.grades!
    # Only the curriculum references for the test, without loading any exercises.
    importer = MekaV2::Importer.new
    importer.instance_variable_set(:@grades, grades)
    MekaV2::Sources::NAMES.each_key { |subject| importer.send(:import_tree, subject) }
    prepare_banks
    assert_equal 0, Konibench::Scenario.where(curriculum_unit_id: nil).count
    password = SecureRandom.hex(18)
    user = User.create!(name: "Relecture", email: "desktop-#{SecureRandom.hex(8)}@example.test", password: password)
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    settings = { port: server.port, email: user.email, password: password,
      ids: Konibench::Scenario.pluck(:scenario_code, :id).to_h }
    out, error, result = Open3.capture3("node", Rails.root.join("test/system/konibench.cjs").to_s, stdin_data: settings.to_json)
    assert result.success?, error.gsub(password, "[…]").first(1800)
    puts out
  end
end
