"use strict"

const assert = require("node:assert/strict")
const { openNotebook, drag, fill, demonstration, run } = require("../support/notebook_browser.cjs")

async function touchSketch(desk, sketch) {
  const token = desk.page.locator("[data-grading-form] input[name=turn]")
  const before = await token.inputValue()
  const svg = sketch.locator("svg")
  if (desk.touch) await svg.tap()
  else await svg.click()
  await desk.page.waitForFunction(old => document.querySelector("[data-grading-form] input[name=turn]").value !== old, before)
}

async function moveObject({ page, act, see }) {
  const token = page.locator("[data-grading-form] input[name=turn]")
  const tray = page.locator("[data-counter-tray]")
  const source = page.locator(".math-set [data-movable-counter] button").first()
  const pieces = page.locator("[data-movable-counter] .math-object")
  const count = await pieces.count()
  const before = await token.inputValue()
  await tray.scrollIntoViewIfNeeded()
  await drag(page, source, tray)
  await tray.locator("button").waitFor()
  assert.notEqual(await token.inputValue(), before)
  assert.equal(await pieces.count(), count)
  assert.equal(await tray.locator("button").count(), 1)
  await see("moved")
  await act(tray.locator("button"))
  assert.equal(await tray.locator("button").count(), 0)
  assert.equal(await pieces.count(), count)
}

async function tryCuts({ page, act, see, press }) {
  const rolls = page.locator("[data-ribbon]")
  const count = await rolls.count()
  for (let i = 0; i < count; i++) {
    const roll = rolls.nth(i)
    await press(roll.locator("summary"))
    await act(roll.getByRole("button", { name: /Découper en 3 parts/ }))
    assert.equal(await roll.locator(".ribbon-part").count(), 3)
    await act(roll.locator(".ribbon-part").nth(i % 2))
  }
  const position = page.locator("[data-sample-position]").first()
  await position.waitFor()
  await position.press("ArrowRight")
  await page.waitForFunction(() => document.querySelector("[data-sample-position]")?.defaultValue === "1")
  if (count > 1) {
    await act(page.getByRole("button", { name: "Aligner les parts" }))
    assert.ok(await page.locator("[data-sample-position]").evaluateAll(sliders => sliders.every(s => s.value === "0")))
  }
  await see("comparison")
  await press(rolls.first().locator("summary"))
  await act(rolls.first().getByRole("button", { name: /Découper en 10 parts/ }))
  const last = rolls.first().locator(".ribbon-part").last()
  const size = await last.boundingBox()
  assert.ok(size.width >= 44 && size.height >= 44, "small ribbon section")
  assert.ok(await rolls.evaluateAll(items => items.every(el => el.getBoundingClientRect().right <= innerWidth)))
  await last.scrollIntoViewIfNeeded()
  await act(last)
  assert.equal(await last.getAttribute("aria-pressed"), "true")
  assert.ok(await last.evaluate(element => element.getBoundingClientRect().right <= window.innerWidth))
  await see("tenths")
}

async function turnDial({ page, act, touch }) {
  const dial = page.locator(".math-dial")
  const numbers = dial.locator(".dial-number")
  await dial.scrollIntoViewIfNeeded()
  await drag(page, numbers.first(), numbers.nth(2), touch)
  const needle = dial.locator('[data-dial-marker][display="inline"][transform="rotate(90 150 150)"]')
  // The SVG line has a zero-height bounding box when perfectly horizontal.
  await needle.waitFor({ state: "attached" })
  assert.ok(await needle.evaluate(line => line.checkVisibility() && line.getTotalLength() > 100))
  await act(page.getByRole("button", { name: "Avancer d’un trait" }))
  await dial.locator('[data-dial-marker][transform="rotate(96 150 150)"]').waitFor()
}

async function slideMark({ page, act, touch }) {
  const strip = page.locator(".math-bar").first()
  const strokes = strip.locator("button.math-stroke")
  await act(strokes.first())
  await strip.scrollIntoViewIfNeeded()
  await drag(page, strokes.first(), strokes.nth(2), touch)
  await strokes.nth(2).locator("span").waitFor()
  await page.waitForFunction(() => document.querySelectorAll(".math-bar button.math-stroke")[2]?.ariaPressed === "true")
  assert.equal(await strokes.first().getAttribute("aria-pressed"), "false")
}

async function placeLabel({ page, act, see }) {
  const tag = page.locator("button.math-tag").first()
  const amount = await tag.textContent()
  await act(tag)
  assert.equal(await tag.getAttribute("aria-pressed"), "true")
  const band = page.locator(".math-bar").last()
  const slot = band.locator("button.math-stroke").nth(1)
  await act(slot)
  assert.equal(await slot.locator(".math-note").textContent(), amount)
  assert.equal(await tag.getAttribute("aria-pressed"), "false")
  await see("label")
  await act(slot)
  assert.equal(await band.locator(".math-note").count(), 0)
}

async function shareObject({ page, touch }) {
  const reserve = page.locator(".math-reserve")
  const pile = page.locator(".math-pile").first()
  const source = reserve.locator(".math-object")
  const size = await source.count()
  await reserve.scrollIntoViewIfNeeded()
  await drag(page, source.last(), pile, touch)
  const piece = pile.locator(".math-object")
  await piece.waitFor()
  assert.equal(await source.count(), size - 1)
  await drag(page, piece, reserve, touch)
  await piece.waitFor({ state: "detached" })
  assert.equal(await source.count(), size)
}

async function checkInstruments(desk) {
  const { page } = desk
  if (await page.locator(".math-dial button").count()) await turnDial(desk)
  if (await page.locator(".math-bar button").count()) {
    if (await page.locator(".math-tags").count()) await placeLabel(desk)
    await slideMark(desk)
    await desk.see("bar-mark")
  }
  if (await page.locator(".math-reserve .math-object").count()) await shareObject(desk)
}

async function manipulate(desk) {
  const { page, act, press } = desk
  const paper = page.locator("[data-draft-line]").first()
  const sketch = page.locator(".math-sketch[data-placement]").first()
  const target = page.locator(".math-material [data-adaptive-action] button:visible").first()
  if (await page.locator(".math-strips.uses-squares").count()) {
    const bands = page.locator(".uses-squares .math-band-set")
    await act(bands.first())
    await act(bands.last())
    const cells = bands.last().locator(".math-part")
    assert.equal(await cells.count(), 100)
    assert.equal(await cells.evaluateAll(list => new Set(list.map(el => el.offsetLeft)).size), 10)
    assert.equal(await cells.evaluateAll(list => new Set(list.map(el => el.offsetTop)).size), 10)
    await act(page.getByRole("button", { name: "Colorier dix parts" }).first())
    assert.equal(await bands.last().locator(".has-colour").count(), 10)
    await act(bands.last())
    assert.equal(await bands.last().locator(".has-colour").count(), 11)
  } else if (await page.locator(".ribbon-roll").count()) {
    await tryCuts(desk)
  } else if (await paper.isVisible()) {
    await paper.click()
    for (const key of ["3", "+", "2"]) await press(page.locator('[data-key="' + key + '"]'))
    assert.equal(await paper.inputValue(), "3+2")
    await paper.press("Escape")
  } else if (await sketch.count()) {
    await touchSketch(desk, sketch)
  } else if (await target.count()) {
    await act(target)
    if (await page.locator(".math-hand button").count()) {
      assert.equal(await page.locator(".worksheet-trail li").count(), 1)
    }
  } else return

  await desk.see("work")
  const undo = page.locator("button.reading-history").first()
  if (await undo.count()) await act(undo)
}

async function adjustBoundary({ page, act, see }) {
  const buttons = page.locator(".partition-lot").first().locator("button.partition-move")
  await act(buttons.last())
  await act(buttons.last())
  const slider = page.locator("input[data-pair='0']")
  assert.equal(await slider.inputValue(), "2")
  await slider.press("ArrowLeft")
  const value = page.locator(".partition-lots [data-amount='1']")
  await page.waitForFunction(() => document.querySelector("[data-partition] input[data-pair='0']")?.defaultValue === "1")
  assert.equal(await value.textContent(), "1")
  await see("partition")
  await act(page.locator("button.message-switch").first())
  for (const i of [0, 1]) {
    assert.equal(await page.locator(".math-pile").nth(i).locator(".math-object").count(), 1)
  }
}

async function checkProofForm(page) {
  const form = page.locator("[data-grading-form]")
  const choices = form.locator(".pupil-evidence .pupil-option")
  assert.equal(await choices.count(), 2)
  const answer = await form.locator("input[name^=answer]:checked").boundingBox()
  const question = await form.locator(".pupil-evidence legend").boundingBox()
  const first = await choices.first().boundingBox()
  const last = await choices.last().boundingBox()
  const submit = await form.locator("[type=submit]").boundingBox()
  assert.ok(answer.y + answer.height <= question.y, "the child answers before explaining")
  assert.ok(first.y >= question.y + question.height)
  assert.ok(last.y - first.y - first.height >= 8, "leave room between evidence choices")
  assert.ok(submit.y >= last.y + last.height)
}

async function checkThread(page) {
  const strips = page.locator(".math-strip[data-ink]")
  const colours = await strips.evaluateAll(items => Object.fromEntries(items.map(el =>
    [el.dataset.ink, getComputedStyle(el.querySelector(".math-part")).backgroundColor])))
  for (const name of Object.keys(colours).filter(label => label.startsWith("fil "))) {
    assert.equal(colours[name], colours[name.slice(4)], name)
    assert.ok(new Set(Object.values(colours)).size > 1)
  }
}

async function tryAlternative(desk, user) {
  const { page, act, press, see } = desk
  const button = page.locator(".math-sheet > [data-adaptive-action] button.message-switch").first()
  if (user.requireSwitch) assert.ok(await button.isVisible(), user.name)
  if (!await button.count()) return

  const proof = page.locator("#repere_support")
  const vote = page.locator("[data-grading-form] input[name^=answer]:checked")
  const initial = user.threshold === 2 ? await vote.inputValue() : null
  if (user.threshold === 2) {
    await checkProofForm(page)
    await press(proof)
  }
  await act(button)
  await checkInstruments(desk)
  if (user.threshold === 2) {
    assert.ok(await proof.isChecked())
    assert.equal(await vote.inputValue(), initial)
    await checkProofForm(page)
  }
  await see("alternative")
  const figure = page.locator(".math-material")
  const split = figure.getByRole("button", { name: /^Découper .* en \d+ parts$/ }).first()
  if (await split.count()) {
    const count = Number((await split.getAttribute("aria-label")).match(/(\d+) parts/)[1])
    await act(split)
    const band = figure.locator("button.math-band-set").first()
    assert.equal(await band.locator(".math-part").count(), count)
    await act(band)
    assert.equal(await band.locator(".has-colour").count(), 1)
    await see("painted")
  }
  const target = figure.locator(".is-cycle button, .math-hand button, button.math-band-set").first()
  if (await target.count() && await target.getAttribute("aria-pressed") === "false") {
    await act(target)
    assert.equal(await target.getAttribute("aria-pressed"), "true")
    await see("alternative-mark")
  }
  if (await figure.locator(".is-cycle").count()) {
    const day = await target.locator("b").textContent()
    await act(button)
    const retained = figure.locator(".is-list button[aria-pressed=true] b")
    assert.equal(await retained.textContent(), day)
    await see("retained")
  }
  if (await figure.locator('.math-strip[data-ink^="fil "]').count()) {
    await checkThread(page)
    const viewport = page.viewportSize()
    await page.setViewportSize({ width: 1280, height: 960 })
    await checkProofForm(page)
    await see("proof-wide")
    await page.setViewportSize(viewport)
  }
  const sketch = figure.locator(".math-sketch[data-placement]").first()
  if (await sketch.count()) {
    await touchSketch(desk, sketch)
    await see("alternative-mark")
  }
  if (await page.locator("[data-partition]").count()) await adjustBoundary(desk)
}

async function exercise(browser, user) {
  const desk = await openNotebook(browser, user)
  const { page, press, advance, see } = desk
  const sheet = page.locator(".math-sheet")
  await sheet.first().waitFor()
  assert.equal(await sheet.getAttribute("data-presentation"), user.layout)
  if (user.layout === "ribbons.length") await checkThread(page)
  await see("start")
  if (await page.locator(".math-landmarks").count()) {
    assert.equal(await page.locator(".math-landmarks button").count(), 3)
    const values = await page.locator(".math-landmarks b").allTextContents()
    assert.equal(values.filter(v => v === "?").length, 2)
  }
  const scroll = page.locator("[data-axis-scroll]").first()
  if (await scroll.locator("button").count() && await scroll.evaluate(el => el.scrollWidth > el.clientWidth)) {
    await page.locator(".axis-scroll-cue").first().waitFor()
    const reverse = await scroll.getAttribute("dir") === "rtl"
    const last = reverse ? scroll.locator("button").first() : scroll.locator("button").last()
    if (reverse) assert.ok(await scroll.locator("button").last().evaluate(el => el.getBoundingClientRect().left > 0))
    await last.scrollIntoViewIfNeeded()
    assert.ok(await last.evaluate(el => el.getBoundingClientRect().right <= innerWidth && el.getBoundingClientRect().left >= 0))
  }
  const labels = page.locator(".plot-axis span")
  assert.ok(await labels.evaluateAll(items => items.every(el => {
    const range = document.createRange()
    range.selectNodeContents(el)
    return range.getClientRects().length <= 1
  })), "vertical scale must keep each number on one line")
  if (user.estimate) {
    await desk.choose({ idee: "0" })
    await advance("Voir la mesure")
    await see("measured")
  }
  if (await page.locator("[data-counter-tray]").count()) await moveObject(desk)
  await checkInstruments(desk)
  await manipulate(desk)
  await fill(desk, user.answers[0])
  await advance("Vérifier")
  assert.ok(await desk.bar.evaluate(el => el.open))
  await see("hint")
  await tryAlternative(desk, user)
  const attempts = user.demo ? user.answers.slice(1, -1) : user.answers.slice(-1)
  for (const attempt of attempts) {
    const proof = page.locator("#repere_support")
    if (await proof.count() && !await proof.isChecked()) await press(proof)
    await fill(desk, attempt)
    await advance("Vérifier")
  }
  if (user.demo) await demonstration(desk, user)
  else {
    await page.locator(".pupil-summary [data-worksheet-result]").first().waitFor()
    await see("success")
  }
  await page.close()
}

run(exercise)
