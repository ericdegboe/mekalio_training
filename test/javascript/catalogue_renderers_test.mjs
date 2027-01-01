import test from "node:test"
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { existsSync, readFileSync } from "node:fs"
import { createHash } from "node:crypto"
import { mathEngine, collectionCard, collectionStage } from "../../app/javascript/meka_renderers/generated/math.js"
import { mathSheet } from "../../app/javascript/meka_renderers/material_projection.js"
import { readingSvg } from "../../app/javascript/meka_renderers/reading_svg.js"

const admin = new URL("../../", import.meta.url)

test("CI browser modules and all six sealed catalogues pass the visual source checks", () => {
  const log = execFileSync("python3", ["-B", "script/extract_meka_renderers.py"], { cwd: admin, encoding: "utf8" })
  assert.deepEqual(log.trim().split("\n").map(line => line.split(" · ")[0]).sort(),
    ["catalogue_critique", "catalogue_lecture", "catalogue_maths", "catalogue_maths_ce2", "catalogue_maths_cm1",
      "catalogue_maths_cm2", "math.js", "math_style.js", "reading.js", "thinking.js", "thinking_style.js"])
})

const matchingCodes = ["M-CI-N01","M-CI-N05","M-CI-P01","M-CI-P05"]
const matchingScope = process.env.MEKA_MATH_SCOPE === "V2-2"
const calculationScope = process.env.MEKA_MATH_SCOPE === "V2-1"
assert.ok(!process.env.MEKA_MATH_SCOPE || matchingScope || calculationScope)

function mathUnits() {
  const base = new URL("../audit_documentaire_meka/etape_2/catalogue_maths/", admin)
  const archived = new URL("compatibility/ci_v2_4/index.html", base)
  const pin = readFileSync(new URL("vendor/meka_v2/maths_ci_v2_4.sha256",admin),"utf8")
    .match(/^([0-9a-f]{64})  index\.html$/m)[1]
  const html = [archived, new URL("index.html", base)].filter(path=>existsSync(path))
    .map(path=>readFileSync(path,"utf8")).find(text=>createHash("sha256").update(text).digest("hex")===pin)
  assert.ok(html, "Lecteur CI V2-4 scellé introuvable")
  const all = JSON.parse(html.split('id="catalogue">')[1].split("</script>")[0]).units.filter(row => row.unit.grade === "CI")
  if (matchingScope) return all.filter(row => matchingCodes.includes(row.unit.id))
  if (calculationScope) return all.filter(row => /^M-CI-C0[2-7]$/.test(row.unit.id))
  return all
}

test("a sheet and the hands-on board can be rendered repeatedly from the public view alone", () => {
  const units = mathUnits()
  let figures = 0
  for (const { cases, autonomy: { messages, tools, task_tools, support_layout } } of units) {
    for (const { id, view } of cases) {
      const input = { view, autonomy: { messages, tools, task_tools, support_layout }, bbox: [0.075, 0.12, 0.85, 0.29] }
      const before = JSON.stringify(input)
      const engine = mathEngine(input, new EventTarget())
      const board = engine.board()
      if (view.support) {
        if (engine.collection) {
          const sheet = mathSheet(engine, input)
          if (!support_layout.matching) assert.doesNotMatch(sheet, /→|↑|↓|data-collection-choice|<button|En haut|En bas/)
          assert.match(sheet, /collection-stage/)
        } else {
          assert.match(mathSheet(engine, input), /viewBox="0 0 637.5 304.5"/, id)
        }
        figures++
      }
      assert.equal(engine.board(), board, id)
      assert.equal(JSON.stringify(input), before, id)
    }
  }
  assert.equal(figures, matchingScope ? 24 : calculationScope ? 36 : 202)
})

if (!matchingScope && !calculationScope) test("the 24 illustrated stories draw the exact named quantities without access to a solution", () => {
  const { cases, series, autonomy: { messages, support_layout } } = mathUnits().find(m => m.unit.id === "M-CI-C01")
  const render = view => mathEngine({view, autonomy: { messages, support_layout }}, new EventTarget()).sheet()
  const drawings = new Map()
  const all = [...cases, ...series.flatMap(t => t.versions)]
  assert.equal(all.length, 24)
  for (const { view } of all) {
    const sheet = render(view)
    const { title, rows, squares } = view.support
    const item = support_layout.illustrations[title]
    const groups = [...sheet.matchAll(/<svg class="items" data-item="(\w+)" data-count="(\d+)"[^>]*aria-label="([^"]+)">([\s\S]*?)<\/svg>/g)]
    assert.equal(groups.length, rows)
    assert.deepEqual(groups.slice(0, 2).map(g => +g[2]), view.scene.match(/\d+/g).map(Number))
    groups.forEach(([, id, count, label, body], i) => {
      assert.equal(id, item.id)
      assert.equal(+count, squares.filter(([, y]) => y === i).length)
      assert.equal(label, count + " " + (+count === 1 ? item.singular : item.plural))
      const icons = [...body.matchAll(/<g transform="[^"]+">([\s\S]+?)<\/g>/g)].map(m => m[1])
      assert.equal(icons.length, +count)
      if (!drawings.has(id)) drawings.set(id, icons[0])
      assert.ok(icons.every(icon => icon === drawings.get(id)))
    })
    assert.doesNotMatch(sheet, /→|↑|↓|En haut|En bas|<button|<script|corrigé|correction/i)
  }
  assert.deepEqual([...drawings.keys()].sort(), ["banana", "chalk", "cowrie", "mango", "marble", "notebook", "orange", "tomato"])
  assert.equal(new Set(drawings.values()).size, 8)
  const changed = structuredClone(cases[0].view)
  changed.scene = changed.scene.replace(/\d+/, "99")
  assert.throws(() => render(changed), /Récit et dessin différents/)
  const broken = structuredClone(cases[0].view)
  broken.support.squares[0][0] = 1
  assert.throws(() => render(broken), /Rangée discontinue/)
  const escaped = structuredClone(cases[0].view)
  escaped.fields[0].options[0] = "<script>invalid()</script>"
  assert.doesNotMatch(render(escaped), /<script>/)
})

if (!matchingScope) test("V2-1 renders all 144 public calculation cases and 48 course drawings without corrections", () => {
  const release = mathUnits().filter(unit => /^M-CI-C0[2-7]$/.test(unit.unit.id))
  assert.equal(release.length, 6)
  let drawings = 0, exercises = 0
  const kinds = new Set()
  for (const { cases, series, autonomy: { messages, tools, task_tools, support_layout, course_cards } } of release) {
    const autonomy = { messages, tools, task_tools, support_layout }
    for (const { view } of [...cases, ...series.flatMap(row => row.versions)]) {
      const publicView = Object.fromEntries(["support", "fields", "scene", "tool", "prompt"].map(k => [k, view[k]]))
      const input = { view: publicView, autonomy }
      const before = JSON.stringify(input)
      const card = collectionCard(publicView, autonomy)
      const engine = mathEngine(input, new EventTarget())
      const stage = collectionStage(card, autonomy)
      if (card.kind === "via_ten") {
        const phases = [0, 1, 2].map(tenStep => collectionStage(card, autonomy, { static: true, tenStep }))
        assert.equal(new Set(phases).size, 3)
        for (const phase of phases) {
          assert.match(phase, /class="calc-sum"[^>]*aria-label="[^"]*= case à compléter"/)
          assert.doesNotMatch(phase, /class="calc-help">[^<]*[+=−]|=\s*\d/)
          assert.match(phase, /class="calc-hole">\?/)
        }
      }
      const sheet = mathSheet(engine, input)
      assert.equal(stage, engine.board())
      assert.equal(sheet, collectionStage(card, autonomy, { static: true }))
      assert.match(sheet, /collection-stage calc-stage/)
      assert.doesNotMatch(sheet, /<button|data-collection-choice/)
      assert.doesNotMatch(stage, /undefined|Infinity|\bNaN\b|En haut|En bas|jeton|correction|<script|<image|<foreignObject/i)
      assert.equal(JSON.stringify(input), before)
      assert.throws(() => collectionCard({ ...publicView, scene: view.scene.replace(/\d+/, "99") }, autonomy))
      kinds.add(card.kind)
      exercises++
    }
    for (const card of [course_cards.visual, ...course_cards.levels, ...course_cards.examples]) {
      const stage = collectionStage(card, autonomy, { static: true, lesson: card === course_cards.visual })
      assert.match(stage, /collection-stage calc-stage/)
      assert.doesNotMatch(stage, /undefined|Infinity|\bNaN\b|<button|<script|<image|<foreignObject/)
      drawings++
    }
  }
  assert.deepEqual([exercises, drawings, kinds.size], [144, 48, 18])
})

if (!matchingScope) test("V2-1 draws all object-based mini-reviews including the shared collection gesture", () => {
  const seen = []
  for (const row of mathUnits().filter(u => /^M-CI-C0[2-7]$/.test(u.unit.id))) {
    const { messages, support_layout, review_practice } = row.autonomy
    for (const [action, practice] of Object.entries(review_practice)) {
      if (!practice.card.item) continue
      for (const moved of [[], [0], [0, 1]]) {
        const board = collectionStage(practice.card, { messages, support_layout }, { practice, moved })
        assert.doesNotMatch(board, /undefined|\bNaN\b|<script|<foreignObject/i)
        assert.equal((board.match(/data-do="dot"/g) || []).length, 3)
        assert.equal((board.match(/aria-pressed="true"/g) || []).length, moved.length)
        if (action === "gather") assert.ok(board.includes(messages.tray))
      }
      seen.push([row.unit.id.slice(-3), action])
    }
  }
  assert.deepEqual(seen, [["C02", "take"], ["C04", "gather"], ["C05", "take"], ["C07", "gather"]])
})

if (!calculationScope) test("V2-2 uses the public scene, all quantities and all four baskets for the 96 matching cases", () => {
  const units = mathUnits().filter(row => matchingCodes.includes(row.unit.id))
  assert.equal(units.length, 4)
  let tasks = 0, lessons = 0, practices = 0
  const occurrences = (html, s) => html.split(s).length - 1
  for (const {cases,series,autonomy:a} of units) {
    const autonomy = {messages:a.messages, support_layout:a.support_layout}
    const views = [...cases,...series.flatMap(row => row.versions)].map(x=>x.view)
    assert.equal(views.length,24)
    for (const view of views) {
      const input = {view,autonomy}
      const engine = mathEngine(input,new EventTarget())
      const board = engine.board(), print = engine.sheet()
      assert.ok(engine.collection)
      assert.match(board,/data-matching=/)
      assert.doesNotMatch(print,/<button|aria-pressed|data-match=|data-collection-choice/)
      assert.doesNotMatch(board,/undefined|NaN|En haut|En bas|Nulle part|[{}]{2}|correction|probes/)
      const card = collectionCard(view,autonomy)
      assert.equal(board,collectionStage(card,autonomy))
      const counts = view.scene.match(/\d+/g).map(Number)
      const first = view.fields[0]
      if (view.support.type === "grille") {
        assert.equal(occurrences(board,'data-match="pair"'),counts[0]+counts[1])
        assert.equal(occurrences(board,'class="mp-hole"'),0)
        assert.equal(occurrences(board,'class="mp-object"'),counts[0]+counts[1])
        assert.doesNotMatch(board,/\bis-left\b|class="mp-node is-linked"/)
      } else if (first.id==="sign" || first.id==="useful") {
        assert.deepEqual([...board.matchAll(/data-quantity="(\d+)"/g)].map(m=>Number(m[1])),counts)
        assert.equal(occurrences(board,'class="mp-object"'),counts.reduce((a,b)=>a+b,0))
        if(first.id==="sign") {
          assert.match(board,/À gauche.*À droite/s)
          assert.match(board,/data-quantity=.*data-sign>\?.*data-quantity=/s)
        } else {
          assert.equal(occurrences(board,'data-illustration="mango"'),counts[0]+counts[1])
          assert.equal(occurrences(board,'data-illustration="orange"'),counts[2]+counts[3])
        }
      } else if (first.type==="ordre") {
        assert.equal(occurrences(board,'class="mp-on"'),counts.reduce((a,b)=>a+b,0))
        assert.deepEqual([...board.matchAll(/data-number="(\d+)"/g)].map(m=>m[1]),first.options)
      } else if (first.id==="before") {
        assert.equal(occurrences(board,'class="tick'),11)
        assert.match(board,/data-neighbour="before"[^>]*>\?.*class="tick given"><b>\d+.*data-neighbour="after"[^>]*>\?/s)
      } else {
        assert.match(board,/Avant.*(?:Gain|Don).*Après/s)
        assert.equal(occurrences(board,'class="mp-unknown"'),1)
        assert.equal(occurrences(board,'class="mp-object"'),counts[0]+counts[1])
      }
      if (["goal","known","useful"].includes(first.id)) {
        assert.match(view.scene,/Combien .* \?$/)
        assert.equal(view.prompt, {goal:"Sans calculer, que cherche-t-on dans cette histoire ?",
          known:"Sans calculer, quel nombre connaît-on déjà ?", useful:"Sans calculer, quels nombres servent à répondre ?"}[first.id])
        assert.ok(!board.includes("Sans calculer"))
      }
      const wrong = structuredClone(view)
      wrong.scene = wrong.scene.replace(/\d+/,"99")
      assert.throws(()=>collectionCard(wrong,autonomy))
      tasks++
    }
    const cards=a.course_cards
    for(const card of [cards.visual,...cards.levels,...cards.examples]) {
      const drawing=collectionStage(card,autonomy,{static:true,lesson:card===cards.visual})
      assert.match(drawing,/mp-stage/)
      assert.doesNotMatch(drawing,/undefined|NaN|<button/)
      lessons++
    }
    for(const practice of Object.values(a.review_practice)) {
      assert.match(collectionStage(practice.card,autonomy,{practice}),/data-match=/)
      practices++
    }
  }
  assert.deepEqual([tasks,lessons,practices],[96,32,5])
})

test("the reading adapter only serializes numeric paths and studio colors", () => {
  const path = ["line", null, "#123456", 2, [0, 0, 100, 100]]
  assert.match(readingSvg([path]), /<polyline points="0 0 100 100" fill="none" stroke="#123456"/)
  for (const invalid of [
    ["unknown", null, null, 1, []],
    ["round", null, null, 1, [0, 0, 10, 10]],
    ["line", "url(example)", null, 1, [0, 0]],
    ["line", null, null, NaN, [0, 0]],
    ["ellipse", null, null, 1, [1, 2, 3, Infinity]]
  ]) assert.throws(() => readingSvg([invalid]), /Tracé de lecture invalide/)
})
