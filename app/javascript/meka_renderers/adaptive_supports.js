import { handleGesture } from "meka_renderers/board_gesture"
import { mountMathAdjustments } from "meka_renderers/math_adjustments"
import { mountLinks } from "meka_renderers/pencil_links"
import { mountCounterTrays } from "meka_renderers/counter_tray"
import { mountPartitions } from "meka_renderers/partition"
import { mountSketches } from "meka_renderers/sketch"
import { mountNumberPad } from "meka_renderers/number_pad"

// One frame and one spoken sentence at a time. With JS off the illustrated
// explanation remains readable in order. No remote speech provider.
function mountDemo(demo, { localVoice, speak }) {
  const frames = Array.from(demo.querySelectorAll("[data-adaptive-frame]"))
  const player = demo.querySelector(".adaptive-player")
  const prev = player.querySelector("[data-adaptive-prev]")
  const next = player.querySelector("[data-adaptive-next]")
  const dots = player.querySelectorAll(".adaptive-dots i")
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
  demo.closest("main#contenu")?.focus({ preventScroll: true })
}

// Only presentation lives here. Reading an existing hint never sends an event to Rails.
function mountTutorBar(bar) {
  const sheet = document.querySelector(".tutor-sheet")
  const form = sheet.querySelector("[data-grading-form]")
  const hint = bar.querySelector("[data-tutor-hint]")
  const notice = bar.querySelector("[data-tutor-notice]")
  const message = bar.querySelector(".tutor-message")
  const label = bar.querySelector(".tutor-label")
  const hintLabel = label.textContent
  const firstMissing = () => form.querySelector(":is(input, textarea, select):invalid")

  // A taller sheet must not move the last choice away from the pupil's finger.
  function keepPosition() {
    if (!bar.open) return
    const remaining = sheet.scrollHeight - sheet.clientHeight - sheet.scrollTop
    const tail = sheet.scrollTop ? Math.max(0, message.offsetHeight - remaining) : 0
    sheet.style.setProperty("--tutor-tail", tail + "px")
  }
  function fold() {
    keepPosition()
    bar.open = false
  }
  function resume() {
    if (bar.hidden) return
    fold()
    bar.querySelector(".message-retry")?.remove()
    if (hint.textContent) {
      notice.hidden = true
      hint.hidden = false
      label.textContent = hintLabel
    } else if (!firstMissing()) {
      bar.hidden = true
    }
  }
  bar.querySelector("summary").addEventListener("click", keepPosition)
  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && bar.open) fold()
  })
  form.addEventListener("input", resume)
  form.addEventListener("change", resume)
  document.addEventListener("notebook:work", resume)
  document.addEventListener("adaptive:updated", resume)
  form.addEventListener("invalid", event => {
    event.preventDefault()
    if (event.target !== firstMissing()) return
    bar.querySelector(".message-retry")?.remove()
    bar.hidden = false
    bar.open = true
    hint.hidden = true
    notice.hidden = false
    label.textContent = "À compléter"
    notice.textContent = event.target.validity.valueMissing ? form.dataset.missingMessage : event.target.dataset.formatMessage
    if (!notice.textContent) notice.textContent = event.target.validationMessage
    event.target.focus({ preventScroll: true })
    const target = event.target.closest("fieldset, label") || event.target
    target.scrollIntoView({ block: "nearest" })
  }, true)

  // On a short screen, keep the answers in sight if both messages still fit.
  if (bar.open && document.body.classList.contains("pupil-notebook")) {
    document.fonts.ready.then(() => {
      const board = sheet.querySelector("[data-adaptive-board]")
      if (board && !sheet.scrollTop && sheet.scrollHeight - sheet.clientHeight <= board.getBoundingClientRect().top) {
        sheet.scrollTop = sheet.scrollHeight
      }
    })
  }
}

function watchAxisWidths() {
  if (!window.ResizeObserver) return
  const axes = new ResizeObserver(entries => {
    for (const { target } of entries) {
      target.nextElementSibling.hidden = target.scrollWidth <= target.clientWidth
    }
  })
  const measureAxes = () => {
    axes.disconnect()
    document.querySelectorAll("[data-axis-scroll]").forEach(line => axes.observe(line))
  }
  measureAxes()
  document.addEventListener("adaptive:updated", measureAxes)
}

export function installAdaptiveSupport(options) {
  const demo = document.querySelector("[data-adaptive-demo]")
  const board = document.querySelector("[data-adaptive-board]")
  if (!board && !demo && !document.querySelector(".adaptive-lab")) return

  watchAxisWidths()

  if (board) {
    const tutorBar = document.querySelector("[data-tutor-bar]")
    if (tutorBar) mountTutorBar(tutorBar)
    const pad = document.querySelector("[data-number-pad]")
    if (pad) mountNumberPad(pad, tutorBar)
    const mountMaterials = () => {
      mountSketches()
      mountPartitions()
      const current = document.querySelector("[data-adaptive-board]")
      mountCounterTrays(current)
      mountLinks(current)
      mountMathAdjustments(current)
    }
    mountMaterials()
    document.addEventListener("adaptive:updated", mountMaterials)
    document.addEventListener("submit", handleGesture)
    document.addEventListener("submit", event => {
      if (document.querySelector("[data-adaptive-board][aria-busy]")) event.preventDefault()
    })
  }
  if (demo) mountDemo(demo, options)
  const refreshSpeakers = () => {
    const enabled = !!options.localVoice()
    for (const b of document.querySelectorAll("[data-speak]")) b.hidden = !enabled
  }
  refreshSpeakers()
  document.addEventListener("adaptive:updated", refreshSpeakers)
  window.speechSynthesis?.addEventListener("voiceschanged", refreshSpeakers)
}
