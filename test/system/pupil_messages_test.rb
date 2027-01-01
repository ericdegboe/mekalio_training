# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/adaptive_support_examples"

class PupilMessagesBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include AdaptiveSupportExamples

  test "pupils can mark, choose, retry and see the right demonstration without an SFT release" do
    pilot_admin
    MekaV2::Importer.new(subject: "CT", grade: "CE1", lot: UNITS.fetch("P29")).run!
    card = Exercise.find_by!(code: "CE1-CT-OPINIONA")
    profiles = [360, 390, 1280].to_h do |width|
      child = pilot_family("page-#{width}", [])
      child.update!(grade: "CE1", auto_read: true)
      [width, child]
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { port: server.port, path: practice_eleve_unit_path(card.curriculum_unit), course: eleve_unit_path(card.curriculum_unit),
      users: profiles.transform_values { |child| child.family.email }, password: PASSWORD }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/pupil_messages.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(PASSWORD, "[…]").first(2400)
    assert_equal profiles.keys, JSON.parse(output)
    profiles.each do |width, profile|
      study = profile.studies.sole.reload
      assert_equal width < 540 ? "demonstration" : "summary", study.phase
      assert_equal "CE1-CT-OPINIONB", study.exercise.code
      assert_equal 3, study.turns.where(exercise_id: card.id).count
      assert_equal 3, study.turns.where(exercise_id: study.exercise_id).count
      assert_equal width < 540 ? 3 : 2, study.errors_count
      assert_equal ["Repère · Afi"], study.turns.order(:turn_index).first.gestures
    end
    refute card.reload.training_allowed?
  end
end
