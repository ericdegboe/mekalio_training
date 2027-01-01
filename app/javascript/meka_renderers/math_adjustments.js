import { allowDrag, inside } from "meka_renderers/material_drag"
import { postGesture } from "meka_renderers/board_gesture"

function mountBar(bar) {
  const strokes = Array.from(bar.querySelectorAll("button.math-stroke"))
  if (!strokes.length) return

  const strokeAt = e => strokes.find(b => inside(b, e))
  const row = Array.from(bar.parentElement.querySelectorAll(".math-bar")).indexOf(bar)
  for (const stroke of strokes) {
    allowDrag(stroke, () => {
      let destination
      return {
        preview(e) {
          destination?.classList.remove("is-moving")
          destination = strokeAt(e)
          destination?.classList.add("is-moving")
        },
        clear() { destination?.classList.remove("is-moving") },
        drop(e) {
          const target = strokeAt(e)
          if (!target || target === stroke || target.ariaPressed === "true") return
          if (stroke.ariaPressed !== "true") return target.form.requestSubmit()
          const index = strokes.indexOf(target)
          postGesture(stroke.form, updated =>
            updated.querySelectorAll(".math-bar")[row]?.querySelectorAll("button.math-stroke")[index])
        }
      }
    }, "horizontal")
  }
}

function mountClock(dial) {
  const needle = dial.querySelector("[data-dial-marker]")
  if (!needle || !dial.querySelector("button")) return

  const numbers = Array.from(dial.querySelectorAll(".dial-number"))
  const closest = e => {
    if (!inside(dial, e)) return
    const { x, y, width, height } = dial.getBoundingClientRect()
    const dx = e.clientX - x - width / 2
    const dy = e.clientY - y - height / 2
    if (Math.hypot(dx, dy) < width / 8) return
    return (12 + Math.round(Math.atan2(dx, -dy) * 6 / Math.PI)) % 12
  }
  allowDrag(dial, e => {
    // Let a tap on a number continue to reach its own form.
    const transform = needle.getAttribute("transform")
    return {
      preview(point) {
        const hour = closest(point)
        if (hour === undefined) return
        needle.setAttribute("transform", "rotate(" + hour * 30 + " 150 150)")
        needle.style.display = "inline"
      },
      clear() {
        needle.setAttribute("transform", transform)
        needle.style.removeProperty("display")
      },
      drop(point) {
        const hour = closest(point)
        if (hour !== undefined) numbers[(hour + 11) % 12].querySelector("button")?.form.requestSubmit()
      },
      handle: e.target.closest("button") || dial
    }
  })
}

// Pull a bundle apart or bring loose sticks together. The number of
// sticks available and the resulting exchange are determined by Rails.
function pullMaterial(button) {
  allowDrag(button, () => {
    const part = button.querySelector("img, .math-stick, .adaptive-loose, .math-strip")
    if (!part) return null
    let shift = 0
    return {
      preview(_event, dx) {
        shift = Math.max(-48, Math.min(48, dx))
        part.style.translate = shift + "px"
      },
      clear() { part.style.removeProperty("translate") },
      drop() { if (Math.abs(shift) >= 30) button.form.requestSubmit() }
    }
  }, "horizontal")
}

function alignRows(desk) {
  const align = desk.querySelector("button.align-ribbons")
  if (!align) return
  const bands = Array.from(desk.querySelectorAll(".math-band-set"))
  for (const band of bands) {
    allowDrag(band, () => ({
      preview(_event, _dx, dy) { band.style.translate = "0 " + dy + "px" },
      clear() { band.style.removeProperty("translate") },
      drop(e) { if (bands.some(el => el !== band && inside(el, e))) align.form.requestSubmit() }
    }))
  }
}

export function mountMathAdjustments(board) {
  board.querySelectorAll(".math-bar").forEach(mountBar)
  board.querySelectorAll(".math-dial").forEach(mountClock)
  board.querySelectorAll("button.math-sticks, button.stick-target, .math-strips:not(.can-align) button.math-band-set").forEach(pullMaterial)
  board.querySelectorAll(".math-strips.can-align").forEach(alignRows)
}
