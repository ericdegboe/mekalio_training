// One frame and one spoken sentence at a time. With JS off the illustrated
// explanation remains readable in order. No remote speech provider.
function mountDemo(demo, { localVoice, speak }) {
  const frames = Array.from(demo.querySelectorAll("[data-aide-frame]"))
  const player = demo.querySelector(".aide-player")
  const prev = player.querySelector("[data-aide-prev]")
  const next = player.querySelector("[data-aide-next]")
  const dots = player.querySelectorAll(".aide-dots i")
  const automatic = !!demo.querySelector("[data-automatic=true]")
  const onward = demo.parentNode.querySelector("form.button_to")
  let current = 0
  let finished = false

  const show = (i, narrate) => {
    current = i
    if (current === frames.length - 1) finished = true
    if (onward) onward.hidden = !finished
    frames.forEach((frame, j) => {
      frame.hidden = j !== i
      dots[j].classList.toggle("is-current", i === j)
    })
    prev.disabled = current === 0
    next.querySelector("span").textContent = current === frames.length - 1 ? "Revoir" : "Suite"
    if (narrate) {
      window.speechSynthesis?.cancel()
      demo.querySelectorAll("[data-speak]").forEach(b => b.setAttribute("aria-pressed", "false"))
      if (automatic && localVoice()) speak(frames[i].querySelector("[data-speak]"))
    }
  }
  prev.addEventListener("click", () => show(Math.max(0, current - 1), true))
  next.addEventListener("click", () => show((current + 1) % frames.length, true))
  show(0, false)
  player.hidden = false
}

// Refresh the real board and its signed state. Preserve the pupil's draft
// answer (including a binary proof) while the pupil manipulates the board.
async function move(event) {
  const form = event.target
  if (!form.matches("form[data-aide-action]")) return
  const board = form.closest("[data-aide-board]")
  if (!board || typeof fetch !== "function") return
  event.preventDefault()
  if (board.hasAttribute("aria-busy")) return

  const button = form.querySelector("button")
  const payload = new FormData(form)
  const offset = button.getBoundingClientRect().top
  board.setAttribute("aria-busy", "true")
  try {
    const result = await fetch(form.action, { method: "POST", body: payload, mode: "same-origin" })
    const doc = new DOMParser().parseFromString(await result.text(), "text/html")
    const updated = doc.querySelector("[data-aide-board]")
    if (!result.ok || !updated || doc.querySelector("[role=alert], .pupil-notice")) throw new Error()
    const panel = document.querySelector("[data-aide-panel]")
    for (const key of ["trace", "turn"]) {
      const replacement = doc.querySelector("form[data-grading-form] input[name=" + key + "]")
      if (replacement) {
        for (const element of document.querySelectorAll("input[name=" + key + "]")) element.value = replacement.value
      }
    }
    const hint = document.querySelector("[data-aide-hint]")
    if (hint && doc.querySelector("[data-aide-hint]")) {
      if (hint.querySelector("[aria-pressed=true]")) window.speechSynthesis?.cancel()
      hint.replaceWith(doc.querySelector("[data-aide-hint]"))
    }
    board.replaceWith(updated)
    if (panel) panel.replaceWith(doc.querySelector("[data-aide-panel]"))
    document.dispatchEvent(new Event("aide:updated"))
    const buttons = Array.from(updated.querySelectorAll("button"))
    const target = buttons.find(b => b.ariaLabel === button.ariaLabel) ||
      buttons.find(b => !b.closest(".aide-ruler")) || buttons[0]
    if (target) {
      target.focus({ preventScroll: true })
      if (target.getBoundingClientRect().bottom > window.innerHeight || target.getBoundingClientRect().top < 0) {
        window.scrollBy(0, target.getBoundingClientRect().top - offset)
      }
    }
  } catch {
    board.removeAttribute("aria-busy")
    // Never replay a possibly consumed move automatically.
    const notice = document.createElement("p")
    notice.setAttribute("role", "alert")
    notice.className = "pupil-notice"
    notice.textContent = "Ce geste n’a pas pu être confirmé. Rouvre l’exercice avant de continuer."
    board.querySelectorAll("button").forEach(b => b.disabled = true)
    board.closest(".pupil-exercise").querySelectorAll("[data-grading-form] input[type=submit]").forEach(b => b.disabled = true)
    board.prepend(notice)
  }
}

export function installAdaptiveSupport(options) {
  const demo = document.querySelector("[data-aide-demo]")
  const board = document.querySelector("[data-aide-board]")
  if (!board && !demo && !document.querySelector(".aide-lab")) return

  if (board) {
    document.addEventListener("submit", move)
    document.addEventListener("submit", event => {
      if (document.querySelector("[data-aide-board][aria-busy]")) event.preventDefault()
    })
  }
  if (demo) mountDemo(demo, options)
  const refreshSpeakers = () => {
    const enabled = !!options.localVoice()
    for (const b of document.querySelectorAll("[data-speak]")) b.hidden = !enabled
  }
  refreshSpeakers()
  document.addEventListener("aide:updated", refreshSpeakers)
  window.speechSynthesis?.addEventListener("voiceschanged", refreshSpeakers)
}
