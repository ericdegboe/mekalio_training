"use strict"

const assert = require("node:assert/strict")
const { openNotebook, drag, run } = require("../support/notebook_browser.cjs")

async function joinWords(page, act, button) {
  const ends = page.locator("[data-connect] [data-reading-position] button")
  await ends.first().scrollIntoViewIfNeeded()
  await drag(page, ends.first(), ends.nth(1))
  await ends.nth(1).locator(".passage-number").waitFor()
  assert.equal(await page.locator("[data-connect] button[aria-pressed=true]").count(), 2)
  await act(button("Tout effacer"))
}

async function exercise(browser, user) {
  const { name, answers, tool, demo, passage, alternatives } = user
  const { page, touch, press, button, advance, bar, change, tokens, choose, act, see } = await openNotebook(browser, user)
  await page.locator(".reading-page").waitFor()
  assert.equal(await page.locator(".decoding-focus, .has-stroke, input:checked, .message-switch, u").count(), 0)
  assert.ok(await bar.isHidden())
  await see("start")
  await choose(answers[0])
  if (tool === "counters") await act(tokens.first())
  await advance("Vérifier")
  assert.ok(await bar.evaluate(el => el.open))
  const hint = await page.locator("[data-tutor-hint]").innerText()
  assert.ok(hint.length > 1)
  await see("hint")
  const dots = page.locator(".reading-dots .pupil-choice-card:has(input:checked)")
  if (await dots.count()) assert.equal(await dots.first().evaluate(el => getComputedStyle(el, "::after").content), "none")
  if (passage) {
    if (name.includes("CM2-L05-E03") || await page.locator(".comic-targets").count()) await joinWords(page, act, button)
    assert.equal(await change.count(), alternatives)
    const initial = await tokens.count()
    if (initial) {
      await act(tokens.first())
      await act(tokens.nth(1))
      assert.equal(await page.locator('.reading-token[aria-pressed="true"]').count(), 2)
      await act(button("Annuler"))
      assert.equal(await page.locator('.reading-token[aria-pressed="true"]').count(), 1)
    }
    for (let i = 0; i < alternatives; i++) {
      await act(change.nth(i))
      await act(tokens.first())
      assert.equal(await page.locator('.reading-token[aria-pressed="true"]').count(), 1)
      await see("draft" + i)
      await act(button("Tout effacer"))
      await act(change.first())
      assert.equal(await tokens.count(), initial)
      assert.equal(await page.locator('.reading-token[aria-pressed="true"]').count(), initial ? 1 : 0)
    }
    if (initial) await act(button("Tout effacer"))
  } else if (tool) {
    if (tool !== "counters") await act(change)
    await act(tokens.nth(1))
    await act(tokens.first())
    if (!touch) assert.ok(await tokens.first().evaluate(el => document.activeElement === el))
    assert.ok(await bar.evaluate(el => !el.open))
    await act(button("Annuler"))
    const stored = await page.locator('.reading-token[aria-pressed="true"]').allInnerTexts()
    assert.equal(stored.length, tool === "counters" ? 2 : 1)
    await see("draft")
    if (tool !== "counters") {
      await act(change)
      assert.equal(await tokens.count(), 0)
      await act(change)
      assert.deepEqual(await page.locator('.reading-token[aria-pressed="true"]').allInnerTexts(), stored)
    }
    await act(button("Tout effacer"))
    assert.equal(await page.locator('.reading-token[aria-pressed="true"]').count(), 0)
  } else assert.equal(await change.count(), 0)

  if (demo) {
    await choose(answers[1])
    await advance("Vérifier")
    assert.notEqual(await page.locator("[data-tutor-hint]").innerText(), hint)
    await choose(answers[2])
    await advance("Vérifier")
    assert.equal(await page.locator("[data-grading-form], [data-adaptive-action]").count(), 0)
    for (let i = 1; i <= 3; i++) {
      if (i > 1) await press(button("Suite"))
      assert.equal(await page.locator("[data-adaptive-frame]:visible [data-decoding-stage='" + i + "']").count(), 1)
      if (i === 2 && name === "CE2-D03-E06") {
        assert.deepEqual(await page.locator(".reading-evidence u").allTextContents(), ["avec", "avec"])
      }
      if (i === 2 && name === "CI-D12-E02") {
        assert.equal(await page.locator(".reading-evidence").innerText(), "bou · lon")
      }
      await see("step" + i)
    }
    await press(button("Précédent"))
    await press(button("Suite"))
    assert.ok(await button("Essayer sur un nouvel exercice").isVisible())
  } else {
    await choose(answers[3])
    await advance("Vérifier")
    await page.locator(".pupil-summary :is(.reading-result, .passage-result)").first().waitFor()
    await see("success")
  }
  await page.close()
}

run(exercise)
