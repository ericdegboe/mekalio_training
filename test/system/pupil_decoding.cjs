"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_DECODING

async function exercise(browser, { width, template, email }) {
  const mobile = width === 360
  const page = await browser.newPage({ baseURL, viewport: { width, height: mobile ? 800 : 900 },
    hasTouch: mobile, isMobile: mobile, colorScheme: "light", reducedMotion: "reduce" })
  const errors = []
  page.setDefaultTimeout(6000)
  page.on("pageerror", err => errors.push(err.message))
  page.on("response", r => { if (r.status() >= 400) errors.push(r.status() + " " + r.url()) })
  await page.route("**/*", r => r.request().url().startsWith(baseURL + "/") ? r.continue() : r.abort())
  const button = name => page.getByRole("button", { name, exact: true })
  const press = el => mobile ? el.tap() : el.click()
  const advance = name => Promise.all([page.waitForNavigation(), press(button(name))])
  const verify = () => advance("Vérifier")
  const bar = page.locator("[data-tutor-bar]")
  const choices = page.locator(".pupil-choice-card")
  const selected = () => page.locator(".pupil-choice-card input:checked").evaluateAll(inputs => inputs.map(e => e.id))
  const see = async stage => {
    await page.evaluate(async () => {
      await document.fonts.ready
      await Promise.all(Array.from(document.images, image => image.decode()))
    })
    if (capture) {
      if (mobile) await page.waitForTimeout(190) // Let the native tap highlight clear for the review image.
      await page.screenshot({ path: capture + "/" + template + "-" + width + "-" + stage + ".png" })
    }
    assert.deepEqual(errors, [], stage)
    assert.ok(await page.evaluate(() => [document.documentElement, ...document.querySelectorAll(
      ".tutor-sheet, .decoding-material, .decoding-answers, .pupil-choices, .adaptive-frame"
    )].every(el => el.scrollWidth <= el.clientWidth + 1)), stage + " horizontal overflow")
    assert.equal(await page.locator("[data-speak], [data-automatic=true], [data-adaptive-action], [data-verdict]").count(), 0)
    assert.doesNotMatch(await page.locator("body").innerText(), /À revoir|Brouillon|Masquer|Découvrir la/)
  }
  await page.goto("/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(data.password)
  await advance("Se connecter")
  await press(button("Maya · CI"))
  await page.locator(".pupil-home-heading").waitFor()
  await page.goto(data.path)
  await choices.first().waitFor()
  await see("start")
  assert.ok(await bar.isHidden())
  assert.ok(await choices.evaluateAll(rows => rows.every(r => r.clientWidth >= 44 && r.clientHeight >= 44)))
  assert.equal(await page.locator(".decoding-focus, .decoding-join, input:checked").count(), 0)
  if (mobile && template === "many_cv") {
    await press(choices.nth(0))
    await press(button("Vérifier"))
    assert.match(await bar.innerText(), /3 cases/)
    await press(choices.nth(2))
    await press(choices.nth(3))
    await see("selected")
    assert.ok(await bar.isHidden(), "the notice disappears as soon as the count is complete")
    await verify()
    assert.deepEqual(await selected(), ["spots_option_0", "spots_option_2", "spots_option_3"])
    assert.ok(await bar.evaluate(b => b.open))
    await see("hint")
    await press(choices.nth(0))
    assert.equal(await bar.evaluate(b => b.open), false)
    await press(choices.nth(1))
    await verify()
    await press(choices.nth(1))
    await press(choices.nth(4))
    await verify()
  } else if (template === "pair_cv") {
    await press(choices.nth(2))
    await press(button("Vérifier"))
    assert.match(await bar.innerText(), /chaque flèche/)
    await press(choices.nth(4))
    await verify()
    await see("partial")
    assert.match(await bar.innerText(), /Garde la syllabe du haut/)
    assert.ok(await button("Vérifier").evaluate(el => {
      const r = el.getBoundingClientRect()
      return document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2) === el
    }), "the hint must leave the verification button visible")
    await press(choices.nth(7))
    assert.deepEqual(await selected(), ["join_option_2", "word_option_3"])
    await verify()
    await see("success")
    assert.equal(await bar.count(), 0)
  } else if (template === "end_cv") {
    for (const i of [0, 1, 2]) {
      await choices.nth(i).locator("input").press("Space")
      await verify()
    }
  } else if (template === "many_cv") {
    for (const i of [0, 3]) await choices.nth(i).locator("input").press("Space")
    await verify()
    await see("success")
    assert.equal(await page.locator(".decoding-focus").count(), 2)
  } else {
    const answer = { assemble_cv: "la", start_cv: "pa", word_cv: "bobo" }[template]
    await press(page.getByRole("radio", { name: answer, exact: true }))
    await verify()
    await see("success")
    const mark = page.locator(".decoding-tile.decoding-focus")
    assert.ok((await mark.innerText()).startsWith(answer))
    if (template === "word_cv") assert.equal(await mark.locator("u").innerText(), "bo")
  }
  if (template === "end_cv" || (mobile && template === "many_cv")) {
    await button("Suite").waitFor()
    for (let step = 1; step <= 3; step++) {
      if (step > 1) await press(button("Suite"))
      const frame = page.locator("[data-adaptive-frame]:visible")
      assert.equal(await frame.count(), 1)
      assert.equal(await frame.locator(".decoding-material").getAttribute("data-decoding-stage"), String(step))
      await see("step" + step)
      if (step === 3) assert.equal(await frame.locator(".decoding-tile.decoding-focus").count(), mobile ? 3 : 1)
    }
    await press(button("Précédent"))
    assert.equal(await page.locator("[data-adaptive-frame]:visible .decoding-tile.decoding-focus").count(), 0)
    await press(button("Suite"))
    await advance("Essayer sur un nouvel exercice")
    await see("next")
    assert.deepEqual(await selected(), [])
    assert.ok(await bar.isHidden())
  }
  await page.close()
}

async function run() {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    for (const user of data.users) await exercise(browser, user)
    console.log(JSON.stringify(data.users.length))
  } finally { await browser.close() }
}
run().catch(error => { console.error(error); process.exitCode = 1 })
