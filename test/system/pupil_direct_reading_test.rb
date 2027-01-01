# frozen_string_literal: true

require "test_helper"
require_relative "../support/notebook_browser"

class PupilDirectReadingBrowserTest < ActiveSupport::TestCase
  include NotebookBrowser

  # Choose different shapes, not one UI script per exercise. The correct
  # option indexes and all gestures come from the active, isolated edition.
  CASES = [
    ["CI-D03-E01", 360, :demo], ["CI-D03-E05", 1280, :success],
    ["CI-D07-E06", 360, :success], ["CI-D07-E05@6", 1280, :demo],
    ["CI-D08-E05@7", 360, :demo], ["CI-D08-E05@9", 1280, :success],
    ["CI-D09-E05", 360, :success], ["CI-D12-E02", 360, :demo], ["CI-D13-E06", 1280, :success],
    ["CP2-D02-E06", 360, :success], ["CP2-D04-E05", 360, :demo], ["CP2-D04-E06@317", 1280, :success],
    ["CP2-D12-E06@243", 360, :demo], ["CP2-D17-E06", 1280, :demo],
    ["CE1-D02-E06@64", 360, :success], ["CE1-D01-E02", 1280, :demo],
    ["CE2-D03-E06", 360, :demo], ["CE2-D03-E05", 1280, :success],
    ["CM1-D02-E02", 360, :demo], ["CM1-D02-E06", 1280, :success],
    ["CM2-D02-E05", 360, :demo], ["CM2-D01-E06@64", 1280, :success],
    ["CI-D08-E03", 390, :success], ["CM2-D02-E06", 768, :demo]
  ].freeze

  test "the light pupil notebook handles touch and keyboard across all six grades" do
    visit_reading_pages(CASES, direct_editions)
  end

  test "printed passages keep the pencil, handwriting, comparisons and checked answers separate" do
    cases = [
      ["CI-D01-E03", 360, :demo], ["CI-D01-E06", 390, :success],
      ["CI-D02-E03", 360, :demo], ["CI-D02-E05", 1280, :demo], ["CI-D02-E06@75", 360, :success],
      ["CI-T01-E04", 360, :demo], ["CI-T04-E03", 360, :success], ["CI-T04-E06", 768, :demo],
      ["CI-C05-E06@27", 360, :demo], ["CI-C06-E02", 360, :success],
      ["CP2-C03-E06@45", 360, :demo], ["CP2-C03-E01", 1280, :success], ["CP2-T01-E06", 390, :demo],
      ["CE1-C03-E02@51", 768, :demo], ["CE2-C09-E05@83", 360, :success],
      ["CM1-T10-E03@35", 1280, :demo], ["CM2-C11-E06@83", 360, :demo], ["CM2-C11-E03@53", 1280, :success]
    ]
    visit_reading_pages(cases, text_editions)
  end

  test "document and diagram pages work on small touch screens, tablets and desktops" do
    cases = [
      ["CI-F03-E06", 360, :demo], ["CP2-T02-E05", 1280, :success],
      ["CM2-L05-E03", 360, :demo], ["CM1-T07-E03", 360, :demo],
      ["CM2-T09-E06", 768, :success], ["CE2-C04-E04", 360, :demo],
      ["CM2-C10-E02", 360, :success], ["CM1-T08-E03", 1280, :demo],
      ["CE1-L06-E06", 390, :demo], ["CI-T02-E06", 360, :demo],
      ["CP2-T03-E06", 360, :success], ["CE1-T04-E06", 360, :demo],
      ["CE2-T02-E06", 360, :demo], ["CE2-T03-E06", 360, :demo],
      ["CM1-T04-E06", 360, :demo], ["CM1-T05-E06", 360, :success],
      ["CM1-T09-E05", 768, :demo], ["CM2-T03-E03", 1280, :success]
    ]
    visit_reading_pages(cases, document_editions + illustrated_editions)
  end

  test "paper review of comic panels, paragraphs and written directions" do
    cases = [
      ["CP2-T03-E01", 360, :demo], ["CP2-T03-E06", 1280, :demo],
      ["CM2-L05-E03", 360, :demo], ["CP2-F03-E01", 360, :success], ["CP2-T02-E02", 360, :success]
    ]
    visit_reading_pages(cases, document_editions + illustrated_editions)
  end

  private

  def visit_reading_pages(cases, inventory)
    rows = select_rows(cases.map { |name, *rest| ["R-#{name}", *rest] }, inventory)
    users = browser_profiles(cases, rows) do |study, row|
      task = study.presented_exercise
      right, misses = answer_options(task)
      { passage: row.dig("views", 0, "display", "mode") != "decoding",
        alternatives: row["views"].count { |view| view["role"] == "alternative" },
        tool: row["views"].find { |v| %w[scratch alternative].include?(v["role"]) }&.dig("scratchpad", "mode"),
        answers: (misses.cycle.take(3) + [right]).map { |answer| form_for(task, answer) } }
    end
    verify_profiles("pupil_direct_reading", users)
  end
end
