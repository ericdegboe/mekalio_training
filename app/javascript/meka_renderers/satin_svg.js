import { svgSignature } from "meka_renderers/svg_signature"

export function mountSatinArtwork(root, replacements, signal, active = () => true) {
  if (!replacements || !Object.keys(replacements).length || !globalThis.crypto?.subtle) return

  const inspected = new WeakMap()
  const images = new Map()
  const encoder = new TextEncoder()
  const namespace = "http://www.w3.org/2000/svg"
  const variants = {
    rouge: "sepia(.3) saturate(1.6) hue-rotate(322deg)",
    bleu: "sepia(.5) saturate(1.6) hue-rotate(166deg)",
    vert: "sepia(.6) saturate(1.5) hue-rotate(48deg)",
    jaune: "sepia(.65) saturate(1.7)",
    "toile-verte": "hue-rotate(-105deg) saturate(1.8)",
    "toile-rouge": "hue-rotate(135deg) saturate(2.8)",
    "bille-bleue": "saturate(2)",
    "bille-jaune": "sepia(1) saturate(2.25)",
    "bille-verte": "saturate(2) hue-rotate(-92deg)",
    "cauri-rouge": "brightness(.53) sepia(1) hue-rotate(-44deg) saturate(2.9)",
    "cauri-bleu": "sepia(1) saturate(3) hue-rotate(168deg) brightness(.88)"
  }
  const reusable = Object.values(replacements).flatMap(artwork =>
    artwork.placements.filter(placement => placement.board && placement.selector))

  function preload(url) {
    if (!images.has(url)) {
      const picture = new Image()
      picture.src = url
      images.set(url, picture.decode().then(() => true, () => false))
    }
    return images.get(url)
  }

  function replaceDrawing(node, url, box, placement, concealed) {
    const doc = root.ownerDocument
    const image = doc.createElementNS(namespace, "image")
    image.setAttribute("href", url)
    image.setAttribute("aria-hidden", "true")
    image.style.pointerEvents = "none"
    const picture = placement.crop ? doc.createElementNS(namespace, "svg") : image
    for (const key of ["x", "y", "width", "height"]) picture.setAttribute(key, box[key])
    picture.setAttribute("preserveAspectRatio",
      placement.stretch ? "none" : placement.crop ? "xMidYMax meet" : "xMidYMid meet")
    if (variants[placement.tint]) image.style.filter = variants[placement.tint]
    if (Number.isFinite(placement.rotate)) {
      picture.setAttribute("transform", "rotate(" + placement.rotate + " " + (box.x + box.width / 2) + " " + (box.y + box.height / 2) + ")")
    }
    if (placement.crop) {
      picture.style.pointerEvents = "none"
      picture.setAttribute("viewBox", placement.crop.join(" "))
      picture.setAttribute("overflow", "hidden")
      image.setAttribute("width", "1")
      image.setAttribute("height", "1")
      image.setAttribute("preserveAspectRatio", "none")
      picture.append(image)
    }
    if (!["g", "svg"].includes(node.localName)) {
      if (node.hasAttribute("transform")) picture.setAttribute("transform", node.getAttribute("transform"))
      node.style.opacity = "0"
      for (const sibling of concealed) sibling.style.opacity = "0"
      node.after(picture)
      node.dataset.satinArtwork = "true"
      return
    }
    const children = [...node.children]
    const foreground = children.filter((child, index) =>
      placement.keep_children?.includes(index) || index >= placement.keep_from ||
      (placement.keep_matching && child.matches(placement.keep_matching)) ||
      (placement.keep_labels && child.localName === "text"))
    if (placement.label_inks) {
      for (const child of foreground) {
        const ink = placement.label_inks[children.indexOf(child)]
        if (!ink) continue

        const labels = child.localName === "text" ? [child] : child.querySelectorAll("text")
        for (const label of labels) label.style.fill = ink
      }
    }
    for (const child of children) {
      if (foreground.includes(child)) continue
      if (!["title", "desc"].includes(child.localName)) child.style.opacity = "0"
    }
    node.append(picture, ...foreground)
    node.dataset.satinArtwork = "true"
  }

  async function apply(svg) {
    if (!svg.isConnected || !active() || signal?.aborted || !svg.checkVisibility({ opacityProperty: true, visibilityProperty: true })) return
    const source = svgSignature(svg)
    const digest = await crypto.subtle.digest("SHA-256", encoder.encode(source))
    const id = Array.from(new Uint8Array(digest), n => n.toString(16).padStart(2, "0")).join("")
    const artwork = replacements[id]

    const targets = []
    function add(node, placement) {
      if (!node || targets.some(target => target.node === node)) return

      const outline = placement.box_from && node.querySelector(placement.box_from)
      const box = placement.box ? new DOMRect(...placement.box) : (outline || node).getBBox()
      if (!box.width || !box.height) return

      const concealed = (placement.hide_siblings || []).map(index => node.parentElement.children[index]).filter(Boolean)
      if (placement.hide_next && node.nextElementSibling?.matches(placement.hide_next)) concealed.push(node.nextElementSibling)
      targets.push({ node, url: placement.url, box, placement, concealed })
    }

    if (artwork?.preview && !svg.querySelector("text")) {
      targets.push({ node: svg, url: artwork.preview, box: svg.viewBox.baseVal, placement: {} })
    } else {
      const figures = [...svg.querySelectorAll("[data-figure]")]
      for (const placement of artwork?.placements || []) {
        const node = placement.path
          ? placement.path.reduce((parent, index) => parent?.children[index], svg)
          : figures.find(candidate => candidate.dataset.figure === placement.figure &&
              !targets.some(target => target.node === candidate))
        add(node, placement)
      }
      for (const placement of reusable) {
        if (!svg.matches(placement.board)) continue

        if (placement.selector === ":scope") {
          if (!targets.length) add(svg, placement)
        } else {
          for (const node of svg.querySelectorAll(placement.selector)) add(node, placement)
        }
      }
    }
    if (!targets.length || targets.some(({ box }) => !box.width || !box.height)) return
    const available = await Promise.all(targets.map(({ url }) => preload(url)))
    if (signal?.aborted || !active() || !svg.isConnected || source !== svgSignature(svg)) return

    targets.forEach(({ node, url, box, placement, concealed }, index) => {
      if (available[index]) replaceDrawing(node, url, box, placement, concealed)
    })
  }

  function scan() {
    if (!active()) return []
    const work = []
    for (const svg of root.querySelectorAll("svg")) {
      if (inspected.has(svg) || !svg.getClientRects().length) continue

      const parent = svg.parentElement?.closest("svg")
      const parentWork = inspected.get(parent) || Promise.resolve()
      const task = parentWork.then(() => apply(svg))
      inspected.set(svg, task)
      work.push(task)
    }
    return work
  }

  const refresh = () => Promise.allSettled(scan())
  const initial = refresh()
  const observer = new MutationObserver(refresh)
  observer.observe(root, { childList: true, subtree: true, attributes: true, attributeFilter: ["hidden"] })
  const visibility = new IntersectionObserver(refresh)
  visibility.observe(root.host || root)
  signal?.addEventListener("abort", () => {
    observer.disconnect()
    visibility.disconnect()
  }, { once: true })
  return initial
}
