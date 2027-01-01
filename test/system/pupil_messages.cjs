"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_MESSAGES

async function exercise(browser, width, email) {
  const mobile = width < 540
  const page = await browser.newPage({ baseURL, viewport: { width, height: mobile ? (width === 360 ? 800 : 844) : 900 },
    hasTouch: mobile, isMobile: mobile, colorScheme: "light" })
  const errors = []
  page.setDefaultTimeout(6000)
  page.on("pageerror", error => errors.push(error.message))
  page.on("response", response => { if (response.status() >= 400) errors.push(response.status() + " " + response.url()) })
  await page.route("**/*", route => route.request().url().startsWith(baseURL + "/") ? route.continue() : route.abort())
  const press = target => mobile ? target.tap() : target.click()
  const stage = async name => {
    await page.waitForLoadState("load")
    await page.evaluate(async () => {
      await document.fonts.ready
      await Promise.all(Array.from(document.images, img => img.decode()))
      window.scrollTo(0, 0)
    })
    assert.equal(await page.locator("html").getAttribute("data-pupil-theme"), "light")
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), name + " overflow")
    assert.ok(await page.evaluate(() => [...document.querySelectorAll(".message-table, .pupil-option, .message-switch")].every(el =>
      el.scrollWidth <= el.clientWidth + 1 && el.clientHeight >= 44)), name + " clipped")
    if (name !== "list") {
      assert.equal(await page.locator("[data-speak], [data-automatic=true], [data-verdict]").count(), 0)
      assert.doesNotMatch(await page.locator("body").innerText(), /À revoir|impression personnelle/)
    }
    assert.deepEqual(errors, [])
    if (capture) {
      // Let Chrome's transient touch highlight fade before saving the resting state.
      if (mobile && ["collapsed", "missing"].includes(name)) await page.waitForTimeout(200)
      await page.screenshot({ path: capture + "/" + name + "-" + page.viewportSize().width + ".png", fullPage: true })
    }
  }
  const form = page.locator("[data-grading-form]")
  const board = page.locator("[data-adaptive-board]")
  const sheet = page.locator(".tutor-sheet")
  const bar = page.locator("[data-tutor-bar]")
  const toggle = bar.locator("summary")
  const hint = bar.locator("[data-tutor-hint]")
  const notice = bar.locator("[data-tutor-notice]")
  const verify = form.getByRole("button", { name: "Vérifier" })
  const token = () => form.locator("input[name=turn]").inputValue()
  const scrollEnd = () => sheet.evaluate(el => { el.scrollTop = el.scrollHeight })
  const verifyFits = () => verify.evaluate(el =>
    el.getBoundingClientRect().bottom <= document.querySelector("[data-tutor-bar]").getBoundingClientRect().top)
  const checkBar = async open => {
    assert.equal(await bar.count(), 1)
    assert.equal(await toggle.isVisible(), true)
    assert.equal(await bar.evaluate(el => el.open), open)
    const box = await bar.boundingBox()
    const work = await sheet.boundingBox()
    const view = page.viewportSize()
    assert.equal(box.width, view.width < 540 ? view.width : (await page.locator("main").boundingBox()).width)
    assert.equal(box.x, (view.width - box.width) / 2)
    assert.equal(box.y + box.height, view.height)
    assert.equal(work.y + work.height, box.y)
    assert.ok((await toggle.boundingBox()).height >= 44)
    if (!open) assert.equal(box.height, 48)
    assert.ok(await bar.evaluate(el => el.scrollWidth <= el.clientWidth && el.querySelector(".tutor-message").scrollHeight <= el.querySelector(".tutor-message").clientHeight + 1))
    await scrollEnd()
    assert.ok(await verifyFits(), "Vérifier must remain above MEKA")
    assert.ok(await verify.evaluate(el => {
      const rect = el.getBoundingClientRect()
      return document.elementFromPoint(rect.x + rect.width / 2, rect.y + rect.height / 2) === el
    }))
  }
  const checked = () => form.locator("input:checked").evaluateAll(inputs => inputs.map(item => item.id))
  const mark = async (target, keyboard = false) => {
    const before = await checked()
    const old = await form.locator("input[name=turn]").inputValue()
    if (await target.locator("xpath=ancestor::td").count()) {
      // The name button spans the whole table row, including the words.
      await target.scrollIntoViewIfNeeded()
      const box = await target.boundingBox()
      const device = mobile ? page.touchscreen : page.mouse
      await device[mobile ? "tap" : "click"](box.x + box.width / 2, box.y + box.height / 2)
    } else if (keyboard) await target.press("Space")
    else await press(target)
    await page.waitForFunction(turn => document.querySelector("[data-grading-form] input[name=turn]")?.value !== turn, old)
    assert.deepEqual(await checked(), before)
  }
  const choose = (field, index) => press(form.locator('label[for="' + field + '_option_' + index + '"]'))
  const submit = async () => {
    await Promise.all([page.waitForNavigation(), press(form.getByRole("button", { name: "Vérifier" }))])
    await page.waitForLoadState("load")
  }
  await page.goto("/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(data.password)
  await Promise.all([page.waitForNavigation(), press(page.getByRole("button", { name: "Se connecter" }))])
  await press(page.getByRole("button", { name: "Maya · CE1" }))
  await page.locator(".pupil-home-heading").waitFor()
  await page.goto(data.course)
  await press(page.getByRole("button", { name: "Commencer les exercices" }))
  await page.locator(".notebook-heading").waitFor()
  assert.equal(new URL(page.url()).pathname, data.path)
  await stage("start")
  assert.ok(await bar.isHidden())
  const initial = await token()
  await press(verify)
  await checkBar(true)
  assert.equal(await notice.innerText(), "Choisis une réponse à chaque question.")
  assert.equal(await page.locator(":focus").getAttribute("id"), "event_option_0")
  assert.equal(await page.locator(".message-retry, .pupil-notice").count(), 0)
  await stage("missing")
  await choose("event", 0)
  await checkBar(false)
  await choose("judgement", 1)
  await choose("owner", 1)
  assert.ok(await bar.isHidden())
  assert.equal(await token(), initial)
  const bytes = await page.evaluate(() => performance.getEntriesByType("resource")
    .filter(entry => entry.initiatorType === "img").reduce((sum, entry) => sum + entry.decodedBodySize, 0))
  assert.ok(bytes > 0 && bytes < 100000, "Exercise illustrations: " + bytes + " bytes")
  assert.ok(await page.locator(".pupil-header h1").evaluate(el => el.offsetHeight < parseFloat(getComputedStyle(el).lineHeight) + 1))
  assert.equal(await form.getByRole("radio").count(), 6)
  assert.equal(await board.locator("button").count(), 2)
  assert.equal(await board.locator(".adaptive-actions, .is-marked").count(), 0)
  if (!mobile) {
    await page.setViewportSize({ width: 768, height: 1024 })
    await stage("start")
    assert.equal((await page.locator(".pupil-main").boundingBox()).width, 720)
    await page.setViewportSize({ width, height: 900 })
  }
  await press(page.getByRole("link", { name: "Retour aux exercices" }))
  await page.locator(".pupil-unit-title .pupil-spot-art").first().waitFor()
  await stage("list")
  await page.goto(data.path)

  await mark(board.locator(".message-author b").last())
  assert.match(await board.locator(".is-marked").innerText(), /Moussa/)
  await mark(board.locator(".message-words").last())
  assert.equal(await board.locator(".is-marked").count(), 0)
  assert.deepEqual(await checked(), [])
  await choose("event", 1)
  if (mobile) await choose("event", 0)
  else await form.locator("#event_option_1").press("ArrowLeft")
  assert.deepEqual(await checked(), ["event_option_0"])
  await mark(mobile ? board.locator(".message-words").first() : board.getByRole("button").first(), !mobile)
  if (!mobile) assert.equal(await page.locator(":focus").getAttribute("data-message-position"), "1")
  assert.equal(await board.locator("button[aria-pressed=true]").count(), 1)
  await stage("mark")
  await choose("judgement", 0)
  await choose("owner", 0)
  await submit()
  assert.deepEqual(await checked(), ["event_option_0", "judgement_option_0", "owner_option_0"])
  assert.equal(await board.locator(".message-line.is-marked").count(), 1)
  const retry = page.locator(".message-retry")
  assert.equal(await retry.count(), 1)
  assert.match(await hint.innerText(), /deux fois le même message/)
  const firstHint = await hint.innerText()
  const firstTurn = await token()
  assert.equal(await page.locator("main [data-adaptive-hint], .adaptive-previous, .pupil-notice").count(), 0)
  await page.evaluate(() => document.fonts.ready)
  assert.ok(await verifyFits(), "Vérifier should fit without scrolling after a wrong answer")
  await checkBar(true)
  await stage("progress")
  if (width === 360) {
    for (const height of [640, 830]) {
      await page.setViewportSize({ width, height })
      await checkBar(true)
      const top = (await verify.boundingBox()).y
      await press(toggle)
      assert.ok(Math.abs((await verify.boundingBox()).y - top) <= 1, "Folding moved the form at " + height)
      await press(toggle)
    }
    await page.setViewportSize({ width, height: 800 })
  }
  if (!mobile) {
    await page.setViewportSize({ width: 768, height: 1024 })
    await checkBar(true)
    await stage("progress")
    await page.setViewportSize({ width, height: 900 })
  }
  await sheet.evaluate(el => { el.scrollTop = 0 })
  assert.ok(await hint.isVisible(), "Scrolling must not dismiss the hint")
  await scrollEnd()
  const before = (await verify.boundingBox()).y
  await press(toggle)
  assert.ok(Math.abs((await verify.boundingBox()).y - before) <= 1, "Folding moved the answer")
  await checkBar(false)
  assert.ok(await retry.isVisible())
  if (mobile) await press(toggle)
  else await toggle.press("Space")
  await checkBar(true)
  if (!mobile) {
    await page.keyboard.press("Escape")
    await checkBar(false)
    await toggle.press("Enter")
  }
  assert.equal(await hint.innerText(), firstHint)
  assert.equal(await token(), firstTurn)
  assert.deepEqual(await checked(), ["event_option_0", "judgement_option_0", "owner_option_0"])
  const firstChoice = form.locator("#event_option_1")
  const choicePosition = (await firstChoice.boundingBox()).y
  await choose("event", 1)
  assert.ok(Math.abs((await firstChoice.boundingBox()).y - choicePosition) <= 1, "Changing a choice moved the form")
  assert.ok(await retry.isHidden())
  await checkBar(false)
  await stage("collapsed")
  await press(toggle)
  assert.equal(await hint.innerText(), firstHint)
  await mark(board.getByRole("button", { name: "Voir le tableau" }), !mobile)
  assert.ok(await retry.isHidden())
  await checkBar(false)
  assert.match(await board.locator("tr.is-marked").innerText(), /Afi/)
  await mark(board.getByRole("button", { name: "Voir les bulles" }), !mobile)
  assert.equal(await board.locator(".message-line.is-marked").count(), 1)
  await submit()
  assert.deepEqual(await checked(), ["event_option_1", "judgement_option_0", "owner_option_0"])
  assert.ok(await retry.isVisible())
  assert.match(await board.locator("tr.is-marked").innerText(), /Afi/)
  await checkBar(true)
  assert.ok((await board.locator(".message-instruction").boundingBox()).y >= 0, "Table instruction clipped")
  await stage("table")
  const tableHint = await hint.innerText()
  await mark(board.locator("td .message-words").last())
  assert.match(await board.locator("tr.is-marked").innerText(), /Moussa/)
  await checkBar(false)
  await press(toggle)
  assert.equal(await hint.innerText(), tableHint)
  await choose("event", 0)
  await choose("judgement", 1)
  await choose("owner", mobile ? 0 : 1)
  await submit()
  assert.equal(await bar.count(), 0)
  if (mobile) {
    const frame = page.locator("[data-adaptive-frame]:visible")
    for (const [i, name] of ["Afi", "Moussa", "Moussa"].entries()) {
      assert.equal(await frame.locator(".is-marked .message-author b").innerText(), name)
      assert.equal(await frame.locator("button.message-target").count(), 0)
      await stage("demo-" + (i + 1))
      if (i < 2) await press(page.getByRole("button", { name: "Suite" }))
    }
    assert.equal(await frame.locator(".adaptive-result").innerText(), "L’avis de Moussa")
    assert.ok(await page.getByRole("button", { name: "Essayer sur un nouvel exercice" }).isVisible())
  } else {
    await page.getByText("Ce que tu peux retenir").waitFor()
    assert.deepEqual(await page.locator(".message-recap .message-bubble b").allTextContents(), ["Ce qui s’est passé", "L’avis de Moussa"])
    assert.equal(await page.locator(".message-recap button, .message-retry, .message-instruction").count(), 0)
    await stage("success")
  }
  assert.equal(await form.count(), 0)
  await press(page.getByRole("button", { name: mobile ? "Essayer sur un nouvel exercice" : "Continuer", exact: true }))
  await page.getByRole("heading", { name: "Après la partie" }).waitFor()
  assert.ok(await bar.isHidden())
  assert.equal(await hint.textContent(), "")
  assert.deepEqual(await checked(), [])
  assert.equal(await board.locator(".is-marked, .message-table").count(), 0)
  assert.match(await board.innerText(), /Le gardien a arrêté le ballon/)
  assert.doesNotMatch(await page.locator("main").innerText(), /danse|Afi|Moussa/)
  assert.equal(await page.locator(".message-author img").count(), 2)
  await stage("football")
  if (!mobile) {
    await page.setViewportSize({ width: 768, height: 1024 })
    await stage("football")
    await page.setViewportSize({ width, height: 900 })
  }
  const nameChoice = name => press(form.locator("label").filter({ hasText: name }))
  await choose("event", 1)
  await choose("judgement", 0)
  await nameChoice("Amadou")
  await submit()
  assert.equal(await board.locator(".message-scene").count(), 1)
  assert.ok(await retry.isVisible())
  assert.equal((await checked()).length, 3)
  await checkBar(true)
  const footballHint = await hint.innerText()
  await stage("football-retry")
  await submit()
  await checkBar(true)
  assert.match(await notice.innerText(), /déjà essayé/)
  assert.ok(await hint.isHidden())
  assert.equal(await page.locator(".pupil-notice").count(), 0)
  await choose("event", 0)
  await checkBar(false)
  await press(toggle)
  assert.equal(await hint.innerText(), footballHint)
  assert.ok(await notice.isHidden())
  await submit()
  assert.equal(await board.locator(".message-scene").count(), 1)
  await mark(board.locator(".message-words").last())
  await checkBar(false)
  await mark(board.getByRole("button", { name: "Voir le tableau" }))
  assert.match(await board.locator("tr.is-marked").innerText(), /Aminata/)
  await stage("football-table")
  await mark(board.getByRole("button", { name: "Voir les bulles" }))
  await choose("judgement", 1)
  if (!mobile) await nameChoice("Aminata")
  await submit()
  assert.equal(await bar.count(), 0)
  if (mobile) {
    const frame = page.locator("[data-adaptive-frame]:visible")
    for (const [i, name] of ["Amadou", "Aminata", "Aminata"].entries()) {
      assert.equal(await frame.locator(".is-marked .message-author b").innerText(), name)
      assert.doesNotMatch(await frame.innerText(), /danse|Afi|Moussa/)
      await stage("football-demo-" + (i + 1))
      if (i < 2) await press(page.getByRole("button", { name: "Suite" }))
    }
    assert.equal(await frame.locator(".adaptive-result").innerText(), "L’avis d’Aminata")
  } else {
    await page.getByText("Ce que tu peux retenir").waitFor()
    assert.deepEqual(await page.locator(".message-recap .message-bubble b").allTextContents(), ["Ce qui s’est passé", "L’avis d’Aminata"])
    assert.equal(await page.locator(".message-recap button, .message-retry, .message-instruction").count(), 0)
    await stage("football-success")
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
