"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_CALCULATIONS

async function exercise(browser, width, email) {
  const mobile = width < 540
  const page = await browser.newPage({ baseURL, viewport: { width, height: mobile ? (width === 360 ? 800 : 844) : 900 },
    hasTouch: mobile, isMobile: mobile, colorScheme: "light" })
  const errors = []
  page.setDefaultTimeout(6500)
  page.on("pageerror", error => errors.push(error.message))
  page.on("response", response => { if (response.status() >= 400) errors.push(response.status() + " " + response.url()) })
  await page.route("**/*", route => route.request().url().startsWith(baseURL + "/") ? route.continue() : route.abort())
  const press = target => mobile ? target.tap() : target.click()
  const button = name => page.getByRole("button", { name, exact: true })
  const first = page.locator("#draft-line-1")
  const answer = page.locator("[data-number-entry]")
  const pad = page.locator("[data-number-pad]")
  const bar = page.locator("[data-tutor-bar]")
  const verify = button("Vérifier")
  const token = () => page.locator("[data-grading-form] input[name=turn]").inputValue()
  const stage = async name => {
    await page.waitForLoadState("load")
    await page.evaluate(async () => {
      await document.fonts.ready
      await Promise.all(Array.from(document.images, img => img.decode()))
    })
    if (capture) {
      if (mobile) await page.waitForTimeout(210)
      await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done))))
      await page.screenshot({ path: capture + "/" + name + "-" + page.viewportSize().width + ".png" })
    }
    assert.deepEqual(errors, [], name)
    assert.ok(await page.evaluate(() => [document.documentElement, ...document.querySelectorAll(
      ".tutor-sheet, .calculation-toolbar, .stick-groups, .number-pad, .adaptive-frame"
    )].every(el => el.scrollWidth <= el.clientWidth + 1)), name + " horizontal overflow")
    assert.equal(await page.locator("[data-speak], [data-automatic=true], [data-verdict]").count(), 0)
    assert.equal(await page.locator("[data-tutor-bar][open]:visible, [data-number-pad]:visible").count() <= 1, true)
    assert.doesNotMatch(await page.locator("body").innerText(), /À revoir|facultatif|Pose ton calcul/i)
  }
  const key = value => press(pad.locator('[data-key="' + value + '"]'))
  const type = async value => { for (const letter of value) await key(letter) }
  const send = async () => {
    await Promise.all([page.waitForNavigation(), press(verify)])
    await page.waitForLoadState("load")
  }
  const move = async target => {
    const before = await token()
    await press(target)
    await page.waitForFunction(old => document.querySelector("[data-grading-form] input[name=turn]")?.value !== old, before)
  }
  const checkBar = async open => {
    assert.ok(await bar.isVisible())
    assert.equal(await bar.evaluate(b => b.open), open)
    const bounds = await bar.boundingBox()
    if (!open) assert.equal(bounds.height, 48)
    assert.equal(bounds.y + bounds.height, page.viewportSize().height)
    assert.ok(await page.locator(".tutor-sheet").evaluate(sheet => sheet.clientHeight === sheet.nextElementSibling.offsetTop))
    await verify.scrollIntoViewIfNeeded()
    assert.ok(await verify.evaluate(el => {
      const r = el.getBoundingClientRect()
      return document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2) === el
    }))
  }
  await page.goto("/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(data.password)
  await Promise.all([page.waitForNavigation(), press(button("Se connecter"))])
  await press(button("Maya · CP2"))
  await page.locator(".pupil-home-heading").waitFor()
  await page.goto(data.path)
  await pad.waitFor()
  await stage("start")
  assert.ok(await bar.isHidden())
  assert.equal(await page.locator("[data-draft-line]").count(), 4)
  assert.ok(await page.locator("[data-draft-line], [data-number-entry]").evaluateAll(fields =>
    fields.every(f => f.inputMode === "none" && !f.value)))
  assert.ok(await pad.locator("button").evaluateAll(keys => keys.every(k => k.clientWidth >= 44 && k.clientHeight >= 44)))
  assert.doesNotMatch(await page.locator("body").innerText(), /\b64\b/)
  if (width === 360) {
    const initial = await token()
    await press(verify)
    await checkBar(true)
    await stage("missing")
    assert.equal(await page.locator(":focus").getAttribute("data-number-entry"), "true")
    assert.equal(await bar.locator("[data-tutor-notice]").innerText(), "Écris ta réponse avant de vérifier.")
    await press(answer)
    await type("54")
    await key("enter")
    assert.ok(await pad.isHidden())
    assert.ok(await bar.isHidden())
    assert.equal(await token(), initial)
    await send()
    await checkBar(true)
    await stage("hint")
    assert.match(await bar.innerText(), /montrer/)
    await press(first)
    await type("48+16=54")
    await checkBar(false)
    await stage("written")
    await page.setViewportSize({ width: 360, height: 640 })
    await press(bar.locator("summary"))
    await checkBar(true)
    await stage("hint-short")
    await press(first)
    await checkBar(false)
    await stage("pad-short")
    await page.setViewportSize({ width: 360, height: 800 })
    await send()
    await checkBar(true)
    await stage("supplement")
    assert.match(await bar.innerText(), /nouveau paquet/)
    await send()
    assert.match(await bar.innerText(), /déjà essayé/)
    await press(answer)
    await answer.selectText()
    await type("64")
    assert.equal(await answer.inputValue(), "64")
    assert.equal(await first.inputValue(), "48+16=54")
    await stage("answer")
    await send()
    await stage("success")
    assert.equal(await bar.count(), 0)
    assert.match(await page.locator(".bundle-total").innerText(), /64 bâtonnets/)
  } else if (width === 390) {
    await type("48")
    await key("enter")
    await type("+16")
    await key("enter")
    await type("53")
    await key("delete")
    await key("4")
    await press(page.locator("[data-paper-clear]"))
    assert.equal(await first.inputValue(), "")
    await press(page.locator("[data-paper-undo]"))
    assert.equal(await first.inputValue(), "48")
    await stage("column")
    await press(answer)
    await type("54")
    await move(button("Bâtonnets"))
    await stage("sticks")
    assert.equal(await page.locator(".adaptive-pack").count(), 5)
    assert.equal(await page.locator(".adaptive-loose i").count(), 14)
    await move(page.locator("button.stick-target"))
    await stage("gathered")
    await move(page.locator("button.stick-target"))
    await stage("grouped")
    assert.equal(await page.locator(".adaptive-pack").count(), 6)
    assert.equal(await page.locator(".adaptive-loose i").count(), 4)
    assert.equal(await answer.inputValue(), "54")
    await move(button("Calcul"))
    assert.deepEqual(await page.locator("[data-draft-line]").evaluateAll(items => items.map(i => i.value)), ["48", "+16", "54", ""])
    await move(button("Bâtonnets"))
    assert.equal(await page.locator(".adaptive-pack").count(), 6)
    await move(page.locator("button.calculation-history").first())
    assert.equal(await page.locator(".adaptive-pack").count(), 5)
    await move(page.locator("button.calculation-history").last())
    assert.equal(await page.locator(".adaptive-loose i").count(), 14)
    await send()
    for (const value of ["56", "60", "63"]) {
      await checkBar(true)
      await answer.fill(value)
      await checkBar(false)
      await send()
    }
    for (let i = 1; i <= 3; i++) {
      await stage("demo-" + i)
      assert.equal(await page.locator("[data-adaptive-frame]:visible").count(), 1)
      assert.equal(await page.locator("[data-number-pad], [data-tutor-bar], [data-grading-form]").count(), 0)
      assert.equal(await button("Essayer sur un nouvel exercice").isVisible(), i === 3)
      if (i < 3) await press(button("Suite"))
    }
    assert.equal(await page.locator(".adaptive-result:visible").innerText(), "64 bâtonnets")
    await press(button("Revoir"))
    assert.match(await page.locator("[data-adaptive-frame]:visible").innerText(), /Étape 1 sur 3/)
  } else {
    await first.fill("48+10=58")
    await first.press("Enter")
    await page.keyboard.type("58+6=63")
    await page.setViewportSize({ width: 768, height: 1024 })
    await stage("paper")
    await page.setViewportSize({ width, height: 900 })
    await stage("paper")
    await move(button("Bâtonnets"))
    await stage("sticks")
    await move(button("Calcul"))
    const before = await token()
    await answer.fill("64")
    await answer.press("Enter")
    assert.equal(await token(), before)
    assert.ok(await pad.isHidden())
    await send()
    await stage("success")
  }
  await page.close()
  return width
}

async function run() {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    const widths = []
    for (const [width, email] of Object.entries(data.users)) widths.push(await exercise(browser, Number(width), email))
    console.log(JSON.stringify(widths))
  } finally {
    await browser.close()
  }
}
run().catch(error => { console.error(error); process.exitCode = 1 })
