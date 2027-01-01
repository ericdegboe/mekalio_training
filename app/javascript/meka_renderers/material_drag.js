// A tap remains a native click. After a drag the preview disappears and the
// caller can submit an existing control. Cancellations never submit anything.
export function allowDrag(handle, start, axis = "both") {
  handle.dataset.handMove = axis
  handle.addEventListener("dragstart", event => event.preventDefault())
  handle.addEventListener("pointerdown", event => {
    if (!event.isPrimary || event.button !== 0 || handle.closest("[aria-busy=true]")) return
    const gesture = start(event)
    if (gesture) track(gesture.handle || handle, event, gesture)
  })
}

function track(handle, origin, gesture) {
  const controller = new AbortController()
  const options = { signal: controller.signal }
  const pointer = origin.pointerId
  let active = false
  handle.setPointerCapture(pointer)
  handle.addEventListener("pointermove", move, options)
  for (const name of ["pointerup", "pointercancel", "lostpointercapture"]) {
    handle.addEventListener(name, finish, options)
  }

  function move(event) {
    if (event.pointerId !== pointer) return
    const dx = event.clientX - origin.clientX
    const dy = event.clientY - origin.clientY
    if (!active && Math.hypot(dx, dy) < 7) return

    active = true
    gesture.preview(event, dx, dy)
  }

  function finish(event) {
    if (event.pointerId !== pointer) return
    controller.abort()
    if (!active) return

    gesture.clear()
    if (event.type !== "pointerup") return
    ignoreClick(handle)
    gesture.drop(event)
  }
}

function ignoreClick(handle) {
  const suppress = event => {
    event.preventDefault()
    event.stopImmediatePropagation()
  }
  handle.addEventListener("click", suppress, { capture: true, once: true })
  setTimeout(() => handle.removeEventListener("click", suppress, true), 0)
}

export function inside(element, event) {
  const box = element.getBoundingClientRect()
  return event.clientX >= box.left && event.clientX <= box.right &&
    event.clientY >= box.top && event.clientY <= box.bottom
}

// Translate only the visible object, keeping its original slot and all
// drop zones in place. A cancelled drag leaves the page untouched.
export function carryTo(handle, targetAt, commit, icon = handle) {
  allowDrag(handle, () => {
    let target
    return {
      preview(event, dx, dy) {
        icon.style.translate = dx + "px " + dy + "px"
        icon.classList.add("is-carried")
        target?.classList.remove("accepts-object")
        target = targetAt(event)
        target?.classList.add("accepts-object")
      },
      clear() {
        icon.classList.remove("is-carried")
        icon.style.removeProperty("translate")
        target?.classList.remove("accepts-object")
      },
      drop(event) {
        const destination = targetAt(event)
        if (destination) commit(destination)
      }
    }
  })
}
