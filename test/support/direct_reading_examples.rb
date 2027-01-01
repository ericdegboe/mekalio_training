# frozen_string_literal: true

require_relative "notebook_examples"
require_relative "notebook_inventory"

module DirectReadingExamples
  include NotebookExamples
  include NotebookInventory

  def reading_cards(units) = notebook_cards("READ", units)
  def sign_in_reader(grade) = sign_in_pupil(grade)

  def assert_visible_reading_question(page, id)
    labels = css_select(".notebook-heading, .decoding-answers legend:not(.pupil-visually-hidden), .decoding-question")
    assert_equal 1, labels.count { |node| node.text.squish == page.question.squish }, id
  end

  def reading_context(study)
    support = support_for(study)
    facts = study.last_submission.attributes.symbolize_keys.merge(seuil_demonstration: 3)
    MekaV2::Pupil::PublicScreen.new(support).tutor_turn(facts, ADAPTER.request_for(support.task.exercise), []).fetch("app_context")
  end
end
