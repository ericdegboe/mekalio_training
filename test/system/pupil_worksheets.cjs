"use strict"

const assert = require("node:assert/strict")
const { openNotebook, run, demonstration } = require("../support/notebook_browser.cjs")

async function pencil({ page, tokens, act, button }) {
  if (await tokens.count() === 0) return
  await act(tokens.first())
  if (await page.locator(".scene-overlay").count()) {
    await page.locator(".worksheet-scene-pictures [data-material-status=ready]").waitFor()
    assert.ok(await tokens.first().evaluate(el => el.offsetHeight >= 44))
  }
  if (await page.locator(".illustrated-strip").count()) {
    const pictures = page.locator(".illustrated-strip button.material-target")
    assert.ok(await pictures.count() > 0)
    assert.ok(await pictures.evaluateAll(items => items.every(item =>
      item.offsetHeight >= 44 && item.offsetWidth >= 44 && item.querySelector("svg.satin-picture image"))))
  }
  assert.equal(await tokens.first().getAttribute("aria-pressed"), "true")
  const arranging = await page.locator('[data-document="sort"] button, [data-presentation="pattern"] button.material-target').count() > 0
  const grouped = page.locator(".worksheet-trail li")
  if (arranging) assert.equal(await grouped.count(), 1)
  if (await tokens.count() > 1) {
    await act(tokens.nth(1))
    if (arranging) assert.equal(await grouped.count(), 2)
    await act(button("Annuler"))
    assert.equal(await tokens.first().getAttribute("aria-pressed"), "true")
  }
  await act(button("Tout effacer"))
  assert.equal(await grouped.count(), 0)
  assert.equal(await page.locator(".material-target[aria-pressed=true]").count(), 0)
}

async function checkSupports(desk, user) {
  const { act, see, change } = desk
  assert.equal(await change.count(), user.alternatives)
  for (let i = 0; i < user.alternatives; i++) {
    await act(change.nth(i))
    await see("other" + i)
    await pencil(desk)
    await act(change.first())
  }
}

async function exercise(browser, user) {
  const desk = await openNotebook(browser, user)
  const { page, bar, choose, advance, see, press } = desk
  await page.locator(user.audio ? ".listening-page" : ".worksheet").first().waitFor()
  assert.equal(await page.locator(".worksheet-clue, input:checked, .message-switch, .is-marked").count(), 0)
  const layout = await page.locator(".pupil-exercise").evaluate(desk => {
    const all = selector => [...desk.querySelectorAll(selector)]
    const weight = el => Number(getComputedStyle(el).fontWeight)
    const copy = all(".notebook-heading, .reading-pencil-tools, .pupil-choice-card, legend, .worksheet-question, .pupil-primary")
    return {
      even: copy.every(el => parseFloat(getComputedStyle(el).fontSize) % 2 === 0),
      normal: all("legend, .worksheet-question, .reading-pencil-tools").every(el => weight(el) < 600),
      bold: all(".pupil-choice-card, .pupil-primary").every(el => weight(el) >= 700),
      below: all(".reading-pencil-tools").every(el => !el.nextElementSibling)
    }
  })
  assert.deepEqual(layout, { even: true, normal: true, bold: true, below: true }, user.name)
  const patterns = page.locator(".pattern-rows")
  if (await patterns.count()) {
    assert.equal(await page.locator(".worksheet-lines").count(), 0)
    assert.ok(await patterns.locator(".pattern-row").evaluateAll(rows => rows.every(row => {
      const icons = [...row.querySelectorAll("img, .worksheet-symbol")]
      const lines = new Set(icons.map(el => Math.round(el.getBoundingClientRect().top)))
      return icons.length > 1 && lines.size === 1 && icons.every(el => el.alt || el.getAttribute("aria-label"))
    })))
  }
  assert.ok(await bar.isHidden())
  if (user.audio) {
    assert.ok(await page.locator("[data-stimulus]").count())
    assert.equal(await page.locator("label [data-stimulus]").count(), 0)
  }
  await see("start")
  await choose(user.answers[0])
  const selected = page.locator(".pupil-choice-card:has(input[type=checkbox]:checked)")
  assert.ok(await selected.evaluateAll(cards => cards.every(el => !getComputedStyle(el, "::after").content.includes("✓"))))
  await pencil(desk)
  await advance("Vérifier")
  assert.ok(await bar.evaluate(el => el.open))
  await see("hint")
  await checkSupports(desk, user)
  const attempts = user.demo ? user.answers.slice(1, -1) : user.answers.slice(-1)
  for (const answer of attempts) {
    if (user.threshold === 2) await press(page.locator("#repere_support"))
    await choose(answer)
    await advance("Vérifier")
  }
  if (user.demo) await demonstration(desk, user)
  else {
    await page.locator(".pupil-summary :is([data-reading-result], [data-worksheet-result])").first().waitFor()
    await see("success")
  }
  await page.close()
}

run(exercise)
