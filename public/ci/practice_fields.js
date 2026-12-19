// Render only the field descriptors and public supports for this turn.
// The server is responsible for all interpretation and grading.
window.CIPracticeFields = ({el, div, button}) => {
  const withUnit = (value, unit) => unit && /^[+−\d,./\s-]+$/u.test(value) ? value + " " + unit : value
  const position = ([x, y]) => "Colonne " + (x + 1) + ", ligne " + (y + 1)
  const sameCell = (a, b) => a && b && a[0] === b[0] && a[1] === b[1]

  function format(field, value) {
    if (value == null || value === "") return ""
    if (field.type === "case_grille") return position(value)
    if (Array.isArray(value)) {
      const labels = field.indexing === "position_zero" ? value.map(n => field.options[n]) : value
      return labels.join(field.type === "ordre" ? " → " : ", ")
    }
    return withUnit(String(value), field.unit)
  }

  function summary(specs, values) {
    return specs.flatMap(spec => {
      const text = format(spec, values[spec.id])
      return text ? [spec.label + " · " + text] : []
    }).join("\n")
  }

  // Use positions internally even when two cards carry the same label.
  function cards(panel, options, kind, update, initial = []) {
    const group = div("practice-cards")
    const picked = initial.slice()
    const preview = el("output", "practice-order")
    const ranked = kind === "order" || kind === "passage"
    if (kind === "order") panel.append(div("sub", "Touche chaque carte dans l’ordre. Touche-la à nouveau pour la retirer."))
    const paint = () => {
      Array.from(group.children).forEach((item, n) => {
        const rank = picked.indexOf(n)
        item.setAttribute("aria-pressed", String(rank !== -1))
        item.firstChild.textContent = rank < 0 ? "" : ranked ? rank + 1 : "✓"
        const suffix = ranked && rank >= 0 ? ", place " + (rank + 1) : ""
        item.setAttribute("aria-label", (ranked ? "Carte " + (n + 1) + ", " : "") + options[n] + suffix)
      })
      if (ranked) {
        const sequence = picked.map(n => options[n]).join(" → ")
        preview.textContent = sequence.length > 160 ? picked.length + " / " + options.length + " cartes placées" : sequence
      }
    }
    options.forEach((label, index) => {
      const card = button("practice-card", "", () => {
        const prior = picked.indexOf(index)
        if (prior !== -1) picked.splice(prior, 1)
        else {
          if (kind === "choice") picked.length = 0
          picked.push(index)
        }
        paint()
        update()
      })
      card.append(el("span", "practice-rank"), el("span", "", label))
      group.append(card)
    })
    panel.append(group)
    if (ranked) panel.append(preview)
    paint()
    return () => picked.slice()
  }

  function table(panel, support, specs, cell, submitted) {
    const scroll = div("practice-table-wrap")
    const table = el("table", "practice-table")
    const header = table.createTHead().insertRow()
    const body = table.createTBody()
    table.createCaption().textContent = support.title
    for (const name of support.columns) {
      const col = el("th", "", name)
      col.scope = "col"
      header.append(col)
    }
    const slots = new Map()
    support.rows.forEach((values, row) => {
      const tr = body.insertRow()
      values.forEach((value, column) => {
        const merge = support.merged_cells?.find(m => m.row === row && m.start <= column && column <= m.end)
        if (merge && merge.start !== column) return
        const td = tr.insertCell()
        if (merge) td.colSpan = merge.end - merge.start + 1
        if (!support.missing_cells.some(pair => sameCell(pair, [row, column]))) {
          td.textContent = value ?? ""
          return
        }
        const field = specs.find(f => sameCell(f.cell || cell, [row, column]))
        td.textContent = "?"
        if (!field) return
        td.classList.add("practice-table-target")
        if (submitted) {
          td.textContent = submitted[field.id] || "?"
          return
        }
        // Keep the full keyboard below the table, even on a narrow phone.
        const target = button("practice-cell", "?", () => slots.get(field.id).input.focus())
        target.setAttribute("aria-label", "Remplir la case " + field.label)
        td.replaceChildren(target)
        slots.set(field.id, {target})
      })
    })
    scroll.append(table)
    panel.append(scroll)
    return slots
  }

  function grid(panel, support, initial, update) {
    const board = div("practice-grid")
    board.style.setProperty("--columns", support.columns)
    const label = el("strong", "practice-grid-title", support.title)
    const preview = el("output", "practice-grid-choice")
    let selected = initial
    const paint = () => {
      for (const item of board.querySelectorAll("button")) {
        const active = sameCell(selected, [+item.dataset.x, +item.dataset.y])
        item.setAttribute("aria-pressed", String(active))
        item.textContent = active ? "✓" : ""
      }
      preview.textContent = selected ? position(selected) : "Choisis une case vide."
    }
    for (let y = 0; y < support.rows; y++) {
      for (let x = 0; x < support.columns; x++) {
        const coord = [x, y]
        const filled = support.squares.some(point => sameCell(point, coord))
        const item = filled || !update ? el("span", "practice-square") : button("practice-square", "", () => {
          selected = sameCell(selected, coord) ? null : coord
          paint()
          update()
        })
        if (filled) item.classList.add("filled")
        if (!update && sameCell(selected, coord)) {
          item.classList.add("chosen")
          item.textContent = "✓"
        }
        item.dataset.x = x
        item.dataset.y = y
        item.setAttribute("aria-label", position(coord) + (filled ? ", occupée" : ""))
        board.append(item)
      }
    }
    panel.append(label, board)
    if (update) panel.append(preview)
    paint()
    return () => selected
  }

  function supports(panel, state) {
    const result = {slots:new Map()}
    const submitted = state.submitted?.fields
    if (state.data?.proposal_to_examine) panel.append(div("practice-scene", state.data.proposal_to_examine))
    for (const support of state.supports || []) {
      if (typeof support === "string") {
        panel.append(div("practice-scene", support))
      } else if (support.type === "texte_partage") {
        const reading = el("section", "practice-scene practice-reading")
        reading.append(el("h2", "", support.title), el("p", "", support.text))
        panel.append(reading)
      } else if (support.type === "tableau") {
        const slots = table(panel, support, state.interaction.fields || [], state.data?.cell, submitted)
        slots.forEach((slot, key) => result.slots.set(key, slot))
      } else if (support.type === "grille") {
        const field = state.interaction.fields?.find(f => f.type === "case_grille")
        if (field && state.phase === "answer") result.grid = support
        else grid(panel, support, field && submitted?.[field.id])
      }
    }
    return result
  }

  function cardField(panel, spec, initial, update) {
    const order = spec.type === "ordre"
    const kind = { ordre: "order", passage: "passage", selection_multiple: "widget" }[spec.type] || "choice"
    const indexed = spec.indexing === "position_zero"
    const prior = initial == null ? [] : [].concat(initial)
    const read = cards(panel, spec.options, kind, update, indexed ? prior : prior.map(s => spec.options.indexOf(s)))
    return () => {
      const selected = read()
      if (!selected.length) return null
      if (order && selected.length < spec.options.length) return false
      if (spec.selection_count && selected.length !== spec.selection_count) return false
      const values = indexed ? selected : selected.map(i => spec.options[i])
      return kind === "choice" ? values[0] : values
    }
  }

  function inputField(panel, field, initial, slot, update, submit, keyboard) {
    const long = ["texte_libre", "trace"].includes(field.type)
    const row = div("practice-write")
    const input = el(long ? "textarea" : "input", "practice-input")
    input.setAttribute("aria-label", field.label)
    input.required = field.required
    input.autocomplete = "off"
    input.maxLength = long ? 1200 : field.type === "expression" ? 384 : 96
    input.value = initial ?? ""
    input.placeholder = {
      date_calendaire:"Jour / mois / année", fraction:"… / …", expression:"Ton calcul", trace:"Décris ta démarche"
    }[field.type] || "Ta réponse"
    if (slot) {
      slot.input = input
      const mirror = () => { slot.target.textContent = input.value.trim() || "?" }
      input.addEventListener("input", mirror)
      mirror()
    }
    input.addEventListener("input", update)
    row.append(input)
    if (field.unit && field.type !== "expression") row.append(el("span", "practice-unit", field.unit))
    if (long) input.rows = 3
    else {
      input.inputMode = ["entier","decimal","fraction","date_calendaire"].includes(field.type) ? "decimal" : "text"
      input.addEventListener("keydown", event => {
        if (event.key === "Enter" && !event.isComposing) {
          const inputs = Array.from(submit.closest(".practice-frame").querySelectorAll(".practice-input"))
          const next = inputs[inputs.indexOf(input) + 1]
          if (next) next.focus()
          else submit.click()
        }
      })
      keyboard(row, input, field.type, update)
    }
    panel.append(row)
    return () => input.value.trim() || null
  }

  function controls(panel, specs, visible, submit, update, keyboard, draft = {}) {
    const group = div("practice-fields")
    const entries = specs.map((field, index) => {
      const block = div("practice-field")
      block.dataset.field = field.id
      block.setAttribute("role", "group")
      const title = el("strong", "practice-label", field.label)
      title.id = "practice-field-" + index
      if (specs.length > 1) title.prepend(el("span", "practice-index", index + 1))
      if (!field.required) title.append(el("small", "", "Facultatif"))
      block.setAttribute("aria-labelledby", title.id)
      block.append(title)
      if (field.irreducible) block.append(div("sub", "Simplifie la fraction autant que possible."))
      const initial = draft[field.id]
      let read
      if (field.type === "case_grille") read = grid(block, visible.grid, initial, update)
      else if (field.options?.length) read = cardField(block, field, initial, update)
      else read = inputField(block, field, initial, visible.slots.get(field.id), update, submit, keyboard)
      group.append(block)
      return {field, read}
    })
    panel.append(group)
    return () => {
      const fields = Object.create(null)
      for (const {field, read} of entries) {
        const value = read()
        if (value === false || (field.required && value == null)) return null
        if (value != null) fields[field.id] = value
      }
      return Object.keys(fields).length ? {fields} : null
    }
  }

  return {controls, cards, supports, summary, withUnit}
}
