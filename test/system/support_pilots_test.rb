# frozen_string_literal: true

require "test_helper"
require "capybara"
require "open3"
require_relative "../support/pupil_browser"
require_relative "../support/notebook_browser"
require_relative "../support/math_examples"

class AdaptiveScreensBrowserTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include PupilBrowser
  include NotebookBrowser
  include MathExamples

  test "the workshop replays the twelve signed revisions in isolation" do
    cards = UNITS.keys.to_h { |id| [id, pilot_exercise(id)] }
    with_pilot_release(*cards.values) do
      Capybara.server = :puma, { Silent: true }
      server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
      data = { port: server.port, admin: pilot_admin.email, themes: browser_themes,
        password: PASSWORD, pilots: cards.keys.to_h { |id| [id, admin_support_pilot_path(id)] } }
      output, error, result = Open3.capture3("node", Rails.root.join("test/system/support_pilots.cjs").to_s, stdin_data: data.to_json)
      assert result.success?, error.gsub(PASSWORD, "[…]").first(2000)
      assert_equal cards.size * browser_themes.size, JSON.parse(output)["demonstrations"]
      assert_equal 0, Pupil::Turn.count
      assert_equal 0, Pupil::Study.count
    end
  end

  test "the twelve live pupil pages use the current catalogue from first attempt to the last visual step" do
    codes = MekaV2::Pupil::Workshop::PILOTS.values.map(&:first)
    rows = NotebookInventory::ROOT.join("CARTOGRAPHIE.jsonl").each_line.filter_map do |line|
      row = JSON.parse(line)
      row if row["kind"] == "reference" && codes.include?(row["exercise"])
    end
    assert_equal codes.sort, rows.pluck("exercise").sort
    users = rows.group_by { |row| row.fetch("subject") }.flat_map do |subject, group|
      cases = group.map { |row| [row["exercise"], 360, :demo] }
      browser_profiles(cases, group) { |study, row| current_attempts(study, row, subject) }
    end
    verify_profiles("pupil_reference_pages", users)
    assert_equal users.sum { |user| user.fetch(:threshold) }, Pupil::Turn.count
    assert_equal users.size, Pupil::Study.count
  end

  private

  def current_attempts(study, row, subject)
    support = support_for(study)
    assert_instance_of MekaV2::Pupil::AdaptiveSupport, support
    task = support.task
    count = row.dig("demo", "threshold")
    wrong = subject == "MATH" ? attempts(task) : answer_options(task.exercise).last
    answers = wrong.cycle.take(count).map { |entry| input(task, entry) }
    { answers: answers, title: support.notebook_page.heading, course: eleve_unit_path(study.curriculum_unit) }
  end
end
