// Installed inside the isolated catalogue page. Only the names, ranges and
// positions of public drawing controls cross the boundary to the pupil view.
module.exports = function installPupilGestures() {
  const forbidden = /vérifi|corrig|solution|réponse|valid|confirm|indice|rappel|aide|bilan|démonstration|je ne sais pas|j’hésite/i
  const forbiddenAction = /verify|check|reveal|solution|correct|answer|feedback|grade|confirm|hint|demo|submit|recall|pause|select|pick|option|hesitate|bank|word/i
  const gestures = /^(move|next|undo|reset|restart|clear|pour|trade|trace|erase|fold|unfold|align|drag|slide|give|add|start|measure|place|step|mark|tap|action)$/i
  const safeLabels = /^(?:verser|transvaser|remplir|poser|ajouter|retirer|déplacer|tracer|plier|déplier|pivoter|tourner|regrouper|échanger|former|partager|avancer|reculer|décomposer|superposer|recommencer|annuler|effacer|montrer la pesée|passer à la représentation|comparer les longueurs|ranger les bandes|piquer en [ab]|relier)(?:\s|$)/i

  function allowed(button) {
    const label = button.textContent.trim() || button.getAttribute("aria-label") || ""
    const { act, do: command, action, token } = button.dataset
    return button.checkVisibility({ visibilityProperty: true }) && label.length <= 100 &&
      !button.matches("[data-field],[data-key],[data-value],[data-option],:is(form) [type=submit]") &&
      !forbidden.test([label, button.getAttribute("aria-label"), button.title].join(" ")) &&
      ![act, command, action, token].some(value => value && forbiddenAction.test(value))
  }

  function range(max, make) {
    if (!Number.isInteger(max) || max < 0 || max > 32) return []
    return Array.from({ length: max + 1 }, (_, index) => make(index))
  }

  // Preserve the ordering of saved p2 positions. New actions are appended,
  // even when they appear before existing controls in the sealed reader.
  function original(button) {
    const label = button.textContent.trim() || button.getAttribute("aria-label") || ""
    const action = button.dataset.act || button.dataset.do || button.dataset.action || ""
    const token = button.dataset.token || ""
    if (token === "ruler25" && button.dataset.geo === "ruler" && !button.disabled) {
      const limit = Number(button.dataset.nx)
      return range(limit, index => {
        const offset = (index + 0.5) / (limit + 1)
        return { button, label: "Marquer la graduation " + index, group: "Graduation", short: String(index),
          point: button.dataset.ny === "1" ? [0.5, offset] : [offset, 0.5] }
      })
    }
    if (action === "move" && /^radius:\d{1,2}$/.test(token)) {
      const short = token.split(":")[1] + " cm"
      return [{ button, label: "Ouvrir le compas à " + short, group: "Compas", short }]
    }
    if (action === "move" && /^dir25:[1-6]$/.test(token)) {
      const short = token.split(":")[1]
      return [{ button, label: "Choisir la direction " + short, group: "Direction", short }]
    }
    if (safeLabels.test(label) && (gestures.test(action) || !action) &&
        (!button.disabled || /^(?:Annuler|Recommencer|Comparer les longueurs|Ranger les bandes|Piquer|Relier)/i.test(label))) {
      return [{ button, label }]
    }
    return []
  }

  function extra(button) {
    const { act, token = "", geo, identifier, plane, count, area } = button.dataset
    if (act !== "move") return []
    const label = button.textContent.trim() || button.getAttribute("aria-label") || ""
    const one = (title = label, group, short) => [{ button, label: title, group, short }]
    if (geo === "point" && token === "grid25" && /^[A-Z](?:\/[A-Z])?$/.test(identifier)) {
      const nx = Number(button.dataset.nx), ny = Number(button.dataset.ny)
      if (![nx, ny].every(n => Number.isInteger(n) && n >= 1 && n <= 32)) return []
      return [{ button, label: identifier === "O" ? "Placer la pointe" : "Placer le point " + identifier,
        inputs: [["Colonne", nx], ["Ligne", ny]],
        coordinates: ([x, y]) => [(x + 0.5) / (nx + 1), 1 - (y + 0.5) / (ny + 1)] }]
    }
    if (/^pin[HM]:point$/.test(token) && plane) {
      const [, , , , nx, ny, kind] = plane.split(",").map(Number)
      if (kind !== 0 || !/une (?:colonne|ligne)/i.test(label)) return []
      const vertical = /une ligne/i.test(label)
      const max = vertical ? ny : nx
      if (!max) return []
      const group = (vertical ? "Ligne" : "Colonne") + " de " + token[3]
      return range(max, i => ({ button, group, short: String(i), label: group + " · " + i,
        point: vertical ? [0.5, 1 - i / max] : [i / max, 0.5] }))
    }
    if (/^bar[0-9]$/.test(area) && count && token.startsWith(area + ":")) {
      const [width, height, pad] = count.split(",").map(Number)
      if (width !== 1 || pad !== 0 || height < 1) return []
      const group = label.match(/^Hauteur pour ([^.]+)/)?.[1] || "Barre " + (Number(area.slice(3)) + 1)
      return range(height - 1, i => ({ button, group, short: String(i + 1), label: group + " · " + (i + 1) + " pas",
        point: [0.5, 1 - (i + 0.5) / height] }))
    }
    if (/^(?:anchor|fourth)$/.test(area) && count && token === area + ":0") {
      const [width, height, pad] = count.split(",").map(Number)
      if (![width, height].every(n => Number.isInteger(n) && n >= 3 && n <= 32) || ![0, 1].includes(pad)) return []
      return [{ button, label: area === "anchor" ? "Placer l’équerre" : "Placer D",
        inputs: [["Colonne", width - 1 - pad, pad], ["Ligne", height - 1 - pad, pad]],
        coordinates: ([x, y]) => [(x + 0.5) / width, 1 - (y + 0.5) / height] }]
    }
    if (/^sq25:[ABCGD]$/.test(token)) return one("Poser l’équerre " + label[0].toLowerCase() + label.slice(1), "Équerre", label)
    if (/^origin:[12]$/.test(token)) return one("Placer le zéro " + label.toLowerCase(), "Zéro", label)
    if (/^ray:\d{1,2}$/.test(token) && /^[A-Z]$/.test(label)) return one("Tracer vers " + label, "Tracer vers", label)
    if (/^lens25:[A-D]$/.test(token)) return one("Placer le guide sur " + token.at(-1), "Guide", label)
    if (/^gap25:\d$/.test(token)) return one(button.getAttribute("aria-label") || label, "Compas", label)
    if (/^round25:\d+,\d+:\d$/.test(token)) return one("Tracer le cercle")
    if (/^(?:east|north):-?1$/.test(token)) {
      const direction = { "east:-1": "à gauche", "east:1": "à droite", "north:1": "en haut", "north:-1": "en bas" }
      return one("Déplacer le fanion " + direction[token], "Fanion", label)
    }
    if (/^lid:-?1$/.test(token)) return one(token === "lid:1" ? "Fixer en bas" : "Fixer en haut")
    if (/^pen:[HM]$/.test(token)) return one("Choisir le point " + token.at(-1))
    if (/^graduation:\d+$/.test(token)) return one("Choisir le pas " + label, "Pas", label)
    if (/^comma:\d+$/.test(token)) return one(label, "Virgule après", label.replace(/^Placer la virgule après /i, ""))
    if (/^tick:\d+$/.test(token)) {
      const arrival = label.match(/^Arrivée à (.+)/)
      const mark = label.match(/(?:Marque |sur le trait )(\d+)/)
      return one(label, arrival ? "Arrivée" : mark ? "Trait" : "Pas depuis le départ",
        arrival?.[1] || mark?.[1] || token.split(":")[1])
    }
    // Only direct manipulation tokens. Never forward arbitrary catalogue
    // actions, answer fields or commands for help, grading and correction.
    if (/^(?:rule25|set25|equal25|fold25|side25:(?:lift|close|open)|pen25:[A-Z]|edge:[12]|drawn:1|flip:1|fold(?::1)?|extend|part:[0-3]|slope:(?:0|90)|guide[AB]|equal)$/.test(token)) return one()
    if (/^(?:place|tips|slide|length|angle|spin|flip|hidden|edge|pivot:[12]|cm)$/.test(token) &&
        /^(?:Placer la règle|Repérer les deux bouts|Faire glisser|Mesurer|Poser l’équerre|Faire tourner|Retourner la boîte|Voir en pointillés|Sur [OA]|Agrandir un décimètre)/i.test(label)) return one()
    if (/^[A-H]$/.test(token) && /^Point [A-H]$/.test(label)) return one(label, "Point", token)
    return []
  }

  function drafts(root, unit) {
    // Only bounded geometry settings, never the reader's blank writing
    // grids or any of its graded "key" and "field" inputs.
    const base = unit === "M-CM2-G14" ? ', input[data-write="base"][aria-label="Base en cm"]' : ""
    const candidates = root.querySelectorAll('input[data-write="land"], input[data-write="ray"]' + base)
    return [...candidates].filter(node => allowed(node) && !node.readOnly).flatMap(button => {
      if (button.dataset.write === "base") {
        return [{ button, label: "Tracer la base", inputs: [["Base en cm", 60, 1]], write: true,
          selected: Number(button.value) || undefined }]
      }
      if (button.dataset.write === "ray") {
        return [{ button, label: "Tracer le rayon", inputs: [["Angle en degrés", 180]], write: true }]
      }
      const ticks = [...root.querySelectorAll("svg.e-drawing text")].map(node => node.textContent.trim()).filter(t => /^\d+$/.test(t))
      return range(Math.max(...ticks.map(Number)), value => ({ button, group: "Graduation", short: String(value),
        label: "Placer la droite à la graduation " + value, write: true, value }))
    })
  }

  // Tools which used to be printed as instructions on a detached image.
  // Only re-use the public drawing actions for the corresponding lesson.
  // A card used as a graded answer must stay in the pupil's response form.
  function drawingTools(button, unit, root) {
    const { act, token = "", action } = button.dataset
    const label = button.textContent.trim() || button.getAttribute("aria-label") || ""
    const one = (title = label, group, short) => [{ button, label: title, group, short }]
    if (action === "move" && button.getAttribute("aria-controls") === "cp-drawing") {
      if (unit === "M-CP2-C02" && /^(Je réunis les bâtonnets seuls|J’attache 10 bâtonnets)$/.test(label)) return one()
      if (unit === "M-CP2-C03" && /^(J’ouvre un paquet|Je barre les bâtonnets du don)$/.test(label)) return one()
    }
    if (/^M-CP2-C(09|10)$/.test(unit) && /^(give|back|clear)22$/.test(action) &&
        /^(Faire un tour|Annuler|Recommencer)$/.test(label)) return one()
    if (unit === "M-CP2-G02" && action === "give23" && /^(Poser la règle|Tracer le segment)$/.test(label)) return one()
    if (unit === "M-CP2-G04" && /^(across|along)23$/.test(action) && /^(← Gauche|Droite →|Haut ↑|Bas ↓)$/.test(label)) return one()
    if (action === "give23" && ((unit === "M-CP2-M02" && label === "Tracer 1 cm") ||
        (unit === "M-CP2-M03" && label === "Verser 1 L"))) return one()
    if (/^M-CP2-(G0[24]|M0[23])$/.test(unit) && /^(back|clear)23$/.test(action) && /^(Annuler|Recommencer)$/.test(label)) return one()
    if (act !== "move" || !label) return []

    if (unit === "M-CE1-P02" && token === "portion" && label === "Faire un tour de partage") return one()
    if (unit === "M-CE2-P09" && /^group23:-?1$/.test(token)) return one()
    if (unit === "M-CE2-M08" && /^(outline|cover|row|restore)24$/.test(token)) {
      const reverse = { outline24: "Effacer le contour", cover24: "Découvrir la surface", restore24: "Retirer le coin" }
      return one(button.getAttribute("aria-pressed") === "true" ? reverse[token] : label)
    }
    if (unit === "M-CM1-M05" && /^pose:[012]$/.test(token)) return one()
    if (unit === "M-CM1-M07" && /^(extend:[01]|tape:[01]|rep:[123])$/.test(token)) {
      return one(token === "extend:0" ? "Retirer le prolongement" : label)
    }
    if (unit === "M-CM1-M08" && /^(lift|row\d):[01]$/.test(token)) return one()
    if (unit === "M-CM1-M11" && /^(minute|hour):[01]$/.test(token)) return one()
    if (unit === "M-CM2-C03" && /^(left|right)$/.test(token)) return one()
    if (unit === "M-CM2-G14") {
      if (/^foot:[012]$/.test(token)) return one("Choisir la base de " + label, "Base", label)
      if (/^circle[AB]$/.test(token)) {
        return one((button.getAttribute("aria-pressed") === "true" ? "Effacer le cercle en " : "Tracer le cercle en ") + token.at(-1))
      }
    }
    if (unit === "M-CM2-M10" && /^(across|down):[1-5]$/.test(token)) return one()
    if (/^M-CM2-M(05|12|13|16)$/.test(unit) && /^(axis:[AB]|see:[01])$/.test(token)) return one()
    if (/^M-CM2-M(11|15)$/.test(unit) && /^(walls|floor|upper):[01]$/.test(token)) {
      if (/^(Parois|Bande|Fond|Dessus)$/.test(label)) return one(label, "Faces à marquer", label)
    }
    if (unit === "M-CM2-M15" && /^see:[01]$/.test(token)) return one()

    if (unit === "M-CE1-C02" && /^(hundred|ten)$/.test(token)) return one()
    if (unit === "M-CE1-C08" && /^(give|string)$/.test(token)) return one()
    if (unit === "M-CE1-M01" && token === "metre") return one()
    if (unit === "M-CE1-M02" && token === "walk") return one()
    if (unit === "M-CE2-C03" && /^(ten:-?10|unit:-?1)$/.test(token)) return one()
    if (unit === "M-CE2-P05" && /^blocks[01]:-?1$/.test(token)) {
      const name = token[6] === "0" ? "Awa" : "Koffi"
      const remove = token.endsWith(":-1")
      return one((remove ? "Retirer" : "Ajouter") + " un bloc pour " + name, name, remove ? "− 1 bloc" : "+ 1 bloc")
    }
    if (unit === "M-CE2-N07" && /^cut:[01]$/.test(token)) return one()
    if (unit === "M-CE2-G07") {
      if (/^foldStage:[0-3]$/.test(token)) return one()
      if (/^face25:[A-F]$/.test(token) && label.length === 1) return one("Suivre la face " + label, "Face", label)
    }
    if (unit === "M-CM2-G08" && /^read\/[0-6]$/.test(token) && label.startsWith("Point du graphique, ")) {
      return one(label, "Point", label.slice("Point du graphique, ".length))
    }
    if (/^M-CM2-G1[56]$/.test(unit) && /^(spread|fold:0|spin:[0-3])$/.test(token)) return one()
    if (unit === "M-CM2-P02" && /^block[0-2]$/.test(token)) return one()
    if (/^M-CM1-C1[01]$/.test(unit) && /^(take[01]:\d{1,2}|divisions:\d{1,2})$/.test(token)) return one()
    if (unit === "M-CM2-G06") {
      if (/^pin[ABC]′:point$/.test(token)) {
        const [, , , , nx, ny, kind] = (button.dataset.plane || "").split(",").map(Number)
        if (kind !== 0 || ![nx, ny].every(n => Number.isInteger(n) && n >= 1 && n <= 32)) return []
        return [{ button, label: "Placer " + token.slice(3, 5), inputs: [["Colonne", nx], ["Ligne", ny]],
          coordinates: ([x, y]) => [x / nx, 1 - y / ny] }]
      }
      if (/^pen:[ABC]′$/.test(token)) return one("Choisir " + label, "Point à placer", label)
      if (token === "visits" && label === "Masquer les trajets") return one()
    }
    if (unit === "M-CM1-G03") {
      if (/^corner:[123]$/.test(token)) return one("Poser l’équerre en " + label.slice(-1), "Équerre", label.slice(-1))
      if (token === "join:0") return one("Reprendre le compas")
    }
    if (unit === "M-CE1-G02" && /^[AB]$/.test(token) && /^Suivre le bord [AB]$/.test(label)) return one()
    if (unit === "M-CE1-M07" && /^(short|long|fives)$/.test(token)) return one()
    if (unit === "M-CE1-G06") {
      if (/^title:\p{L}+$/u.test(token)) return one("Placer le titre " + label, "Titres", label)
      if (/^put:\d$/.test(token)) return one("Ajouter un trait pour " + label, "Un trait pour", label)
    }
    if (unit === "M-CE1-M08" && /^cash:\d{1,3}$/.test(token)) {
      return one("Ajouter " + label, "Monnaie", label)
    }
    if (unit === "M-CM1-C06" && /^shift:-?[0-4]$/.test(token)) {
      const left = button === root.querySelector('button[data-act="move"][data-token^="shift:"]')
      return one(left ? "Un rang à gauche" : "Un rang à droite")
    }
    if (unit === "M-CM1-C06" && /^zero[0-6]:1$/.test(token)) return one()
    if (unit === "M-CM1-C13") {
      if (/^edit:[01]$/.test(token)) return one(label + " carré")
      if (/^side[01]:\d{1,2}$/.test(token)) return one("Côté de " + label, "Côté", label)
    }
    if (unit === "M-CM1-M12" && /^(period|century):\d+$/.test(token)) return one()
    if (unit === "M-CM1-N03") {
      if (/^cuts:\d{1,2}$/.test(token)) return one("Découper en " + label + " parts", "Parts égales", label)
      if (/^color:\d{1,2}$/.test(token)) return one(label, "Colorier", token === "color:0" ? "Aucune part" : token.split(":")[1])
    }
    if (/^M-CM1-N0[46]$/.test(unit) && /^(band[0-2]|ticks):\d+$/.test(token)) {
      return one(unit === "M-CM1-N04" ? label.replace(/^\+ 1 part/, "Colorier une part") : label)
    }
    if (unit === "M-CM1-N05" && token === "draw:1") return one()
    if (unit === "M-CM1-N11" && /^steps[01]:\d+$/.test(token)) return one()
    if (unit === "M-CM1-N12" && /^group:\d{1,2}$/.test(token) && label === "Découper une bande") return one()
    if (/^M-CM1-N(05|11)$/.test(unit) && /^by:\d+$/.test(token)) {
      const group = unit === "M-CM1-N05" ? "Parts par groupe" : "Diviseur"
      return one(group + " " + label, group, label)
    }
    if (/^M-CM1-N0[68]$/.test(unit) && /^line:[123]$/.test(token)) return one("Comparer la ligne " + label, "Ligne", label)
    if (unit === "M-CM1-N08" && /^zoom:\d{1,2}$/.test(token)) return one(label, "Intervalle", token.split(":")[1])
    if (/^M-CM1-N0[78]$/.test(unit) && /^point:\d{1,2}$/.test(token)) return one(label, "Pas depuis le début", token.split(":")[1])
    if (unit === "M-CM2-N05") {
      if (/^card:\d$/.test(token)) return one(label, "Carte", label.slice(-1))
      if (/^(lessFive|shorter|longer|five)$/.test(token)) return one("Graines par rangée " + label, "Graines par rangée", label)
    }
    return []
  }

  // The detached image has no toolbar of its own. Project the reader's
  // current instrument as well, so a pencil choice is visible before the
  // next placement. These are drawing controls, never graded responses.
  function instrumentState(moves, root, unit, lastGesture) {
    const active = new Set([...root.querySelectorAll('button[data-act="move"][aria-pressed="true"]')]
      .map(button => button.dataset.token))
    const has = prefix => [...active].some(token => token?.startsWith(prefix))
    const pen = root.querySelector('button[data-token="grid25"]')?.dataset.identifier?.split("/")[0]
    const pin = root.querySelector('button[data-token^="pin"][data-token$=":point"]')?.dataset.token
    for (const move of moves) {
      const token = move.button.dataset.token || ""
      if (unit === "M-CM1-M08" && /^row\d:[01]$/.test(token)) {
        move.group = "Rangées à cocher"
        move.short = String(Number(token[3]) + 1)
        move.pressed = active.has(token)
      }
      if ((unit === "M-CM1-M11" && /^(minute|hour):/.test(token)) ||
          (/^M-CM2-M(11|15)$/.test(unit) && /^(walls|floor|upper):/.test(token))) {
        move.pressed = active.has(token)
      }
      if ((unit === "M-CM2-G14" && /^foot:/.test(token)) ||
          (/^M-CM2-M(05|12|13|16)$/.test(unit) && /^axis:/.test(token))) move.current = active.has(token)
      if (/^(?:on25|sq25|lens25):off$/.test(token)) {
        move.unavailable = !has(token.split(":")[0] + ":") || active.has(token)
      }
      if (/^(?:part|foldStage):0$/.test(token) && !has(token.split(":")[0] + ":")) move.unavailable = true
      if (/^(?:sq25|lens25|on25|face25|foldStage|part|pen|pen25|edit|slope|dir25|tick|corner|color|cuts|side[01]|zoom|point|card):/.test(token)) {
        move.current = active.has(token)
      }
      if (token.startsWith("pen:") && pin) move.current = pin === "pin" + token.slice(4) + ":point"
      if (token.startsWith("pen25:") && !has("pen25:")) move.current = token === "pen25:" + pen
      if (token.startsWith("edit:") && !has("edit:")) move.current = token === "edit:0"
      // These position selectors often have no aria-pressed state in the
      // reader. A second press on the same value would add an invisible
      // undo step. Never lock repeatable operations or a coordinate form.
      if (!move.inputs && move.label === lastGesture &&
          (/^(?:ruler25|tick:\d+|point:\d+|zoom:\d+|lid:-?1|bar\d:0|op:[+−]|pin[HM]:point)$/.test(token) ||
           move.button.dataset.write === "land")) move.current = true
      if (token === "grid25" && pen && move.label.includes("/")) {
        const choice = [...active].find(t => t?.startsWith("pen25:"))?.slice(6) || pen
        move.label = unit === "M-CE2-G06" ? "Placer " + (choice === "R" ? "A′" : "B′") : "Placer le point " + choice
      }
      if (/^slope:(?:0|90)$/.test(token)) {
        move.group = "Direction de mon tracé"
        move.short = move.label
        move.label = "Tracer une droite " + move.short.toLowerCase()
      }
    }
  }

  window.pupilMoves = lastGesture => {
    const root = pupilMain()
    const buttons = [...root.querySelectorAll("button")].filter(allowed)
    const previous = buttons.flatMap(original)
    const used = new Set(previous.map(move => move.button.dataset.token))
    const additions = []
    for (const button of buttons) {
      if (used.has(button.dataset.token)) continue
      const moves = extra(button)
      if (moves.length) {
        used.add(button.dataset.token)
        additions.push(...moves)
      }
    }
    const unit = location.hash.match(/^#(M-\w+-[A-Z]\d+)\/(?:tasks|variants)\//)?.[1]
    const moves = [...previous, ...additions, ...drafts(root, unit)]
    if (unit) {
      const known = new Set(moves.map(move => move.button))
      for (const button of buttons) {
        if (!known.has(button)) moves.push(...drawingTools(button, unit, root))
      }
      instrumentState(moves, root, unit, lastGesture)
      // Preserve the indices of old study records. Only offer paths once
      // the pupil has put an image point on this very grid.
      if (unit === "M-CM2-G06") {
        const placed = [...root.querySelectorAll("svg.e-drawing text")].some(t => /^[ABC]′$/.test(t.textContent))
        for (const move of moves) {
          if (move.button.dataset.token === "visits" && !placed) move.unavailable = true
        }
      }
    }
    return moves.slice(0, 64)
  }

  window.pupilConstruction = () => {
    const control = pupilMain().querySelector('.e-course button[data-act="move"][data-token="construct"]')
    if (control && allowed(control) && !control.disabled &&
        /^(?:Voir la construction|Voir la démarche|Revenir au départ)$/.test(control.textContent.trim())) return control
  }

  window.replayPupilMove = index => {
    if (Number.isInteger(index)) {
      const button = pupilLegacyMoves()[index]
      if (!button || !allowed(button)) return false
      button.click()
      return button.textContent.trim()
    }
    if (typeof index !== "string" || !/^p2:\d{1,2}(?::\d{1,3}){0,2}$/.test(index)) return false
    const [position, ...values] = index.slice(3).split(":").map(Number)
    const move = pupilMoves()[position]
    if (!move || move.unavailable || move.button.disabled) return false
    const { button, inputs = [] } = move
    if (values.length !== inputs.length || inputs.some(([, max, min = 0], i) => values[i] < min || values[i] > max)) return false
    const point = move.coordinates ? move.coordinates(values) : move.point
    if (point) {
      const { x, y, width, height } = button.getBoundingClientRect()
      button.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1,
        clientX: x + width * point[0], clientY: y + height * point[1] }))
    } else if (move.write) {
      button.value = String(move.value ?? values[0])
      button.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText" }))
    } else button.click()
    return [move.label, ...inputs.map(([name], i) => name + " " + values[i])].join(" · ")
  }
}
