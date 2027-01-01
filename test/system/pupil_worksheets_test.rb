# frozen_string_literal: true

require "test_helper"
require_relative "../support/notebook_browser"
require_relative "../support/pupil_voice_helpers"

class PupilWorksheetsBrowserTest < ActiveSupport::TestCase
  include NotebookBrowser
  include PupilVoiceHelpers

  test "the illustrated exercise has one task, a direct draft and a readable answer form" do
    cases = [
      ["CI-CT-TWOSHAPES@37", 360, :demo], ["CI-CT-SINGLESHAPE@126", 360, :success],
      ["CI-CT-EXPLAIN@1003", 360, :demo], ["CI-CT-RETURN@0", 360, :demo],
      ["CI-CT-RHYTHM", 768, :success], ["CP2-CT-DOOR@2", 360, :demo],
      ["CE1-CT-CROSSINGA", 1280, :demo]
    ]
    check_choices(cases, inventory("CT", %w[picture.scene cards.sort cards.pattern table.data]))
  end

  test "children can mark, change, correct and replay the evidence at four widths" do
    cases = [
      ["CI-CT-REQUEST", 360, :demo], ["CI-CT-ODDSHAPE", 390, :success], ["CI-CT-RHYTHM", 360, :success],
      ["CP2-CT-SHOP", 360, :demo], ["CP2-CT-DANCE", 1280, :success], ["CE1-CT-TESTINGA", 360, :demo],
      ["CE1-CT-RECORDA", 390, :success], ["CE2-CT-CHAINA", 768, :demo], ["CE2-CT-ROUTEA", 360, :demo],
      ["CM1-CT-NESTEDA", 1280, :demo], ["CM1-CT-REASONA", 360, :demo], ["CM1-CT-ORIGINA", 360, :success],
      ["CM1-CT-LEGENDA", 360, :demo], ["CM2-CT-GROUNDSA", 390, :success], ["CM2-CT-LEDGERA", 768, :demo],
      ["CP2-CT-YARD", 360, :demo], ["CE1-CT-GROWTHA", 390, :success],
      ["CM2-CT-HEADLINEA", 360, :demo], ["CM2-CT-POLLA", 1280, :success]
    ]
    rows = inventory("CT", %w[document.evidence document.compare document.links picture.scene cards.sort
      cards.pattern table.data chart.legend map.plan])
    check_choices(cases, rows)
  end

  test "audio references stay separate from choices, marks and answers" do
    cases = [
      ["R-CI-C01-E01", 360, :demo], ["R-CI-C02-E01", 390, :demo], ["R-CI-C03-E01", 768, :success],
      ["R-CI-L02-E01", 360, :demo], ["R-CP2-C01-E01", 360, :success], ["R-CE1-C09-E01", 1280, :demo],
      ["R-CE2-C07-E01", 360, :demo]
    ]
    with_local_text_tts(true) { check_choices(cases, inventory("READ", %w[sound.reference])) }
  end

  test "paper review of marks directly on pictures and evidence in context" do
    cases = [
      ["CI-CT-BIGBLOCK", 360, :demo], ["CI-CT-TWIN", 360, :success],
      ["CP2-CT-SHOP", 360, :demo], ["CP2-CT-YARD", 360, :demo],
      ["CM2-CT-GROUNDSA", 1280, :demo], ["CM2-CT-HEADLINEA", 360, :demo]
    ]
    check_choices(cases, inventory("CT", %w[document.evidence document.compare document.links picture.scene
      cards.sort cards.pattern table.data chart.legend map.plan]))
  end

  test "paper review of retried answers on a two-question picture" do
    check_choices([["CP2-CT-BAG", 360, :demo]], inventory("CT", %w[picture.scene]))
  end

  test "the same comparison artwork survives marking, feedback and the worked example" do
    cases = [
      ["CI-CT-TWIN@1654", 360, :demo], ["CI-CT-EXPLAIN@1298", 360, :success],
      ["CI-CT-PROOF@1115", 360, :demo], ["CI-CT-REPLICA@1091", 1280, :success],
      ["CI-CT-SUPPORT@1310", 360, :demo], ["CI-CT-REMOVE@14", 360, :demo]
    ]
    check_choices(cases, inventory("CT", %w[picture.scene cards.sort]))
  end

  test "a missing SVG layer restores the whole reading set including the draft and the worked example" do
    with_local_text_tts(true) do
      cases = [["R-CI-L02-E02@29", 360, :demo]]
      users = browser_profiles(cases, select_rows(cases, inventory("READ", %w[sound.reference]))) do |study, row|
        variant = study.resolved_variant
        first = MekaV2::Pupil::Programme.exercises(study.curriculum_unit).first
        study.update!(exercise: first, resolved_variant: nil, seen_ids: [first.id])
        flow = MekaV2::Pupil::StudyFlow.new(study)
        flow.submit(study.turn_token, answer_options(first).first)
        flow.advance(study.turn_token)
        assert_equal row["exercise"], study.exercise.code
        study.update!(resolved_variant: variant)
        task = study.presented_exercise
        _, misses = answer_options(task)
        { audio: true, answers: misses.take(row.dig("demo", "threshold")).map { |answer| form_for(task, answer) } }
      end
      verify_profiles("pupil_reading_recovery", users)
    end
  end

  private

  def check_choices(cases, inventory)
    users = browser_profiles(cases, select_rows(cases, inventory)) do |study, row|
      support = support_for(study)
      task = support.task.exercise
      right, misses = answer_options(task)
      { audio: support.kind == :listening, alternatives: support.alternatives.size,
        answers: (misses.cycle.take(row.dig("demo", "threshold")) + [right]).map { |answer| form_for(task, answer) } }
    end
    verify_profiles("pupil_worksheets", users)
  end
end
