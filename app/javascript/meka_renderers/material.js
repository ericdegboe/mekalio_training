// Standalone DOM adapter for an exercise. No Rails, Stimulus, grading state
// or transcript is required. Each board owns its gestures, SVG IDs and CSS.
const loaders = {
  MATH: () => Promise.all([import("meka_renderers/generated/math"), import("meka_renderers/generated/math_style")]),
  CT: () => Promise.all([import("meka_renderers/generated/thinking"), import("meka_renderers/generated/thinking_style")]),
  READ: () => Promise.all([import("meka_renderers/generated/reading"), import("meka_renderers/reading_svg")])
}

async function mountSatinArtwork(root, replacements, signal) {
  if (!replacements) return
  const { mountSatinArtwork: enhance } = await import("meka_renderers/satin_svg")
  if (!signal?.aborted) enhance(root, replacements, signal)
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

function displayReadingTile(host, drawing, signal) {
  const picture = host.querySelector(".reading-satin")
  const showSource = () => {
    delete host.dataset.direction
    host.innerHTML = drawing
  }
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

// Public preview only. A host may provide response buttons outside the
// shadow tree. The choices and the manipulation never read a correction.
function collectionMaterial(canvas, data, engine, css, choices, answers, signal) {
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
  mountSatinArtwork(root, data.satin, signal)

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
}

export async function renderMaterial(data, { canvas, tiles, atlas, choices = [], answers = [], signal }) {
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
    tiles.forEach((host, i) => displayReadingTile(host, drawings[i], signal))
    return
  }
  if (data.subject === "MATH" && data.autonomy.support_layout.illustrations) {
    return collectionMaterial(canvas, data, engine, assets.collectionStyles, choices, answers, signal)
  }
  const root = canvas.shadowRoot || canvas.attachShadow({ mode: "open" })
  const style = canvas.ownerDocument.createElement("style")
  if (data.subject === "CT" && (engine.CiStory.kind(data.support) || engine.CiWave.kind(data.support))) {
    const renderer = engine.CiWave.kind(data.support) ? engine.CiWave : engine.CiStory
    // The reader, the preview and the admin share one SVG and one set of public controls.
    // Only an ephemeral, ungraded selection lives in this shadow root.
    style.textContent = ":host{display:block;width:100%}" + engine.storyCSS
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
    mountSatinArtwork(root, data.satin, signal)
    signal?.addEventListener("abort", () => root.replaceChildren(), { once: true })
    return
  }
  style.textContent = pageStyles(assets.default) + panelFont(canvas)
  const page = canvas.ownerDocument.createElement("div")
  page.className = "manuscript v24"
  root.replaceChildren(style, page)
  if (data.subject === "CT") page.innerHTML = engine.shownBoard(data.support)
  else if (data.autonomy.support_layout.illustrated_ci) {
    page.innerHTML = engine.mathEngine(data, page).task()
    canvas.dataset.mode = "board"
  } else mathBoard(root, data, engine.mathEngine)
  mountSatinArtwork(root, data.satin, signal)
  signal?.addEventListener("abort", () => root.replaceChildren(), { once: true })
}

export function mountMaterial(element, signal) {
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
    signal
  })
}
