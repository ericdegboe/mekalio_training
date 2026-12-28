import { mountMaterial } from "meka_renderers/material"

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
  const speech = text.replace(/(\d+)\s*\/\s*(\d+)/g, "$1 sur $2")
    .replaceAll("×", " fois ").replaceAll("÷", " divisé par ")
    .replaceAll("=", " égale ").replaceAll("+", " plus ").replaceAll("−", " moins ")
    .replace(/\s*·\s*/g, ", ").replaceAll("★", " étoile ").replaceAll("○", " rond ")
    .replaceAll("²", " au carré ").replaceAll("³", " au cube ")
    .replaceAll("<", " est inférieur à ").replaceAll(">", " est supérieur à ")
    .replace(/\s+/g, " ").trim()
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
  const message = button.closest(".pupil-exercise").querySelector(".pupil-audio-message")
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
  choices[0]?.setCustomValidity(selected === count ? "" : `Coche exactement ${count} réponses.`)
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

document.addEventListener("change", event => {
  const countGroup = event.target.closest("[data-answer-count]")
  if (countGroup) updateAnswerCount(countGroup)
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
  const reference = board.closest(".pupil-exercise").querySelector("[data-pupil-table] table")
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

function openCahier() {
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
  for (const root of document.querySelectorAll('[data-controller="exercise-material"]')) {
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
  for (const board of document.querySelectorAll(".pupil-board")) {
    const pictures = [...board.querySelectorAll("img[data-pupil-repeats-table]")]
    if (!pictures.length) continue
    Promise.all(pictures.map(picture => picture.decode())).then(
      () => board.setAttribute("data-pupil-table-covered", ""),
      () => board.setAttribute("data-pupil-board-failed", "")
    )
  }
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
