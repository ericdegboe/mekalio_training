// Only the detached pupil picture is adjusted. The reader remains sealed.
module.exports = function installDrawingDetails() {
  window.pupilDrawingDetails = svg => {
    const unit = location.hash.slice(1).split("/")[0]
    if (unit === "M-CM1-M11") {
      // The learner answers below the duration diagram. Keep the exchange
      // row, but do not show a second, inert set of text fields.
      for (const cell of svg.querySelectorAll("g[data-clock-work] text[data-copy]")) {
        if (cell.previousElementSibling?.localName === "rect") cell.previousElementSibling.remove()
        cell.textContent = "?"
      }
    }
    if (unit === "M-CM1-N06" || unit === "M-CM1-N08" || unit === "M-CM2-P08") {
      // These are interactive diagrams. Only the reader's writing area
      // has gone away, the comparison lines and scale markers still work.
      for (const label of svg.querySelectorAll("text")) {
        if (label.textContent === "Mon brouillon") label.textContent = "Comparaison"
        if (label.textContent === "Brouillon · terrain en cm") label.textContent = "Ne mesure pas à l’écran."
      }
    }
    if (unit === "M-CE1-M05") {
      // A and B now have their values on the two real radio buttons.
      // Remove the lookalike buttons and centre the original object.
      const object = svg.querySelector("g[data-estimate]")
      const choices = svg.querySelectorAll("g[data-proposal]")
      if (object && choices.length === 2) {
        for (const choice of choices) choice.remove()
        object.setAttribute("transform", "translate(0 34) " + object.getAttribute("transform"))
      }
    }
    if (unit === "M-CM2-P02") {
      svg.setAttribute("aria-label", (svg.getAttribute("aria-label") || "").replace(/Groupe le mieux servi · [AB]\. /, ""))
    }
    if (unit === "M-CE1-M09") {
      // At the last edge the reader annotates the computed differences.
      // Keep both ruler endpoints and the full path, without those results.
      for (const text of svg.querySelectorAll("text")) {
        if (Number(text.getAttribute("x")) < 390 && /^\d+ (?:d?m|cm)$/.test(text.textContent)) text.remove()
      }
    }
    if (unit === "M-CE1-G02" && svg.querySelector('[data-square="rigide"]')) {
      // Both badges use the same local frame, even on an inclined rule.
      // The orange guide ends 3 units before the actual edge. Attach the
      // two endpoints to the square itself, regardless of the A/B order.
      for (const path of svg.querySelectorAll("path")) {
        const leader = path.getAttribute("d")?.match(/^M(-?[\d.]+) (-?[\d.]+)v-9M(-?[\d.]+) (-?[\d.]+)h-14$/)
        if (!leader) continue
        const x = Number(leader[3]) + 25, y = Number(leader[4])
        const top = y - 30
        path.setAttribute("d", `M${leader[1]} ${top - 13}V${top}M${x - 39} ${y}H${x}`)
        path.setAttribute("stroke", "var(--e-blue)")
        const outline = path.cloneNode()
        outline.setAttribute("stroke", "var(--e-pan)")
        outline.setAttribute("stroke-width", "4")
        path.before(outline)
        for (const [cx, cy] of [[leader[1], top], [x, y]]) {
          const dot = document.createElementNS(svg.namespaceURI, "circle")
          for (const [key, value] of Object.entries({ cx, cy, r: 3.4, fill: "var(--e-blue)", stroke: "var(--e-pan)" })) {
            dot.setAttribute(key, value)
          }
          path.after(dot)
        }
      }
    }
    if (unit === "M-CE2-G02") {
      const segment = svg.querySelector("path[data-axis]")
      const square = svg.querySelector('[data-instrument="equerre"]')
      if (!segment || !square) return
      const length = segment.getTotalLength()
      const a = segment.getPointAtLength(0), b = segment.getPointAtLength(length)
      const x = (b.x + a.x) / 2, y = (b.y + a.y) / 2
      const dx = (b.y - a.y) * 89 / length, dy = (a.x - b.x) * 89 / length
      const line = document.createElementNS(svg.namespaceURI, "path")
      line.setAttribute("d", `M${x - dx} ${y - dy}L${x + dx} ${y + dy}`)
      line.setAttribute("fill", "none")
      line.setAttribute("stroke", square.getAttribute("stroke"))
      line.setAttribute("stroke-width", "2.4")
      line.setAttribute("stroke-dasharray", "5 4")
      square.before(line)
    }
  }
}
