import { installAdaptiveSupport } from "meka_renderers/adaptive_supports"
import { pupilSpeech } from "meka_renderers/pupil_speech"
import { mountMaterial } from "meka_renderers/material"
import { mountLocalTool } from "meka_renderers/pupil_tools"

const localVoice = () => {
  const voices = window.speechSynthesis?.getVoices() || []
  return voices.find(voice => voice.localService && voice.lang === "fr-FR") ||
    voices.find(voice => voice.localService && voice.lang.startsWith("fr"))
}

let activeSpeech
let currentAudio

function stopAudio() {
  if (!currentAudio) return
  currentAudio.audio.pause()
  currentAudio.button.setAttribute("aria-pressed", "false")
  currentAudio = null
}

function speak(button) {
  const synthesis = window.speechSynthesis
  const lines = Array.from(button.closest("[data-speak-block]").querySelectorAll("[data-speak-text]"),
    node => node.textContent.trim()).filter(Boolean)
  const text = lines.map((line, i) => i === lines.length - 1 || /[.!?…:;]$/.test(line) ? line : line + ".").join(" ")
  if (!text || !synthesis) return
  if (document.querySelector("[data-adaptive-board], [data-adaptive-demo], .adaptive-lab") && !localVoice()) return
  stopAudio()
  if (activeSpeech === button && synthesis.speaking) {
    if (synthesis.paused) {
      synthesis.resume()
      button.setAttribute("aria-pressed", "true")
    } else {
      synthesis.pause()
      button.setAttribute("aria-pressed", "false")
    }
    return
  }

  synthesis.cancel()
  activeSpeech?.setAttribute("aria-pressed", "false")
  activeSpeech = button
  const speech = pupilSpeech(text, { area: !!button.closest("[data-pupil-area]") })
  const utterance = new SpeechSynthesisUtterance(speech)
  utterance.lang = "fr-FR"
  utterance.rate = 0.9
  const voice = localVoice()
  if (voice) utterance.voice = voice
  utterance.onstart = () => button.setAttribute("aria-pressed", "true")
  utterance.onend = utterance.onerror = () => {
    button.setAttribute("aria-pressed", "false")
    if (activeSpeech === button) activeSpeech = null
  }
  synthesis.speak(utterance)
}

async function playStimulus(button) {
  window.speechSynthesis?.cancel()
  activeSpeech?.setAttribute("aria-pressed", "false")
  activeSpeech = null
  if (currentAudio?.button === button) {
    if (!currentAudio.audio.paused) {
      currentAudio.audio.pause()
      button.setAttribute("aria-pressed", "false")
      return
    }
  } else {
    stopAudio()
    const audio = new Audio(button.dataset.stimulus)
    currentAudio = { button, audio }
    audio.addEventListener("ended", () => {
      if (currentAudio?.audio === audio) stopAudio()
    }, { once: true })
  }
  const playback = currentAudio
  const message = button.closest(".pupil-exercise, .pupil-example").querySelector(".pupil-audio-message")
  message.hidden = true
  try {
    await playback.audio.play()
    if (currentAudio !== playback || playback.audio.paused) return
    button.setAttribute("aria-pressed", "true")
  } catch (error) {
    if (currentAudio !== playback || error.name === "AbortError") return
    stopAudio()
    message.hidden = false
  }
}

document.addEventListener("click", event => {
  const button = event.target.closest("[data-speak], [data-stimulus]")
  if (!button) return
  if (button.dataset.stimulus) void playStimulus(button)
  else speak(button)
})

function updateAnswerCount(group) {
  const choices = Array.from(group.querySelectorAll('input[type="checkbox"]'))
  const count = Number(group.dataset.answerCount)
  const selected = choices.filter(choice => choice.checked).length
  const progress = group.querySelector("[data-answer-progress]")
  progress.value = `${selected} sur ${count}`
  progress.hidden = false
  const help = group.dataset.countInstruction
    ? group.dataset.countInstruction + (selected > count ? " Pour enlever un choix, touche-le encore." : "")
    : `Coche exactement ${count} réponses.`
  choices[0]?.setCustomValidity(selected === count ? "" : help)
}

function updateAnswerSequence(group) {
  const slots = Array.from(group.querySelectorAll("select"))
  const used = new Set(slots.map(slot => slot.value).filter(Boolean))
  for (const slot of slots) {
    for (const option of slot.options) {
      option.disabled = option.value !== slot.value && used.has(option.value)
    }
  }
}

// Refresh native validity before the exercise form decides whether to
// dismiss the tutor's missing-answer reminder.
document.addEventListener("change", event => {
  const countGroup = event.target.closest("[data-answer-count]")
  if (countGroup) updateAnswerCount(countGroup)
}, true)

document.addEventListener("change", event => {
  const sequence = event.target.closest("[data-answer-sequence]")
  if (sequence) updateAnswerSequence(sequence)
  if (event.target.matches("[data-active-grade] select")) event.target.form.requestSubmit()
  if (event.target.matches("[data-choose-grade]")) {
    const preference = event.target.form.querySelector("[data-auto-preference=default]")
    if (preference) preference.checked = ["CI", "CP2"].includes(event.target.value)
  }
  if (event.target.matches("[data-auto-preference]")) event.target.dataset.autoPreference = "fixed"
})

document.addEventListener("meka:choice", event => {
  const { field, value } = event.detail
  const form = event.target.closest(".pupil-exercise")?.querySelector("[data-grading-form]")
  for (const input of form?.querySelectorAll("[data-field][data-option]") || []) {
    if (input.dataset.field !== field) continue
    input.checked = Array.isArray(value) ? value.includes(input.dataset.option) : value === input.dataset.option
  }
  for (const group of form?.querySelectorAll("[data-answer-count]") || []) updateAnswerCount(group)
  for (const sequence of form?.querySelectorAll("[data-answer-sequence]") || []) {
    if (sequence.dataset.answerSequence !== field || !Array.isArray(value)) continue
    for (const [index, slot] of Array.from(sequence.querySelectorAll("select")).entries()) {
      slot.value = Array.from(slot.options).find(option => option.dataset.nativeOption === value[index])?.value || ""
    }
    updateAnswerSequence(sequence)
  }
})

document.addEventListener("click", event => {
  const control = event.composedPath().find(node => node instanceof HTMLButtonElement &&
    (node.dataset.do || node.hasAttribute("data-piece")))
  const gestures = document.querySelector("[data-pupil-gestures]")
  if (!control || !gestures) return

  const action = control.hasAttribute("data-piece") ? "piece" : control.dataset.do
  if (!["move", "piece", "dot", "fill-cup", "mark", "pour", "step", "trace", "reset-board"].includes(action)) return

  const recent = gestures.value ? gestures.value.split(" ") : []
  gestures.value = [...recent, action].slice(-12).join(" ")
})

function updateNativeTable(board, material) {
  if (board.hasAttribute("data-pupil-repeats-table")) {
    board.setAttribute("data-pupil-table-covered", "")
    return
  }
  const reference = board.closest(".pupil-exercise")?.querySelector("[data-pupil-table] table")
  const canvas = material.querySelector('[data-exercise-material-target="canvas"]')
  if (!reference || !canvas?.shadowRoot) return

  const clean = text => text.replace(/\s+/g, " ").trim()
  const cells = table => JSON.stringify(Array.from(table.rows, row =>
    Array.from(row.cells, cell => [cell.colSpan, cell.rowSpan, clean(cell.textContent)])))
  const expected = cells(reference)
  const title = clean(reference.caption?.textContent || "")
  const refresh = () => board.toggleAttribute("data-pupil-table-covered", Array.from(canvas.shadowRoot.querySelectorAll("table")).some(table =>
    table.checkVisibility({ opacityProperty: true, visibilityProperty: true }) && cells(table) === expected &&
      (!title || clean(table.caption?.textContent || "") === title))
  )
  refresh()
  new MutationObserver(refresh).observe(canvas.shadowRoot, { childList: true, subtree: true, attributes: true, attributeFilter: ["hidden"] })
}

// Follow the child's own line and column, even when either is wrong.
// Values, not radio indices, identify the headers in a shuffled question.
function followCrossing(table) {
  const form = table.closest(".pupil-exercise")?.querySelector("[data-grading-form]")
  if (!form) return
  const choice = name => form.querySelector('input[data-field="' + name + '"]:checked')?.dataset.option
  const headers = [...table.tHead.rows[0].cells]
  const highlight = () => {
    const line = choice("line")
    const column = choice("column")
    const x = headers.findIndex(header => header.textContent.trim() === column)
    for (const row of table.rows) {
      const selected = row.cells[0].textContent.trim() === line
      for (const cell of row.cells) {
        cell.classList.toggle("pupil-track", selected || cell.cellIndex === x)
        cell.classList.toggle("pupil-intersection", selected && cell.cellIndex === x)
      }
    }
  }
  form.addEventListener("change", highlight)
  highlight()
}

function syncDrawingTables(root) {
  for (const board of root.querySelectorAll(".pupil-board")) {
    const pictures = [...board.querySelectorAll("img[data-pupil-repeats-table]")]
    if (!pictures.length) continue
    Promise.all(pictures.map(picture => picture.decode())).then(
      () => board.setAttribute("data-pupil-table-covered", ""),
      () => board.setAttribute("data-pupil-board-failed", "")
    )
  }
}

// Only post the gesture. Typed answers stay in their original DOM controls,
// never in storage, in the drawing request or in a separate draft.
async function moveDrawing(event) {
  const board = event.currentTarget
  const form = event.target
  const answer = board.closest(".pupil-exercise").querySelector("form[data-grading-form]")
  if (!answer || !form.closest(".pupil-gestures")) return
  event.preventDefault()
  if (board.ariaBusy === "true") return

  const submit = answer.querySelector("[type=submit]")
  const controls = [...board.querySelectorAll("button:enabled,select:enabled")]
  const data = new FormData(form)
  const name = event.submitter?.getAttribute("aria-label") || event.submitter?.textContent
  board.ariaBusy = "true"
  submit.disabled = true
  controls.forEach(item => { item.disabled = true })
  try {
    const response = await fetch(form.action, { method: "POST", body: data, mode: "same-origin",
      headers: { "X-Requested-With": "XMLHttpRequest" } })
    if (response.redirected) return location.assign(response.url)
    if (!response.ok) throw new Error("gesture")
    const updated = document.createElement("template")
    updated.innerHTML = await response.text()
    const token = updated.content.querySelector(".pupil-gestures input[name=turn]")
    if (!token) throw new Error("turn")
    answer.querySelector("input[name=turn]").value = token.value
    board.replaceChildren(updated.content)
    syncDrawingTables(board)
    // A toggle can change its name (trace → erase). Return to its slot
    // unless the pupil has already moved on to the answer while waiting.
    if (document.activeElement === document.body) {
      const next = [...board.querySelectorAll("button:enabled")]
      const same = next.find(button => (button.getAttribute("aria-label") || button.textContent) === name)
      const slot = next.find(button => button.form?.elements.namedItem("position")?.value === data.get("position"))
      const focus = same || slot || next[0]
      focus?.focus({ preventScroll: true })
    }
  } catch {
    controls.forEach(item => { item.disabled = false })
    const notice = board.querySelector("[role=status]") || document.createElement("p")
    notice.setAttribute("role", "status")
    notice.textContent = "Le dessin n’a pas pu être actualisé. Réessaie."
    board.append(notice)
  } finally {
    board.ariaBusy = "false"
    submit.disabled = false
  }
}

function mountIllustrations() {
  for (const root of document.querySelectorAll('[data-controller="exercise-material"]:not([data-material-status])')) {
    root.dataset.materialStatus = "loading"
    const board = root.closest("[data-pupil-native-board]")
    mountMaterial(root, undefined, board ? () => updateNativeTable(board, root) : undefined).then(() => {
      root.dataset.materialStatus = "ready"
    }).catch(() => {
      root.dataset.materialStatus = "unavailable"
      root.hidden = true
      board?.removeAttribute("data-pupil-table-covered")
      board?.setAttribute("data-pupil-board-failed", "")
    })
  }
}

function openCahier() {
  document.querySelector("[data-inline-board]")?.addEventListener("submit", moveDrawing)
  for (const table of document.querySelectorAll("table[data-crossing]")) followCrossing(table)
  for (const root of document.querySelectorAll("[data-local-tool]")) mountLocalTool(root)
  for (const form of document.querySelectorAll("[data-active-grade]")) {
    // Keep the manual action if a selection changed while the module loaded.
    const pending = form.querySelector("option:checked:not([selected])")
    form.querySelector("button[type=submit]").hidden = !pending
  }
  for (const group of document.querySelectorAll("[data-answer-count]")) updateAnswerCount(group)
  for (const sequence of document.querySelectorAll("[data-answer-sequence]")) updateAnswerSequence(sequence)
  for (const plates of document.querySelectorAll(".pupil-plates")) {
    // Reuse the decoded image and split between plates, without sending a
    // second copy of its embedded PNGs or announcing it twice.
    const second = plates.querySelector("img").cloneNode()
    second.alt = ""
    second.setAttribute("aria-hidden", "true")
    second.removeAttribute("data-pupil-repeats-table")
    plates.append(second)
  }
  mountIllustrations()
  document.addEventListener("adaptive:updated", mountIllustrations)
  syncDrawingTables(document)
  installAdaptiveSupport({ localVoice, speak })
  const automatic = document.querySelector("[data-automatic=true] [data-speak]")
  if (automatic && window.speechSynthesis) {
    const pending = new AbortController()
    const start = () => {
      if (!localVoice()) return
      pending.abort()
      speak(automatic)
    }
    // Chrome may announce the local voices after DOMContentLoaded.
    for (const event of ["pointerdown", "keydown", "pagehide"]) {
      window.addEventListener(event, () => pending.abort(), { signal: pending.signal, once: true })
    }
    window.speechSynthesis.addEventListener("voiceschanged", start, { signal: pending.signal })
    start()
  }
}

window.addEventListener("pageshow", event => {
  // A cached page already contains the results of its original selection.
  if (event.persisted) {
    for (const form of document.querySelectorAll("[data-active-grade]")) form.reset()
  }
})

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", openCahier, { once: true })
} else {
  openCahier()
}
