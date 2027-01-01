// Rails sends only the public JSON that Stimulus receives. The same modules
// and sheet adapter run here without a browser, external packages or network.
import { readFileSync } from "node:fs"
import { mathEngine, collectionStage } from "../app/javascript/meka_renderers/generated/math.js"
import { shownBoard, CiWave, CiStory } from "../app/javascript/meka_renderers/generated/thinking.js"
import * as reading from "../app/javascript/meka_renderers/generated/reading.js"
import { mathSheet, readingTiles } from "../app/javascript/meka_renderers/material_projection.js"
import { readingSvg, readingPaths } from "../app/javascript/meka_renderers/reading_svg.js"

const { materials, atlases } = JSON.parse(readFileSync(0, "utf8"))
const output = materials.map(data => {
  switch (data.subject) {
    case "MATH": {
      if (data.courseCard) return { board: collectionStage(data.courseCard, data.autonomy, { static: true, lesson: data.role === "visual" }) }
      const engine = mathEngine(data, new EventTarget())
      if (engine.collection) return { board: engine.board(), sheet: null }
      return { board: data.autonomy.support_layout.illustrated_ci ? engine.task() : engine.board(), sheet: data.bbox && mathSheet(engine, data) }
    }
    case "CT": {
      const renderer = CiWave.kind(data.support) ? CiWave : CiStory
      return { board: data.task ? renderer.card({...data.task, support: data.support}) : shownBoard(data.support) }
    }
    case "READ": return { tiles: data.paths ? readingPaths(data) : readingTiles(data, atlases[data.bank], reading, readingSvg) }
    default: throw new Error("Matière inconnue")
  }
})
process.stdout.write(JSON.stringify(output))
