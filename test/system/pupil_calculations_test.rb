# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/adaptive_support_examples"

class PupilCalculationsBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include AdaptiveSupportExamples

  test "the CP2 pupil can use the paper, the real sticks and the answer independently" do
    pilot_admin
    MekaV2::Importer.new(subject: "MATH", grade: "CP2", lot: UNITS.fetch("P11")).run!
    card = Exercise.find_by!(code: "M-CP2-C02-SOMME1")
    profiles = [360, 390, 1280].to_h do |width|
      child = pilot_family("calculation-#{width}", [card])
      child.update!(grade: "CP2", auto_read: true)
      [width, child]
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { port: server.port, path: practice_eleve_unit_path(card.curriculum_unit),
      users: profiles.transform_values { |child| child.family.email }, password: PASSWORD }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/pupil_calculations.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(PASSWORD, "[…]").first(2400)
    assert_equal profiles.keys, JSON.parse(output)
    first, extra, success = profiles.fetch(360).studies.sole.turns.order(:turn_index)
    assert_empty first.gestures
    assert_equal "supplement", extra.phase
    assert_equal ["Brouillon · ligne 1 · 48+16=54"], extra.gestures
    assert_equal [1, 1, 1], [first, extra, success].map(&:numero_erreur)
    assert_equal "JUSTE", success.verdict_deterministe
    assert_equal extra.gestures, success.gestures
    assert_equal 4, profiles.fetch(390).studies.sole.turns.count
    assert_equal 1, profiles.fetch(1280).studies.sole.turns.count
    refute card.reload.training_allowed?
  end
end
