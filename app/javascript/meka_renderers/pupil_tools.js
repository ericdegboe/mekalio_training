// A workbench lives only for the current page. It has no named form fields,
// access to the answer key, or network/storage side effects.
function element(parent, tag, text, className) {
  const item = document.createElement(tag)
  if (text) item.textContent = text
  if (className) item.className = className
  parent.append(item)
  return item
}

function shape(svg, tag, attrs) {
  const item = document.createElementNS("http://www.w3.org/2000/svg", tag)
  for (const [name, value] of Object.entries(attrs)) item.setAttribute(name, value)
  svg.append(item)
  return item
}

function button(parent, label, click, name) {
  const item = element(parent, "button", label, "pupil-secondary")
  item.type = "button"
  if (name) item.setAttribute("aria-label", name)
  item.addEventListener("click", click)
  return item
}

function actions(root) {
  return element(root, "div", "", "tool-actions")
}

function history(root, initial, setup) {
  let current = initial
  const past = []
  const update = next => {
    if (next === current) return
    past.push(current)
    current = next
    refresh()
  }
  const draw = setup(() => current, update)
  const controls = actions(root)
  controls.classList.add("tool-history")
  const undo = button(controls, "Annuler", () => { current = past.pop(); refresh() })
  const reset = button(controls, "Recommencer", () => { past.length = 0; current = initial; refresh() })
  function refresh() {
    draw(current)
    undo.disabled = reset.disabled = !past.length
  }
  refresh()
}

// Start with the quantities in the question. The child decides how many
// rounds to make and when to exchange the remaining tens or hundreds.
function sharing(root, { total, parts }) {
  const digits = String(total).split("").map(Number)
  const ranks = ["centaine", "dizaine", "unité"].slice(-digits.length)
  const amount = (n, rank) => n + " " + ranks[rank] + (n > 1 ? "s" : "")
  const left = element(root, "output")
  const display = element(root, "div", "", "tool-shares")
  const cards = Array.from({ length: parts }, (_, i) => {
    const card = element(display, "div")
    element(card, "strong", "Part " + (i + 1))
    return element(card, "span")
  })
  history(root, { remaining: digits[0], turns: [0] }, (get, update) => {
    const group = actions(root)
    const give = button(group, "Faire un tour", () => {
      const { remaining, turns } = get()
      const next = turns.slice()
      next[next.length - 1]++
      update({ remaining: remaining - parts, turns: next })
    })
    const exchange = button(group, "", () => {
      const { remaining, turns } = get()
      update({ remaining: remaining * 10 + digits[turns.length], turns: [...turns, 0] })
    })
    return ({ remaining, turns }) => {
      const rank = turns.length - 1
      left.textContent = "À partager · " + amount(remaining, rank)
      const groupText = turns.map(amount).join("\n")
      for (const card of cards) card.textContent = groupText
      give.disabled = remaining < parts
      exchange.hidden = turns.length === digits.length
      exchange.textContent = exchange.hidden ? "" : "Passer aux " + ranks[rank + 1] + "s"
    }
  })
}

// Independent strips allow too little or too much. Never complete the
// other part automatically, or compute either of the graded products.
function split(root, { total, factor }) {
  const drawing = element(root, "div", "", "tool-split")
  drawing.setAttribute("aria-hidden", "true")
  const reference = element(element(drawing, "div"), "span")
  const row = element(drawing, "div")
  const bars = [element(row, "span"), element(row, "span")]
  const expression = element(root, "output")
  history(root, [0, 0], (get, update) => {
    const controls = actions(root)
    const buttons = ["Première partie", "Deuxième partie"].map((label, i) => {
      const group = element(controls, "span")
      element(group, "b", label)
      return [10, 1].map(step => button(group, "+ " + step, () => {
        const next = get().slice()
        next[i] += step
        update(next)
      }, label + " · ajouter " + step))
    })
    return values => {
      const width = Math.max(total, values[0] + values[1])
      reference.style.width = 100 * total / width + "%"
      values.forEach((value, i) => {
        bars[i].style.width = 100 * value / width + "%"
        buttons[i][0].disabled = value + 10 > 99
        buttons[i][1].disabled = value === 99
      })
      expression.textContent = values.some(Boolean) ? values.map(n => factor + " × " + n).join(" + ") :
        "Ajoute des dizaines ou des unités."
    }
  })
}

function clock(root, { labels, values, dial_only }) {
  const [h, m, s] = values[0].match(/\d+/g).map(Number)
  const seconds = s !== undefined
  const initial = h * 3600 + m * 60 + (s || 0)
  const row = element(root, "div", "", "tool-clock")
  const svg = shape(row, "svg", { viewBox: "-106 -106 212 212", "aria-hidden": true })
  shape(svg, "circle", { r: 102, fill: "var(--paper)", stroke: "var(--line)", "stroke-width": 2 })
  for (let i = 0; i < 60; i++) {
    shape(svg, "line", { y1: -98, y2: i % 5 ? -94 : -89, transform: "rotate(" + i * 6 + ")",
      stroke: "currentColor", "stroke-width": i % 5 ? 1 : 2 })
    if (i % 5) continue
    const a = i * Math.PI / 30
    shape(svg, "text", { x: 75 * Math.sin(a), y: -75 * Math.cos(a), "text-anchor": "middle",
      "dominant-baseline": "central", fill: "currentColor" }).textContent = i ? i / 5 : 12
  }
  const hands = [[43200, 42, 6, "currentColor"], [3600, 67, 4, "var(--pencil)"]]
  if (seconds) hands.push([60, 87, 1.8, "var(--second-hand)"])
  const needles = hands.map(([period, length, width, stroke]) => [period, shape(svg, "line",
    { y1: 7, y2: -length, stroke, "stroke-width": width, "stroke-linecap": "round" })])
  shape(svg, "circle", { r: 4, fill: "currentColor" })
  const data = element(row, "div")
  labels.forEach((label, i) => element(data, "p", label + " · " + values[i]))
  // For a missing start or end time, reading the dial is part of the task.
  // Do not create a hidden numerical answer, even for live announcements.
  const trial = dial_only ? null : element(data, "output")
  if (seconds) element(data, "small", "L’aiguille fine indique les secondes.")
  history(root, initial, (get, update) => {
    const group = actions(data)
    const steps = [[3600, "h"], [60, "min"]]
    if (seconds) steps.push([1, "s"])
    const controls = steps.flatMap(([by, unit]) => {
      const pair = element(group, "span")
      const increments = unit === "h" ? [-1, 1] : [-10, -1, 1, 10]
      return increments.map(step => [by * step, button(pair, (step > 0 ? "+ " : "− ") + Math.abs(step) + " " + unit,
        () => update(get() + by * step))])
    })
    return time => {
      for (const [period, hand] of needles) hand.setAttribute("transform", "rotate(" + (time % period) * 360 / period + ")")
      if (trial) trial.textContent = "Mon essai · " + Math.floor(time / 3600) + " h " + Math.floor(time / 60 % 60) + " min" +
        (seconds ? " " + (time % 60) + " s" : "")
      for (const [delta, control] of controls) control.disabled = time + delta < 0 || time + delta >= 86400
    }
  })
}

// Leave room to go beyond the target, including when start and goal
// coincide. The pupil counts the moves instead of reading a computed gap.
function steps(root, { start, bundle, tenths }) {
  const line = element(root, "div", "", "tool-steps")
  line.setAttribute("aria-hidden", "true")
  if (tenths) line.classList.add("tool-tenths-line")
  const marks = Array.from({ length: (tenths || 12) + 1 }, (_, i) => {
    const label = tenths ? (i % 10 ? "\u00a0" : String(start + i / 10)) : String(start + i)
    return element(line, "span", label)
  })
  const sticks = bundle ? element(root, "div", "", "tool-bundle") : null
  const items = sticks ? marks.slice(1).concat(Array(start).fill(null)).map(() => element(sticks, "span")) : []
  const current = element(root, "output")
  history(root, 0, (get, update) => {
    const group = actions(root)
    const add = button(group, bundle ? "Ajouter une unité" : "Avancer d’un pas", () => update(get() + 1))
    return n => {
      marks.forEach((item, i) => item.classList.toggle("painted", i === n))
      items.forEach((item, i) => { item.hidden = i >= start + n })
      current.textContent = tenths ? "Trait " + (n + 1) + " · " + n + " pas" : "Départ · " + start + "   Maintenant · " + (start + n)
      add.disabled = n === marks.length - 1
    }
  })
}

function tenths(root) {
  const strips = element(root, "div", "", "tool-tenths")
  const cells = []
  for (let i = 0; i < 5; i++) {
    const strip = element(strips, "div")
    for (let j = 0; j < 10; j++) cells.push(element(strip, "span"))
  }
  const count = element(root, "output")
  history(root, null, (get, update) => {
    const group = actions(root)
    const cut = button(group, "Partager chaque bande en dix", () => update(0))
    const tenth = button(group, "Ajouter un dixième", () => update(get() + 1))
    const whole = button(group, "Ajouter une unité", () => update(get() + 10))
    return n => {
      strips.classList.toggle("is-cut", n !== null)
      cells.forEach((item, i) => item.classList.toggle("painted", i < n))
      count.textContent = n === null ? "" : "Dixièmes posés · " + n
      cut.hidden = n !== null
      tenth.hidden = whole.hidden = n === null
      tenth.disabled = n === cells.length
      whole.disabled = n > cells.length - 10
    }
  })
}

function colour(root, { kind, size, fixed = 0 }) {
  const initial = Array.from({ length: size }, (_, i) => i < fixed)
  const surface = element(root, "div", "", "tool-paint " + kind)
  if (fixed) element(root, "small", "Les parts déjà bleues restent en place.")
  const count = element(root, "output")
  history(root, initial, (get, update) => {
    function toggle(i) {
      if (i < fixed || i < 0) return
      const next = get().slice()
      next[i] = !next[i]
      update(next)
    }
    let draw
    if (kind === "disk") {
      const svg = shape(surface, "svg", { viewBox: "-101 -101 202 202", "aria-hidden": true })
      const point = i => [100 * Math.sin(i * 2 * Math.PI / size), -100 * Math.cos(i * 2 * Math.PI / size)]
      const sectors = initial.map((_, i) => {
        const path = shape(svg, "path", { d: "M0 0L" + point(i) + "A100 100 0 0 1 " + point(i + 1) + "Z" })
        path.addEventListener("click", () => toggle(i))
        return path
      })
      draw = values => sectors.forEach((p, i) => p.classList.toggle("painted", values[i]))
    } else {
      const cells = initial.map((_, i) => {
        const item = button(surface, "", () => toggle(i), kind === "grid" ?
          "Ligne " + (1 + Math.floor(i / 10)) + ", case " + (i % 10 + 1) : "Part " + (i + 1))
        item.disabled = i < fixed
        return item
      })
      draw = values => cells.forEach((c, i) => c.setAttribute("aria-pressed", values[i]))
    }
    const group = actions(root)
    const add = button(group, "Colorier une part", () => toggle(get().indexOf(false)))
    const remove = button(group, "Retirer une part", () => toggle(get().lastIndexOf(true)))
    const row = kind === "grid" ? button(group, "Colorier dix cases", () => {
      let left = 10
      update(get().map(value => value || left-- > 0))
    }) : null
    return values => {
      const n = values.filter(Boolean).length
      draw(values)
      // Do not give the number of *additional* pieces in the CE1 task.
      count.textContent = fixed ? "" : n + " sur " + size
      add.disabled = n === size
      remove.disabled = n === fixed
      if (row) row.disabled = size - n < 10
    }
  })
}

function compare(root, { size }) {
  history(root, [0, 0], (get, update) => {
    const rows = [size, 100].map((max, i) => {
      const name = i ? "B" : "A"
      const row = actions(root)
      element(row, "strong", name)
      const bar = element(row, "div", "", "tool-strip")
      const parts = Array.from({ length: max }, () => element(bar, "span"))
      const count = element(row, "output")
      const buttons = (i ? [-10, -1, 1, 10] : [-1, 1]).map(delta => {
        const label = (delta < 0 ? "− " : "+ ") + Math.abs(delta)
        return [delta, button(row, label, () => {
          const next = get().slice()
          next[i] += delta
          update(next)
        }, "Jardin " + name + " " + label)]
      })
      return n => {
        parts.forEach((part, j) => part.classList.toggle("painted", j < n))
        count.textContent = n + " sur " + max
        for (const [delta, item] of buttons) item.disabled = n + delta < 0 || n + delta > max
      }
    })
    return values => rows.forEach((render, i) => render(values[i]))
  })
}

function votes(root, { votes: [morning, evening, absent] }) {
  history(root, Array(absent).fill(0), (get, update) => {
    const summary = element(root, "output")
    const tokens = get().map((_, i) => {
      const row = actions(root)
      element(row, "strong", "Voix " + (i + 1))
      return ["En attente", "Matin", "Soir"].map((name, j) => button(row, name, () => {
        if (get()[i] === j) return
        const next = get().slice()
        next[i] = j
        update(next)
      }, "Voix " + (i + 1) + " · " + name))
    })
    return values => {
      tokens.forEach((row, i) => row.forEach((item, j) => {
        item.setAttribute("aria-pressed", j === values[i])
        item.disabled = j === values[i]
      }))
      summary.textContent = "Matin · " + (morning + values.filter(x => x === 1).length) +
        "   Soir · " + (evening + values.filter(x => x === 2).length)
    }
  })
}

function calculator(root) {
  const pad = element(root, "div", "", "tool-calculator")
  const screen = element(pad, "output")
  screen.setAttribute("aria-label", "Calcul en cours")
  const operators = { "+": (x, y) => x + y, "−": (x, y) => x - y, "×": (x, y) => x * y, "÷": (x, y) => x / y }
  let left = "", op = "", right = "", done = false
  const clear = () => { left = op = right = ""; done = false }
  const number = text => Number(text.replace(",", "."))
  function press(key) {
    if (key === "C" || (done && !Object.hasOwn(operators, key))) clear()
    if (key === "⌫") {
      if (right) right = right.slice(0, -1)
      else if (op) op = ""
      else left = left.slice(0, -1)
    } else if (/^[0-9,]$/.test(key)) {
      let part = op ? right : left
      if (part.length >= 12 || (key === "," && part.includes(","))) return
      if (key === "," && !part) part = "0"
      if (op) right = part + key
      else left = part + key
    } else if (left && (key === "=" || Object.hasOwn(operators, key))) {
      if (op && right) {
        const result = operators[op](number(left), number(right))
        if (!Number.isFinite(result)) {
          clear()
          screen.textContent = "Division par zéro impossible"
          return
        }
        left = String(Number(result.toPrecision(14))).replace(".", ",")
        right = op = ""
        if (key === "=") {
          screen.textContent += " = " + left
          done = true
          return
        }
      }
      if (key !== "=") { op = key; done = false }
    }
    screen.textContent = [left, op, right].filter(Boolean).join(" ")
  }
  for (const key of "C⌫÷×789−456+1230,=") {
    const control = button(pad, key, () => press(key), ({ C: "Effacer le calcul", "⌫": "Effacer le dernier chiffre" })[key])
    control.dataset.key = key
  }
  pad.addEventListener("keydown", event => {
    if (event.altKey || event.ctrlKey || event.metaKey) return
    const key = ({ "/": "÷", "*": "×", "-": "−", ".": ",", Backspace: "⌫", Escape: "C" })[event.key] || event.key
    if (/^[0-9+,×÷−=C⌫]$/.test(key)) { event.preventDefault(); press(key) }
  })
}

export function mountLocalTool(root) {
  const settings = JSON.parse(root.dataset.localTool)
  const tools = { steps, tenths, colour, grid: colour, disk: colour, compare, votes, clock, calculator, sharing, split }
  if (!Object.hasOwn(tools, settings.kind)) return
  tools[settings.kind](root, settings)
  if (!settings.supplementary) root.setAttribute("data-pupil-table-covered", "")
  root.hidden = false
}
