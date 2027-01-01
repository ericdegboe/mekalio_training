// Standalone DOM adapter for an exercise. No Rails, Stimulus, grading state
// or transcript is required. Each board owns its gestures, SVG IDs and CSS.
const loaders = {
  MATH: () => Promise.all([import("meka_renderers/generated/math"), import("meka_renderers/generated/math_style")]),
  CT: () => Promise.all([import("meka_renderers/generated/thinking"), import("meka_renderers/generated/thinking_style")]),
  READ: () => Promise.all([import("meka_renderers/generated/reading"), import("meka_renderers/reading_svg")])
}

async function mountSatinArtwork(root, replacements, signal) {
  if (!replacements || !Object.keys(replacements).length) return
  const { mountSatinArtwork: enhance } = await import("meka_renderers/satin_svg")
  if (!signal?.aborted) return enhance(root, replacements, signal)
}

const paperStyle = `
  :host { display: block; container-type: inline-size; text-align: center; }
  .manuscript { color-scheme: light; background: #fff; padding: 10px; border-radius: 10px;
    font: 16px/1.5 -apple-system, BlinkMacSystemFont, "Segoe UI", Arial, sans-serif;
    letter-spacing: normal; color: var(--ink); overflow-wrap: anywhere; }
  .manuscript [hidden] { display: none !important; }
  .manuscript .board { margin: 8px 0 0; }
  .manuscript .sheet { width: 100%; height: auto; box-shadow: none; }
  .manuscript .guide { font: 550 14px/1.4 system-ui, sans-serif; margin: 0 0 8px; color: var(--ink); }
  .manuscript .board-buttons { margin-top: 8px; }
  .material-toolbar { display: flex; justify-content: center; align-items: center; gap: 6px; margin-bottom: 9px; flex-wrap: wrap; }
  .material-switch { display: inline-flex; gap: 3px; padding: 3px; border-radius: 9px;
    background: var(--bg-surface, #f1f4f6); border: 1px solid var(--border-default, #d2dfe0); }
  .material-switch button { min-height: 34px; padding: 6px 14px; white-space: nowrap; border-radius: 6px; border: 0; background: transparent;
    font: 600 13px/1.3 system-ui, sans-serif; color: var(--text-primary, #16393a); cursor: pointer; }
  .material-switch button[aria-pressed=true] { color: white; background: #11695a; }
  .material-switch button[aria-pressed=false]:hover, .material-toolbar .sheet-zoom:hover { background: #dceee5; color: #133e39; }
  .material-switch button[aria-pressed=true]:hover { background: #0c5347; }
  .material-toolbar button:focus-visible { outline: 3px solid var(--accent-soft, #115e54); outline-offset: 2px; }
  .material-toolbar .sheet-zoom { display: none; min-height: 36px; padding: 5px; border: 0; background: transparent;
    color: var(--text-secondary, #31495e); font: 550 13px/1.3 system-ui, sans-serif; text-decoration: underline;
    text-underline-offset: 3px; cursor: zoom-in; }
  .material-toolbar .sheet-zoom[aria-pressed=true] { cursor: zoom-out; }
  .paper-window { overflow-x: auto; overscroll-behavior-inline: contain; }
  .paper-window:focus-visible { outline: 2px solid var(--sea); outline-offset: 2px; }
  @container (max-width: 560px) {
    .material-toolbar .sheet-zoom:not([hidden]) { display: block; }
    .paper-window.enlarged .sheet { min-width: min(155%, 638px); }
  }
  .box-key { display: flex; flex-wrap: wrap; justify-content: center; gap: 9px 22px;
    font-size: 14px; font-weight: 600; margin-top: 4px; }
  @container (max-width: 340px) {
    .manuscript { padding: 6px; }
    .material-switch button { padding-inline: 9px; }
  }
`

// The admin font variable crosses the shadow boundary, its CSS selectors do not.
function panelFont(canvas) {
  if (canvas.closest(".pupil-space")) {
    return `
      :host button, :host input, :host label, :host p, :host h2, :host h3 { font-family: Nunito, system-ui, sans-serif; }
      :host .material-switch { background: #f3f3f3; border-color: #dedede; }
      :host .material-switch button[aria-pressed=true], :host .material-switch button[aria-pressed=true]:hover {
        background: #171717; color: #fff;
      }
      :host .material-switch button[aria-pressed=false]:hover, :host .material-toolbar .sheet-zoom:hover { background: #ececec; }
      :host .collection-stage { --ci-green: var(--soft); --ci-gold: var(--soft); background: var(--paper); }
      :host .collection-stage .story-row, :host .collection-stage .bag-row { border-color: var(--line); }
      :host .collection-stage .pupil-reference-card { cursor: default; }
      :host .collection-stage .calc-rim.is-plate { display: none; }
      /* Keep actual baskets, including the empty side of a comparison. */
      :host .pupil-loose-items .calc-vessel:has(.calc-items:not(.is-empty)) .calc-rim { display: none; }
      /* The arrow and the nearest object can be only 40/310 of the plot apart. */
      :host [data-tool=look_around] .g-plot .g-sensor {
        min-width: 0; min-height: 0; width: min(12.8%, 48px); height: min(12.8%, 48px);
      }
      /* Both pots use the same measuring cup, even with different counts. */
      :host .v24 .m-board[data-tool=tap_cups] .m-cup-track {
        display: grid; grid-template-columns: repeat(var(--count), minmax(0, 64px)); justify-content: start;
      }
      :host .v24 .m-board[data-tool=tap_cups][data-revealed=false] .m-cup-track { gap: 4px; }
      @container (max-width: 430px) {
        :host .v24 .m-board .m-cup-row { grid-template-columns: minmax(0, 1fr) 22px minmax(0, 2.5fr); gap: 4px; }
        :host .v24 .m-cup-row .water-pot, :host .v24 .m-cup-row .water-arrow { width: 100%; }
        :host .v24 .m-cup-row .jar-column { min-width: 0; font-size: 13px; }
      }
      @container (max-width: 310px) {
        :host .v24 .m-board .m-cup-row { grid-template-columns: 1fr; justify-items: center; }
        :host .v24 .m-cup-row .jar-column { display: flex; align-items: center; gap: 5px; }
        :host .v24 .m-cup-row .water-pot { width: 70px; }
        :host .v24 .m-cup-row .water-arrow { width: 24px; margin: 6px auto; transform: rotate(90deg); }
        :host .v24 .m-board .m-cup-track { width: 100%; }
        :host .v24 .m-board[data-tool=tap_cups][data-revealed=false] .m-cup-track { display: flex; justify-content: center; }
        :host .v24 .m-board .m-cup-track .m-cup { flex: 0 0 min(64px, calc((100% - 12px) / 4)); }
      }
      @container (max-width: 320px) {
        :host .v24 .m-board .m-week-circle { aspect-ratio: .9; }
        :host .v24 .m-board .m-week-circle .m-day { font-size: clamp(11px, 4.2cqi, 14px); }
        :host .v24 .m-board .m-week-circle .vignette { width: 38px; height: 38px; }
      }
      /* Keep the first ten together, with the loose units alongside or below. */
      :host .v24 .calc-stage .calc-items.calc-packed { flex-wrap: wrap; justify-content: center; }
      :host .v24 .calc-stage[data-kind=mental_more] .calc-pair:has(.calc-packed) {
        grid-template-columns: minmax(0, 1.65fr) auto minmax(0, 1fr);
      }
      :host .v24 .calc-stage[data-kind=mental_more] .calc-packed { --piece: clamp(18px, 6.5cqi, 32px); }
      :host .v24 .calc-stage .calc-packed:has([data-calc-action=strike]) {
        --piece: 44px;
      }
      :host .v24 .calc-packed:has([data-calc-action=strike]) .calc-loose {
        grid-template-columns: repeat(5, var(--piece));
      }
      :host .collection-stage .op-sign, :host .collection-stage .choice-card[aria-pressed=true] .choice-title {
        background: var(--action); color: var(--on-action);
      }
      :host .collection-stage :is(.move-toggle, .restart-move, .move-pieces button) { min-height: 44px; min-width: 44px; }
    `
  }
  return canvas.closest(".admin-space") ? "\n:host * { font-family: var(--font-ui) !important; }" : ""
}

function pageStyles(css) {
  // A card can be much narrower than its viewport, especially in a split view.
  const catalogue = css.replaceAll(":root", ".manuscript")
    .replaceAll("@media(max-width:", "@container (max-width:")
    .replace(/(\d)vw\b/g, "$1cqw")
  // Keep the original button states in the board without allowing its global
  // hover rule to recolor the controls on a dark host.
  return `@layer catalogue { ${catalogue} }\n${paperStyle}`
}

const boxKey = '<div class="box-key"><span>↑ En haut</span><span>↓ En bas</span></div>'

// The normalized bounds refer to a 750 × 1050 catalogue page.
export function mathSheet(engine, { view, bbox }) {
  if (engine.collection) return engine.sheet()
  const [, , w, h] = bbox
  const width = w * 750, height = h * 1050
  const content = engine.sheet(width, height)
  const boxes = (content.includes("↑") && content.includes("↓")) || view.tool === "two_frames"
  return `<svg class="sheet" role="img" viewBox="0 0 ${width} ${height}">${content}</svg>` +
    (boxes ? boxKey : "")
}

export function readingTiles(data, atlas, engine, svg) {
  const studio = { "READ-CI-6-RENDERING": engine.draw, "READ-CI-7-RENDERING": engine.paint }[data.bank]
  return data.tiles.map(tile => svg(studio(tile, atlas)))
}

function displayReadingChoices(tiles, drawings, signal) {
  // One broken image must not single out an answer by its drawing style.
  let restored = false
  const showSource = () => {
    if (restored || signal?.aborted) return
    restored = true
    tiles.forEach((host, index) => {
      delete host.dataset.direction
      host.innerHTML = drawings[index]
    })
  }
  const sources = new Set()
  tiles.forEach((host, index) => {
    if (restored) return
    const picture = host.querySelector(".reading-satin")
    if (picture?.localName === "svg") {
      watchReadingLayers(picture, sources, signal, showSource)
    } else {
      displayReadingImage(host, picture, drawings[index], signal, showSource)
    }
  })
}

function watchReadingLayers(picture, sources, signal, showSource) {
  for (const part of picture.querySelectorAll("image")) {
    const url = part.getAttribute("href")
    if (!url) return showSource()
    part.addEventListener("error", showSource, { signal, once: true })
    // An error may predate the reader module. Check each resource once,
    // reusing the browser's original image wherever SVG decoding is available.
    if (sources.has(url)) continue
    sources.add(url)
    if (typeof part.decode === "function") {
      part.decode().catch(showSource)
    } else {
      const check = new Image()
      check.onerror = showSource
      check.src = url
    }
  }
}

function displayReadingImage(host, picture, drawing, signal, showSource) {
  if (!picture || (picture.complete && !picture.naturalWidth)) {
    showSource()
    return
  }
  picture.addEventListener("error", showSource, { once: true, signal })

  if (host.dataset.direction && !host.querySelector(".reading-direction")) {
    // In lève/pose the original arrow is the final primitive of the drawing.
    // Keep it at its original coordinates alongside the satin vignette.
    const template = host.ownerDocument.createElement("template")
    template.innerHTML = drawing
    const overlay = template.content.firstElementChild
    const arrow = overlay.lastElementChild
    if (arrow?.localName !== "polygon") {
      showSource()
      return
    }
    overlay.replaceChildren(arrow)
    overlay.classList.add("reading-direction")
    host.append(overlay)
  }
}

function mathBoard(root, data, factory) {
  const { view, autonomy, bbox } = data
  const doc = root.ownerDocument
  const page = root.querySelector(".manuscript")
  const pupil = doc.createElement("div")
  pupil.className = "pupil"
  const engine = factory(data, pupil)
  const guide = doc.createElement("p")
  guide.className = "guide"
  guide.textContent = autonomy.tools[view.tool]
  pupil.append(guide)
  pupil.insertAdjacentHTML("beforeend", engine.board())
  if (view.tool === "two_frames") pupil.insertAdjacentHTML("beforeend", boxKey)
  page.append(pupil)
  if (!bbox) return

  const paper = doc.createElement("div")
  const viewport = doc.createElement("div")
  viewport.className = "paper-window"
  viewport.id = "sheet-view"
  viewport.innerHTML = mathSheet(engine, data)
  viewport.firstElementChild.setAttribute("aria-label", view.support.title)
  paper.append(viewport)
  const key = viewport.querySelector(".box-key")
  if (key) paper.append(key)
  page.append(paper)

  const toolbar = doc.createElement("div")
  toolbar.className = "material-toolbar"
  const modes = doc.createElement("div")
  modes.className = "material-switch"
  modes.setAttribute("role", "group")
  modes.setAttribute("aria-label", "Présentation du support")
  modes.innerHTML = '<button type="button">Feuille</button><button type="button">Manipuler</button>'
  const [sheetButton, boardButton] = modes.children
  const zoom = doc.createElement("button")
  zoom.type = "button"
  zoom.className = "sheet-zoom"
  zoom.textContent = "Agrandir"
  zoom.setAttribute("aria-controls", viewport.id)
  zoom.setAttribute("aria-pressed", "false")
  zoom.addEventListener("click", () => {
    const enlarged = viewport.classList.toggle("enlarged")
    zoom.textContent = enlarged ? "Réduire" : "Agrandir"
    zoom.setAttribute("aria-pressed", String(enlarged))
    if (enlarged) viewport.tabIndex = 0
    else viewport.removeAttribute("tabindex")
    viewport.scrollLeft = 0
  })
  toolbar.append(modes, zoom)
  function select(sheet) {
    paper.hidden = !sheet
    pupil.hidden = sheet
    zoom.hidden = !sheet
    sheetButton.setAttribute("aria-pressed", String(sheet))
    boardButton.setAttribute("aria-pressed", String(!sheet))
    root.host.dataset.mode = sheet ? "sheet" : "board"
  }
  sheetButton.addEventListener("click", () => select(true))
  boardButton.addEventListener("click", () => select(false))
  page.before(toolbar)
  // Some paper sheets contain only a measurement table. Start with the
  // actual tools there. Use the simultaneous before/after drawing for counts.
  select(["gather", "add_to", "take", "link", "follow", "path", "compare_sides",
    "parts", "fill_sum", "mental_path", "unit_track", "jump_track"].includes(view.tool))
}

function usePupilResponseForm(page, view, form) {
  for (const node of page.querySelectorAll(".scene, .prompt")) {
    if ([view.scene, view.prompt].includes(node.textContent.trim())) node.hidden = true
  }

  const responses = page.querySelector(".responses")
  if (!responses) return

  const choices = Array.from(form.querySelectorAll('input[type="radio"][data-field][data-option]'))
  for (const entry of responses.querySelectorAll('.entry[data-type="choix"]')) {
    const field = view.fields[Number(entry.dataset.field)]
    if (!field) continue

    for (const key of entry.querySelectorAll('button[data-do="key"]')) {
      const artwork = key.querySelector(".key-symbol svg")
      if (!artwork) continue

      const option = field.options[Number(key.dataset.key)]
      const input = choices.find(choice => choice.dataset.field === field.id && choice.dataset.option === option)
      if (!input) continue

      artwork.classList.add("pupil-native-answer-art")
      artwork.setAttribute("aria-hidden", "true")
      input.after(artwork)
    }
  }
  responses.hidden = true
}

function usePupilCollectionOptions(frame, field, form) {
  const cards = Array.from(frame.querySelectorAll("button[data-collection-choice]"))
  if (!cards.length) return

  const choices = Array.from(form.querySelectorAll('input[type="radio"][data-field][data-option]'))
  const placements = cards.map(card => ({
    artwork: card.querySelector(":scope > svg.items"),
    input: choices.find(choice => choice.dataset.field === field.id &&
      choice.dataset.option === field.options[Number(card.dataset.collectionChoice)])
  }))
  const grid = cards[0].closest(".choices-grid")
  const heading = grid?.previousElementSibling
  if (heading?.matches(".zone-label")) {
    if (heading.previousElementSibling?.matches(".divider")) heading.previousElementSibling.remove()
    heading.remove()
  }

  if (grid && placements.every(({ artwork, input }) => artwork && input)) {
    for (const { artwork, input } of placements) {
      const label = input.closest("label")
      label.classList.add("pupil-option-illustrated")
      artwork.classList.add("pupil-collection-answer-art")
      label.append(artwork)
    }
    grid.remove()
  } else {
    // The numbers and illustrated baskets remain visible as evidence.
    for (const card of cards) {
      const reference = card.ownerDocument.createElement("div")
      reference.className = `${card.className} pupil-reference-card`
      reference.append(...card.childNodes)
      card.replaceWith(reference)
    }
    frame.querySelector(".mp-order")?.remove()
  }
}

// Public preview only. A host may provide response buttons outside the
// shadow tree. The choices and the manipulation never read a correction.
async function collectionMaterial(canvas, data, engine, css, choices, answers, signal, onBoardRendered) {
  const root = canvas.shadowRoot || canvas.attachShadow({ mode: "open" })
  const style = canvas.ownerDocument.createElement("style")
  style.textContent = ":host{display:block;--sea:var(--accent-soft,#0b675c);--cool:#dfefe7}" + css + panelFont(canvas)
  const frame = canvas.ownerDocument.createElement("div")
  frame.className = "v24"
  const { autonomy, view, courseCard } = data
  const card = courseCard || engine.collectionCard(view, autonomy)
  frame.innerHTML = engine.collectionStage(card, autonomy, { static: !!courseCard, lesson: data.role === "visual" })
  // On a narrow card, shrink both drawings in a pair by the same factor.
  // Otherwise two large pieces can occupy as much space as four small ones.
  for (const row of frame.querySelectorAll(".story-row, .choices-grid")) {
    const pictures = [...row.querySelectorAll("svg.items")]
    if (!pictures.length) continue
    const widest = Math.max(...pictures.map(svg => svg.viewBox.baseVal.width))
    for (const svg of pictures) svg.style.maxWidth = (100 * svg.viewBox.baseVal.width / widest) + "%"
  }
  canvas.dataset.mode = "collection"
  root.replaceChildren(style, frame)
  const form = canvas.closest(".pupil-exercise")?.querySelector("[data-grading-form]")
  if (form && view) {
    if (["mental_less", "mental_more", "gap_left", "gap_right", "via_ten"].includes(card.kind)) {
      frame.classList.add("pupil-loose-items")
    }
    usePupilCollectionOptions(frame, view.fields[0], form)
  }

  const order = []
  const change = (field, value) => {
    if (autonomy.support_layout.matching) engine.matchingSetAnswer(frame, field, value)
    canvas.dispatchEvent(new CustomEvent("meka:choice", { bubbles: true, detail: { field, value } }))
  }
  const pick = index => {
    const field = view.fields[0]
    if (field.type === "ordre") {
      const at = order.indexOf(index)
      if (at < 0) order.push(index)
      else order.splice(at, 1)
      choices.forEach((button, i) => button.setAttribute("aria-pressed", String(order.includes(i))))
      change(field.id, order.map(i => field.options[i]))
      return
    }
    engine.selectCollection(frame, index)
    choices.forEach((button, i) => button.setAttribute("aria-pressed", String(i === index)))
    change(field.id, field.options[index])
  }
  if (!courseCard) {
    frame.addEventListener("click", event => engine.collectionAction(event, autonomy, pick), { signal })
    for (const input of answers) {
      input.addEventListener("input", () => {
        input.value = input.value.replace(/[^0-9]/g, "").slice(0, 2)
        change(input.dataset.responseField, input.value)
      }, { signal })
    }
    choices.forEach((button, i) => {
      button.setAttribute("aria-pressed", "false")
      button.addEventListener("click", () => pick(i), { signal })
    })
  }
  signal?.addEventListener("abort", () => {
    root.replaceChildren()
    delete canvas.dataset.mode
  }, { once: true })
  onBoardRendered?.()
  await Promise.all([
    mountSatinArtwork(root, data.satin, signal),
    form && view && mountSatinArtwork(form, data.satin, signal)
  ])
}

export async function renderMaterial(data, { canvas, tiles, atlas, choices = [], answers = [], signal, onBoardRendered }) {
  if (data.subject === "READ" && data.paths) {
    const { readingPaths } = await import("meka_renderers/reading_svg")
    if (signal?.aborted) return
    if (tiles.length !== data.paths.length) throw new Error("Nombre de tracés incorrect")
    const drawings = readingPaths(data)
    tiles.forEach((host, i) => { host.innerHTML = drawings[i] })
    return
  }
  const [engine, assets] = await loaders[data.subject]()
  if (signal?.aborted) return
  if (data.subject === "READ") {
    if (tiles.length !== data.tiles.length) throw new Error("Nombre de vignettes incorrect")
    const drawings = readingTiles(data, atlas, engine, assets.readingSvg)
    displayReadingChoices(tiles, drawings, signal)
    return
  }
  if (data.subject === "MATH" && data.autonomy.support_layout.illustrations) {
    return collectionMaterial(canvas, data, engine, assets.collectionStyles, choices, answers, signal, onBoardRendered)
  }
  const root = canvas.shadowRoot || canvas.attachShadow({ mode: "open" })
  const style = canvas.ownerDocument.createElement("style")
  if (data.subject === "CT" && (engine.CiStory.kind(data.support) || engine.CiWave.kind(data.support))) {
    const renderer = engine.CiWave.kind(data.support) ? engine.CiWave : engine.CiStory
    // The reader, the preview and the admin share one SVG and one set of public controls.
    // Only an ephemeral, ungraded selection lives in this shadow root.
    style.textContent = ":host{display:block;width:100%}" + engine.storyCSS + panelFont(canvas)
    const card = canvas.ownerDocument.createElement("div")
    card.className = "ci-material"
    card.innerHTML = data.task ? renderer.card({ ...data.task, support: data.support }) : engine.shownBoard(data.support)
    card.addEventListener("click", event => {
      const selected = event.target.closest("button[data-act='option']")
      if (!selected) return
      const pressed = selected.getAttribute("aria-pressed") !== "true"
      const field = selected.closest("fieldset")
      if (data.task.fields.find(f => f.id === field.dataset.field)?.type === "selection_multiple") {
        if (!pressed || field.querySelectorAll('[aria-pressed="true"]').length < 2) selected.setAttribute("aria-pressed", String(pressed))
      } else {
        field.querySelectorAll("button").forEach(button => button.setAttribute("aria-pressed", String(button === selected && pressed)))
      }
    }, { signal })
    root.replaceChildren(style, card)
    signal?.addEventListener("abort", () => root.replaceChildren(), { once: true })
    onBoardRendered?.()
    return mountSatinArtwork(root, data.satin, signal)
  }
  style.textContent = pageStyles(assets.default) + panelFont(canvas)
  const page = canvas.ownerDocument.createElement("div")
  page.className = "manuscript v24"
  root.replaceChildren(style, page)
  let form
  if (data.subject === "CT") page.innerHTML = engine.shownBoard(data.support)
  else if (data.autonomy.support_layout.illustrated_ci) {
    const math = engine.mathEngine(data, page)
    page.innerHTML = data.guided ? math.board() : math.task()
    canvas.dataset.mode = "board"
    form = canvas.closest(".pupil-exercise")?.querySelector("[data-grading-form]")
    if (form) usePupilResponseForm(page, data.view, form)
  } else mathBoard(root, data, engine.mathEngine)
  signal?.addEventListener("abort", () => root.replaceChildren(), { once: true })
  onBoardRendered?.()
  await Promise.all([mountSatinArtwork(root, data.satin, signal), form && mountSatinArtwork(form, data.satin, signal)])
}

export function mountMaterial(element, signal, onBoardRendered) {
  const target = name => `[data-exercise-material-target="${name}"]`
  const material = JSON.parse(element.querySelector(target("input")).textContent)
  const atlas = material.bank && element.ownerDocument.getElementById(`meka-atlas-${material.bank}`)
  const task = element.closest(".collection-task")

  return renderMaterial(material, {
    canvas: element.querySelector(target("canvas")),
    tiles: [...element.querySelectorAll(target("tile"))],
    choices: task?.querySelectorAll("[data-choice]") || [],
    answers: task?.querySelectorAll("[data-response-field]") || [],
    atlas: atlas && JSON.parse(atlas.textContent),
    signal,
    onBoardRendered
  })
}
