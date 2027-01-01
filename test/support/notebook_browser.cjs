"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_READING

async function openNotebook(browser, { name, grade, width, path, email, audio }) {
  const touch = width < 1000
  const height = { 360: 800, 390: 844, 768: 1024, 1280: 900 }[width]
  const page = await browser.newPage({ baseURL, viewport: { width, height },
    hasTouch: touch, isMobile: touch, colorScheme: "light", reducedMotion: "reduce" })
  page.setDefaultTimeout(5500)
  const errors = []
  page.on("pageerror", error => errors.push(error.message))
  page.on("response", r => { if (r.status() >= 400) errors.push(r.status() + " " + r.url()) })
  await page.route("**/*", route => route.request().url().startsWith(baseURL + "/") ? route.continue() : route.abort())
  const press = el => touch ? el.tap() : el.press("Space")
  const button = label => page.getByRole("button", { name: label, exact: true })
  const advance = label => Promise.all([page.waitForNavigation(), press(button(label))])
  const bar = page.locator("[data-tutor-bar]")
  const change = page.locator("button.message-switch")
  const tokens = page.locator("button.reading-token")
  const selected = () => page.locator(".pupil-choice-card input:checked").evaluateAll(elements => elements.map(el => el.id))
  async function choose(answer) {
    const groups = page.locator("[data-grading-form] fieldset")
    for (const [name, codes] of Object.entries(answer)) {
      const values = [codes].flat()
      if (Array.isArray(codes)) {
        const selected = groups.locator(`input[type=checkbox][name="answer[${name}][]"]:checked`)
        while (await selected.count()) await press(selected.first())
      }
      for (const index of values) {
        const element = page.locator("#" + name + "_option_" + index)
        if (!await element.isChecked()) await press(element)
        assert.ok(await element.isChecked())
      }
    }
  }
  async function act(locator) {
    const token = page.locator("[data-grading-form] input[name=turn]")
    const previous = await token.inputValue()
    const saved = await selected()
    await press(locator)
    await page.waitForFunction(t => document.querySelector("[data-grading-form] input[name=turn]")?.value !== t, previous)
    assert.deepEqual(await selected(), saved, "a draft action changed the form")
  }
  async function see(stage) {
    await page.evaluate(() => document.fonts.ready)
    assert.deepEqual(errors, [], stage)
    const defects = await page.evaluate(() => {
      const boxes = [document.documentElement, ...document.querySelectorAll(
        ".tutor-sheet, .reading-page, .reading-copy, .reading-row, .reading-strip, .pupil-choice-card, .reading-token, .adaptive-frame, .tutor-bar, .worksheet, .worksheet-entry, .material-target, .notebook-table, .notebook-answers")]
      return boxes.filter(el => el.clientWidth && el.scrollWidth > el.clientWidth + 1)
        .map(el => [el.className, el.scrollWidth, el.clientWidth])
    })
    assert.deepEqual(defects, [], stage + " horizontal overflow")
    const small = await page.locator(".pupil-choice-card, button.reading-token, button.message-switch, button.reading-history")
      .evaluateAll(items => items.flatMap(el => {
        const { width, height } = el.getBoundingClientRect()
        return width < 44 || height < 44 ? [[el.className, width, height]] : []
      }))
    assert.deepEqual(small, [], stage + " touch targets")
    assert.equal(await page.locator("[data-speak], [data-verdict], [data-automatic=true]" + (audio ? "" : ", [data-stimulus]")).count(), 0)
    if (capture) await page.screenshot({ path: capture + "/" + name + "-" + stage + ".png", fullPage: true })
  }

  await page.goto("/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(data.password)
  await advance("Se connecter")
  await press(button("Maya · " + grade))
  await page.locator(".pupil-home-heading").waitFor()
  await page.goto(path)
  return { page, touch, press, button, advance, bar, change, tokens, selected, choose, act, see }
}

async function fill({ page, choose }, answer) {
  for (const [name, value] of Object.entries(answer)) {
    const field = page.locator('[name="answer[' + name + ']"]')
    const sequence = page.locator('select[name="answer[' + name + '][]"]')
    const numerator = page.locator("#" + name + "_numerator")
    if (Array.isArray(value) && !(await sequence.count())) {
      await choose({ [name]: value })
    } else if (await numerator.count()) {
      const [a, b = ""] = value.split("/")
      await numerator.fill(a)
      await page.locator("#" + name + "_denominator").fill(b)
    } else if (await sequence.count()) {
      for (const [i, index] of value.entries()) await sequence.nth(i).selectOption(index)
    } else if (await field.first().getAttribute("type") === "radio") {
      await choose({ [name]: value })
    } else {
      await field.fill(value)
    }
  }
}

async function demonstration({ page, press, button, see }, user) {
  assert.equal(await page.locator("[data-grading-form], [data-adaptive-action]").count(), 0)
  assert.equal(await button("Je passe").count(), 0)
  assert.equal(await page.locator(".pupil-skip:focus").count(), 0)
  const skip = page.locator(".pupil-skip")
  if (await skip.count()) assert.equal(await skip.evaluate(el => getComputedStyle(el).clipPath), "inset(50%)")
  const attr = user.audio ? "decoding" : "worksheet"
  for (let i = 1; i <= 3; i++) {
    if (i > 1) await press(button("Suite"))
    assert.equal(await page.locator("[data-adaptive-frame]:visible [data-" + attr + "-stage='" + i + "']").count(), 1)
    await see("step" + i)
  }
  await press(button("Précédent"))
  await press(button("Suite"))
  assert.ok(await button("Essayer sur un nouvel exercice").isVisible())
}

async function run(exercise) {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    for (const user of data.users) {
      try { await exercise(browser, user) }
      catch (error) { throw new Error(user.name + " · " + error.stack) }
    }
    console.log(JSON.stringify(data.users.length))
  } finally { await browser.close() }
}

async function drag(page, source, target, touch = false) {
  const middle = async element => {
    const { x, y, width, height } = await element.boundingBox()
    return { x: x + width / 2, y: y + height / 2 }
  }
  const from = await middle(source)
  const to = await middle(target)
  if (!touch) {
    await page.mouse.move(from.x, from.y)
    await page.mouse.down()
    await page.mouse.move(to.x, to.y, { steps: 6 })
    await page.mouse.up()
    return
  }

  const client = await page.context().newCDPSession(page)
  const dispatch = (type, ...touchPoints) => client.send("Input.dispatchTouchEvent", { type, touchPoints })
  try {
    await dispatch("touchStart", from)
    for (let step = 1; step <= 6; step++) {
      const interpolate = key => from[key] + (to[key] - from[key]) * step / 6
      await dispatch("touchMove", { x: interpolate("x"), y: interpolate("y") })
    }
    await dispatch("touchEnd")
  } finally {
    await client.detach()
  }
}

module.exports = { openNotebook, drag, fill, demonstration, run: exercise => run(exercise).catch(error => { console.error(error); process.exitCode = 1 }) }
