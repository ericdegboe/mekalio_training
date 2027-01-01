# frozen_string_literal: true

require "test_helper"
require_relative "../support/notebook_examples"
require_relative "../support/pupil_voice_helpers"

class PupilParameterChangesTest < ActionDispatch::IntegrationTest
  include NotebookExamples
  include PupilVoiceHelpers

  test "an edited comparison changes both baskets, the gesture set, the grading and the demonstration" do
    card = notebook_cards("MATH", ["M-CI-N05"]).fetch("M-CI-N05-FILETS")
    child = sign_in_pupil("CI")
    edit(card, "reference_inputs" => { "left" => 4, "right" => 2, "item" => "mango" })
    study = start_sheet(child, card)
    page = support_for(study).notebook_page
    assert_equal [4, 2], page.figure(:base).groups.map(&:count)
    assert_equal 6, css_select(".math-object").size
    assert_select ".worksheet-scene", /4 mangues.*2 mangues/
    assert_select ".math-groups [name=support_action]", count: 6
    assert_includes MekaV2::Pupil::PublicScreen.new(support_for(study)).transcript, "4 mangues"
    right, wrong = answer_options(card)
    assert_equal [">"], right.values
    attempts = wrong + [wrong.first]
    attempts.each { |answer| submit(study, card, answer) }
    assert_equal "demonstration", study.reload.phase
    assert_equal right, support_for(study).worked_example.answers
    assert_select "[data-adaptive-frame]", count: 3
    assert_select "[data-worksheet-result]", />/
    refute_match(/3 oranges|5 oranges/, response.body)
  end

  test "a new text stimulus keeps the current order of the picture choices" do
    with_local_text_tts(true) do
      card = notebook_cards("READ", ["R-CI-C01"]).fetch("R-CI-C01-E05")
      original = card.vision_sheet
      edit(card, "reference_seed" => card.template_defaults.fetch("analogue_seed"))
      refute_equal original, card.vision_sheet
      study = start_sheet(sign_in_pupil("CI"), card)
      assert_equal :listening, support_for(study).kind
      task = support_for(study).task
      material = task.tiles(task.fields.sole)
      assert_equal card.vision_sheet.dig("scenes", "pick").pluck("element"), material.fetch("tiles").pluck("element")
      art = material.fetch("tiles").map { |tile| MekaV2::SatinLibrary.open.reading_ci(material.fetch("bank"), tile) }
      paths = art.all? ? art.map { |entry| eleve_artwork_path(entry.fetch(:entry).fetch("id")) } :
        MekaV2::Pupil::ReadingFallback.images(material)
      assert_equal paths, css_select("[data-grading-form] .reading-tile img").pluck("src")
      submit(study, card, answer_options(card).first)
      assert_equal "summary", study.phase
    end
  end

  test "a new classification changes the public facts without carrying the original solution" do
    card = notebook_cards("CT", ["CT-CI-C01"]).fetch("CI-CT-DISCS")
    original = card.payload.dig("source", "support")
    edit(card, "reference_inputs" => { "layout" => 1 })
    study = start_sheet(sign_in_pupil("CI"), card)
    assert_equal :reasoning_sheet, support_for(study).kind
    current = card.payload.dig("source", "support")
    refute_equal original, current
    transcript = MekaV2::Pupil::PublicScreen.new(support_for(study)).transcript
    current.fetch("rows").each { |row| assert_includes transcript, row.last }
    submit(study, card, answer_options(card).first)
    assert_equal "summary", study.phase
  end

  private

  def edit(card, change)
    before = card.version_number
    MekaV2::Editor.apply!(card, change)
    assert_equal before + 1, card.reload.version_number
    assert_equal ["draft", false, false], [card.status, card.training_allowed, card.publication_allowed]
    assert_nil MekaV2::Pupil::Analogue.resolve(card)
    assert_not MekaV2::Pupil::NotebookRegistry.current?(card)
    copy = card.dup
    copy.payload = copy.payload.merge("unit" => "invalid")
    assert_not MekaV2::Pupil::NotebookRegistry.renderable?(copy)
  end

  def start_sheet(child, card)
    study = child.studies.create!(curriculum_unit: card.curriculum_unit, exercise: card, seen_ids: [card.id])
    display(study)
    assert support_for(study)&.notebook_page
    assert_select "[data-grading-form]", count: 1
    study
  end

  def submit(study, card, answer)
    post answer_eleve_unit_path(study.curriculum_unit), params: { turn: study.turn_token, answer: form_for(card, answer) }
    assert_redirected_to practice_eleve_unit_path(study.curriculum_unit)
    study.reload
    follow_redirect!
    assert_response :success
  end
end
