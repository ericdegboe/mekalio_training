# frozen_string_literal: true

require "test_helper"
require_relative "../support/direct_reading_examples"

class PupilHeldPagesTest < ActionDispatch::IntegrationTest
  include DirectReadingExamples

  # Exercise the same ERB as the pupil route without publishing, substituting
  # a recording, sending any sound to a browser, or creating a pupil session.
  test "render all three offline frames for each held version in isolation" do
    listening = inventory("READ", %w[sound.reference])
    rows = (document_editions + listening).reject { |row| row["access"] == "listed" }
    assert_equal({ "audio_hold" => 288, "hold" => 24 }, rows.pluck("access").tally)
    cards = reading_cards(rows.pluck("unit").uniq)
    rows.each do |row|
      support = projection(cards.fetch(row["exercise"]), row)
      assert_equal row.fetch("source_code"), support.task.exercise.payload.fetch("code"), row["id"]
      1.upto(3) { |stage| check_frame(support, stage, row["id"]) }
    end
  end

  private

  def projection(card, row)
    if row["kind"] == "variant"
      data = MekaV2::Pupil::SealedVariant.new(card).sealed_copy(row.fetch("seed"))
      assert data.present?, row["id"]
    end
    study = Pupil::Study.new(curriculum_unit: card.curriculum_unit, exercise: card,
      resolved_variant: data, observations: [], phase: "demonstration")
    task = MekaV2::Pupil::Task.new(study.presented_exercise, study: study)
    kind = row["access"] == "audio_hold" ? :listening : :text_reading
    MekaV2::Pupil::AdaptiveSupport.new(task, study, nil, "light", kind: kind)
  end

  def check_frame(support, stage, id)
    markup = Eleve::UnitsController.render(
      partial: "eleve/units/adaptive/#{support.kind}", locals: { support: support, frame: stage },
      assigns: { study: support.study, unit: support.study.curriculum_unit })
    html = Nokogiri::HTML5.fragment(markup)
    assert_equal [stage.to_s], html.css("[data-decoding-stage]").map { |el| el["data-decoding-stage"] }, id
    assert_empty html.css("[data-grading-form], [name=support_action]"), id
    assert_empty html.css("[data-stimulus]"), id if support.task.audio_blocked?
    expected = stage == 3 ? support.fields.size : 0
    assert_equal expected, html.css("[data-reading-result]").size, id
  end
end
