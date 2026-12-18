/* Carnets et expériences de PC01–PC12. Les choix de l'atelier ne corrigent
 * jamais l'exercice et les observations ne sont pas envoyées à sa place. */
(() => {
  const names = {
    "📦": "boîte", "📁": "pochette", "🪵": "bois", "🧺": "panier", "🥭": "mangue", "🍃": "feuille",
    "✋": "main", "🍂": "feuille", "🪨": "caillou", "👒": "chapeau", "🧴": "gourde", "🥁": "tambour",
    "☕": "tasse", "🥣": "bol", "🥄": "cuillère", "🍊": "orange", "🍽️": "assiette", "🏠": "maison",
    "🌳": "arbre", "🌲": "sapin", "🛖": "case", "🐟": "poisson", "⭐": "étoile", "🌙": "lune",
    "🟩": "carré vert", "🟦": "carré bleu", "🟥": "carré rouge", "🟨": "carré jaune", "🟫": "carré marron",
    "🟧": "carré orange", "🟪": "carré violet", "⬜": "carré blanc", "⚪": "jeton blanc", "🔵": "rond bleu",
    "🔴": "rond rouge", "🟢": "rond vert", "🟡": "rond jaune", "🟠": "rond orange", "⭕": "anneau",
    "🪢": "nœud", "🔒": "fermé", "🔓": "ouvert", "🧱": "briques", "📎": "pince", "📚": "livres",
    "🎒": "sac", "☀️": "soleil", "❤️": "cœur", "🌴": "palmier", "☁️": "nuage", "🌸": "fleur",
    "⭐️": "étoile", "🪶": "plume", "🐚": "coquillage", "⛵": "bateau", "🟦🥁": "carré bleu et tambour",
    "🔴🥁": "rond rouge et tambour", "🟦🎸": "carré bleu et guitare", "🪣": "seau", "🪥": "brosse",
    "🎀": "ruban", "〰": "vagues", "▦": "carreaux", "⠿": "pois", "≡": "traits", "➖": "trait",
    "✚": "croix", "●": "point", "★": "étoile", "✿": "fleur", "▲": "triangle", "💦": "eau",
    "🥛": "verre", "🪑": "chaise", "🧣": "foulard", "🚗": "voiture", "🪮": "peigne"
  }
  const named = (icon, i) => names[icon] || "Carte " + (i + 1)
  const side = i => i === 0 ? "À gauche" : "À droite"
  const signs = ["?", "✓", "✕"]
  const words = ["à vérifier", "oui", "non"]

  window.CIWorkshops ||= {}
  window.CIWorkshops.pensee = (host, tool, emit, speak) => {
    const d = tool.data
    const make = (parent, cls, text = "", tag = "div") => {
      const el = document.createElement(tag)
      el.className = "pca-" + cls
      el.textContent = text
      parent.append(el)
      return el
    }
    const root = make(host, "root")
    const say = (text, rate) => speak(text, rate)
    function button(parent, text, action, label) {
      const el = make(parent, "btn", text, "button")
      el.type = "button"
      if (label) el.setAttribute("aria-label", label)
      el.addEventListener("click", () => action(el))
      return el
    }
    const selected = (el, yes) => el.setAttribute("aria-pressed", String(yes))
    function grid(count, parent = root) {
      const row = make(parent, "grid")
      row.style.gridTemplateColumns = "repeat(" + count + ", minmax(0, 1fr))"
      return row
    }
    function instruction(text) {
      const el = button(root, "🔊 " + text, () => {
        emit("reecouter_consigne", 1)
        say(text, .84)
      }, text)
      el.classList.add("pca-guide")
    }
    function optionRow(labels, action, initial = -1) {
      const row = grid(labels.length)
      const buttons = labels.map((label, i) => {
        const b = button(row, label, () => {
          buttons.forEach((other, j) => selected(other, i === j))
          action(i)
        })
        selected(b, i === initial)
        return b
      })
    }
    function stage(text = "") {
      const el = make(root, "stage", text)
      el.setAttribute("aria-live", "polite")
      return el
    }

    // La démonstration concerne la fiche réelle. L'exemple neutre disparaît.
    if (tool.reveal === true && typeof tool.answer === "string" && tool.answer.length) {
      const pieces = tool.answer.split(" + ")
      const spoken = pieces.map(p => names[p] || p.replace(" · ", ", ")).join(" et ")
      const steps = d.steps || []
      instruction(steps[0] || "Observe la réponse de MEKA.")
      const strip = grid(Math.min(3, pieces.length))
      pieces.forEach((piece, i) => {
        const b = button(strip, piece, () => {
          emit("revoir_solution", i + 1)
          say(names[piece] || piece.replace(" · ", ", "), .82)
        }, "Écouter " + (names[piece] || piece))
        b.classList.add("pca-demo")
      })
      button(root, "🔊 Pourquoi ?", () => {
        emit("expliquer_solution", 1)
        say(spoken + ". " + (steps[1] || ""), .82)
      })
      if (steps[1]) make(root, "reason", steps[1])
      return
    }

    function details() {
      instruction("Touche chaque image pour l’agrandir.")
      const row = grid(2)
      const zoom = stage("🔍")
      const marks = d.marks.slice()
      const cards = []
      function show(parent, i) {
        make(parent, "object", d.objects[i])
        make(parent, "detail", marks[i])
      }
      d.objects.forEach((_, i) => {
        const b = button(row, "", () => {
          emit("agrandir_vue", i + 1)
          zoom.replaceChildren()
          show(zoom, i)
          say(side(i) + ". Regarde le bord et le milieu.")
        }, "Agrandir " + side(i).toLowerCase())
        cards.push(b)
        show(b, i)
      })
      if (d.moved) optionRow(["Avant", "Maintenant"], view => {
        marks[0] = d.marks[1 - view]
        marks[1] = d.marks[view]
        cards.forEach((card, i) => {
          card.replaceChildren()
          show(card, i)
        })
        zoom.textContent = "🔍"
        emit("voir_instant", view)
        say(view ? "Regarde la nouvelle image." : "Voici l’image du début.")
      }, 1)
    }

    function swap() {
      instruction("Autre exemple. Fais voyager le soleil entre les paniers.")
      const row = grid(2)
      let current = 0
      function draw() {
        row.replaceChildren()
        for (let i = 0; i < 2; i++) make(row, "scene", "🧺 " + (i === current ? "☀️" : ""))
      }
      draw()
      button(root, "↔ Déplacer", () => {
        current = 1 - current
        draw()
        emit("deplacer_signe", current + 1)
        say("Où vois-tu le soleil maintenant ?")
      })
    }

    function dimensions(camera) {
      instruction(camera ? "Essaie les deux vues. Que peux-tu voir ?" : "Observe le dessin, puis la largeur.")
      const row = grid(2)
      const discs = d.widths.map(w => {
        const disk = make(make(row, "center"), "disc")
        disk.style.width = w + "px"
        return disk
      })
      function draw(mode) {
        discs.forEach((el, i) => {
          el.style.width = (mode === 0 ? 66 : d.widths[i]) + "px"
          el.textContent = !camera && mode === 1 ? "" : d.marks[i]
        })
      }
      draw(2)
      const labels = camera ? ["🔎 Motifs", "Vue entière"] : ["Dessin", "Largeur"]
      optionRow(labels, i => {
        draw(i)
        emit("choisir_vue", i)
        say(i === 0 ? "Compare les dessins." : "Regarde les bords des deux objets.")
      })
    }

    function align(camera) {
      instruction(camera ? "Change de vue pour chercher les deux bouts." : "Touche chaque bande pour la faire partir du trait.")
      const frame = make(root, "ruler")
      // Les bandes masquées n'ont aucune longueur connue. Le cache reste fixe.
      const bars = (d.lengths || [85, 85]).map((length, i) => {
        const offset = i === 0 ? "5%" : "18%"
        const band = button(frame, "", b => {
          const on = b.getAttribute("aria-pressed") !== "true"
          b.style.marginLeft = on ? "0" : offset
          selected(b, on)
          emit("aligner_bande", (i + 1) + (on ? "_trait" : "_depart"))
          say(on ? "Regarde l’autre bout." : "La bande est de nouveau décalée.")
        }, "Déplacer la bande " + (i + 1))
        band.classList.add("pca-band")
        band.style.width = length + "%"
        band.style.marginLeft = offset
        return band
      })
      if (!d.lengths) make(frame, "cover", "🔒")
      if (camera) optionRow(["🔎 Milieu", "Vue entière"], i => {
        frame.classList.toggle("pca-crop", i === 0)
        emit("choisir_vue", i)
        say(i ? "Regarde les extrémités." : "Vois-tu les deux extrémités ?")
      }, 1)
      else button(root, "↻ Recommencer", () => {
        bars.forEach(b => { if (b.getAttribute("aria-pressed") === "true") b.click() })
        emit("reprendre_alignement", 1)
      })
    }

    function sortCards() {
      instruction("Touche une carte pour la mettre dans un panier. Retouche-la pour la déplacer.")
      const buckets = grid(2)
      const places = [make(root, "tray")]
      for (const mark of ["🌙", "☀️"]) places.push(make(buckets, "basket", mark))
      d.cards.forEach((card, i) => {
        let index = 0
        const label = named(card, i)
        const tile = button(places[0], card, el => {
          index = (index + 1) % 3
          const where = ["sur la table", "dans le panier lune", "dans le panier soleil"][index]
          places[index].append(el)
          el.focus({ preventScroll: true })
          el.setAttribute("aria-label", label + " " + where)
          emit("ranger_carte", (i + 1) + "_" + index)
          say(label + ", " + where)
        }, label)
        tile.classList.add("pca-tile")
      })
    }

    function compareCards() {
      instruction("Choisis deux cartes. Quel détail ont-elles en commun ?")
      const strip = grid(2)
      const slots = [make(strip, "scene", "?"), make(strip, "scene", "?")]
      let slot = 0
      const tray = grid(2)
      d.cards.forEach((card, i) => button(tray, card, () => {
        emit("rapprocher_carte", i + 1)
        slots[slot].textContent = card
        slot = 1 - slot
        say(named(card, i))
      }, named(card, i)))
    }

    // L'enfant renseigne ses propres observations. Aucune case précochée.
    function record(tests, prompt, predict = false) {
      instruction(prompt)
      if (predict) {
        optionRow([...d.cards, "?"], i => {
          emit("idee_initiale", i + 1)
          say("Tu peux changer d’idée après l’essai.")
        })
      }
      const table = make(root, "matrix")
      table.style.gridTemplateColumns = "minmax(0,1fr) repeat(" + tests.length + ", minmax(0,1.45fr))"
      make(table, "label", "Carte")
      tests.forEach(text => button(table, "🔊 " + text, () => {
        emit("ecouter_critere", text)
        say(text)
      }))
      d.cards.forEach((card, i) => {
        const name = named(card, i)
        make(table, "card", card)
        tests.forEach((test, j) => {
          let pick = 0
          const b = button(table, "?", el => {
            pick = (pick + 1) % signs.length
            el.textContent = signs[pick]
            const spoken = name + ", " + test + ", " + words[pick]
            el.setAttribute("aria-label", spoken)
            say(spoken)
            emit("noter_observation", [i + 1, j + 1, pick].join("_"))
          }, name + ", " + test + ", à vérifier")
          b.classList.add("pca-note")
        })
      })
    }

    function machine() {
      instruction("Autre exemple. Une machine prend les étoiles et l’autre les cartes bleues. Essaie chaque carte.")
      const view = grid(2)
      const slots = ["⭐", "🟦"].map(mark => make(view, "scene", mark + " · ?"))
      const tray = grid(3)
      const cards = [["🟦⭐", true, true], ["🟥⭐", true, false], ["🟥🌙", false, false]]
      cards.forEach(([card, star, blue], i) => button(tray, card, () => {
        slots[0].textContent = "⭐ " + (star ? "✓" : "✕")
        slots[1].textContent = "🟦 " + (blue ? "✓" : "✕")
        emit("essayer_machine", i + 1)
        say("Étoile, " + words[star ? 1 : 2] + ". Bleu, " + words[blue ? 1 : 2] + ".")
      }, ["Étoile sur bleu", "Étoile sur rouge", "Lune sur rouge"][i]))
    }

    function picture() {
      instruction("Touche un détail que tu vois vraiment sur la photo.")
      const images = d.shot.split(" ")
      const row = grid(images.length)
      images.forEach((icon, i) => button(row, icon, el => {
        const on = el.getAttribute("aria-pressed") !== "true"
        selected(el, on)
        emit("encadrer_detail", i + 1)
        say(named(icon, i))
      }, named(icon, i)))
    }

    function story(film) {
      instruction(film ? "Autre exemple. Cherche le moment où le livre change de place." : "Autre exemple. Deux histoires peuvent-elles finir sur la même photo ?")
      const photo = stage("📕 🪑")
      const captions = film ? ["Le livre est sur le sol.", "Une main soulève le livre.", "Le livre est sur la chaise."] :
        ["Quelqu’un a pu poser le livre sur la chaise.", "Le livre a pu rester là depuis hier.", "On voit le livre sur la chaise."]
      optionRow(film ? ["Avant", "Action", "Après"] : ["💭 1", "💭 2", "📷"], i => {
        photo.textContent = (film ? ["📕 ⬇", "🤚 📕 ↗", "📕 🪑"] : ["💭 🤚 📕", "💭 🌙 📕", "📕 🪑"])[i]
        emit(film ? "instant_film" : "histoire", i + 1)
        say(captions[i])
      })
    }

    function boxes() {
      const single = !!d.icon
      instruction(single ? "Imagine une place pour l’objet. Déplace-le sans en ajouter un deuxième." : "Touche chaque case. Que peux-tu voir ?")
      const row = grid(2)
      const slots = d.covers.map((cover, i) => {
        const card = button(row, "", () => {
          emit(single ? "supposer_cachette" : "observer_cachette", i + 1)
          if (single) {
            slots.forEach((slot, j) => { slot.textContent = i === j ? d.icon : "·" })
            say("C’est une idée. Vérifie-la avec l’image de l’exercice.")
          } else {
            const value = d.cells[i]
            say(side(i) + ". " + (value === "🔒" ? "L’intérieur est caché." : value === "∅" ? "La case est vide." : "On voit un objet."))
          }
        }, side(i))
        make(card, "card", cover)
        return make(card, "card", single ? "·" : d.cells[i])
      })
    }

    function peek() {
      instruction("Autre exemple. Regarde ce qu’un gros plan laisse caché.")
      const scene = stage("🧺 | 🔒")
      optionRow(["🔍 Agrandir", "👁 Découvrir"], i => {
        scene.textContent = i ? "🧺 | 🍐" : "🧺"
        emit("observer_vue", i)
        say(i ? "Maintenant tu vois les deux côtés." : "Tu vois un seul côté, en plus grand.")
      })
    }

    function sight(sandbox) {
      instruction(sandbox ? "Autre exemple. Change le mur de place. Puis suis chaque regard." : "Touche chaque enfant. Suis son regard jusqu’au premier obstacle.")
      let wall = sandbox ? "left" : d.wall
      const actors = sandbox ? ["👧🏽", "👦🏿"] : d.actors
      const scene = make(root, "line")
      function draw() {
        scene.replaceChildren()
        const parts = [actors[0], wall === "left" || wall === "both" ? "🧱" : "→", d.icon || "🍍",
          wall === "right" || wall === "both" ? "🧱" : "←", actors[1]]
        const tiles = parts.map((symbol, i) => {
          if (i !== 0 && i !== 4) return make(scene, "card", symbol)
          return button(scene, symbol, () => {
            const path = i === 0 ? [0, 1] : [4, 3]
            if (parts[path[1]] !== "🧱") path.push(2)
            tiles.forEach((tile, k) => tile.classList.toggle("pca-lit", path.includes(k)))
            emit("suivre_regard", i === 0 ? 1 : 2)
            say("Où s’arrête ton doigt quand tu suis ce regard ?")
          }, "Regard de l’enfant " + side(i).toLowerCase())
        })
      }
      draw()
      if (sandbox) optionRow(["🧱 ←", "🧱 →", "Sans mur"], i => {
        wall = ["left", "right", "none"][i]
        emit("deplacer_mur", i)
        draw()
      }, 0)
    }

    function prediction() {
      instruction("Dans l’exercice, où est le drapeau ? Puis, où as-tu vu l’objet s’arrêter ?")
      const area = grid(2)
      const cells = d.markers.map(mark => make(area, "scene", mark))
      let flag = d.flag
      let stop = null
      function show() {
        cells.forEach((el, i) => { el.textContent = (i === flag ? "🚩" : "") + d.markers[i] + (stop === i ? " ⏹" : "") })
      }
      if (flag == null) optionRow(d.markers.map(mark => "🚩 " + mark), i => {
        flag = i
        emit("placer_fanion", i + 1)
        show()
      })
      optionRow([...d.markers.map(mark => "⏹ " + mark), "?"], i => {
        stop = i
        emit("indiquer_arret", i + 1)
        show()
        say("Compare ton observation au drapeau.")
      })
      show()
    }

    function road() {
      instruction("Autre trajet. Avance pas à pas. Où la voiture s’arrête-t-elle ?")
      const lane = grid(3)
      const markers = ["🏁", "🌴", "🏠"]
      const cells = markers.map(mark => make(lane, "scene", mark))
      let position = 0
      function draw() {
        cells.forEach((cell, i) => { cell.textContent = markers[i] + (position === i ? " 🚗" : "") })
      }
      draw()
      button(root, "Un pas →", b => {
        position = (position + 1) % 3
        b.textContent = position === 2 ? "↻ Rejouer" : "Un pas →"
        emit("suivre_trajet", position)
        draw()
        say(["Au départ.", "La voiture passe devant le palmier.", "La voiture s’arrête devant la maison."][position])
      })
    }

    function conditions() {
      instruction("Regarde les deux essais. Touche les signes qui changent.")
      const view = make(root, "conditions")
      function show(index) {
        view.replaceChildren()
        d.pairs[index].forEach((trial, n) => {
          const parts = trial.split(" ")
          const row = grid(parts.length + 1, view)
          make(row, "label", "Essai " + (n + 1))
          parts.forEach((symbol, j) => button(row, symbol, el => {
            selected(el, el.getAttribute("aria-pressed") !== "true")
            emit("marquer_changement", [index + 1, n + 1, j + 1].join("_"))
          }, "Essai " + (n + 1) + ", signe " + (j + 1)))
        })
      }
      show(0)
      if (d.pairs.length > 1) optionRow(["⭐ Étoile", "🌙 Lune"], i => {
        emit("choisir_paire", i + 1)
        show(i)
        say("Regarde les deux lignes de cette paire.")
      }, 0)
    }

    function badges() {
      instruction("Autre exemple. Touche le point d’interrogation pour indiquer pareil ou changé.")
      const row = grid(3)
      ;[["☀️", "☀️"], ["🛶", "🛶"], ["💨", "💨💨"]].forEach(([first, second], i) => {
        const group = make(row, "condition")
        make(group, "card", first)
        make(group, "card", second)
        let pick = 0
        button(group, "?", b => {
          pick = (pick + 1) % 3
          b.textContent = ["?", "=", "≠"][pick]
          emit("badge_condition", [i + 1, pick].join("_"))
          say(["À vérifier", "Pareil", "Changé"][pick])
        }, ["Comparer le soleil", "Comparer le bateau", "Comparer le vent"][i])
      })
    }

    function hypothesis(all) {
      instruction(all ? "Autre exemple. Le vent fait-il bouger tous les objets ? Souffle sur chacun." :
        "Autre exemple. Le vent peut-il déplacer le caillou ? Donne ton idée puis essaie.")
      const row = grid(all ? 2 : 1)
      const scene = (all ? ["🍂", "🪨"] : ["🪨"]).map(icon => make(row, "scene", icon))
      if (!all) optionRow(["Je pense que oui", "Je pense que non"], i => emit("mon_idee", i))
      const actions = grid(scene.length)
      scene.forEach((el, i) => {
        const icon = el.textContent
        button(actions, "💨 Souffler", () => {
          const moves = icon === "🍂"
          el.textContent = "💨 " + icon + (moves ? " →" : " ⏹")
          emit("essayer_vent", i + 1)
          say(moves ? "La feuille avance." : "Le caillou reste en place.")
        }, "Souffler sur " + (icon === "🍂" ? "la feuille" : "le caillou"))
      })
      if (!all) optionRow(["Je garde", "Je change"], i => {
        emit("revision_idee", i)
        say("Observe aussi ce qui se passe dans ton exercice.")
      })
    }

    function taste() {
      instruction("Autre exemple. Comment connaître le goût de Lila ? Comment savoir ce qui tient debout ?")
      const panel = stage("🟣    🟧")
      optionRow(["👂 Écouter", "🧪 Tester"], i => {
        emit("distinguer_gout", i + 1)
        panel.textContent = i === 0 ? "🤍 🟣" : "🟣 ↘   🟧 ⏹"
        say(i === 0 ? "Lila dit qu’elle aime le rond violet." : "Le rond roule et le carré reste en place.")
      })
    }

    function hearts() {
      instruction("Touche un visage puis une carte. Deux personnes peuvent aimer la même chose.")
      const people = grid(2)
      let active = 0
      const faces = ["👧🏽", "👦🏿"]
      const buttons = faces.map((face, i) => button(people, face + " ♡", () => {
        active = i
        buttons.forEach((el, j) => selected(el, i === j))
        emit("choisir_personne", i + 1)
      }, "Personne " + (i + 1)))
      selected(buttons[0], true)
      const cards = grid(2)
      d.cards.forEach((card, j) => button(cards, card, () => {
        buttons[active].textContent = faces[active] + " ♥ " + card
        emit("attribuer_gout", [active + 1, j + 1].join("_"))
        say(named(card, j))
      }, named(card, j)))
    }

    function wind() {
      instruction("Autre exemple. Touche une carte pour l’attacher. Teste plusieurs attaches avec le vent.")
      const fixed = [false, false, false]
      const row = grid(3)
      const cards = ["🎴", "🃏", "🎴"]
      const buttons = cards.map((card, i) => button(row, card, b => {
        fixed[i] = !fixed[i]
        b.textContent = card + (fixed[i] ? " 📎" : "")
        selected(b, fixed[i])
        emit("attacher_carte", (i + 1) + "_" + Number(fixed[i]))
        say(fixed[i] ? "Carte attachée." : "Carte libre.")
      }, "Attacher ou libérer la carte " + (i + 1)))
      button(root, "💨 Souffler", () => {
        buttons.forEach((b, i) => { b.textContent = fixed[i] ? cards[i] + " 📎" : "↗" })
        emit("tester_attaches", fixed.map(Number).join(""))
        say("Quelles cartes sont restées ? Essaie autrement.")
      })
    }

    function place() {
      instruction("Autre exemple. Place le pot près de la main, hors du chemin. Essaie plusieurs places.")
      const mat = grid(2)
      const tiles = ["🌿", "🛤️", "✋", "🛤️"]
      let pick = null
      const cells = tiles.map((icon, i) => button(mat, icon, () => {
        pick = i
        cells.forEach((el, j) => {
          selected(el, i === j)
          el.textContent = tiles[j] + (j === i ? " 🪴" : "")
        })
        emit("placer_pot", i + 1)
        show.textContent = "✋ ?  ·  🚂 ?"
      }, "Poser le pot en " + (i < 2 ? "haut " : "bas ") + side(i % 2).toLowerCase()))
      const show = stage("✋ ?  ·  🚂 ?")
      button(root, "▶ Vérifier", () => {
        if (pick == null) return say("Choisis une place pour le pot.")
        const near = pick >= 2
        const free = pick % 2 === 0
        show.textContent = "✋ " + (near ? "✓" : "✕") + "  ·  🚂 " + (free ? "✓" : "✕")
        emit("verifier_place", pick + 1)
        say((near ? "La main atteint le pot. " : "Le pot est trop loin. ") + (free ? "Le train passe." : "Le passage est bloqué."))
      })
    }

    switch (tool.name) {
      case "afficher_cadre_comparaison": d.objects ? details() : dimensions(false); break
      case "permuter_vues": swap(); break
      case "basculer_camera_vue_entiere": d.widths ? dimensions(true) : align(true); break
      case "afficher_butee_alignement": align(false); break
      case "trier_par_famille": sortCards(); break
      case "surligner_critere_commun": compareCards(); break
      case "comparer_deux_regles": record(["Règle 1", "Règle 2"], "Pour chaque carte, touche les cases pour indiquer oui ou non. Cherche une seule règle qui marche."); break
      case "montrer_fente_regle_unique": machine(); break
      case "encadrer_fait_visible": picture(); break
      case "rejouer_film_3_temps": story(true); break
      case "separer_photo_et_bulles": story(false); break
      case "rappeler_objet_unique":
      case "surligner_zone_encore_cachee": boxes(); break
      case "comparer_vue_utile_vs_inutile": peek(); break
      case "tracer_ligne_de_vue": sight(false); break
      case "comparer_positions_temoins": sight(true); break
      case "verrouiller_drapeau_prevision": prediction(); break
      case "surligner_point_arret": road(); break
      case "surligner_badges_differences": conditions(); break
      case "afficher_badges_conditions": badges(); break
      case "afficher_cadre_portee": hypothesis(true); break
      case "reviser_hypothese": hypothesis(false); break
      case "separer_gout_et_essai": taste(); break
      case "valider_deux_gouts": hearts(); break
      case "tester_contrainte_1": wind(); break
      case "tester_contrainte_2": place(); break
      case "surligner_indice_decision": record(d.tests, "Pose une idée. Après l’essai, touche chaque case pour noter oui ou non.", true); break
      case "surligner_but_1_et_2":
      case "noter_mes_essais": record(d.tests, "Fais les essais de l’exercice. Touche les cases pour noter oui ou non."); break
    }
  }
})()
