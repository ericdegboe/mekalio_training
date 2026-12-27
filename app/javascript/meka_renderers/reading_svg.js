// CI D02 and T02 provide the exact outlines. Only the anonymous strokes
// reach the drawing component. No glyph name or grading data is required.
export function readingPaths({ style, paths }) {
  const letters = style.view_box === "0 0 100 112"
  const validFrame = letters ? style.baseline === 86 && style.lowercase_top === 42 : style.view_box === "0 0 120 88"
  if (!validFrame || style.fill !== "none" || (style.stroke ?? "currentColor") !== "currentColor" ||
      style.linejoin !== "round" || style.linecap !== "round" || ![3, 5].includes(style.stroke_width)) {
    throw new Error("Style de tracé non reconnu")
  }
  const guides = letters ? [style.lowercase_top, style.baseline].map(y =>
    `<line x1="3" x2="97" y1="${y}" y2="${y}" stroke="currentColor" opacity=".24" stroke-width="1.25"/>`).join("") : ""
  return paths.map(path => {
    if (typeof path !== "string" || !/^M[MLCQZ0-9., \-]+$/.test(path)) throw new Error("Tracé de carte invalide")
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${style.view_box}" aria-hidden="true">${guides}` +
      `<path d="${path}" fill="none" stroke="currentColor" stroke-width="${style.stroke_width}" stroke-linecap="round" stroke-linejoin="round"/></svg>`
  })
}

// The two studios output the same geometry format in a 240 × 200 frame.
// Translate the four primitives to SVG without recomputing their coordinates.
const tags = { round: "rect", ellipse: "ellipse", polygon: "polygon", line: "polyline" }
const coordinates = { round: ["x", "y", "width", "height", "rx"], ellipse: ["cx", "cy", "rx", "ry"] }
const color = value => value === null || /^#[\da-f]{6}$/i.test(value)

export function readingSvg(parts) {
  const shapes = parts.map(([type, fill, stroke, width, values]) => {
    if (!Object.hasOwn(tags, type) || !color(fill) || !color(stroke) || !Number.isFinite(width) ||
        !values.every(Number.isFinite) || (coordinates[type] && coordinates[type].length !== values.length)) {
      throw new Error("Tracé de lecture invalide")
    }
    const layout = coordinates[type]
      ? coordinates[type].map((name, i) => `${name}="${values[i]}"`).join(" ")
      : `points="${values.join(" ")}"`
    return `<${tags[type]} ${layout} fill="${fill || "none"}" stroke="${stroke || "none"}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round"/>`
  })
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 200" aria-hidden="true">${shapes.join("")}</svg>`
}
