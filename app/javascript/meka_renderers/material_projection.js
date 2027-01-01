// Pure SVG projections shared by Node previews and the browser.
export const boxKey = '<div class="box-key"><span>↑ En haut</span><span>↓ En bas</span></div>'

// The normalized bounds refer to a 750 × 1050 catalogue page.
export function mathSheet(engine, { view, bbox }) {
  if (engine.collection) return engine.sheet()
  const [, , w, h] = bbox
  const width = w * 750, height = h * 1050
  const content = engine.sheet(width, height)
  const boxes = (content.includes("↑") && content.includes("↓")) || view.tool === "two_frames"
  return `<svg class="sheet" role="img" viewBox="0 0 ${width} ${height}">${content}</svg>` +
    (boxes ? boxKey : "")
}

export function readingTiles(data, atlas, engine, svg) {
  const studio = { "READ-CI-6-RENDERING": engine.draw, "READ-CI-7-RENDERING": engine.paint }[data.bank]
  return data.tiles.map(tile => svg(studio(tile, atlas)))
}
