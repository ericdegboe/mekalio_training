// Bind the public artwork to the existing form, preserving the original field values.
export function usePupilResponseForm(page, view, form) {
  for (const node of page.querySelectorAll(".scene, .prompt")) {
    if ([view.scene, view.prompt].includes(node.textContent.trim())) node.hidden = true
  }

  const responses = page.querySelector(".responses")
  if (!responses) return

  const choices = Array.from(form.querySelectorAll('input[type="radio"][data-field][data-option]'))
  for (const entry of responses.querySelectorAll('.entry[data-type="choix"]')) {
    const field = view.fields[Number(entry.dataset.field)]
    if (!field) continue

    for (const key of entry.querySelectorAll('button[data-do="key"]')) {
      const artwork = key.querySelector(".key-symbol svg")
      if (!artwork) continue

      const option = field.options[Number(key.dataset.key)]
      const input = choices.find(choice => choice.dataset.field === field.id && choice.dataset.option === option)
      if (!input) continue

      artwork.classList.add("pupil-native-answer-art")
      artwork.setAttribute("aria-hidden", "true")
      input.after(artwork)
    }
  }
  responses.hidden = true
}

export function usePupilCollectionOptions(frame, field, form) {
  const cards = Array.from(frame.querySelectorAll("button[data-collection-choice]"))
  if (!cards.length) return

  const choices = Array.from(form.querySelectorAll('input[type="radio"][data-field][data-option]'))
  const placements = cards.map(card => ({
    artwork: card.querySelector(":scope > svg.items"),
    input: choices.find(choice => choice.dataset.field === field.id &&
      choice.dataset.option === field.options[Number(card.dataset.collectionChoice)])
  }))
  const grid = cards[0].closest(".choices-grid")
  const heading = grid?.previousElementSibling
  if (heading?.matches(".zone-label")) {
    if (heading.previousElementSibling?.matches(".divider")) heading.previousElementSibling.remove()
    heading.remove()
  }

  if (grid && placements.every(({ artwork, input }) => artwork && input)) {
    for (const { artwork, input } of placements) {
      const label = input.closest("label")
      label.classList.add("pupil-option-illustrated")
      artwork.classList.add("pupil-collection-answer-art")
      label.append(artwork)
    }
    grid.remove()
  } else {
    // The numbers and illustrated baskets remain visible as evidence.
    for (const card of cards) {
      const reference = card.ownerDocument.createElement("div")
      reference.className = `${card.className} pupil-reference-card`
      reference.append(...card.childNodes)
      card.replaceWith(reference)
    }
    frame.querySelector(".mp-order")?.remove()
  }
}
