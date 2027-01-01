export function displayReadingChoices(tiles, drawings, signal) {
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
