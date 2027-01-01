"use strict"

const assert = require("node:assert/strict")
const { openNotebook, fill, run } = require("../support/notebook_browser.cjs")

async function play(browser, user) {
  const desk = await openNotebook(browser, user)
  const { page, press, button, advance, see } = desk
  const board = page.locator("[data-adaptive-board]")
  await board.waitFor()
  assert.equal((await page.locator(".notebook-heading").innerText()).trim(), user.title)
  assert.equal(await page.locator("[data-grading-form] input:checked").count(), 0)
  await see("opening")
  for (const [i, attempt] of user.answers.entries()) {
    const proof = page.locator("#repere_support")
    if (await proof.count()) await press(proof)
    await fill(desk, attempt)
    await advance("Vérifier")
    if (i + 1 === user.threshold) break

    await desk.bar.waitFor()
    await see("hint" + i)
    const change = board.locator("button.message-switch:visible").first()
    if (i === 0 && await change.count()) await desk.act(change)
    const token = board.locator("button.reading-token:visible").first()
    if (i === 0 && await token.count()) await desk.act(token)
  }

  const frame = page.locator("[data-adaptive-frame]:visible")
  const next = button("Essayer sur un nouvel exercice")
  const captions = new Set()
  for (let step = 1; step <= 3; step++) {
    if (step > 1) await press(button("Suite"))
    assert.equal(await frame.count(), 1)
    assert.ok((await frame.innerText()).includes("Étape " + step + " sur 3"))
    assert.equal(await next.isVisible(), step === 3)
    captions.add((await frame.innerText()).replace(/Étape \d sur 3/, "").trim())
    await see("step" + step)
  }
  assert.equal(captions.size, 3)
  await press(button("Revoir"))
  assert.match(await frame.innerText(), /Étape 1 sur 3/)
  if (process.env.MEKA_CAPTURE_SUPPORTS) {
    assert.equal((await page.goto(user.course)).status(), 200)
    await page.locator(".pupil-course .pupil-course-copy").waitFor()
    await page.screenshot({ path: process.env.MEKA_CAPTURE_SUPPORTS + "/" + user.name + "-course.png", fullPage: true })
  }
  await page.close()
}

run(play)
