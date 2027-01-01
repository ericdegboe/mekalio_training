# frozen_string_literal: true

# Fixtures for the original reader (raw SVG, native CI material and its
# coordinate gestures). These cards predate a bound notebook template.
# Preserve their exact content and source route. Current, fully bound cards
# are exercised separately through NotebookBrowser and the edition matrix.
module ReaderFixture
  def unbound_reader_card(card)
    card.update_column(:template_payload, card.template_payload.except("reference_id"))
    assert_nil MekaV2::Pupil::NotebookRegistry.resolve(MekaV2::Pupil::Task.new(card))
    card
  end
end
