/* Ateliers du CI. Ces gestes ne valident jamais la réponse de l'exercice. */
(() => {
  window.CIWorkshops ||= {}
  const fruits = newer => typeof mango === "function" ? mango(newer) : "🥭"
  const range = n => Array.from({ length: n }, (_, i) => i)
  const add = (parent, cls, text, tag = "div") => {
    const element = document.createElement(tag)
    element.className = "mt-" + cls
    if (text != null) element.textContent = text
    parent.append(element)
    return element
  }
  const row = (parent, cls = "row") => add(parent, cls)
  const toggle = (el, value) => el.setAttribute("aria-pressed", String(value))
  const grid = (parent, columns) => {
    const el = add(parent, "grid")
    el.style.setProperty("--mt-cols", columns)
    return el
  }
  const boardSVG = (node, body, box = "0 0 100 100") => {
    node.innerHTML = '<svg aria-hidden="true" viewBox="' + box + '">' + body + '</svg>'
  }

  // Le corrigé n'est jamais déduit des gestes. Au quatrième essai la réponse
  // transmise par le serveur peut être montrée sur le support correspondant.
  function demonstration(root, data, answer) {
    const card = add(root, "demo")
    let text = ""
    if (data.mode === "bridge") {
      const amount = 10 - data.a
      text = data.a + " + " + amount + " = 10 · 10 + " + (data.b - amount) + " = " + answer
    } else if (data.card) text = data.card.replace("?", answer)
    else if (data.topic === "M21.6") {
      const index = Number(answer)
      text = "Arrivée, ligne " + (Math.floor(index / 4) + 1) + ", colonne " + (index % 4 + 1) + "."
    } else if (data.topic === "M21.5") {
      const cells = answer.split(" ").map(Number)
      const model = grid(card, 3)
      model.classList.add("mt-stamp")
      range(9).forEach(i => add(model, "square", cells.includes(i) ? "●" : ""))
      return
    } else if (data.topic === "M20.1") {
      const [, a, b] = answer.split("/")
      text = "Les deux parties sont " + a + " et " + b + ". Le tout est à chercher."
    } else if (data.topic === "M06.3" || data.topic === "M18.3") {
      text = answer.split(" ").join(" → ")
    } else if (data.topic === "M22.6") {
      let rest = Number(answer)
      const coins = []
      for (const n of [10, 5, 1]) {
        while (rest >= n && coins.length < 10) { coins.push(n); rest -= n }
      }
      text = coins.join(" + ") + " = " + answer + " F"
    } else if (data.topic === "M05.1" && answer === "0") {
      text = "Il n’y a aucun objet à compter. On écrit 0."
    } else text = "Pour ton exercice, la réponse est « " + answer + " »."
    card.textContent = text
  }

  window.CIWorkshops.maths = (host, tool, emit, speak, item) => {
    const data = tool.data
    const reveal = tool.reveal === true && tool.answer != null
    const answer = reveal ? String(tool.answer) : ""
    const root = add(host, "root")
    if (reveal) demonstration(root, data, answer)
    const stage = add(root, "stage")
    const footer = add(root, "footer")
    const hint = add(footer, "hint", null, "output")
    hint.setAttribute("aria-live", "polite")
    const say = (text, aloud = false) => {
      hint.textContent = text
      if (aloud) speak(text)
    }
    const button = (parent, label, action, value, click, cls = "key") => {
      const b = add(parent, cls, label, "button")
      b.type = "button"
      b.addEventListener("click", () => {
        if (b.disabled) return
        emit(typeof action === "function" ? action() : action, value)
        click(b)
      })
      return b
    }
    const titled = (b, text) => { b.setAttribute("aria-label", text); return b }
    const reset = button(footer, "↻", "recommencer", tool.name, () => start(), "small")
    titled(reset, "Recommencer l’atelier")
    const controls = (target, label, update) => {
      const strip = row(target)
      const less = titled(button(strip, "−", "retirer", label, () => update(-1)), "Retirer " + label)
      const value = add(strip, "value", "", "output")
      const more = titled(button(strip, "+", "ajouter", label, () => update(1)), "Ajouter " + label)
      return (caption, min, max) => {
        value.textContent = caption
        less.disabled = min
        more.disabled = max
      }
    }
    function start() {
      stage.replaceChildren()
      say("")
      switch (tool.name) {
        case "repere_mobile": case "mots_position": return positions()
        case "cartes_formes": return shapes()
        case "tri": return sort()
        case "rythme": case "motif_sonore": return patterns()
        case "duos": return pairs()
        case "collections": return collections()
        case "boite_cinq": case "boite_dix": return box()
        case "doigts": return fingers()
        case "droite_numerique": return track()
        case "serie_progressive": return series()
        case "deux_paniers": return baskets()
        case "fagots": case "tableau_du": return placeValue()
        case "diagramme_barres": return bars()
        case "petit_probleme": return story()
        case "empreintes": return stamp()
        case "calque": return copy()
        case "quadrillage": return path()
        case "reglette": return ribbon()
        case "balance": return scale()
        case "verres": return water()
        case "semaine": return calendar()
        case "monnaie": return wallet()
        case "petit_defi": {
          const activities = { length: ribbon, weight: scale, water, days: calendar, money: wallet, trace: path, stamp }
          return activities[data.mode]()
        }
      }
    }

    function positions() {
      const layout = data.layout
      const challenge = tool.name === "mots_position"
      const locations = {
        table: ["sur le banc", "sous le banc", "à côté du banc"],
        shelf: ["au-dessus de la planche", "sur la planche", "au-dessous de la planche"],
        height: ["en haut", "au milieu", "en bas"],
        circle: ["à l’intérieur du cercle", "sur le trait", "à l’extérieur du cercle"],
        queue: ["derrière le chien", "devant le chien"],
        distance: ["près de la maison", "loin de la maison"],
        between: ["à gauche des arbres", "entre les arbres", "à droite des arbres"],
        path: ["juste avant le drapeau", "juste après le drapeau"],
        sides: ["à gauche du chat", "à droite du chat"]
      }
      const labels = locations[layout]
      const spots = {
        table: [[38, 24], [38, 76], [85, 76]], shelf: [[27, 16], [67, 43], [47, 82]],
        height: [[50, 16], [50, 50], [50, 84]], circle: [[24, 50], [55, 50], [85, 50]],
        distance: [[33, 57], [88, 57]], between: [[10, 50], [50, 50], [90, 50]]
      }[layout] || [[18, 57], [82, 57]]
      const scene = add(stage, "scene")
      if (layout === "path" || layout === "queue") scene.classList.add("mt-direction")
      const marker = (text, x, y) => {
        const m = add(scene, "marker", text)
        m.style.left = x + "%"
        m.style.top = y + "%"
      }
      if (layout === "table") boardSVG(scene, '<path d="M36 60V111M146 60V111M18 60H165" stroke="#efa166" stroke-width="10" stroke-linecap="round"/>', "0 0 240 140")
      if (layout === "shelf") boardSVG(scene, '<path d="M26 84H214" stroke="#efa166" stroke-width="9" stroke-linecap="round"/>', "0 0 240 140")
      if (layout === "circle") boardSVG(scene, '<circle cx="77" cy="70" r="55" fill="#2c605a" stroke="#91efe0" stroke-width="5"/>', "0 0 240 140")
      if (layout === "height") { marker("☁️", 20, 16); marker("🌱", 20, 84) }
      if (layout === "distance") marker("🏠", 10, 57)
      if (layout === "between") { marker("🌴", 30, 50); marker("🌴", 70, 50) }
      if (layout === "sides") marker("🐱", 50, 57)
      if (layout === "path" || layout === "queue") {
        // The event value is the logical position (before/after), never the screen side.
        const mirror = item?.scene?.mirror === true
        if (mirror) spots.reverse()
        window.CIExtras.direction(scene, mirror)
        if (layout === "path" && item?.scene?.layout === "path") {
          // Keep the fruit landmarks in place. The flag marks the star and
          // the ball is still placed with the original two workshop buttons.
          window.CIExtras.pathLandmarks(scene, item.scene.props)
          marker("🚩", 57, 43)
        } else marker(layout === "path" ? "🚩" : "🐶", 50, 57)
      }
      let target = 0
      function question(read) { say("Place le ballon " + labels[target] + ".", read) }
      const places = spots.map(([x, y], i) => {
        const b = button(scene, "", "placer_ballon", i, () => {
          place(i)
          if (!challenge) say("Le ballon est " + labels[i] + ".", true)
          else if (i !== target) question(true)
          else {
            target = (target + 1) % labels.length
            say("Bien vu ! Essaie maintenant " + labels[target] + ".", true)
          }
        }, "spot")
        b.style.left = x + "%"
        b.style.top = y + "%"
        return titled(b, labels[i])
      })
      function place(index) {
        places.forEach((el, j) => {
          el.textContent = index === j ? "⚽" : ""
          toggle(el, index === j)
        })
      }
      if (challenge) question(false)
      else say("Touche un cercle pour y placer le ballon.")
    }

    function shapes() {
      const linear = data.family === "line"
      const set = linear ? ["droite", "courbe", "brisée", "fermée"] : ["triangle", "carré", "rectangle", "disque"]
      const picture = add(stage, "shape")
      const controls = row(stage)
      let index = 0, turn = 0
      function draw() {
        const figures = linear ? [
          '<path d="M12 77L88 23"/>', '<path d="M6 60Q20 15 50 55T94 55"/>',
          '<path d="M8 70L34 26L63 74L92 24"/>', '<ellipse cx="50" cy="50" rx="38" ry="29"/>'
        ] : [
          '<path d="M50 9L91 82H9Z"/>', '<rect x="22" y="22" width="56" height="56"/>',
          '<rect x="10" y="30" width="80" height="40"/>', '<circle cx="50" cy="50" r="39"/>'
        ]
        boardSVG(picture, '<g transform="rotate(' + turn + ' 50 50)" fill="' + (linear ? "none" : "#398779") +
          '" stroke="#ffc95f" stroke-width="5" stroke-linejoin="round" stroke-linecap="round">' + figures[index] + '</g>', "-8 -8 116 116")
        say(linear ? "Ligne " + set[index] : set[index] + " · " + [3, 4, 4, 0][index] + " coins")
      }
      button(controls, "Pivoter", "rotation", 45, () => { turn = (turn + 45) % 360; draw() })
      button(controls, linear ? "Autre ligne" : "Autre forme", "autre_forme", linear ? "ligne" : "forme", () => {
        index = (index + 1) % set.length
        draw()
        speak(hint.textContent)
      })
      draw()
    }

    function sort() {
      const line = data.by === "closed"
      const symbols = line ? ["○", "∿", "⌁", "◇"] : ["●", "▲", "●", "■"]
      const colors = ["#f5c557", "#f5c557", "#ff8475", "#77c7ff"]
      const right = { color: 1, shape: 2, closed: 3 }[data.by]
      const sample = add(stage, "sample", symbols[0])
      sample.style.color = colors[0]
      const bar = row(stage)
      const text = { closed: "Trouve une autre ligne fermée.", color: "Cherche la même couleur.", shape: "Cherche la même forme." }[data.by]
      symbols.forEach((symbol, i) => {
        if (i === 0) return
        const b = button(bar, symbol, "classer", i, () => {
          say(i === right ? "Ces deux cartes vont ensemble !" : text, true)
        }, "symbol")
        b.style.color = line ? colors[0] : colors[i]
        titled(b, line ? ["", "Courbe", "Zigzag", "Losange"][i] : ["", "Triangle jaune", "Rond rouge", "Carré bleu"][i])
      })
      say(text)
    }

    function patterns() {
      const audio = tool.name === "motif_sonore"
      const icons = ["🌞", "🌙"]
      const names = ["soleil", "lune"]
      const line = row(stage)
      let index = 4
      const beat = i => audio ? [0, 0, 1][i % 3] : i % 2
      const read = () => speak(range(index).map(i => names[beat(i)]).join(", "), 0.75)
      function draw() {
        line.replaceChildren()
        range(index).forEach(i => add(line, "note", icons[beat(i)]))
        if (index < 6) add(line, "note", "?")
      }
      const choices = row(stage)
      button(choices, "Écouter", "ecouter_motif", tool.name, read)
      icons.forEach((icon, i) => titled(button(choices, icon, "poursuivre", names[i], () => {
        if (index >= 6) index = 4
        if (i === beat(index)) { index++; draw(); say(index === 6 ? "Le groupe se répète !" : "Et ensuite ?") }
        else { draw(); read() }
      }), names[i]))
      draw()
      say("Quelle image vient ensuite ?")
    }

    function pairs() {
      const top = grid(stage, 4), bottom = grid(stage, 4)
      range(4).forEach(i => {
        add(top, "animal", ["🐣", "🐵", "🐰", "🐱"][i])
        const el = button(bottom, "", "donner", i, b => {
          const given = b.getAttribute("aria-pressed") !== "true"
          toggle(b, given)
          b.innerHTML = given ? fruits(false) : ""
          say([...bottom.children].every(child => child.getAttribute("aria-pressed") === "true") ?
            "Chaque ami a un fruit." : "Qui attend encore son fruit ?")
        }, "fruit")
        titled(el, "Fruit de l’ami " + (i + 1))
        toggle(el, false)
      })
      say("Un fruit pour chacun.")
    }

    function collections() {
      const counts = [3, 3], rows = [], update = []
      let spaced = true
      function draw() {
        counts.forEach((n, i) => {
          const line = rows[i]
          line.replaceChildren()
          line.classList.toggle("mt-spaced", spaced && i === 1)
          range(n).forEach(() => add(line, "dot" + (i ? " mt-orange" : "")))
          update[i](data.count ? n : (i ? "En bas" : "En haut"), n === 0, n === 5)
        })
      }
      counts.forEach((_, i) => {
        rows.push(row(stage, "beads"))
        update.push(controls(stage, i ? "en bas" : "en haut", delta => { counts[i] += delta; draw() }))
      })
      button(stage, "Changer l’écart", "espacer", "jetons", () => { spaced = !spaced; draw() })
      say("L’espace change-t-il la quantité ?")
      draw()
    }

    function box() {
      const bridge = data.mode === "bridge"
      const fixed = bridge ? data.a : 0
      const moved = new Set()
      const counted = new Map()
      const fullBox = () => fixed + moved.size === 10
      if (bridge && reveal) range(10 - fixed).forEach(i => moved.add(i))
      const count = add(stage, "equation")
      const cells = grid(stage, 5)
      const loose = bridge ? grid(stage, 5) : null
      const rest = bridge && !reveal ? add(stage, "rest") : null
      let solved = false
      if (rest) {
        add(rest, "hint", "Combien de mangues restent en bas ?")
        const choices = grid(rest, 5)
        range(10).forEach(n => titled(button(choices, String(n), "reponse_reste", n, () => {
          solved = n === data.b - moved.size
          draw()
          if (!solved) say("Recompte les mangues du bas.")
        }), "En bas · " + n))
      }
      const active = new Set(range(data.start || 0))
      function draw() {
        if (bridge) {
          count.textContent = fixed + " + " + (moved.size || "?") + " = " + (moved.size ? fixed + moved.size : 10)
          if (rest) rest.hidden = !fullBox() || solved
          if (solved) {
            count.textContent = "10 + " + (data.b - moved.size) + " = ?"
            say("Dans le calcul du haut, écris le total des mangues.")
          } else if (!fullBox()) say("Touche une mangue orange.")
          else if (counted.size + moved.size < data.b) say("Touche une à une les mangues du bas pour les compter.")
          else say(reveal ? "Tu as compté toutes les mangues." : "Dans le calcul du haut, écris le total des mangues.")
          if (!solved && counted.size) count.textContent = "10 + " + counted.size + " = " + (reveal && counted.size + moved.size === data.b ? answer : "?")
        } else say("Une mangue par case. Tu peux aussi en enlever.")
        for (const [i, el] of Array.from(cells.children).entries()) {
          const full = bridge ? i < fixed + moved.size : active.has(i)
          el.innerHTML = full ? fruits(bridge ? i >= fixed : i >= 5) : ""
          toggle(el, full)
          if (bridge) el.disabled = i < fixed || (!full && i !== fixed + moved.size)
        }
        if (loose) [...loose.children].forEach((el, i) => {
          el.disabled = solved || moved.has(i) || counted.has(i)
          el.classList.toggle("mt-counted", counted.has(i))
          if (counted.has(i)) {
            el.textContent = counted.get(i)
            titled(el, "Mangue comptée " + counted.get(i))
          } else {
            el.innerHTML = moved.has(i) ? "" : fruits(true)
            titled(el, (moved.has(i) ? "Mangue déplacée " : fullBox() ? "Mangue à compter " : "Mangue à placer ") + (i + 1))
          }
        })
      }
      range(data.capacity).forEach(i => {
        const b = button(cells, "", "case_mangue", i, () => {
          if (bridge) {
            solved = false
            counted.clear()
            if (i >= fixed + moved.size) moved.add(range(data.b).find(k => !moved.has(k)))
            else moved.delete([...moved][i - fixed])
          } else if (active.has(i)) active.delete(i)
          else active.add(i)
          draw()
        }, "fruit")
        titled(b, "Case " + (i + 1) + " de l’atelier")
      })
      if (loose) range(data.b).forEach(i => {
        button(loose, "", () => fullBox() ? "compter_mangue" : "placer_mangue", i, () => {
          if (fullBox()) counted.set(i, counted.size + 1)
          else moved.add(i)
          draw()
        }, "fruit")
      })
      draw()
    }

    function fingers() {
      const palms = row(stage)
      for (let side = 0; side < data.hands; side++) {
        const hand = add(palms, "hand")
        if (side === 1) hand.classList.add("mt-mirror")
        range(5).forEach(i => {
          const name = ["Pouce", "Index", "Majeur", "Annulaire", "Auriculaire"][i]
          const b = button(hand, "", "doigt", side * 5 + i, el => {
            const extended = el.getAttribute("aria-pressed") !== "true"
            toggle(el, extended)
            say(extended ? "Doigt levé" : "Doigt replié")
          }, "finger")
          toggle(b, false)
          titled(b, name + (side ? " de la main droite" : " de la main gauche"))
          b.style.setProperty("--length", [53, 86, 100, 87, 65][i] + "%")
        })
      }
      say("Touche le bout d’un doigt pour le lever.")
    }

    function track() {
      const min = data.limit === 5 ? 1 : 0
      let current = data.start, step = 1
      const line = row(stage, "track")
      const menu = row(stage)
      function draw() {
        const size = Math.min(7, data.limit - min + 1)
        const first = Math.min(Math.max(current - 3, min), data.limit - size + 1)
        line.replaceChildren()
        for (let i = first; i < first + size; i++) add(line, i === current ? "current" : "tick", i)
        back.disabled = current - step < min
        forward.disabled = current + step > data.limit
        say("Un pas de " + step + ".")
      }
      function move(direction) { current += direction * step; draw(); speak(String(current)) }
      const back = titled(button(menu, "←", "reculer", "pion", () => move(-1)), "Reculer")
      const steps = (data.limit === 100 ? [1, 2, 5, 10] : data.limit === 20 ? [1, 2, 5] : [1])
      const choices = steps.map(n => {
        const b = button(menu, n, "taille_pas", n, el => {
          step = n
          choices.forEach(btn => toggle(btn, el === btn))
          draw()
        })
        toggle(b, n === 1)
        return titled(b, "Pas de " + n)
      })
      const forward = titled(button(menu, "→", "avancer", "pion", () => move(1)), "Avancer")
      draw()
    }

    function series() {
      let index = 0
      const done = add(stage, "solved")
      const line = add(stage, "equation")
      const choices = row(stage)
      function show() {
        const [a, b] = data.pairs[index]
        const total = data.sign === "+" ? a + b : a - b
        line.textContent = a + " " + data.sign + " " + b + " = ?"
        say("Petit calcul " + (index + 1) + " sur trois.")
        choices.replaceChildren()
        const first = Math.max(0, total - ((index + 1) % 3))
        range(3).forEach(i => titled(button(choices, first + i, "mini_calcul", first + i, el => {
          if (first + i !== total) return say("Essaie avec un pas de plus ou de moins.", true)
          add(done, "fact", line.textContent.replace("?", total) + " ✓")
          if (index < data.pairs.length - 1) { index++; show(); choices.firstElementChild.focus({ preventScroll: true }) }
          else {
            choices.replaceChildren()
            line.textContent = ""
            say("Tu peux reprendre ton calcul.", true)
          }
        }), "Petit calcul · " + (first + i)))
      }
      show()
    }

    function baskets() {
      let total = 6, left = 3
      const split = grid(stage, 2)
      const bowls = [0, 1].map(i => {
        const el = button(split, "", "changer_panier", i, () => {
          left = Math.max(0, Math.min(total, left + (i ? 1 : -1)))
          draw()
        }, "bowl")
        return titled(el, "Déplacer une mangue du panier " + (i ? "droit" : "gauche"))
      })
      const controlsForTotal = controls(stage, "une mangue", delta => {
        total += delta
        left = Math.min(left, total)
        draw()
      })
      function draw() {
        controlsForTotal(total + " en tout", total === 1, total === data.limit)
        ;[left, total - left].forEach((n, i) => {
          bowls[i].disabled = n === 0
          bowls[i].innerHTML = range(n).map(() => fruits(i === 1)).join("")
        })
        say("Touche un panier pour déplacer un fruit.")
      }
      draw()
    }

    function placeValue() {
      const free = tool.name === "fagots"
      let tens = 0, ones = free ? 8 : 0
      const table = grid(stage, 2)
      const labels = ["Dizaines", "Unités"]
      const material = [], setters = []
      labels.forEach((key, i) => {
        const group = add(table, "column")
        add(group, "caption", key)
        material.push(add(group, "sticks"))
        setters.push(controls(group, i ? "une unité" : "une dizaine", step => {
          if (i) ones += step
          else tens += step
          draw()
        }))
      })
      const trade = free && button(stage, "Former un paquet", "grouper", 10, () => {
        if (ones === 10) { tens++; ones = 0 }
        else { tens--; ones = 10 }
        draw()
      })
      function draw() {
        const total = 10 * tens + ones
        ;[tens, ones].forEach((n, i) => {
          const el = material[i]
          el.replaceChildren()
          range(n).forEach(() => add(el, i === 0 ? "bundle" : "stick"))
          setters[i](n, n === 0, total + (i ? 1 : 10) > data.limit || (i && n === (free ? 10 : 9)))
        })
        if (trade) {
          const unpack = ones === 0 && tens > 0
          trade.disabled = !unpack && ones !== 10
          trade.textContent = unpack ? "Ouvrir un paquet" : "Former un paquet"
        }
        say(free ? "Dix bâtons forment un paquet." : "Les dizaines à gauche, les unités à droite.")
      }
      draw()
    }

    function bars() {
      const quantities = [3, 2]
      const display = add(stage, "diagram")
      const inputs = quantities.map((_, i) => controls(stage, i ? "sur la bande orange" : "sur la bande verte", delta => {
        quantities[i] += delta
        draw()
      }))
      function draw() {
        display.replaceChildren()
        if (!data.separate) add(display, "total", "?")
        let strip = row(display, "strips")
        quantities.forEach((n, i) => {
          if (data.separate && i) strip = row(display, "strips")
          const bar = add(strip, i ? "bar mt-orange" : "bar", n)
          const length = data.separate ? Math.max(...quantities) : quantities[0] + quantities[1]
          bar.style.width = 100 * n / length + "%"
          inputs[i]((i ? "Orange " : "Verte ") + n, n === 1, n === 20)
        })
        say(data.separate ? "Observe la partie qui dépasse." : "Mises bout à bout, les parties forment le tout.")
      }
      draw()
    }

    function story() {
      const [text, options, target, explain] = [
        ["Deux bananes et une orange. Combien de fruits ?", ["1", "2", "3"], 2, "Les deux groupes forment un tout."],
        ["Sur trois mangues, deux sont visibles. Combien sont cachées ?", ["0", "1", "3"], 1, "Cherche ce qui manque pour arriver au total."],
        ["Léo a trois billes et Ana en a deux. Combien de billes en plus pour Léo ?", ["1", "3", "5"], 0, "Compte ce qui dépasse."],
        ["Ana a deux billes, une de moins que Léo. Combien Léo en a-t-il ?", ["1", "2", "3"], 2, "Léo en a davantage."],
        ["Un panier contient deux mangues et des pommes. Combien de fruits ?", ["2", "3", "On ne sait pas"], 2, "Le nombre de pommes manque."]
      ][data.story - 1]
      button(stage, text, "ecouter_histoire", data.story, () => speak(text), "story")
      const choices = row(stage)
      options.forEach((opt, i) => titled(button(choices, opt, "choix_histoire", i, () => {
        say(i === target ? "Bravo ! " + explain : "Cherche encore. " + explain, true)
      }), "Petite histoire · " + opt))
      say("Touche l’histoire pour l’écouter.")
    }

    function stamp() {
      const challenge = data.mode === "stamp"
      const shapes = [
        ['<path d="M10 72H90V25H10Z" fill="#ff905d"/><ellipse cx="50" cy="72" rx="40" ry="16" fill="#ff905d"/><ellipse cx="50" cy="25" rx="40" ry="16" fill="#ffe1ba"/>', "●", "le cylindre"],
        ['<path d="M12 25L40 8L88 20L60 37Z" fill="#b8fae1"/><path d="M12 25L60 37V90L12 76Z" fill="#77e4cf"/><path d="M60 37L88 20V71L60 90Z" fill="#429881"/>', "■", "le cube"],
        ['<path d="M3 40L27 20L97 25L73 46Z" fill="#bbdefd"/><path d="M3 40L73 46V79L3 73Z" fill="#74beea"/><path d="M73 46L97 25V59L73 79Z" fill="#3e91c9"/>', "▬", "le pavé allongé"]
      ]
      let selected = 1
      const strip = row(stage)
      const buttons = shapes.map(([figure, symbol, name], i) => {
        const b = button(strip, "", "solide", i, () => {
          if (challenge) {
            if (i !== selected) return say("Regarde la face du dessous.", true)
            selected = (selected + 1) % 3
            say("Bien vu ! Essaie avec une autre trace.", true)
          } else {
            selected = i
            say("Voici la trace que laisse " + name + ".", true)
            buttons.forEach((el, j) => toggle(el, j === selected))
          }
          mark.textContent = shapes[selected][1]
        }, "solid")
        boardSVG(b, figure)
        return titled(b, "Tampon · " + name)
      })
      const mark = add(stage, "imprint", challenge ? shapes[selected][1] : "?")
      say(challenge ? "Quel solide peut laisser cette trace ?" : "Touche un solide pour le tamponner.")
    }

    function copy() {
      const model = [0, 3, 4]
      const holder = grid(stage, 2)
      const left = grid(holder, 3), right = grid(holder, 3)
      const marked = new Set()
      range(9).forEach(i => {
        add(left, "square", model.includes(i) ? "●" : "")
        const b = button(right, "", "case_calque", i, el => {
          if (marked.has(i)) marked.delete(i)
          else marked.add(i)
          el.textContent = marked.has(i) ? "●" : ""
          toggle(el, marked.has(i))
          say(marked.size === model.length && model.every(n => marked.has(n)) ? "Les deux dessins sont pareils !" : "Compare ligne par ligne.")
        }, "square")
        titled(b, "Atelier · ligne " + (1 + Math.floor(i / 3)) + ", colonne " + (1 + i % 3))
        toggle(b, false)
      })
      say("Recopie les points à droite.")
    }

    function path() {
      const challenge = data.mode === "trace"
      const steps = [1, 4, 4, -1]
      let position = 0, progress = 0
      const cells = grid(stage, 4)
      cells.classList.add("mt-map")
      range(16).forEach(() => add(cells, "tile"))
      const directions = [["←", -1, "Gauche"], ["↑", -4, "Haut"], ["↓", 4, "Bas"], ["→", 1, "Droite"]]
      const strip = row(stage)
      const buttons = directions.map(([symbol, delta, name]) => {
        const b = button(strip, symbol, "fleche", delta, () => {
          if (challenge && progress < steps.length && steps[progress] !== delta) return say("Regarde encore la flèche suivante.", true)
          if (challenge) progress++
          position += delta
          draw()
        })
        return titled(b, name)
      })
      function draw() {
        Array.from(cells.children).forEach((el, i) => { el.textContent = i === position ? "●" : i === 0 ? "⭐" : "" })
        const blocked = [position % 4 === 0, position < 4, position >= 12, position % 4 === 3]
        buttons.forEach((button, i) => { button.disabled = blocked[i] || progress >= steps.length })
        say(challenge ? (progress >= steps.length ? "Tu as suivi le chemin !" : "À suivre " + steps.slice(progress).map(n => directions.find(d => d[1] === n)[0]).join(" ")) : "Fais un pas à la fois.")
      }
      draw()
    }

    function ribbon() {
      const challenge = data.mode === "length"
      const target = challenge ? 4 : 6
      const board = add(stage, "ruler")
      const model = add(board, "ribbon")
      model.style.width = 100 * target / 10 + "%"
      const line = grid(board, 10)
      let count = 0
      const control = controls(stage, "une bande dans l’atelier", delta => { count += delta; draw() })
      function draw() {
        line.replaceChildren()
        range(count).forEach(() => add(line, "strip"))
        control(count + (count > 1 ? " bandes" : " bande"), count === 0, count === 10)
        say(count === target ? "Les deux bouts sont alignés." : "Compare les deux extrémités.")
      }
      draw()
    }

    function scale() {
      const weights = data.mode === "weight" ? [1, 3] : [1, 1]
      const stand = add(stage, "stand")
      const sets = grid(stage, 2)
      const updates = weights.map((_, i) => controls(add(sets, "column"), i ? "à droite" : "à gauche", delta => {
        weights[i] += delta
        draw()
      }))
      function draw() {
        const tilt = Math.sign(weights[1] - weights[0]) * 18
        let body = '<path d="M135 47L118 104H152Z" fill="#7dd8c3"/><path d="M45 ' + (47 - tilt) + ' L225 ' + (47 + tilt) + '" stroke="#f5f7f5" stroke-width="6" stroke-linecap="round"/>'
        weights.forEach((n, i) => {
          updates[i](n, n === 0, n === 5)
          body += '<g transform="translate(' + (i ? 225 : 45) + ' ' + (47 + (i ? tilt : -tilt)) + ')">' +
            '<path d="M-40 31L0 0L40 31" fill="none" stroke="#93b8b7" stroke-width="2"/>' +
            '<path d="M-40 31H40" stroke="#e6eaea" stroke-width="5" stroke-linecap="round"/>'
          range(n).forEach(j => { body += '<circle cx="' + (j - (n - 1) / 2) * 14 + '" cy="22" r="6.5" fill="' + (i ? "#7bcaff" : "#fec150") + '"/>' })
          body += "</g>"
        })
        boardSVG(stand, body, "0 0 270 110")
        say(tilt === 0 ? "Les plateaux sont à la même hauteur." : "Observe le côté qui descend.")
      }
      draw()
    }

    function water() {
      const equal = data.mode === "water"
      const amounts = equal ? [4, 4] : [2, 5]
      const poured = [0, 0]
      amounts.forEach((amount, i) => {
        const strip = row(stage, "cups")
        const b = button(strip, "Verser", "verser", i, el => {
          const glass = strip.children[++poured[i]]
          glass.classList.add("mt-filled")
          el.disabled = poured[i] === amount
          say(poured.every((n, j) => n === amounts[j]) ? "Compare les deux rangées." : "Remplis les verres un par un.")
        })
        b.classList.add(i === 0 ? "mt-red" : "mt-blue")
        titled(b, "Verser la bouteille " + (i ? "bleue" : "rouge"))
        range(5).forEach(() => add(strip, "glass"))
      })
      say("Un verre rempli à chaque touche.")
    }

    function calendar() {
      const days = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]
      const challenge = data.mode === "days"
      let i = challenge ? 4 : 0
      const strip = row(stage)
      const back = button(strip, "←", "jour", -1, () => change(-1))
      const show = button(strip, days[i], "ecouter_jour", "jour", el => speak(el.textContent))
      const next = button(strip, "→", "jour", 1, () => change(1))
      titled(back, "La veille")
      titled(next, "Le lendemain")
      function change(delta) {
        i = (i + delta + 7) % 7
        show.textContent = days[i]
        speak(days[i])
        if (challenge && i === 5) say("Tu es arrivé au lendemain de vendredi.")
        else say(challenge ? "Cherche le lendemain de vendredi." : "Après le dernier jour, une autre semaine commence.")
      }
      say(challenge ? "Cherche le lendemain de vendredi." : "Touche le jour pour entendre son nom.")
    }

    function wallet() {
      const challenge = data.mode === "money"
      const coins = [10, 5, 5, 1, 1, 1, 1]
      const amount = challenge ? 10 : 11
      add(stage, "equation", challenge ? "5 F + 5 F" : "✏️  ·  11 F")
      const wallet = grid(stage, 4)
      const picked = new Set()
      coins.forEach((value, index) => {
        const b = button(wallet, value + " F", "piece", value, el => {
          if (picked.has(index)) picked.delete(index)
          else picked.add(index)
          toggle(el, picked.has(index))
          const sum = [...picked].reduce((s, i) => s + coins[i], 0)
          if (sum === amount) say(challenge && picked.size === 2 ? "Trouve une autre façon de payer." : "Tu as le compte juste !", true)
          else say(sum > amount ? "Tu as donné trop de pièces." : "Il manque encore de l’argent.")
        }, "coin")
        toggle(b, false)
      })
      say(challenge ? "Même somme, d’autres pièces." : "Paie ce crayon avec les pièces.")
    }
    start()
  }
})()
