/* M15. Une aide fait manipuler la dizaine. Elle ne valide jamais le calcul principal. */
(() => {
  window.CIExtras ||= {}
  window.CIExtras.passage = (container, item, onDone, speak, attemptNumber) => {
    const { a, b } = item.scene
    const gap = 10 - a
    const remaining = b - gap
    const gestures = []
    let done = false
    const record = (action, value) => {
      if (gestures.length < 45) gestures.push({ action, value })
    }
    const append = (parent, cls, text, tag = "div") => {
      const el = document.createElement(tag)
      el.className = cls
      if (text != null) el.textContent = text
      parent.append(el)
      return el
    }
    const btn = (parent, cls, label, click) => {
      const el = append(parent, cls, label, "button")
      el.type = "button"
      el.addEventListener("click", () => { if (!el.disabled && !done) click(el) })
      return el
    }
    const root = append(container, "pass-root")
    const guide = btn(root, "pass-guide", "", () => speak(guide.textContent))
    const body = append(root, "pass-body")
    function say(message, read = true) {
      guide.textContent = message
      if (read) speak(message)
    }
    function finish() {
      btn(body, "ci-btn pass-next", "Reprendre le calcul  →", () => {
        done = true
        gestures.push({ action: "retour", value: attemptNumber })
        onDone(gestures)
      })
    }
    function keyboard() {
      say("Essayons de faire 10. Combien faut-il ajouter à " + a + " ?")
      const equation = append(body, "pass-gap")
      append(equation, "", a + " + ", "span")
      const result = append(equation, "pass-answer", "", "output")
      result.setAttribute("aria-label", "Ma réponse")
      append(equation, "", " = 10", "span")
      const pad = append(body, "pass-pad")
      function type(digit) {
        if (result.textContent.length === 2) return
        record("chiffre", digit)
        result.textContent += digit
        erase.disabled = check.disabled = false
      }
      for (let i = 1; i <= 9; i++) btn(pad, "ci-choice", i, () => type(i))
      const erase = btn(pad, "ci-choice", "⌫", () => {
        record("effacer", result.textContent)
        result.textContent = result.textContent.slice(0, -1)
        erase.disabled = check.disabled = !result.textContent
      })
      erase.setAttribute("aria-label", "Effacer le dernier chiffre")
      btn(pad, "ci-choice", "0", () => type(0))
      const check = btn(pad, "ci-btn", "✓ Valider", () => {
        const input = result.textContent
        record("complément", input)
        if (Number(input) === gap) board("filled")
        else board("move")
      })
      check.disabled = erase.disabled = true
      pad.addEventListener("keydown", event => {
        if (event.metaKey || event.ctrlKey || event.altKey) return
        if (/^[0-9]$/.test(event.key)) type(event.key)
        else if (event.key === "Backspace") erase.click()
        else return
        event.preventDefault()
        event.stopPropagation()
      })
    }
    function board(mode) {
      body.replaceChildren()
      const panel = append(body, "pass-panel")
      const formula = append(panel, "pass-bridge")
      const box = append(panel, "pass-box")
      box.setAttribute("role", "img")
      const cells = Array.from({ length: 10 }, () => append(box, "pass-cell"))
      const loose = append(panel, "pass-loose")
      const sum = append(body, "pass-sum", "", "output")
      let moved = mode === "move" ? 0 : gap
      let counted = 0
      function renderBox() {
        formula.textContent = a + " + " + (moved || "?") + " = " + (moved ? a + moved : 10)
        box.setAttribute("aria-label", (a + moved) + " mangues dans la boîte de dix")
        cells.forEach((cell, j) => {
          cell.innerHTML = j < a + moved ? mango(j >= a) : ""
        })
      }
      function take(el, position) {
        record("déplacer", position)
        el.remove()
        moved++
        renderBox()
        if (moved < gap) return
        if (attemptNumber >= 3) board("count")
        else board("filled")
      }
      function count(el, position) {
        counted++
        const current = 10 + counted
        record("compter", { position, nombre: current })
        el.disabled = true
        el.classList.add("pass-counted")
        el.textContent = current
        el.setAttribute("aria-label", String(current))
        sum.textContent = "10 + " + counted + " = " + current
        if (counted === remaining) {
          say("On a compté ensemble jusqu’à " + current + ".")
          finish()
        } else speak(String(current))
      }
      renderBox()
      for (let j = 0; j < b - moved; j++) {
        const active = mode !== "filled"
        const el = active ? btn(loose, "pass-fruit", "", target => mode === "move" ? take(target, j) : count(target, j)) :
          append(loose, "pass-still")
        el.innerHTML = mango(true)
        if (active) el.setAttribute("aria-label", (mode === "move" ? "Placer" : "Compter") + " la mangue " + (j + 1))
      }
      if (mode === "move") {
        say("Touche les mangues du bas pour remplir les cases vides.")
      } else if (mode === "count") {
        say("On part de 10. Touche une à une les mangues du bas pour continuer à compter.")
        sum.textContent = "10 + 0 = 10"
      } else {
        say("La boîte contient 10 mangues. Il reste " + remaining + " à ajouter. Combien y en a-t-il en tout ?")
        sum.textContent = "10 + " + remaining + " = ?"
        finish()
      }
    }
    record("aide", attemptNumber)
    if (attemptNumber <= 2) keyboard()
    else board(attemptNumber === 3 ? "move" : "count")
  }
})()
