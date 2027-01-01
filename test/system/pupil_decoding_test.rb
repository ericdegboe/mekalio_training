# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/adaptive_support_examples"

class PupilDecodingBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include AdaptiveSupportExamples

  test "CI reading with touch and keyboard keeps the pupil in control of choices and demonstrations" do
    pilot_admin
    MekaV2::Importer.new(subject: "READ", grade: "CI", lot: "R-CI-D06").run!
    unit = CurriculumUnit.find_by!(code: "R-CI-D06")
    cases = [["many_cv", 28, 360], ["pair_cv", nil, 360], ["end_cv", 38, 1280], ["many_cv", nil, 1280],
      ["assemble_cv", nil, 360], ["start_cv", nil, 1280], ["word_cv", 6, 360]]
    users = cases.map do |template, seed, width|
      card = unit.exercises.find { |c| c.template_payload["family"] == template }
      child = pilot_family("decode-#{template}-#{width}", [card])
      child.update!(auto_read: true)
      child.studies.sole.update!(resolved_variant: MekaV2::Pupil::SealedVariant.new(card).resolve(seed)) if seed
      { template: template, width: width, email: child.family.email }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { port: server.port, path: practice_eleve_unit_path(unit), users: users, password: PASSWORD }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/pupil_decoding.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(PASSWORD, "[…]").first(2200)
    assert_equal cases.size, JSON.parse(output)
    assert_equal [3, 2, 3, 1, 1, 1, 1], users.map { |u| Pupil::Family.find_by!(email: u[:email]).profiles.sole.studies.sole.turns.count }
  end
end
