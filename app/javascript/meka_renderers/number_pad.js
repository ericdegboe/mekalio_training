// One keypad follows the active line or the answer. Editing is entirely
// local. Only a submission or a change of material sends the four lines.
export function mountNumberPad(pad, bar) {
  const answers = [...document.querySelectorAll("[data-number-entry]")]
  const comma = pad.querySelector("[data-key=',']")
  const onPaper = field => field.hasAttribute("data-draft-line")
  const operators = pad.querySelector(".number-pad-operators")
  const enter = pad.querySelector("[data-key=enter]")
  const rows = () => [...document.querySelectorAll("[data-draft-line]")]
  const entries = () => [...rows(), ...answers]
  const read = () => rows().map(row => row.value)
  const history = []
  let previous = read()
  let active
  let line = 0
  const resume = () => document.dispatchEvent(new Event("notebook:work"))

  function close() {
    pad.hidden = true
    active?.classList.remove("is-writing")
    active = null
  }

  function open(field) {
    if (active === field) return
    resume()
    close()
    active = field
    active.classList.add("is-writing")
    const paper = onPaper(field)
    if (paper) line = Number(field.dataset.draftLine)
    const decimals = field.dataset.numberEntry === "decimal"
    operators.hidden = !paper && !decimals
    if (comma) comma.hidden = !paper && !decimals
    pad.classList.toggle("is-answer", !paper)
    enter.ariaLabel = field === entries().at(-1) ? "Terminer la saisie" : paper && field !== rows().at(-1) ? "Ligne suivante" : "Réponse suivante"
    if (paper) document.querySelector("[data-pad-slot]").append(pad)
    else field.closest(".pupil-number-answer, .pupil-fraction, .calculation-answer").after(pad)
    pad.hidden = false
  }

  function focus(field) {
    open(field)
    field.focus({ preventScroll: true })
    const sheet = field.closest(".tutor-sheet")
    if (!sheet) return
    const top = field.getBoundingClientRect().top
    const bottom = pad.getBoundingClientRect().bottom
    if (bottom > sheet.clientHeight || top < 0) {
      sheet.scrollBy(0, Math.min(top - 8, Math.max(0, bottom - sheet.clientHeight + 10)))
    }
  }

  function updateHistory() {
    document.querySelector("[data-paper-undo]").disabled = !history.length
    document.querySelector("[data-paper-clear]").disabled = !previous.some(Boolean)
  }

  function save() {
    const current = read()
    if (previous.some((value, i) => current[i] !== value)) {
      history.push({ values: previous, line })
      if (history.length > 64) history.shift()
      previous = current
    }
    updateHistory()
    resume()
  }

  function mount() {
    close()
    const fields = rows()
    for (const input of entries()) input.inputMode = "none"
    if (!fields.length) return
    previous = read()
    const undo = document.querySelector("[data-paper-undo]")
    const clear = document.querySelector("[data-paper-clear]")
    undo.hidden = clear.hidden = false
    undo.addEventListener("click", () => {
      const entry = history.pop()
      if (!entry) return
      previous = entry.values
      fields.forEach((row, i) => { row.value = previous[i] })
      updateHistory()
      resume()
      focus(fields[entry.line])
    })
    clear.addEventListener("click", () => {
      fields.forEach(row => { row.value = "" })
      save()
      focus(fields[0])
    })
    updateHistory()
    if (!bar.open && !pad.hasAttribute("data-compact")) open(fields[line])
  }

  function next(field) {
    const fields = entries()
    const target = fields[fields.indexOf(field) + 1]
    if (target) return focus(target)
    close()
    field.blur()
  }

  const selector = "[data-draft-line], [data-number-entry]"
  document.addEventListener("adaptive:updated", mount)
  bar.addEventListener("toggle", () => { if (bar.open) close() })
  document.addEventListener("focusin", event => {
    if (event.target.matches(selector) && !(bar.open && event.target.matches(":invalid"))) open(event.target)
  })
  document.addEventListener("click", event => {
    if (event.target.matches(selector)) focus(event.target)
  })
  document.addEventListener("keydown", event => {
    if (!event.target.matches(selector)) return
    if (event.key === "Enter") {
      event.preventDefault()
      next(event.target)
    } else if (event.key === "Escape") close()
  })
  document.addEventListener("input", event => {
    const field = event.target
    if (!field.matches(selector)) return
    open(field)
    if (!onPaper(field)) return
    const blocked = comma ? /[^\d+−×÷=*/ .(),%-]/g : /[^\d+−×÷=*/ -]/g
    const clean = value => value.replace(blocked, "").replaceAll("-", "−").replaceAll("*", "×").replaceAll("/", "÷")
    if (clean(field.value) !== field.value) {
      const caret = clean(field.value.slice(0, field.selectionStart)).length
      field.value = clean(field.value)
      field.setSelectionRange(caret, caret)
    }
    save()
  })

  // Do not move the text caret when the pupil taps the keypad.
  pad.addEventListener("pointerdown", event => event.preventDefault())
  pad.addEventListener("click", event => {
    const key = event.target.closest("[data-key]")?.dataset.key
    if (!key || !active) return
    if (key === "enter") return next(active)
    const field = active
    let start = field.selectionStart
    const end = field.selectionEnd
    if (key === "delete" && start === end) start = Math.max(0, start - 1)
    if (key !== "delete" && start === end && field.value.length >= field.maxLength) return
    focus(field)
    field.setRangeText(key === "delete" ? "" : key, start, end, "end")
    field.dispatchEvent(new Event("input", { bubbles: true }))
  })
  mount()
}
