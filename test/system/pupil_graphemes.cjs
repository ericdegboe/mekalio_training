"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_GRAPHEMES

async function exercise(browser, { width, template, email, path }) {
  const mobile = width === 360
  const page = await browser.newPage({ baseURL, viewport: { width, height: mobile ? 800 : 900 },
    hasTouch: mobile, isMobile: mobile, colorScheme: "light", reducedMotion: "reduce" })
  const errors = []
  page.setDefaultTimeout(5500)
  await page.route("**/*", r => r.request().url().startsWith(baseURL + "/") ? r.continue() : r.abort())
  page.on("pageerror", err => errors.push(err.message))
  page.on("response", r => { if (r.status() >= 400) errors.push(r.status() + " " + r.url()) })
  const button = name => page.getByRole("button", { name, exact: true })
  const press = el => mobile ? el.tap() : el.press("Space")
  const advance = name => Promise.all([page.waitForNavigation(), press(button(name))])
  const verify = () => advance("Vérifier")
  const bar = page.locator("[data-tutor-bar]")
  const choices = page.locator(".pupil-choice-card input")
  const select = async (...indices) => { for (const i of indices) await press(choices.nth(i)) }
  const marks = page.locator("button.reading-token")
  const move = async locator => {
    const token = page.locator("[data-grading-form] input[name=turn]")
    const previous = await token.inputValue()
    await press(locator)
    await page.waitForFunction(t => document.querySelector("[data-grading-form] input[name=turn]").value !== t, previous)
  }
  const see = async stage => {
    await page.evaluate(() => document.fonts.ready)
    assert.deepEqual(errors, [], stage)
    assert.ok(await page.evaluate(() => [document.documentElement, ...document.querySelectorAll(
      ".tutor-sheet, .grapheme-page, .decoding-answers, .pupil-choices, .adaptive-frame, .pupil-choice-card, .decoding-tile"
    )].filter(el => el.clientWidth).every(el => el.scrollWidth <= el.clientWidth + 1)), stage + " horizontal overflow")
    assert.ok(await page.locator(".pupil-choice-card, button.reading-token, button.reading-history")
      .evaluateAll(els => els.every(el => el.clientWidth >= 44 && el.clientHeight >= 44)))
    assert.equal(await page.locator("[data-speak], [data-automatic=true], [data-stimulus], [data-verdict]").count(), 0)
    assert.doesNotMatch(await page.locator("body").innerText(), /À revoir|Écoute|Masquer/)
    if (capture) {
      if (mobile) await page.waitForTimeout(180)
      await page.screenshot({ path: capture + "/" + template + "-" + width + "-" + stage + ".png" })
    }
  }
  await page.goto("/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(data.password)
  await advance("Se connecter")
  await press(button("Maya · CI"))
  await page.locator(".pupil-home-heading").waitFor()
  await page.goto(path)
  await choices.first().waitFor()
  await see("start")
  assert.ok(await bar.isHidden())
  assert.equal(await page.locator(".decoding-focus, u, .has-stroke, input:checked").count(), 0)
  if (template === "vowel_word") {
    await select(0)
    await move(marks.nth(1))
    await move(marks.nth(2))
    assert.equal(await page.locator("button.has-stroke").count(), 2)
    await see("marks")
    await move(button("Annuler"))
    assert.equal(await page.locator("button.has-stroke").innerText(), "loupe")
    await move(button("Tout effacer"))
    assert.ok(await choices.nth(0).isChecked())
    assert.equal(await page.locator("button.has-stroke").count(), 0)
    await verify()
    assert.ok(await bar.evaluate(b => b.open))
    await move(marks.nth(0))
    assert.ok(await bar.evaluate(b => !b.open))
    await select(2)
  } else if (template === "vowel_pair") {
    const box = await button("Vérifier").boundingBox()
    assert.ok(box.y + box.height <= 800, "first view must fit the two rows and the submit button")
    await select(1, 7)
    await move(marks.nth(0))
    await move(marks.nth(6))
    assert.equal(await page.locator("input:checked").count(), 2)
    await see("marks")
  } else if (template === "vowel_peer") {
    for (const i of [3, 4, 5]) {
      await move(marks.nth(i))
      assert.ok(await marks.nth(i).evaluate(e => document.activeElement === e))
    }
    assert.equal(await page.locator("input:checked").count(), 0)
    await see("marks")
    await select(0)
  } else if (template === "nasal_pair") {
    await select(0, 4)
    await verify()
    assert.match(await bar.innerText(), /Garde le mot du haut/)
    await see("partial")
    await select(5)
  } else if (template.endsWith("_set")) {
    await press(button("Vérifier"))
    assert.equal(await page.locator("[data-tutor-notice]").innerText(), "Choisis 2 cases.")
    await select(0, 1, 2)
    await press(button("Vérifier"))
    assert.match(await bar.innerText(), /enlever/)
    await select(0)
    assert.ok(await bar.isHidden())
  } else if (template.endsWith("_gap") || template === "vowel_unit") {
    if (template === "vowel_gap") await move(marks.nth(2))
    const errorsByTask = { vowel_unit: [0, 1, 2], vowel_gap: [0, 1, 3], nasal_gap: [0, 2, 3] }
    for (const i of errorsByTask[template]) {
      await select(i)
      await verify()
    }
    for (let step = 1; step <= 3; step++) {
      if (step > 1) await press(button("Suite"))
      assert.equal(await page.locator("[data-adaptive-frame]:visible [data-decoding-stage='" + step + "']").count(), 1)
      await see("step" + step)
    }
    await press(button("Précédent"))
    await press(button("Suite"))
    await advance("Essayer sur un nouvel exercice")
    await see("next")
    assert.equal(await page.locator("input:checked, .has-stroke").count(), 0)
    assert.ok(await bar.isHidden())
    await page.close()
    return
  } else {
    await select({ nasal_word: 2, nasal_peer: 2, nasal_unit: 3 }[template])
  }
  await verify()
  assert.equal(await page.locator(".pupil-summary .grapheme-page").count(), 1, template)
  await see("success")
  await page.close()
}

async function run() {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    for (const user of data.users) {
      try { await exercise(browser, user) }
      catch (err) { throw new Error(user.template + " · " + err.stack) }
    }
    console.log(JSON.stringify(data.users.length))
  } finally { await browser.close() }
}
run().catch(error => { console.error(error); process.exitCode = 1 })
