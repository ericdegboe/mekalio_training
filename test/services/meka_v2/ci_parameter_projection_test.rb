# frozen_string_literal: true

require "test_helper"
require_relative "../../support/notebook_inventory"
require_relative "../../support/notebook_examples"
require_relative "../../support/pupil_voice_helpers"

class CiParameterProjectionTest < ActiveSupport::TestCase
  include NotebookInventory
  include NotebookExamples
  include PupilVoiceHelpers

  { "MATH" => 204, "CT" => 60, "READ" => 252 }.each do |subject, count|
    test "#{subject} can rebuild each CI exercise, its three editions and a fresh draw" do
      rows = ci_editions(subject)
      cards = notebook_cards(subject, rows.pluck("unit").uniq)
      assert_equal count, cards.size
      assert_equal count * 4, rows.size

      with_local_text_tts(true) do
        series = rows.group_by { |row| row.fetch("exercise") }
        rounds(series).each { |round| verify_projection(cards, round) }
      end
    end
  end

  private

  def ci_editions(subject)
    ROOT.join("CARTOGRAPHIE.jsonl").each_line.filter_map do |line|
      next unless line.include?('"CI"') && line.include?(%Q("#{subject}"))

      row = JSON.parse(line)
      row if row.values_at("grade", "subject") == ["CI", subject]
    end
  end

  # One call to the real batch resolver per round, with one edit per code.
  def rounds(series)
    signed = series.transform_values do |rows|
      assert_equal 1, rows.count { |row| row["kind"] == "reference" }
      assert_equal 3, rows.count { |row| row["kind"] == "variant" }
      rows.sort_by { |row| row.fetch("kind") }
    end
    fresh = series.to_h do |code, rows|
      seed = ((0..4).to_a - rows.pluck("seed")).first
      [code, { "kind" => "fresh", "seed" => seed, "id" => "#{code}@#{seed}" }]
    end
    Array.new(4) { |index| signed.transform_values { |rows| rows.fetch(index) } } << fresh
  end

  def verify_projection(cards, round)
    copies = cards.transform_values { |card| editable_copy(card) }
    changes = round.transform_values { |row| row["kind"] == "reference" ? {} : { "reference_seed" => row.fetch("seed") } }
    MekaV2::Resolver.call(copies.values, changes)
    copies.each do |code, current|
      row = round.fetch(code)
      assert_equal row.fetch("seed"), current.template_defaults.fetch("reference_seed"), row["id"]
      check_material(cards.fetch(code), current, row) unless row["kind"] == "fresh"
      check_page(current, row["id"])
    end
  end

  def editable_copy(card)
    card.dup.tap do |copy|
      copy.curriculum_unit = card.curriculum_unit
      copy.lesson = card.lesson
      copy.version_number = card.version_number + 1
    end
  end

  def check_material(original, current, row)
    if row["kind"] == "reference"
      assert_equal original.payload, current.payload, row["id"]
    else
      edition = MekaV2::Pupil::SealedVariant.new(original).sealed_copy(row.fetch("seed"))
      expected = edition.fetch("payload")
      keys = %w[steps interaction correction]
      assert_equal expected.slice(*keys), current.payload.slice(*keys), row["id"]
      assert_equal support_content(expected), support_content(current.payload), row["id"]
      assert_equal [edition["vision_sheet"]], [current.vision_sheet], row["id"] if row["subject"] == "READ"
    end
    return unless row["subject"] == "READ"

    assert_equal row.fetch("active_targets").sort, MekaV2::Pupil::ReadingGuidance.new(current).targets.sort, row["id"]
  end

  def support_content(payload)
    payload.dig("source", "support").to_h.except("id")
  end

  def check_page(current, id)
    task = MekaV2::Pupil::Task.new(current)
    return if task.audio_blocked?

    kind = MekaV2::Pupil::NotebookRegistry.resolve(task)
    assert kind, id
    study = Pupil::Study.new(exercise: current, curriculum_unit: current.curriculum_unit,
      observations: [], phase: "exercise", errors_count: 1)
    desk = MekaV2::Pupil::AdaptiveSupport.new(task, study, nil, "light", kind: kind)
    assert_kind_of Array, desk.actions, id
    assert_kind_of Array, desk.options, id

    study.phase = "demonstration"
    board = MekaV2::Pupil::AdaptiveSupport.new(task, study, nil, "light", kind: kind)
    frames = MekaV2::Pupil::VisualDemonstration.new(board).steps
    assert frames.size.between?(2, 3) && frames.all?(&:present?), id
  end
end
