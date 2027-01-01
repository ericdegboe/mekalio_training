# frozen_string_literal: true

require "test_helper"
require_relative "../support/direct_reading_examples"
require_relative "../support/notebook_inventory"
require_relative "../support/pupil_voice_helpers"

class PupilListeningNotebookTest < ActionDispatch::IntegrationTest
  include DirectReadingExamples
  include PupilVoiceHelpers
  include NotebookInventory

  test "listening tracks, draft and three frames for 288 playable editions with 288 offline studio controls" do
    with_local_text_tts(true) do
      rows = inventory("READ", %w[sound.reference])
      assert_equal({ "audio_hold" => 288, "listed" => 288 }, rows.map { |r| r["access"] }.tally)
      cards = reading_cards(rows.pluck("unit").uniq)
      rows.group_by { |r| r["grade"] }.each do |grade, group|
        child = sign_in_reader(grade)
        group.group_by { |r| r["unit"] }.each_value do |unit|
          study = child.studies.new(curriculum_unit: cards.fetch(unit.first["exercise"]).curriculum_unit)
          unit.each { |row| check_edition(study, cards.fetch(row["exercise"]), row) }
        end
      end
    end
  end

  test "mixed and missing atlas variants keep one style through the listening exercise and its demonstration" do
    ids = %w[R-CI-C02-E04@141 R-CI-L01-E01@3 R-CI-L01-E02@5 R-CI-L02-E06@168
      R-CI-T03-E03@8 R-CI-T03-E04@75 R-CI-T03-E05@74 R-CI-T03-E06@325]
    rows = inventory("READ", %w[sound.reference]).select { |row| ids.include?(row["id"]) }
    assert_equal ids.sort, rows.pluck("id").sort
    with_local_text_tts(true) do
      cards = reading_cards(rows.pluck("unit").uniq)
      child = sign_in_reader("CI")
      rows.group_by { |row| row["unit"] }.each_value do |group|
        study = child.studies.new(curriculum_unit: cards.fetch(group.first["exercise"]).curriculum_unit)
        group.each do |row|
          check_edition(study, cards.fetch(row["exercise"]), row)
          assert_select "[data-reading-result] .reading-satin", minimum: 1
        end
      end
    end
  end

  private

  def check_edition(study, card, row)
    id = row["id"]
    available = row["access"] == "listed"
    data = if row["kind"] != "reference"
      variant = MekaV2::Pupil::SealedVariant.new(card)
      assert_nil variant.resolve(row["seed"]), id unless available
      variant.sealed_copy(row["seed"])
    end
    study.update!(exercise: card, resolved_variant: data, phase: "exercise", errors_count: 0,
      observations: [], focus_field: nil, seen_ids: [card.id], completed_ids: [])
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    assert_equal row.fetch("source_code"), task.exercise.payload.fetch("code"), id
    assert_equal !available, task.audio_blocked?, id
    flow = MekaV2::Pupil::StudyFlow.new(study)
    assert_equal row.dig("demo", "threshold"), flow.threshold, id
    right, misses = answer_options(task.exercise)
    if available
      support = support_for(study)
      assert_equal :listening, support&.kind, id
      check_listening_screen(support, row)
      check_flow(flow, study, right, misses, id)
    else
      # Never enable a studio recording, even to test the paper projection.
      assert_nil support_for(study), id
      assert_raises(MekaV2::Pupil::StudyFlow::Stale) { flow.assess(task, right) }
      support = MekaV2::Pupil::AdaptiveSupport.new(task, study, nil, "light", kind: :listening)
      check_marks(support, row)
      study.phase = "demonstration"
      assert_equal right, support.worked_example.answers, id
      assert_equal 3, support.worked_example.steps.size, id
    end
  end

  def check_marks(support, row)
    id = row["id"]
    assert_equal row["active_targets"].sort, support.notebook_page.targets.sort, id
    scratch = row["views"].select { |v| v["role"] == "scratch" }.map { |v| v.dig("scratchpad", "mode") }
    marks = support.workspace
    assert_equal scratch.include?("counters"), Array(marks&.counters).any?, id
    assert_equal scratch.include?("mark"), Array(marks&.cards).any?, id
    return if scratch.empty?

    support.act!(support.actions.first["ref"])
    assert_equal 1, support.observations.size, id
    support.act!(support.actions[-2]["ref"])
    assert_empty support.observations
  end

  def check_listening_screen(support, row)
    display(support.study)
    id = row["id"]
    assert_select ".listening-page", count: 1
    assert_select "label [data-stimulus], [data-speak], [data-adaptive-frame], .pupil-form input[checked]", count: 0
    routes = support.task.clips.each_index.map do |slot|
      stimulus_eleve_unit_path(support.study.curriculum_unit, slot: slot, tour: support.study.turn_token)
    end
    assert_equal routes.sort, css_select("[data-stimulus]").map { |el| el["data-stimulus"] }.sort, id
    assert_equal support.actions.pluck("ref").sort, css_select("[name=support_action]").map { |el| el["value"] }.sort, id
    assert_equal row["fields"].sum { |field| field["options"].size }, css_select(".pupil-choice-card input").size, id
    css_select(".pupil-choices").each do |choices|
      tiles = choices.css(".reading-tile:not([data-kind=audio])")
      next if tiles.empty?

      pictures = tiles.map { |tile| tile.element_children.select { |child| %w[img svg].include?(child.name) }.sole }
      assert_equal 1, pictures.map { |picture| [picture.name, picture["class"]] }.uniq.size, id
      assert_equal "reading-satin", pictures.first["class"], id if row["grade"] == "CI"
      assert_equal tiles.size, pictures.map { |picture| picture["src"] || picture.to_html }.uniq.size, id
    end
    check_marks(support, row)
  end

  def check_flow(flow, study, right, misses, id)
    misses.cycle.take(flow.threshold).each_with_index do |answer, index|
      flow.submit(study.turn_token, answer, repere: ("support" if study.phase == "proof"))
      assert_equal index + 1, study.errors_count, id
      next unless study.phase == "proof"

      display(study)
      assert_select "input[name=repere][required]", count: 2
      assert_select "[data-adaptive-frame], [data-speak]", count: 0
      actions = support_for(study).actions.pluck("ref")
      assert_equal actions.sort, css_select("[name=support_action]").pluck("value").sort, id
    end
    assert_equal "demonstration", study.phase, id
    display(study)
    assert_select "[data-adaptive-frame]", count: 3
    frames = css_select("[data-adaptive-frame]")
    prompts = frames.first.css("[data-stimulus]").map { |cue| cue["data-stimulus"] }
    frames.drop(1).each do |frame|
      replay = frame.css("[data-stimulus]").map { |cue| cue["data-stimulus"] }
      assert_empty prompts - replay, id
      assert_equal replay.uniq, replay, id
    end
    assert_select "[data-reading-result]", count: right.size
    assert_equal study.last_submission.tutor_messages.map(&:squish),
      css_select(".notebook-explanation").map { |el| el.text.squish }, id
    study.update!(phase: "exercise", errors_count: 0, observations: [], focus_field: nil)
    flow.submit(study.turn_token, right)
    assert_equal "summary", study.phase, id
    display(study)
    assert_select "[data-reading-result]", count: right.size
  end
end
