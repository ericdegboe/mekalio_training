# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/adaptive_support_examples"

class PupilGraphemesBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include AdaptiveSupportExamples

  test "pencil gestures, hints, keyboard choices and demonstrations work in the actual CI notebook" do
    pilot_admin
    cases = [
      ["vowel_word", nil, 360], ["vowel_pair", 52, 360], ["vowel_gap", 74, 360],
      ["vowel_peer", 28, 1280], ["vowel_unit", 102, 360], ["vowel_set", 25, 1280],
      ["nasal_set", nil, 360], ["nasal_pair", 19, 360], ["nasal_gap", 38, 1280],
      ["nasal_word", nil, 1280], ["nasal_peer", 59, 360], ["nasal_unit", 76, 360]
    ]
    cards = %w[R-CI-D10 R-CI-D11].flat_map do |code|
      MekaV2::Importer.new(subject: "READ", grade: "CI", lot: code).run!
      CurriculumUnit.find_by!(code: code).exercises.to_a
    end.index_by { |card| card.template_payload.fetch("family") }
    users = cases.map do |template, seed, width|
      card = cards.fetch(template)
      child = pilot_family("grapheme-#{template}-#{width}", [card])
      child.update!(auto_read: true)
      child.studies.sole.update!(resolved_variant: MekaV2::Pupil::SealedVariant.new(card).resolve(seed)) if seed
      { template: template, width: width, email: child.family.email, path: practice_eleve_unit_path(card.curriculum_unit) }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { port: server.port, users: users, password: PASSWORD }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/pupil_graphemes.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(PASSWORD, "[…]").first(2300)
    assert_equal cases.size, JSON.parse(output)
    assert_equal [2, 1, 3, 1, 3, 1, 1, 2, 3, 1, 1, 1], users.map { |u| Pupil::Family.find_by!(email: u[:email]).profiles.sole.studies.sole.turns.count }
  end
end
