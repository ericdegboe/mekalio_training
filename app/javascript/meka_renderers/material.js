import { boxKey, mathSheet, readingTiles } from "meka_renderers/material_projection"
import { pageStyles, panelFont } from "meka_renderers/material_styles"
import { usePupilCollectionOptions, usePupilResponseForm } from "meka_renderers/material_answers"
import { displayReadingChoices } from "meka_renderers/reading_choices"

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
