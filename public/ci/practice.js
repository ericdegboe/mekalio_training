// The server owns the turn, progression and verdict. Keep work in this view only.
window.CIPractice = ({body, unit, api, path, guide, el, div, button, icons, check, review}) => {
  const frame = div("practice-frame")
  const fields = window.CIPracticeFields({el, div, button})
  body.classList.add("practice")
  body.append(frame)
  if (check || review) {
    const footer = div("practice-footer")
    if (review) footer.append(button("basis-link", "Revoir les bases", review))
    if (check) {
      const verify = button("basis-link", "Vérifier mes acquis", check)
      verify.insertAdjacentHTML("beforeend", icons.next)
      footer.append(verify)
    }
    body.append(footer)
  }
  const error = div("practice-error")
  error.setAttribute("role", "alert")
  let state, pending = false

  async function request(action, answer) {
    if (pending || !body.isConnected) return
    pending = true
    frame.inert = true
    frame.setAttribute("aria-busy", "true")
    error.replaceChildren()
    window.speechSynthesis?.cancel()
    try {
      const result = await api(path, action && {turn: state.turn, command: action, answer})
      if (!body.isConnected) return
      const draft = result.status === "incorrect" && result.revision === state?.revision ? answer?.fields : undefined
      state = result
      frame.inert = false
      render(draft)
    } catch (err) {
      if (!body.isConnected) return
      if (action && err.message === "422") {
        error.textContent = "Vérifie la forme de ta réponse, puis réessaie."
        error.scrollIntoView({block:"nearest"})
      } else {
        const stale = err.message === "409"
        const message = stale ? "Ta séance a changé." : "On n’a pas pu retrouver cet exercice."
        guide(message, "Tu peux reprendre ta séance.")
        const refresh = button("programme-action", "Reprendre", () => request())
        error.append(message, refresh)
        if (!action || stale) frame.replaceChildren(error)
      }
    } finally {
      frame.inert = false
      pending = false
      frame.removeAttribute("aria-busy")
    }
  }

  async function listen(panel, play) {
    const unavailable = () => {
      if (panel.isConnected) error.textContent = "Le son est indisponible. Vérifie ton appareil ou change d’exercice."
    }
    if (!window.speechSynthesis || !window.SpeechSynthesisUtterance) return unavailable()
    play.disabled = true
    try {
      const {audio} = await api(path, {turn:state.turn, command:"listen"})
      if (!panel.isConnected || pending) return
      window.speechSynthesis.cancel()
      const voice = new SpeechSynthesisUtterance(audio)
      voice.lang = "fr-FR"
      voice.rate = 0.84
      voice.onerror = event => {
        if (!["canceled", "interrupted"].includes(event.error)) unavailable()
      }
      window.speechSynthesis.speak(voice)
    } catch {
      unavailable()
    } finally {
      play.disabled = false
    }
  }

  function render(draft) {
    const {phase, scene, prompt, audio, mask, index, total, status, feedback} = state
    const specs = state.interaction.fields
    // A single catalogue control keeps its specialized gesture and request format.
    const interaction = specs?.length === 1 && specs[0].kind ? specs[0] : state.interaction
    const typed = interaction.kind === "fields"
    const header = div("practice-header")
    header.append(el("span", "practice-topic", unit.title), el("span", "tag", "Exercice " + index + " / " + total))
    const panel = div("practice-panel")
    const title = el("h1", "practice-title", prompt)
    title.tabIndex = -1
    const actions = div("practice-actions")
    frame.replaceChildren(header, panel, actions, error)
    if (phase === "answer" && interaction.instruction) {
      const help = div("sub", interaction.instruction)
      help.id = "practice-help"
      panel.append(help)
      title.setAttribute("aria-describedby", help.id)
    }
    const visible = phase === "answer" && interaction.kind === "select" ? "" : (state.passage || scene)
    if (visible) {
      const passage = div("practice-scene", visible)
      passage.id = "practice-scene"
      title.setAttribute("aria-describedby", [title.getAttribute("aria-describedby"), passage.id].filter(Boolean).join(" "))
      panel.append(passage)
      if (!typed && state.subject !== "READ" && window.MekalioToolsSvg) {
        const drawing = window.MekalioToolsSvg.renderTool("support_primaire", {
          discipline:state.subject, texte:visible, question:prompt, diagramOnly:true
        })
        if (drawing) {
          const diagram = div("practice-diagram")
          diagram.setAttribute("aria-hidden","true")
          diagram.innerHTML = drawing
          panel.append(diagram)
        }
      }
    }
    const supports = fields.supports(panel, state)
    if (audio) {
      const play = button("programme-action", "Écouter", () => listen(panel, play))
      play.insertAdjacentHTML("afterbegin", icons.hear)
      panel.append(play)
    }
    if (state.initial_text) panel.append(note("Ta première idée", state.initial_text))
    panel.append(title)
    if (phase === "complete") {
      const message = {review:"Compare ta réponse", demonstrated:"Regardons la méthode", correct:"Bravo !"}[status]
      guide(message, feedback, status === "correct" ? "joy" : "calm")
      const response = typed ? fields.summary(specs, state.submitted.fields) : answerLine(state.submitted, interaction)
      if (response) panel.append(note("Ta réponse", response))
      const steps = status === "demonstrated" ? state.steps || [] : []
      if (steps.length) {
        const method = div("practice-note")
        const list = el("ol", "practice-steps")
        for (const step of steps) list.append(el("li", "", step))
        method.append(el("strong", "", steps.length === 1 ? "Méthode" : "Pas à pas"), list)
        panel.append(method)
      }
      const key = text => (text || "").trim().replace(/\s+/g, " ").replace(/[.!]$/, "")
      const seen = new Set([...steps, steps.join(" ")].map(key))
      const solution = seen.has(key(state.solution)) ? "" : state.solution
      seen.add(key(solution))
      const detail = seen.has(key(state.explanation)) ? "" : state.explanation
      if (solution) panel.append(note(status === "review" ? "Réponse proposée" : "Solution", solution, detail))
      else if (detail) panel.append(note("Explication", detail))
      actions.append(button("primary", index === total ? "Refaire la série" : "Exercice suivant", () => request("advance")))
    } else {
      if (phase === "observe") {
        guide(mask ? "Lis à ton rythme." : "Observe bien.")
        if (mask) {
          actions.append(button("primary", "Masquer le texte", () => request("reveal")))
        } else {
          const field = el("textarea", "practice-input")
          field.maxLength = 1200
          field.placeholder = "Ta première idée"
          field.setAttribute("aria-label", field.placeholder)
          field.autocomplete = "off"
          const row = div("practice-write")
          row.append(field)
          panel.append(row)
          const reveal = button("primary", "Voir la suite", () => request("reveal", {text:field.value.trim()}))
          reveal.disabled = true
          field.addEventListener("input", () => { reveal.disabled = !field.value.trim() })
          actions.append(reveal)
        }
      } else {
        const retry = status === "incorrect"
        guide(retry ? "Essaie encore." : "À toi de jouer !", feedback, retry ? "retry" : "calm")
        const compare = interaction.manual || (typed && specs.every(f => ["texte_libre", "trace"].includes(f.type)))
        const submit = button("primary", compare ? "Comparer ma réponse" : "Valider", () => {
          const response = read()
          if (response) request("answer", response)
        })
        const update = () => { submit.disabled = !read() }
        const read = typed ? fields.controls(panel, specs, supports, submit, update, keyboard, draft)
          : controls(panel, interaction, submit, update)
        update()
        actions.append(submit)
      }
      actions.append(button("basis-link", "Changer d’exercice", () => request("skip")))
    }
    body.parentElement.scrollTop = 0
    title.focus({preventScroll:true})
  }

  function note(label, text, detail) {
    const node = div("practice-note")
    node.append(el("strong", "", label), div("", text))
    if (detail && detail !== text) node.append(div("practice-detail", detail))
    return node
  }

  function answerLine(answer, interaction) {
    if (!answer) return
    const {options = [], unit} = interaction
    const {choice, selected, order, start, end, text} = answer
    const pieces = []
    if (choice != null) pieces.push(options[choice])
    if (selected || order) pieces.push((selected || order).map(index => options[index]).join(order ? " → " : ", "))
    if (start != null) pieces.push("« " + Array.from(state.scene).slice(start, end).join("") + " »")
    // Complete a bare number only. Never rewrite the child's own unit,
    // even when it differs from the one in the question.
    if (text) pieces.push(fields.withUnit(text, unit))
    return pieces.filter(Boolean).join(" · ")
  }

  function controls(panel, spec, submit, update) {
    const {kind, options, unit, explain} = spec
    let selected = () => ({})
    if (kind === "select") selected = selectPassage(panel, update, spec)
    if (kind === "order" || kind === "widget" || kind === "choice") {
      const read = fields.cards(panel, options, kind, update)
      selected = () => {
        const picked = read()
        if (kind === "order") return picked.length === options.length && {order: picked}
        if (!picked.length) return null
        return kind === "widget" ? {selected: picked} : {choice: picked[0]}
      }
    }
    const date = kind === "date"
    const numeric = kind === "number" || date
    if (!explain && !numeric && kind !== "text") return selected
    const row = div("practice-write")
    const input = el(numeric ? "input" : "textarea", "practice-input")
    input.maxLength = numeric ? 80 : 1200
    input.placeholder = date ? "JJ/MM" : explain ? "Explique ton choix" : "Ta réponse"
    input.setAttribute("aria-label", date ? "Date, jour puis mois (JJ/MM)" : input.placeholder)
    input.autocomplete = "off"
    input.addEventListener("input", update)
    row.append(input)
    if (numeric) {
      input.inputMode = date ? "numeric" : "decimal"
      input.addEventListener("keydown", event => {
        if (event.key === "Enter" && !event.isComposing) submit.click()
      })
      if (unit) row.append(el("span", "practice-unit", unit))
      keyboard(row, input, date ? "date_calendaire" : "number", update)
    } else {
      input.rows = 3
      input.spellcheck = false
    }
    panel.append(row)
    return () => {
      const part = selected()
      const text = input.value.trim()
      return part && text ? {...part, text} : null
    }
  }

  function keyboard(row, input, type, update) {
    const date = type === "date_calendaire"
    const symbols = div("practice-symbols")
    const keys = date ? [["/", "Séparer le jour et le mois"]] : [["−", "Moins"]]
    if (type === "expression") {
      keys.unshift(["+", "Plus"])
      keys.push(["×", "Fois"], ["÷", "Diviser"], [",", "Virgule"], ["/", "Fraction"], ["=", "Égal"])
      row.classList.add("practice-operation")
    } else {
      if (["number", "decimal"].includes(type)) keys.push([",", "Virgule"])
      if (["number", "fraction"].includes(type)) keys.push(["/", "Fraction"])
    }
    for (const [symbol, name] of keys) {
      const key = button("programme-action", symbol, () => {
        if (input.value.length < input.maxLength || input.selectionStart !== input.selectionEnd) {
          input.setRangeText(symbol, input.selectionStart, input.selectionEnd, "end")
        }
        input.focus()
        update()
      })
      key.setAttribute("aria-label", name)
      symbols.append(key)
    }
    row.append(symbols)
  }

  // Select whole words. Segment offsets are Unicode code points to match Ruby.
  function selectPassage(panel, update, spec) {
    const single = spec.selection === "word"
    panel.append(div("sub", single ? "Touche un mot. Pour changer, touche un autre mot." :
      "Touche le premier mot, puis le dernier mot du passage à choisir."))
    const passage = div("practice-passage")
    const words = []
    let offset = 0, anchor, range
    const clear = button("basis-link", "Effacer la sélection", () => {
      const current = words.find(({node}) => node.tabIndex === 0)
      reset()
      current?.node.focus()
    })
    clear.disabled = true
    function reset() {
      range = anchor = null
      clear.disabled = true
      words.forEach(({node}) => node.setAttribute("aria-pressed", "false"))
      update()
    }
    function mark(i) {
      if (range?.start === words[i].start && range.end === words[i].end) return reset()
      const from = anchor ?? i
      range = {start: words[Math.min(i, from)].start, end: words[Math.max(i, from)].end}
      anchor = !single && anchor == null ? i : null
      clear.disabled = false
      words.forEach(({node, start, end}) => node.setAttribute("aria-pressed", String(start >= range.start && end <= range.end)))
      update()
    }
    // Keep punctuation on screen but outside the first and last selected word.
    const letters = Array.from(state.scene)
    for (const [start, end] of spec.ranges) {
      passage.append(letters.slice(offset,start).join(""))
      const token = letters.slice(start,end).join("")
      offset = end
      const i = words.length
      const node = button("practice-word", token, () => mark(i))
      node.setAttribute("aria-pressed", "false")
      node.tabIndex = i === 0 ? 0 : -1
      node.addEventListener("focus", () => words.forEach(word => { word.node.tabIndex = word.node === node ? 0 : -1 }))
      node.addEventListener("keydown", event => {
        if (event.key === "Escape") return reset()
        const move = {ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: words.length - 1}[event.key]
        if (move == null) return
        event.preventDefault()
        words[move]?.node.focus()
      })
      words.push({node, start, end: offset})
      passage.append(node)
    }
    passage.append(letters.slice(offset).join(""))
    panel.append(passage, clear)
    return () => range
  }

  frame.append(div("sub", "Préparons ton exercice…"))
  return request()
}
