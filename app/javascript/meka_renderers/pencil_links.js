import { allowDrag, carryTo, inside } from "meka_renderers/material_drag"
import { postGesture } from "meka_renderers/board_gesture"

// Dragging is a shortcut for two touches. The second endpoint is looked
// up again on the confirmed board, by its public position, never its label.
function beginLink(group, source, event) {
  const pressed = '[aria-pressed="true"]'
  const busy = group.querySelectorAll("button" + pressed).length % 2
  if (source.matches(pressed) && !busy) return null

  const line = document.createElement("span")
  line.className = "pencil-connection"
  line.ariaHidden = "true"
  line.style.left = event.clientX + "px"
  line.style.top = event.clientY + "px"
  let target

  function endpoint(e) {
    const hit = document.elementFromPoint(e.clientX, e.clientY)?.closest("[data-reading-position]")
    const button = hit?.querySelector("button[aria-pressed=false]")
    return hit && group.contains(hit) && button && button !== source ? hit : null
  }
  return {
    preview(e, dx, dy) {
      if (!line.isConnected) document.body.append(line)
      line.style.width = Math.hypot(dx, dy) + "px"
      line.style.transform = "rotate(" + Math.atan2(dy, dx) + "rad)"
      target?.classList.remove("accepts-object")
      target = endpoint(e)
      target?.classList.add("accepts-object")
    },
    clear() {
      line.remove()
      target?.classList.remove("accepts-object")
    },
    drop(e) {
      const end = endpoint(e)
      if (!end) return
      if (busy) return end.querySelector("button").form.requestSubmit()

      const index = end.dataset.readingPosition
      postGesture(source.form, updated =>
        updated.querySelector('[data-connect] [data-reading-position="' + index + '"] button[aria-pressed=false]'))
    }
  }
}

function bindPair(group) {
  for (const item of group.querySelectorAll("[data-reading-position] button")) {
    allowDrag(item, event => beginLink(group, item, event), "horizontal")
  }
}

// A move between two occupied/empty positions reuses the two separate
// eraser and pencil actions. Positions are stable within a material.
function movableMarks(board, selector, icon) {
  const buttons = Array.from(board.querySelectorAll(selector))
  const target = e => buttons.find(button => button.ariaPressed === "false" && inside(button, e))
  for (const button of buttons) {
    if (button.ariaPressed !== "true") continue
    carryTo(button, target, next => {
      const index = buttons.indexOf(next)
      postGesture(button.form, updated => updated.querySelectorAll(selector)[index])
    }, button.querySelector(icon) || button)
  }
}

export function mountLinks(board) {
  board.querySelectorAll("[data-connect]").forEach(bindPair)
  movableMarks(board, ".math-ten button.math-square", ".counter-dot")
  movableMarks(board, ".listening-counters button.material-target", ".listening-counter")
  movableMarks(board, '[data-reading-tool="counters"] button.reading-token', ".passage-number")
  movableMarks(board, ".math-water button.material-target", ".math-cup")
}
