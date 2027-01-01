// Snap to a point offered by Rails. Neither grades nor answer fields are
// involved. The select is also the keyboard and no-JavaScript fallback.
function nearest(svg, event, options) {
  const at = new DOMPoint(event.clientX, event.clientY).matrixTransform(svg.getScreenCTM().inverse())
  const distance = point => Math.hypot(at.x - point.dataset.x, at.y - point.dataset.y)
  return Array.from(options).reduce((a, b) => distance(a) <= distance(b) ? a : b)
}

function mount(canvas) {
  const svg = canvas.querySelector("svg")
  const field = canvas.querySelector("select")
  const vertex = svg.querySelector(".vertex-grip")
  const caption = canvas.querySelector(".math-legend")
  const original = caption?.textContent
  const marker = document.createElementNS("http://www.w3.org/2000/svg", "circle")
  marker.setAttribute("class", "trace")
  marker.setAttribute("r", svg.viewBox.baseVal.width / 36)
  canvas.classList.add("is-touchable")

  const preview = event => {
    const option = nearest(svg, event, field.options)
    field.value = option.value
    marker.setAttribute("cx", option.dataset.x)
    marker.setAttribute("cy", option.dataset.y)
    if (vertex && caption) caption.textContent = option.dataset.label
    svg.append(marker)
  }

  svg.addEventListener("pointerdown", event => {
    if (!event.isPrimary || event.button !== 0) return
    document.dispatchEvent(new Event("notebook:work"))
    svg.setPointerCapture(event.pointerId)
    preview(event)
  })
  svg.addEventListener("pointermove", event => {
    if (svg.hasPointerCapture(event.pointerId)) preview(event)
  })
  svg.addEventListener("pointercancel", () => {
    marker.remove()
    if (vertex && caption) caption.textContent = original
  })
  svg.addEventListener("pointerup", event => {
    if (!svg.hasPointerCapture(event.pointerId)) return
    preview(event)
    field.form.requestSubmit()
  })
}

export function mountSketches() {
  document.querySelectorAll("[data-placement]:not(.is-touchable)").forEach(mount)
}
