// Only the server can advance an exercise. Each gesture uses the current
// form, including after the first endpoint of a link has been confirmed.
export function handleGesture(event) {
  const form = event.target
  if (!form.matches("form[data-adaptive-action]") || !form.closest("[data-adaptive-board]")) return
  if (typeof fetch !== "function") return

  event.preventDefault()
  postGesture(form)
}

export async function postGesture(form, follow) {
  const board = form.closest("[data-adaptive-board]")
  if (!board || board.hasAttribute("aria-busy")) return

  const focus = rememberFocus(form)
  board.setAttribute("aria-busy", "true")
  try {
    const doc = await submitGesture(form, board)
    const updated = replaceBoard(board, doc)
    const next = follow?.(updated)
    if (next?.form) return postGesture(next.form)
    restoreFocus(updated, focus)
  } catch {
    failGesture(board)
  }
}

async function submitGesture(form, board) {
  const payload = new FormData(form)
  for (const row of board.querySelectorAll("[data-draft-line]")) payload.append("draft[]", row.value)
  const result = await fetch(form.action, { method: "POST", body: payload, mode: "same-origin" })
  const doc = new DOMParser().parseFromString(await result.text(), "text/html")
  const problem = doc.querySelector("[role=alert], .pupil-notice, [data-tutor-notice]:not([hidden])")
  if (!result.ok || problem || !doc.querySelector("[data-adaptive-board]")) throw new Error("Gesture declined")
  return doc
}

function replaceBoard(board, doc) {
  const updated = doc.querySelector("[data-adaptive-board]")
  const panel = document.querySelector("[data-adaptive-panel]")
  for (const key of ["trace", "turn"]) {
    const replacement = doc.querySelector("form[data-grading-form] input[name=" + key + "]")
    if (replacement) {
      for (const element of document.querySelectorAll("input[name=" + key + "]")) element.value = replacement.value
    }
  }
  const hint = document.querySelector("[data-adaptive-hint]")
  if (hint && doc.querySelector("[data-adaptive-hint]")) {
    if (hint.querySelector("[aria-pressed=true]")) window.speechSynthesis?.cancel()
    hint.replaceWith(doc.querySelector("[data-adaptive-hint]"))
  }
  const restorePosition = rememberScroll(board, updated)
  board.replaceWith(updated)
  restorePosition()
  if (panel) panel.replaceWith(doc.querySelector("[data-adaptive-panel]"))
  document.dispatchEvent(new Event("adaptive:updated"))
  return updated
}

// A tap near the far end of a ruler or a table must not move the desk
// back to the beginning. A change of representation starts a fresh view.
function rememberScroll(board, updated) {
  const layout = root => root.querySelector("[data-presentation]")?.dataset.presentation
  const sameMaterial = layout(board) === layout(updated)
  const scrollers = ".math-scroll, .math-table"
  const offsets = Array.from(board.querySelectorAll(scrollers), element => element.scrollLeft)
  return () => {
    if (!sameMaterial) return
    updated.querySelectorAll(scrollers).forEach((element, i) => {
      if (offsets[i]) element.scrollLeft = offsets[i]
    })
  }
}

function rememberFocus(form) {
  const button = form.querySelector("button")
  const sketch = form.closest("[data-placement]")
  const range = form.querySelector("input[type=range]")
  const byKeyboard = form.contains(document.activeElement)
  const offset = (range || sketch || button).getBoundingClientRect().top
  return { button, sketch, range, byKeyboard, offset }
}

function peerButton(updated, button) {
  const buttons = Array.from(updated.querySelectorAll("button:not(.sketch-commit)"))
  // A mark becomes an erase action. Keep keyboard focus on the same message.
  const position = button.dataset.messagePosition
  const mark = button.closest("[data-reading-position]")?.dataset.readingPosition
  return (button.matches(".message-switch") && updated.querySelector(".message-switch")) ||
    (mark && updated.querySelector(`[data-reading-position="${mark}"] button`)) ||
    (button.matches(".calculation-switch") && updated.querySelector(".calculation-switch")) ||
    (button.matches(".stick-target") && updated.querySelector("button.stick-target")) ||
    (position && buttons.find(b => b.dataset.messagePosition === position)) ||
    buttons.find(b => b.ariaLabel === button.ariaLabel) ||
    buttons.find(b => !b.closest(".adaptive-ruler")) || buttons[0]
}

function focusReadingStart(updated) {
  const aid = updated.querySelector(".reading-workspace")
  const start = aid?.querySelector("button.reading-token") || updated.querySelector(".reading-passage")
  if (!start) return false

  start.focus({ preventScroll: true })
  const material = aid || start
  material.scrollIntoView({ block: "start" })
  return true
}

function restoreFocus(updated, { button, sketch, range, byKeyboard, offset }) {
  if (button.matches(".message-switch") && updated.querySelector(".reading-page") && focusReadingStart(updated)) return
  if (range) {
    const key = range.hasAttribute("data-pair") ? "data-pair" : "data-sample-position"
    const slider = updated.querySelector(`input[${key}="${range.getAttribute(key)}"]`)
    if (byKeyboard) slider?.focus({ preventScroll: true })
    return
  }
  if (sketch) {
    if (byKeyboard) updated.querySelector(".sketch-coordinates select")?.focus({ preventScroll: true })
    return
  }
  const target = peerButton(updated, button)
  if (!target) return

  target.focus({ preventScroll: true })
  const sheet = target.closest(".tutor-sheet")
  const bounds = target.getBoundingClientRect()
  if (bounds.bottom > (sheet?.clientHeight ?? window.innerHeight) || bounds.top < 0) {
    const viewport = sheet || window
    viewport.scrollBy(0, bounds.top - offset)
  }
}

function failGesture(board) {
  board.removeAttribute("aria-busy")
  // Never replay a possibly consumed move automatically.
  const notice = document.createElement("p")
  notice.setAttribute("role", "alert")
  notice.className = "pupil-notice"
  notice.textContent = "Ce geste n’a pas pu être confirmé. Rouvre l’exercice avant de continuer."
  board.querySelectorAll("button").forEach(b => b.disabled = true)
  board.closest(".pupil-exercise")?.querySelectorAll("[data-grading-form] input[type=submit]").forEach(b => b.disabled = true)
  board.prepend(notice)
}
