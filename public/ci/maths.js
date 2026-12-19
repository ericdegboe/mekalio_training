/* CI. Les scènes dessinent les données publiques. Seul le serveur connaît le corrigé. */
(() => {
  const icons = {
    étoile: "⭐", ballon: "⚽", fleur: "🌸", chat: "🐱", soleil: "☀️", feuille: "🍃",
    poisson: "🐟", poussin: "🐥", lapin: "🐰", tortue: "🐢", oiseau: "🐦", chien: "🐶",
    maison: "🏠", arbre: "🌳", poire: "🍐", fraise: "🍓", cerise: "🍒",
    "En haut": "↑", "En bas": "↓", "Autant": "⚖️", "Même poids": "⚖️"
  }
  const colors = { jaune: "#ffca50", bleu: "#71bfff", rouge: "#ff796d" }
  const svg = (content, box = "0 0 80 80") =>
    '<svg xmlns="http://www.w3.org/2000/svg" aria-hidden="true" viewBox="' + box + '">' + content + '</svg>'
  const shape = (d, fill) => '<path d="' + d + '" fill="' + fill + '"/>'
  const drawings = {
    banane: shape("M7 18l11-5c6 22 27 33 50 18l6 4Q63 69 27 58Q11 52 9 27Z", "#ffb125")
      + shape("M11 18l6-2Q34 51 68 31Q57 53 35 50Q14 47 11 18", "#ffde51")
      + shape("M17 24q12 25 43 14Q28 54 17 24", "#fff196")
      + shape("M7 21L4 13l11-4 4 8ZM67 32l6-4 4 6-5 5Z", "#845043"),
    mangue: shape("M42 17C70 5 80 49 52 65C30 80 2 65 15 47Q31 31 42 17", "#ffbd34")
      + shape("M45 18Q20 18 23 4q17-1 22 14", "#4bbb88")
      + shape("M50 21Q62 22 62 39Q57 28 50 21", "#fff2ae"),
    orange: '<circle cx="40" cy="45" r="30" fill="#ff912b"/>' + shape("M41 19Q44-1 65 6Q54 23 41 19", "#45ba82")
      + '<ellipse cx="23" cy="32" rx="5" ry="8" fill="#ffcc62" transform="rotate(37 23 32)"/>',
    pomme: shape("M40 24C13 5 0 42 17 65Q25 79 40 72Q56 80 65 61C82 29 61 9 40 24", "#ff6a60")
      + shape("M41 24Q37 4 58 4Q58 19 41 24", "#4acb84") + shape("M17 47Q15 27 30 28Q20 33 17 47", "#ffe2b5"),
    "le cube": shape("M8 19L43 5L72 19L39 34Z", "#ffe9a4") + shape("M8 19L39 34V75L8 58Z", "#ffbf42") + shape("M39 34L72 19V59L39 75Z", "#ed8332"),
    "le pavé allongé": shape("M3 31L28 14L77 22L55 40Z", "#c0eeff") + shape("M3 31L55 40V66L3 57Z", "#68c5ea") + shape("M55 40L77 22V48L55 66Z", "#3e8dbb"),
    "le cylindre": shape("M14 15H66V62C66 79 14 79 14 62Z", "#ed735e") + shape("M47 16H66V62Q66 69 47 74Z", "#ba5950")
      + '<ellipse cx="40" cy="15" rx="26" ry="11" fill="#ffb6a6"/>',
    "la boule": '<circle cx="40" cy="40" r="34" fill="#249980"/><circle cx="35" cy="34" r="28" fill="#56d5ae"/><ellipse cx="25" cy="23" rx="9" ry="7" fill="#d6fff3"/>'
  }
  const lines = {
    "la ligne fermée": "M8 40C8 1 72 1 72 40C72 79 8 79 8 40Z",
    "la ligne droite": "M8 58L72 22",
    "la ligne brisée ouverte": "M7 56L29 19L46 60L72 25",
    "la ligne courbe ouverte": "M6 42Q25 4 40 42T74 42"
  }
  function picture(node, label, turn = 0) {
    node.classList.add("mx-pic")
    node.setAttribute("aria-label", label)
    if (icons[label]) { node.textContent = icons[label]; return }
    let drawing = drawings[label]
    if (lines[label]) drawing = '<path fill="none" stroke="#b76b00" stroke-width="6" stroke-linecap="round" stroke-linejoin="round" d="' + lines[label] + '"/>'
    if (!drawing) {
      const paint = colors[label.split(" ").pop()] || ["#ffcc53", "#80e6d7", "#ff907f"][turn % 3]
      if (/rond|disque/.test(label)) drawing = '<circle cx="40" cy="40" r="30" fill="' + paint + '"/>'
      if (/carré/.test(label)) drawing = shape("M16 16H64V64H16Z", paint)
      if (/triangle/.test(label)) drawing = shape("M40 8L74 67H6Z", paint)
      if (/rectangle/.test(label)) drawing = shape("M6 23H74V57H6Z", paint)
      if (drawing) drawing = '<g transform="rotate(' + [0, 90, 45, -25, 90, 45, 0][turn % 7] + ' 40 40)">' + drawing + '</g>'
    }
    if (drawing) node.innerHTML = svg(drawing)
    else node.textContent = label
  }

  // One arrow for the exercise and its workshop. Mirror only the drawing.
  function direction(scene, mirror, guided) {
    const shaft = '<path d="M48 47H355m-20-18 20 18-20 18" fill="none" stroke="var(--accent)" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
    const trace = guided ? '<path class="mx-trace" d="M63 47H340" fill="none" stroke="white" stroke-width="4" stroke-linecap="round"/>' : ""
    const arrow = shaft + trace + '<circle cx="48" cy="47" r="13" fill="var(--accent)" stroke="white" stroke-width="3"/>'
    scene.setAttribute("role", "group")
    scene.setAttribute("aria-label", mirror ? "Flèche de droite à gauche" : "Flèche de gauche à droite")
    return (mirror ? '<g transform="translate(400 0) scale(-1 1)">' + arrow + '</g>' : arrow)
      + '<text x="' + (mirror ? 352 : 48) + '" y="23" text-anchor="middle" fill="var(--accent)" font-size="17" font-weight="850">Départ</text>'
  }

  // L’ordre des objets spatiaux est celui du dessin, indépendant de l’ordre
  // aléatoire des réponses renvoyées par l’API.
  function landscape(stage, s, button, guided, solved) {
    const props = s.props.slice()
    let centers, furniture = "", size = 68
    const reflect = x => s.mirror ? 400 - x : x
    const plank = (x, y, w) => '<rect x="' + x + '" y="' + y + '" width="' + w + '" height="16" rx="6" fill="#db7750"/><rect x="' + x + '" y="' + y + '" width="' + w + '" height="10" rx="5" fill="#ffb779"/>'
    const group = drawing => s.mirror ? '<g transform="translate(400 0) scale(-1 1)">' + drawing + '</g>' : drawing
    const scene = document.createElement("div")
    scene.className = "mx-landscape"
    stage.append(scene)
    const place = (el, x, y, width) => {
      el.style.left = x / 4 + "%"
      el.style.top = y / 2.4 + "%"
      el.style.width = width / 4 + "%"
    }
    const decorate = (label, x, y, w) => {
      const span = document.createElement("span")
      scene.append(span)
      picture(span, label)
      place(span, x, y, w)
    }
    switch (s.layout) {
      case "table":
        furniture = group(shape("M74 91H99L88 211H65ZM239 91H264L272 211H249Z", "#bf6848")
          + shape("M74 104H264V135H73Z", "#a4533f") + plank(43, 89, 250))
        centers = [[reflect(161), props[0] === "banane" ? 68 : 63], [reflect(164), 187], [reflect(343), 187]]
        size = 85
        break
      case "above":
        furniture = plank(45, 128, 310)
        centers = [[reflect(113), 44], [reflect(256), 105], [reflect(165), 197]]
        break
      case "height":
        furniture = shape("M95 12H109V230H95ZM291 12H305V230H291Z", "#b6704d")
          + [64, 140, 216].map(y => plank(87, y, 226)).join("")
        centers = [[reflect(139), 38], [199, 114], [reflect(258), 190]]
        break
      case "inside":
        furniture = group('<circle cx="151" cy="120" r="96" fill="#53deba22" stroke="var(--mx-accent)" stroke-width="7"/>')
        centers = [[reflect(129), 122], [reflect(228), 62], [reflect(334), 148]]
        break
      case "near":
        decorate("maison", reflect(42), 134, 72)
        centers = [[reflect(112), 140], [reflect(225), 140], [reflect(355), 140]]
        furniture = '<path d="M38 181H365" stroke="#83cbad" stroke-dasharray="7 11" stroke-width="4"/>'
        break
      case "between":
        centers = props.map((_, i) => [42 + i * 79, s.mirror ? 175 - i * 28 : 120])
        size = 66
        break
      default:
        if (s.layout === "path") props[1] = "étoile"
        if (s.layout === "sides") props[1] = "arbre"
        else {
          furniture = direction(scene, s.mirror, guided)
        }
        centers = [[72, 137], [200, 137], [328, 137]]
    }
    scene.insertAdjacentHTML("afterbegin", svg(
      '<ellipse cx="200" cy="212" rx="194" ry="18" fill="#081c233a"/>' + furniture, "0 0 400 240"))
    centers.forEach(([x, y], i) => {
      if (solved != null) {
        decorate(props[i], x, y, size)
        if (s.labels[i] === solved) {
          const target = scene.lastElementChild
          target.classList.add("mx-solved")
          target.setAttribute("aria-label", "Bonne réponse, " + props[i] + " · " + solved)
        }
        return
      }
      const el = button(scene, s.labels[i], "mx-target")
      picture(el, props[i])
      el.setAttribute("aria-label", props[i] + " · " + s.labels[i])
      place(el, x, y, size)
    })
  }

  window.CIExtras ||= {}
  window.CIExtras.pathLandmarks = (scene, props) => {
    scene.classList.add("mt-landmarks")
    for (const [i, label] of [props[0], "étoile", props[2]].entries()) {
      const icon = document.createElement("span")
      picture(icon, label)
      icon.style.left = (18 + 32 * i) + "%"
      scene.append(icon)
    }
  }
  window.CIExtras.direction = (scene, mirror) => {
    scene.insertAdjacentHTML("afterbegin", svg(direction(scene, mirror, true), "0 0 400 240"))
  }
  window.CIExtras.maths = (container, item, choose, speak, {guided = false, solved} = {}) => {
    const s = item.scene, options = item.options
    const events = []
    const log = (action, value) => { if (events.length < 48) events.push({ action, value }) }
    const add = (parent, cls, text, tag = "div") => {
      const el = document.createElement(tag)
      el.className = cls
      if (text != null) el.textContent = text
      parent.append(el)
      return el
    }
    const wrap = add(container, "mx-root")
    const stage = add(wrap, "mx-stage")
    if (s.type === "space" && solved != null) return landscape(stage, s, null, false, solved)
    const tray = add(wrap, "mx-actions")
    const control = (parent, label, cls, click) => {
      const el = add(parent, "mx-key " + cls, label, "button")
      el.type = "button"
      el.addEventListener("click", () => { if (!el.disabled) click(el) })
      return el
    }
    let answer = null, active = null
    const validate = control(wrap, "✓  Valider", "mx-submit", () => {
      if (answer == null || !options.includes(answer)) return
      validate.disabled = true
      choose(answer, { gestes: events })
    })
    validate.disabled = true
    function set(value) {
      answer = value == null ? null : String(value)
      validate.disabled = answer == null || !options.includes(answer)
    }
    const press = (el, on) => el.setAttribute("aria-pressed", String(on))
    function button(parent, value, cls = "", text = value) {
      const el = control(parent, text, cls, () => {
        if (active) press(active, false)
        active = el
        press(el, true)
        log("choix", value)
        set(value)
      })
      press(el, false)
      return el
    }
    function row(parent = stage, more = "") { return add(parent, "mx-row " + more) }
    function icon(parent, key) { picture(add(parent, "mx-cell"), key) }
    function grid(parent, cols, cls = "") {
      const el = add(parent, "mx-grid " + cls)
      el.style.setProperty("--cols", cols)
      return el
    }
    function digits() {
      const choices = options.slice().sort((a, b) => Number(a) - Number(b))
      const buttons = grid(tray, Math.min(choices.length, choices.length === 11 ? 4 : 5))
      choices.forEach(v => button(buttons, v))
    }
    function frame(parent, cap, n, pic, touch = false) {
      const box = grid(parent, 5, "mx-frame")
      for (let i = 0; i < cap; i++) {
        const cell = touch ? control(box, "", "mx-cell", el => {
          const on = el.getAttribute("aria-pressed") !== "true"
          press(el, on)
          log("pointage", i)
        }) : add(box, "mx-cell")
        if (i < n) picture(cell, pic)
        else if (touch) cell.setAttribute("aria-label", "Case vide")
      }
    }
    function multi(parent, n, fn, render, required) {
      const picked = new Set()
      Array.from({ length: n }, (_, i) => {
        const el = control(parent, "", "mx-cell", () => {
          if (picked.has(i)) picked.delete(i)
          else if (required && picked.size >= required) return
          else picked.add(i)
          press(el, picked.has(i))
          log(picked.has(i) ? "poser" : "retirer", i)
          const indexes = [...picked].sort((a, b) => a - b)
          set(required && picked.size !== required ? null : fn(indexes))
        })
        press(el, false)
        render(el, i)
      })
    }
    function coin(parent, value) {
      add(parent, "mx-coin mx-f" + value, value)
    }
    function labeledChoices() {
      options.forEach(v => {
        const el = button(tray, v, "mx-word")
        if (icons[v]) el.textContent = icons[v] + " " + v
        if (v === "Bleue" || v === "Rouge" || v === "Jaune") el.style.color = { Bleue: "#0055a3", Rouge: "#ba3026", Jaune: "#936600" }[v]
        el.addEventListener("click", () => speak(v))
      })
    }
    switch (s.type) {
      case "space":
        landscape(stage, s, button, guided)
        break
      case "pictures": {
        if (s.model) {
          const strip = row(stage, s.model.length > 1 ? "mx-sequence" : "mx-model")
          s.model.forEach(v => picture(add(strip, ""), v, s.turn))
          if (s.gap) add(strip, "mx-gap", "?")
        }
        const cards = grid(tray, options.length > 3 ? 2 : options.length, "mx-pictures")
        options.forEach(v => picture(button(cards, v), v, s.turn))
        break
      }
      case "digits":
        digits()
        break
      case "frame":
        frame(stage, s.capacity, s.count, s.icon, true)
        if (s.color != null) stage.style.background = ["#e4f5ed", "#e5f0fa", "#f5edfa", "#e2f8f1", "#eaf5fd", "#fff0f3", "#f0f6e9"][s.color]
        digits()
        break
      case "rank": {
        const strip = row()
        if (!s.reverse) icon(strip, "étoile")
        const values = s.reverse ? [...s.row].reverse() : s.row
        values.forEach(v => picture(button(strip, v, "mx-cell"), v))
        if (s.reverse) icon(strip, "étoile")
        break
      }
      case "fill": {
        if (s.model) frame(stage, 5, s.model, s.icon)
        const target = grid(stage, 5, "mx-frame")
        multi(target, s.capacity, indices => s.paired && indices.some(i => i >= s.model) ? "hors paire" : indices.length, (el, i) => {
          el.classList.add("mx-drop")
          el.setAttribute("aria-label", "Case " + (i + 1))
          if (s.token) icon(el, s.token)
          else add(el, "mx-bead")
        })
        break
      }
      case "rows": {
        ;[s.a, s.b].forEach((n, i) => {
          const strip = row(stage, s.wide === !i ? "mx-wide" : "mx-close")
          for (let j = 0; j < n; j++) icon(strip, s.icon)
        })
        labeledChoices()
        break
      }
      case "order": {
        const order = []
        const output = row()
        const cards = grid(tray, s.cards.length)
        const inputs = []
        const refresh = () => {
          output.replaceChildren()
          s.cards.forEach((_, i) => add(output, "mx-gap", order[i] ?? "·"))
          inputs.forEach((el, i) => press(el, order.includes(s.cards[i])))
          set(order.length === s.cards.length ? order.join(" ") : null)
        }
        s.cards.forEach(n => inputs.push(control(cards, n, "", () => {
          if (order.includes(n)) order.splice(order.indexOf(n), 1)
          else order.push(n)
          log("rangement", n)
          refresh()
        })))
        refresh()
        break
      }
      case "compare": {
        if (s.concrete) {
          const boxes = grid(stage, 2)
          ;[s.a, s.b].forEach(n => frame(boxes, 10, n, "orange"))
        }
        add(stage, "mx-sum", s.a + "   ?   " + s.b)
        options.forEach(v => button(tray, v, "mx-sign"))
        break
      }
      case "bond": {
        const bond = add(stage, "mx-bond" + (s.flip ? " mx-invert" : ""))
        add(bond, "mx-round mx-whole", s.total)
        const branch = row(bond)
        s.parts.forEach(n => add(branch, "mx-round", n))
        digits()
        break
      }
      case "hidden": {
        const strip = row()
        for (let j = 0; j < s.shown; j++) icon(strip, s.icon)
        add(strip, "mx-gap", "?")
        digits()
        break
      }
      case "groups": {
        ;[s.a, s.b].forEach(n => {
          const strip = row(stage, "mx-fruitgroup")
          for (let j = 0; j < n; j++) icon(strip, s.icon)
        })
        digits()
        break
      }
      case "cross": {
        const box = grid(stage, 5, "mx-frame")
        for (let j = 0; j < s.a; j++) {
          const cell = add(box, "mx-cell" + (j >= s.a - s.b ? " mx-crossed" : ""))
          picture(cell, s.icon)
        }
        digits()
        break
      }
      case "bundles": {
        const strip = row(stage, "mx-bundles")
        for (let j = 0; j < s.tens; j++) {
          const bundle = add(strip, "mx-bundle")
          for (let k = 0; k < 10; k++) add(bundle, "mx-stick")
        }
        const loose = row()
        for (let j = 0; j < s.ones; j++) add(loose, "mx-stick")
        digits()
        break
      }
      case "column": {
        const table = grid(stage, 3, "mx-column")
        ;["", "d", "u", "", ...String(s.a), s.b > 0 ? "+" : "−", ...String(Math.abs(s.b)), "", "?", "?"].forEach(v => add(table, "", v))
        digits()
        break
      }
      case "diagrams": {
        options.forEach(v => {
          const card = button(tray, v, "mx-diagram", "")
          v.split("/").forEach(x => add(card, "", x))
        })
        break
      }
      case "bars": {
        ;[s.a, s.b].forEach(n => {
          const bar = add(stage, "mx-bar", n)
          bar.style.width = n / s.a * 100 + "%"
        })
        digits()
        break
      }
      case "copy": {
        const pair = grid(stage, 2, "mx-twins")
        const model = grid(pair, 3, "mx-copy")
        for (let i = 0; i < 9; i++) add(model, "mx-cell", s.cells.includes(i) ? "●" : "")
        multi(grid(pair, 3, "mx-copy"), 9, cells => cells.join(" "), (el, i) => {
          el.setAttribute("aria-label", "Case " + (i + 1))
          el.classList.add("mx-dot")
        }, s.cells.length)
        break
      }
      case "grid": {
        add(stage, "mx-arrows", s.arrows)
        const board = grid(stage, 4, "mx-path")
        for (let i = 0; i < 16; i++) {
          const el = button(board, i, "mx-cell", i === s.start ? "⭐" : "")
          el.setAttribute("aria-label", "Ligne " + (Math.floor(i / 4) + 1) + ", colonne " + ((i % 4) + 1))
        }
        break
      }
      case "ribbon": {
        if (s.length) add(stage, "mx-ribbon").style.width = s.length * 10 + "%"
        const ruler = grid(stage, 10, "mx-ruler")
        let n = 0
        function change(delta) {
          n += delta
          ruler.replaceChildren()
          for (let i = 0; i < n; i++) add(ruler, "")
          log("bandes", n)
          minus.disabled = n === 0
          plus.disabled = n === 10
          set(n)
        }
        const minus = control(tray, "−", "", () => change(-1))
        const plus = control(tray, "+", "", () => change(1))
        minus.disabled = true
        minus.setAttribute("aria-label", "Retirer une bande")
        plus.setAttribute("aria-label", "Ajouter une bande")
        break
      }
      case "scale": {
        const d = s.tilt * 29
        let art = shape("M200 81L163 188H237Z", "#35baa5")
        art += '<line x1="65" x2="335" y1="' + (81 - d) + '" y2="' + (81 + d) + '" stroke="#e1fbf6" stroke-width="9" stroke-linecap="round"/>'
        ;[65, 335].forEach((x, i) => {
          const y = 81 + (i ? d : -d)
          const w = 42 + ((s.size + i) % 3) * 11
          art += '<g transform="translate(' + x + ' ' + y + ')"><path d="M-53 58L0 0L53 58" stroke="#b1c9cb" fill="none" stroke-width="3"/><rect x="' + (-w / 2) + '" y="19" width="' + w + '" height="39" rx="6" fill="' + (i ? colors.bleu : colors.jaune) + '"/><rect x="-56" y="56" width="112" height="10" rx="5" fill="#bbdad4"/></g>'
        })
        add(stage, "mx-scale").innerHTML = svg(art + '<circle cx="200" cy="81" r="12" fill="#ffb54c"/>', "0 0 400 200")
        labeledChoices()
        break
      }
      case "pour": {
        let pours = 0
        ;[s.a, s.b].forEach((n, i) => {
          const strip = row(stage, "mx-water")
          const bottle = control(strip, "", "mx-bottle", el => {
            el.disabled = true
            for (let j = 0; j < n; j++) add(strip, "mx-glass")
            log("verser", i)
            if (++pours === 2) labeledChoices()
          })
          bottle.setAttribute("aria-label", i ? "Bouteille bleue" : "Bouteille rouge")
          bottle.style.color = i ? colors.bleu : colors.rouge
        })
        break
      }
      case "coins": {
        multi(grid(stage, 4), s.coins.length, cells => cells.reduce((sum, i) => sum + s.coins[i], 0),
          (el, i) => coin(el, s.coins[i]))
        break
      }
      case "purses":
        ;[s.a, s.b].forEach(values => {
          const strip = row(stage, "mx-purse")
          values.forEach(n => coin(strip, n))
        })
        labeledChoices()
        break
    }
  }
})()
