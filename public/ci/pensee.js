/* Les gestes exploratoires sont observés séparément. Seul le serveur évalue la réponse finale. */
(() => {
  const signs = {
    "Oui": "✓", "Non": "✕", "On ne sait pas encore": "?", "On ne voit pas assez": "?",
    "Pareil": "=", "Différent": "≠", "À gauche": "←", "À droite": "→",
    "Les deux": "↔", "Personne": "∅", "Étoile": "⭐", "Lune": "🌙"
  }

  window.CIExtras ||= {}
  window.CIExtras.pensee = function (container, item, choose, speak) {
    const s = item.scene
    const events = []
    const trace = (action, value) => {
      if (events.length < 48) events.push({ action, value })
    }
    const element = (parent, kind, cls, text) => {
      const node = document.createElement(kind)
      node.className = cls
      if (text != null) node.textContent = text
      parent.append(node)
      return node
    }
    const div = (parent, cls, text) => element(parent, "div", cls, text)
    const btn = (parent, text, click, cls = "", aria) => {
      const b = element(parent, "button", "pc-btn " + cls, text)
      b.type = "button"
      if (aria) b.setAttribute("aria-label", aria)
      b.addEventListener("click", () => { if (!b.disabled) click(b) })
      return b
    }
    const pressed = (b, on) => b.setAttribute("aria-pressed", String(on))
    const root = div(container, "pc-root")
    const tools = div(root, "pc-tools")
    const board = div(root, "pc-board")
    const note = div(root, "pc-note")
    const controls = div(root, "pc-controls")
    let selected = null
    const validate = btn(root, "✓  Valider", () => {
      if (selected === null) return
      validate.disabled = true
      choose(selected, { gestes: events })
    }, "pc-validate")
    function setAnswer(value) {
      selected = value
      validate.disabled = !selected
    }
    setAnswer(null)
    function guide(message, read = false) {
      note.replaceChildren()
      if (message) {
        btn(note, "🔊  " + message, () => speak(message), "pc-listen", message)
        if (read) speak(message)
      }
    }
    function options(parent = controls, labels = item.options, picture = false) {
      const chosen = new Set()
      const grid = div(parent, "pc-grid pc-grid-" + labels.length)
      const buttons = labels.map((label, index) => {
        const b = btn(grid, null, () => {
          if (s.multi && chosen.has(index)) chosen.delete(index)
          else {
            if (!s.multi) chosen.clear()
            chosen.add(index)
          }
          buttons.forEach((button, pos) => pressed(button, chosen.has(pos)))
          setAnswer(labels.filter((_, i) => chosen.has(i)).join(" + "))
          trace("choix", label)
          if (signs[label] || !picture) speak(label)
        }, "pc-answer", label)
        pressed(b, false)
        if (signs[label]) {
          div(b, "pc-sign", signs[label])
          div(b, "pc-label", label)
        } else {
          div(b, picture ? "pc-icon" : "pc-label", label)
        }
        return b
      })
      return buttons
    }
    function detail() {
      const sides = ["À gauche", "À droite"]
      const current = s.marks.slice()
      const renderPair = (before) => {
        board.replaceChildren()
        controls.replaceChildren()
        setAnswer(null)
        guide(before ? "Regarde d’abord les deux images." : "Touche une image, puis le détail.")
        const grid = div(board, "pc-grid pc-grid-2")
        s.objects.forEach((base, index) => {
          const mark = current[before ? 1 - index : index]
          const card = before ? div(grid, "pc-card") : btn(grid, null, () => zoom(index), "pc-card", sides[index])
          div(card, "pc-object", base)
          div(card, "pc-mark", mark)
        })
        if (before) btn(controls, "↻  Changer de place", () => {
          trace("changement", true)
          renderPair(false)
          speak(item.prompt)
        })
      }
      function zoom(index) {
        trace("image", sides[index])
        board.replaceChildren()
        guide("Touche ce qui te le prouve.", true)
        const card = div(board, "pc-card pc-zoom")
        function pick(b, zone) {
          card.querySelectorAll("button").forEach(other => pressed(other, b === other))
          trace("preuve", zone)
          setAnswer(sides[index] + " · " + zone)
        }
        btn(card, s.objects[index], b => pick(b, "le support"), "pc-object", "Le support")
        if (current[index]) btn(card, current[index], b => pick(b, "le dessin"), "pc-mark", "Le détail")
        btn(controls, "↩  Revoir les images", () => renderPair(false))
      }
      renderPair(s.moved)
    }
    function compare() {
      const grid = div(board, "pc-grid pc-grid-2")
      const touched = new Set()
      guide("Touche les deux objets pour comparer.")
      s.marks.forEach((mark, i) => {
        const b = btn(grid, mark, node => {
          pressed(node, true)
          touched.add(i)
          trace("objet", i)
          if (touched.size === 2 && !controls.childElementCount) {
            guide("")
            options()
          }
        }, "pc-disc", "Objet " + (i + 1))
        b.style.width = s.widths[i] + "px"
      })
    }
    function align() {
      const strip = div(board, "pc-tape")
      const lines = (s.lengths || [85, 85]).map((len, i) => {
        const line = div(strip, "pc-ruler")
        line.style.width = len + "%"
        line.style.marginLeft = i === 1 ? "20%" : "0"
        return line
      })
      if (s.lengths) {
        btn(tools, "⇤  Aligner sur le trait", b => {
          lines[1].style.marginLeft = "0"
          trace("alignement", true)
          b.disabled = true
          options()
        })
      } else {
        div(strip, "pc-cover", "🔒")
        options()
      }
    }
    function hidden() {
      div(tools, "pc-icon", "1 × " + s.icon)
      const grid = div(board, "pc-grid pc-grid-2")
      guide("Touche ce que tu regardes pour décider.")
      const cards = s.covers.map((cover, i) => {
        const b = btn(grid, null, () => {
          pressed(b, b.getAttribute("aria-pressed") !== "true")
          trace("cachette", i)
          if (!controls.childElementCount) options()
        })
        div(b, "pc-sign", cover)
        div(b, "pc-slot", s.cells[i])
        div(b, "pc-label", s.cells[i] === "🔒" ? "Fermé" : s.cells[i] === "∅" ? "Vide" : "Ouvert")
        return b
      })
      cards.forEach(b => pressed(b, false))
    }
    function look() {
      const frame = div(board, "pc-grid pc-grid-2")
      const left = div(frame, "pc-slot", "∅")
      const right = div(frame, "pc-slot", "🔒")
      div(tools, "pc-icon", s.icon)
      const keys = div(root, "pc-grid pc-grid-2")
      root.insertBefore(keys, controls)
      btn(keys, "🔍 Agrandir", b => {
        trace("vue", "zoom")
        b.disabled = true
        left.classList.add("pc-big")
        guide("Voici le côté déjà visible.", true)
      })
      btn(keys, "👁 " + s.action, () => {
        trace("vue", s.action)
        keys.remove()
        left.classList.remove("pc-big")
        right.textContent = s.inside
        guide("Voici tout l’intérieur.", true)
        options()
      })
    }
    function witness() {
      const row = div(board, "pc-row")
      const wall = side => s.wall === "both" || s.wall === side ? "🧱" : side === "left" ? "→" : "←"
      const parts = [s.actors[0], wall("left"), s.icon, wall("right"), s.actors[1]]
      parts.forEach(text => div(row, "pc-sign", text))
      options()
    }
    function track() {
      const lane = div(board, "pc-lane")
      const obj = div(lane, "pc-runner", s.icon)
      if (s.stop == null) div(lane, "pc-curtain", "?")
      const markers = div(board, "pc-markers")
      const flag = div(lane, "pc-flag", "🚩")
      let done = false
      const posts = s.markers.map((mark, i) => btn(markers, mark, () => place(i), "pc-icon"))
      const run = btn(tools, "▶  Lancer", () => {
        run.disabled = true
        trace("lancer", true)
        posts.forEach(b => b.disabled = true)
        obj.style.left = "6%"
        obj.classList.remove("pc-running")
        void obj.offsetWidth
        obj.classList.add("pc-running")
        obj.style.left = s.stop === 0 ? "40%" : "84%"
        setTimeout(() => {
          if (!root.isConnected) return
          run.disabled = false
          run.textContent = "↻  Revoir"
          if (!done) {
            done = true
            guide(s.flag == null ? "Où s’arrête l’objet ?" : item.prompt, true)
            options(controls, item.options, true)
          }
        }, 1150)
      })
      function place(index) {
        posts.forEach((b, i) => pressed(b, index === i))
        flag.style.left = index === 0 ? "40%" : "84%"
        flag.hidden = false
        trace(s.flag == null ? "prévision" : "drapeau", s.markers[index])
        run.disabled = false
      }
      if (s.flag == null) {
        flag.hidden = true
        run.disabled = true
        guide("Touche une marque pour poser ton drapeau.")
      } else {
        place(s.flag)
        posts.forEach(b => b.disabled = true)
      }
    }
    function pairs() {
      const labels = ["Étoile", "Lune"]
      const buttons = labels.map((label, i) => {
        const b = btn(board, null, () => {
          trace("paire", label)
          buttons.forEach((entry, j) => pressed(entry, j === i))
          setAnswer(label)
          speak(label)
        }, "pc-pair", label)
        div(b, "pc-sign", signs[label])
        div(b, "pc-series", s.rows[i][0])
        div(b, "", "→")
        div(b, "pc-series", s.rows[i][1])
        return b
      })
    }
    function tests() {
      const cards = options(board, s.labels, true)
      const provisional = ["dry", "predict"].includes(s.mode)
      const visited = new Set()
      const rows = cards.map(card => {
        card.disabled = true
        const row = div(card, "pc-checks")
        return s.tests.map(() => div(row, "pc-result", "·"))
      })
      if (provisional) {
        guide("Quelle est ta première idée ?")
        const predictions = div(controls, "pc-grid pc-grid-3")
        for (const text of [...s.labels, "?"]) {
          btn(predictions, text, () => {
            trace("idée", text)
            predictions.remove()
            showTests()
          }, "pc-icon")
        }
      } else showTests()
      function showTests() {
        guide("Lance chaque essai.")
        const keys = div(tools, "pc-grid pc-grid-" + s.tests.length)
        s.tests.forEach((action, index) => {
          btn(keys, "▶ " + action, b => {
            trace("essai", action)
            b.disabled = true
            visited.add(index)
            rows.forEach((row, i) => {
              const observed = s.results[index][i]
              const cell = row[index]
              if (s.mode === "checks") {
                cell.textContent = observed
                cell.classList.add(observed === "✓" ? "pc-pass" : "pc-fail")
              } else if (s.mode === "dry") {
                cell.textContent = observed.startsWith("↘") ? "💧" + s.icon : s.icon
              } else {
                cell.textContent = s.icon
                cell.classList.add(observed.startsWith("↘") ? "pc-out" : "pc-in")
              }
            })
            if (visited.size === s.tests.length) {
              cards.forEach(card => card.disabled = false)
              guide("Touche toutes les solutions qui marchent.", true)
            } else speak(action)
          })
        })
      }
    }
    function reveal(result, film) {
      const shot = div(board, "pc-shot", film ? s.shot : "⋯")
      btn(tools, film ? "▶  Voir le geste" : "▶  Faire l’essai", b => {
        trace("essai", true)
        b.disabled = true
        shot.textContent = result
        shot.classList.add("pc-reveal")
        options()
      })
    }

    switch (s.type) {
      case "detail": detail(); break
      case "compare": compare(); break
      case "align": align(); break
      case "tiles":
        options(board, s.labels || item.options, true)
        if (s.multi) guide("Tu peux choisir plusieurs cartes.")
        break
      case "evidence":
        if (s.film) reveal(s.film, true)
        else {
          div(board, "pc-shot", s.shot)
          options()
        }
        break
      case "hidden": hidden(); break
      case "look": look(); break
      case "witness": witness(); break
      case "track": track(); break
      case "pairs": pairs(); break
      case "extra":
        s.rows.forEach(row => div(board, "pc-series", row))
        options()
        break
      case "test": reveal(s.result, false); break
      case "tests": tests(); break
    }
  }
})()
