# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/adaptive_support_examples"

class AdaptiveScreensBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include AdaptiveSupportExamples

  test "the workshop and the classroom exercise the same twelve offline pilots" do
    cards = UNITS.keys.to_h { |id| [id, pilot_exercise(id)] }
    paths = cards.transform_values { |ex| practice_eleve_unit_path(ex.curriculum_unit) }
    users = %w[light dark].to_h { |mode| [mode, pilot_family(mode, cards.values).family.email] }
    with_pilot_release(*cards.values) do
      Capybara.server = :puma, { Silent: true }
      server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
      data = { port: server.port, admin: pilot_admin.email, users: users,
        courses: cards.transform_values { |ex| eleve_unit_path(ex.curriculum_unit) },
        password: PASSWORD, paths: paths, pilots: cards.keys.to_h { |id| [id, admin_support_pilot_path(id)] } }
      output, error, result = Open3.capture3("node", Rails.root.join("test/system/support_pilots.cjs").to_s, stdin_data: data.to_json)
      assert result.success?, error.gsub(PASSWORD, "[…]").first(2000)
      assert_equal 48, JSON.parse(output)["demonstrations"]
      assert_equal 74, Pupil::Turn.count
      assert_equal 24, Pupil::Study.count
    end
  end
end
