// Reuse the CI reader's public primitives when a device has no scripting.
// No question, answer, speech binding or catalogue HTML enters this process.
import { readFileSync } from "node:fs"
import * as studio from "../app/javascript/meka_renderers/generated/reading.js"
import { readingPaths, readingSvg } from "../app/javascript/meka_renderers/reading_svg.js"
import { readingTiles } from "../app/javascript/meka_renderers/material_projection.js"

const { material, atlas } = JSON.parse(readFileSync(0, "utf8"))
const images = material.paths ? readingPaths(material) : readingTiles(material, atlas, studio, readingSvg)
process.stdout.write(JSON.stringify(images))
