const installPupilGestures = require("./eleve_gestures.cjs")
const installDrawingDetails = require("./eleve_drawing.cjs")
const { chromium } = require("./local_playwright.cjs")
const { readFileSync } = require("node:fs")
const { join } = require("node:path")

const input = JSON.parse(readFileSync(0, "utf8"))
const origin = "http://localhost"
const render = join(__dirname, "../app/javascript/meka_renderers")
const source = name => readFileSync(join(render, name), "utf8").replace(/^import .*\n/m, "").replace("export function", "function")

// Navigation has its own timeout, but a stalled renderer can also stop
// responding during evaluate(), image decoding or shutdown. Bound the
// lifetime of this single-use process so Rails can display its fallback.
const deadline = setTimeout(() => {
  process.stderr.write("Délai de rendu de la planche dépassé")
  process.exit(1)
}, 20000)
deadline.unref()

async function main() {
  const browser = await chromium.launch({ channel: "chrome", timeout: 8000, args: ["--disable-background-networking"] })
  try {
    // This isolated page receives verified local sources only. It cannot reach the network.
    const page = await browser.newPage({ viewport: { width: 1120, height: 900 }, colorScheme: input.theme, bypassCSP: true })
    await page.route("**/*", route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname === "/planche") return route.fulfill({ contentType: "text/html; charset=utf-8", body: input.document })

      const file = input.files[url.pathname]
      return file ? route.fulfill({ path: file, contentType: "image/png" }) : route.abort()
    })
    await page.goto(origin + "/planche?theme=" + input.theme + "#" + input.route, { timeout: 8000 })
    await page.waitForFunction(({ route, subject, display_code, course }) => {
      const main = [...document.querySelectorAll("main")].findLast(node => node.checkVisibility())
      if (!main || decodeURIComponent(location.hash.slice(1)) !== route) return false
      if (course) return Boolean(main.querySelector("h1, h2"))
      const edition = route.match(/\/variants\/[1-6]\/([1-3])$/)
      if (edition && main.querySelector("select#edition, select#version")?.selectedIndex !== Number(edition[1])) return false
      return subject === "MATH" ? main.querySelector("[data-exercise]")?.dataset.exercise === display_code
        : main.querySelector("[data-case]")?.dataset.case === route
    }, { route: input.route, subject: input.subject, display_code: input.display_code, course: input.course }, { timeout: 5000 })
    await page.evaluate(() => {
      window.pupilMain = () => [...document.querySelectorAll("main")].findLast(node => node.checkVisibility())
      const gestures = /^(move|next|undo|reset|restart|clear|pour|trade|trace|erase|fold|unfold|align|drag|slide|give|add|start|measure|place|step|mark|tap|action)$/i
      const forbidden = /\b(corrigé|solution|réponse|valider|confirmer|aide|bilan|démonstration)\b/i
      // Integer positions saved by earlier studies use the original list.
      const legacyLabels = /^(?:verser|transvaser|remplir|poser|ajouter|retirer|déplacer|tracer|plier|déplier|pivoter|tourner|regrouper|échanger|former|partager|avancer|reculer|décomposer|superposer|recommencer|annuler|effacer|montrer la pesée|passer à la représentation)(?:\s|$)/i
      window.pupilLegacyMoves = () => [...pupilMain().querySelectorAll("button")].filter(button => {
        const label = button.textContent.trim()
        const action = button.dataset.act || button.dataset.do || button.dataset.action || ""
        return !button.disabled && button.checkVisibility() && label.length <= 100 &&
          !forbidden.test(label) && !/check|reveal|solution|correct|answer|feedback|grade|confirm|hint|demo|submit/i.test(action) &&
          legacyLabels.test(label) && (gestures.test(action) || !action)
      }).slice(0, 14)
    })
    await page.evaluate(installPupilGestures)
    await page.evaluate(installDrawingDetails)
    if (input.course && input.constructed) {
      await page.evaluate(() => pupilConstruction()?.click())
    }
    const observedMoves = []
    for (const position of input.moves) {
      const clicked = await page.evaluate(index => replayPupilMove(index), position)
      if (!clicked) throw new Error("Geste indisponible")
      observedMoves.push(clicked)
    }
    if (Object.keys(input.artwork).length) {
      await page.addScriptTag({ content: [source("svg_signature.js"), source("satin_svg.js"), "window.decoratePupil = mountSatinArtwork"].join("\n") })
      await page.evaluate(artwork => decoratePupil(pupilMain(), artwork, undefined), input.artwork)
    }
    const result = await page.evaluate(async lastGesture => {
      const root = pupilMain()
      const selector = "svg.cp-figure, svg.e-drawing, svg.ci-stage, svg.ci-upper-object, svg.cm2-art, svg.cp-board, svg.m-board"
      let figures = [...root.querySelectorAll(selector)].filter(svg => svg.checkVisibility() &&
        !svg.parentElement?.closest("svg") && !svg.closest("button,[hidden],nav,aside,dialog"))
      if (figures.length === 0) {
        figures = [...root.querySelectorAll("svg[viewBox]")].filter(svg => {
          const box = svg.getBoundingClientRect()
          return svg.checkVisibility() && box.width >= 90 && box.height >= 35 &&
            !svg.parentElement?.closest("svg") && !svg.closest("button,nav,aside,dialog,[hidden]")
        })
      }
      const imageUrls = new Set()
      const pictureSizes = new Map()
      const available = pupilMoves(lastGesture)
      // This reader puts the compass dimensions next to the SVG, in HTML.
      // They change as the child chooses another base. Keep just the three
      // public lengths, never the surrounding reader or its answer fields.
      let compass
      if (/^#M-CM2-G14\/(tasks|variants)\//.test(location.hash)) {
        const facts = [...root.querySelectorAll('[data-facts="figure"] .geo-fact')]
        const labels = ["Distance AB", "Rayon depuis A", "Rayon depuis B"]
        const values = facts.map(node => node.querySelector("b")?.textContent)
        if (facts.length === 3 && facts.every((node, i) => node.querySelector("span")?.textContent === labels[i] &&
            /^\d{1,2} cm$/.test(values[i]))) compass = labels.map((label, i) => label + " " + values[i]).join(" · ")
      }
      const drawings = figures.slice(0, 12).map(svg => {
        const practice = /\/(tasks|variants)\//.test(location.hash)
        if (practice) pupilDrawingDetails(svg)
        // Adjust the detached presentation only, after the original signature
        // has been matched. Retain all measuring ticks and numerical labels.
        const instructions = practice ? svg.querySelectorAll("text") : []
        for (const text of instructions) {
          const value = text.textContent
          const instruction = value
            .replace(/^Touche une graduation(?: sur cette partie agrandie)?\. /, "")
            .replace(/^Touche un intervalle pour le voir en plus grand\./, "Choisis un intervalle à agrandir.")
            .replace(/^Touche une carte pour étudier son nombre\.$/, "Choisis une carte pour étudier son nombre.")
            .replace(/^Touche un trait pour poser ton repère\.$/, "Utilise les boutons sous la droite pour placer ton repère.")
            .replace(/^Touche chaque case jaune pour placer un zéro\.$/, "Utilise les boutons pour placer les zéros dans les cases jaunes.")
            .replace("Touche la dernière part à colorier", "Choisis la dernière part à colorier")
            .replace(/^Coche les cases\.$/, "Repère les cases libres.")
          if (value !== instruction) text.textContent = instruction
        }
        if (svg.querySelector('[data-segment="AB"]')) {
          const ruler = svg.querySelector('rect[fill="var(--e-warm)"]')
          const unit = [...svg.querySelectorAll("text")].find(node => node.textContent.trim() === "cm")
          if (unit && ruler && ruler.width.baseVal.value > ruler.height.baseVal.value) {
            unit.setAttribute("x", ruler.x.baseVal.value + ruler.width.baseVal.value / 2)
            unit.setAttribute("y", ruler.y.baseVal.value + ruler.height.baseVal.value + 15)
          }
        }
        for (const bottle of svg.querySelectorAll('g[data-vessel="bouteille"][data-satin-artwork]')) {
          const water = bottle.querySelector('[fill="url(#cp-eau)"]')
          if (water) water.style.opacity = bottle.dataset.water === "true" ? "0.34" : "0"
          const badge = bottle.querySelector('rect[fill="#fff7ce"]')
          if (badge) {
            badge.setAttribute("fill", "#fffaf1")
            badge.setAttribute("stroke", "#b9a784")
          }
        }
        for (const fill of svg.querySelectorAll('g[data-fill][data-satin-artwork] > rect:is([fill="#d96b82"],[fill="#93d8f6"])')) {
          // Keep the true level and the thin meniscus legible over the 3D vessel.
          fill.style.opacity = "0.48"
        }
        const copy = svg.cloneNode(true)
        const original = [svg, ...svg.querySelectorAll("*")]
        const clones = [copy, ...copy.querySelectorAll("*")]
        const paint = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin",
          "stroke-opacity", "opacity", "font-size", "font-weight", "font-family", "text-anchor",
          "dominant-baseline", "stop-color", "stop-opacity", "paint-order"]
        for (const [index, node] of original.entries()) {
          if (!(node instanceof SVGElement)) continue
          const style = getComputedStyle(node)
          if (index > 0 && !node.closest("defs,symbol,clipPath,mask,pattern") &&
              (style.display === "none" || style.visibility === "hidden" || Number(style.opacity) === 0)) {
            clones[index].remove()
            continue
          }
          for (const name of paint) {
            let value = style.getPropertyValue(name)
            if (value.includes("url(")) {
              const match = value.match(/#([\w.-]+)["']?\)$/)
              if (!match) continue
              value = "url(#" + match[1] + ")"
            }
            if (value) clones[index].style.setProperty(name, value)
          }
        }
        copy.removeAttribute("width")
        copy.removeAttribute("height")
        // Size small objects for the largest place they occupy, even when
        // one PNG is reused in several panels. Keep a margin for zoom.
        for (const image of svg.querySelectorAll('image[href^="/visuels/"]')) {
          const url = image.getAttribute("href")
          const { width, height } = image.getBoundingClientRect()
          const size = Math.ceil(3 * Math.max(width, height))
          pictureSizes.set(url, Math.max(pictureSizes.get(url) || 210, size))
        }
        for (const image of copy.querySelectorAll('image[href^="/visuels/"]')) imageUrls.add(image.getAttribute("href"))
        if (!copy.hasAttribute("viewBox")) {
          const b = svg.getBBox()
          copy.setAttribute("viewBox", [b.x, b.y, b.width, b.height].join(" "))
        }
        // In the CM2 reader the right side is reserved for HTML controls.
        // In the detached drawing those controls are outside the image.
        // Keep a stable frame throughout construction, including long arcs.
        if (svg.matches("svg.e-drawing") && svg.querySelector(":scope > g[data-figure]:only-child")) {
          const box = svg.viewBox.baseVal
          const ink = svg.getBBox()
          if (box.width === 840 && box.height === 242 && ink.x + ink.width <= 460) {
            copy.setAttribute("viewBox", "0 0 464 242")
          }
        }
        const bounds = svg.getBoundingClientRect()
        if (!bounds.width || !bounds.height) return { svg: new XMLSerializer().serializeToString(copy), labels: [] }
        const labels = original.filter(node => node.localName === "text" &&
          !node.closest("defs,symbol,clipPath,mask,pattern,foreignObject") &&
          node.checkVisibility({ opacityProperty: true, visibilityProperty: true })).flatMap(node => {
          const box = node.getBoundingClientRect()
          const x = Math.round((box.left + box.width / 2 - bounds.left) / bounds.width * 1000)
          const y = Math.round((box.top + box.height / 2 - bounds.top) / bounds.height * 1000)
          if (!box.width || !box.height || x < 0 || x > 1000 || y < 0 || y > 1000) return []

          return [[x, y, node.textContent.trim()]]
        })
        return { svg: new XMLSerializer().serializeToString(copy), labels, compass, plates: svg.querySelectorAll("g[data-plate]").length,
          layout: svg.getAttribute("data-art"), view: svg.getAttribute("data-view"), label: svg.getAttribute("aria-label") }
      })
      const images = await Promise.all([...imageUrls].map(async url => {
        const picture = new Image()
        picture.src = url
        await picture.decode()
        const limit = Math.min(520, pictureSizes.get(url) || 520)
        const scale = Math.min(1, limit / Math.max(picture.naturalWidth, picture.naturalHeight))
        const canvas = document.createElement("canvas")
        canvas.width = Math.max(1, Math.round(picture.naturalWidth * scale))
        canvas.height = Math.max(1, Math.round(picture.naturalHeight * scale))
        canvas.getContext("2d").drawImage(picture, 0, 0, canvas.width, canvas.height)
        return [url, { width: canvas.width, height: canvas.height, png: canvas.toDataURL("image/png") }]
      }))
      return { drawings, images: Object.fromEntries(images),
        moves: available.map(({ button, label, unavailable }) => button.disabled || unavailable ? null : label),
        controls: available.map(({ group, short, inputs, button, current, pressed, selected }) => ({ group, short, inputs, current, pressed, selected,
          history: ["undo", "restart"].includes(button.dataset.act) ? button.dataset.act :
            ({ back22: "undo", clear22: "restart", back23: "undo", clear23: "restart" })[button.dataset.action] })),
        construction: pupilConstruction()?.textContent.trim() }
    }, observedMoves.at(-1))
    process.stdout.write(JSON.stringify({ ...result, observed_moves: observedMoves }))
  } finally {
    await browser.close()
  }
}

main().catch(error => { process.stderr.write(error.message); process.exitCode = 1 })
