"use strict"

const assert = require("node:assert/strict")
const { openNotebook, run } = require("../support/notebook_browser.cjs")

async function checkSource(page, count) {
  await page.waitForFunction(expected => {
    const cards = document.querySelectorAll(".reading-tile")
    return cards.length === expected && [...cards].every(card =>
      card.querySelector("svg:not(.reading-satin)") && !card.querySelector("image, .reading-satin"))
  }, count)
  assert.equal(await page.locator("[data-material-status=unavailable]").count(), 0)
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth), false)
}

run(async (browser, user) => {
  const { page, choose, advance, see } = await openNotebook(browser, user)
  await page.waitForFunction(() => !document.querySelector("[data-material-status=loading]"))
  assert.equal(await page.locator(".pupil-header").count(), 1)
  assert.equal(await page.locator("svg.reading-satin").count(), 8)
  assert.equal(await page.locator("[id^=meka-atlas-]").count(), 1)
  for (const width of [360, 1280]) {
    await page.setViewportSize({ width, height: width === 360 ? 800 : 900 })
    if (width !== user.width) await page.reload()
    const steps = await page.locator(".pupil-segments span").evaluateAll(nodes => nodes.map(node => ({
      state: node.dataset.step, color: getComputedStyle(node).backgroundColor,
      mark: getComputedStyle(node, "::after").content !== "none"
    })))
    assert.deepEqual(steps.map(step => step.state), ["done", "current", ...Array(4).fill("remaining")])
    assert.equal(new Set(steps.map(step => step.color)).size, 3)
    assert.deepEqual(steps.slice(0, 3).map(step => step.mark), [true, true, false])
    assert.equal(await page.locator(".pupil-segments").getAttribute("aria-valuenow"), "1")
    await see("progress-" + width)
  }

  // A late failure on one choice must replace the whole group without
  // changing the selected answer.
  await choose(user.answers[0])
  const choices = page.locator(".pupil-choices")
  await choices.locator("svg.reading-satin image").first().dispatchEvent("error")
  assert.equal(await choices.locator("svg.reading-satin").count(), 0)
  assert.equal(await choices.locator("input:checked").count(), 1)

  // Also fail the original request, which can precede the reader import.
  await page.setViewportSize({ width: 360, height: 800 })
  await page.route("**/eleve/visuels/tomate", route => route.fulfill({ status: 404 }))
  await page.reload()
  for (const [index, answer] of user.answers.entries()) {
    await checkSource(page, 8)
    if (index === 0 && process.env.MEKA_CAPTURE_READING) {
      await page.screenshot({ path: process.env.MEKA_CAPTURE_READING + "/reading-fallback.png", fullPage: true })
    }
    assert.equal(await page.locator(".pupil-choices input").count(), 4)
    await choose(answer)
    await advance("Vérifier")
  }
  await checkSource(page, 5)
  assert.equal(await page.locator("[data-reading-result] .reading-tile svg").count(), 1)
  assert.equal(await page.locator(".pupil-segments").getAttribute("aria-valuenow"), "1")
  await page.close()
})
