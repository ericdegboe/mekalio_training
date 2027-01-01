const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")

async function listen(page, button) {
  const path = await button.getAttribute("data-stimulus")
  const loaded = page.waitForResponse(response => new URL(response.url()).pathname === path.split("?")[0])
  await button.click()
  const response = await loaded
  assert.equal(response.status(), 200)
  assert.match(response.headers()["content-type"], /^audio\/wav/)
  await page.locator("[data-stimulus][aria-pressed=true]").waitFor()
  assert.equal(await button.getAttribute("aria-pressed"), "true")
  assert.equal(await page.locator(".pupil-audio-message:visible, .pupil-option input:checked").count(), 0)
  await button.click()
  assert.equal(await button.getAttribute("aria-pressed"), "false")
}

async function checkCard(page, card, theme, totals) {
  const name = card.code + (card.retry ? "-retry-" : "-") + theme
  assert.equal(await page.locator("html").getAttribute("data-pupil-theme"), theme)
  assert.equal(await page.getByText("Un nouvel essai", { exact: true }).count(), Number(card.retry), name)
  await page.waitForFunction(() => !document.querySelector('[data-material-status="loading"]'))
  await page.evaluate(async () => {
    await document.fonts.ready
    await Promise.all(Array.from(document.images, img => img.decode()))
  })
  assert.equal(await page.locator('[data-material-status="unavailable"], .pupil-reading').count(), 0, name)
  assert.equal(await page.locator(".pupil-option:visible").count(), card.choices, name)
  assert.equal(await page.locator("form[data-grading-form]").count(), 1, name)
  assert.equal(await page.getByRole("button", { name: "Vérifier", exact: true }).count(), 1, name)
  const slots = await page.locator("[data-stimulus]:visible").evaluateAll(nodes =>
    nodes.map(node => Number(node.dataset.stimulus.match(/\/ecouter\/(\d+)\?tour=/)[1])).sort((a, b) => a - b))
  assert.deepEqual(slots, Array.from({ length: card.slots }, (_, i) => i), name)
  totals.slots += slots.length
  // The notebook may offer a separate set of markable cards above the response.
  const tiles = page.locator("#exercise-response .pupil-tile[data-kind]:not([data-kind=audio])")
  const pictures = await tiles.evaluateAll(nodes => nodes.map(tile => {
    const image = tile.querySelector("img.reading-satin")
    if (image) return {
      src: image.getAttribute("src"), presentation: image.dataset.presentation,
      direction: tile.querySelector(".reading-direction polygon") ? tile.dataset.direction : null
    }
    const drawing = tile.querySelector("svg")
    const host = tile.closest(".pupil-material")
    const data = JSON.parse(host.querySelector("script[data-exercise-material-target=input]").textContent)
    const index = [...host.querySelectorAll(".reading-tile")].indexOf(tile)
    return { drawing: drawing?.children.length && drawing.getBoundingClientRect().width ? data.tiles[index] : null }
  }))
  assert.deepEqual(pictures, card.pictures, name)
  assert.equal(await tiles.locator("img.reading-satin:visible, svg:visible:not(.reading-direction)").count(), pictures.length, name)
  totals.pictures += pictures.length
  totals.arrows += await tiles.locator(".reading-direction polygon:visible").count()
  const copies = page.locator(".listening-draft .pupil-tile[data-kind]")
  if (await copies.count()) {
    assert.equal(await copies.count(), pictures.length, name)
    assert.deepEqual(await copies.evaluateAll(cards => cards.map(c => c.dataset.direction || null)),
      pictures.map(p => p.direction || null), name)
    assert.equal(await copies.locator(".pupil-static-arrow:visible").count(), pictures.filter(p => p.direction).length, name)
  }
  for (const width of [360, 390, 768, 1280]) {
    await page.setViewportSize({ width, height: 900 })
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))))
    const issues = await page.evaluate(() => {
      const issues = []
      if (document.documentElement.scrollWidth > innerWidth) issues.push("page")
      for (const label of document.querySelectorAll(".pupil-option > span:last-child")) {
        if (label.getBoundingClientRect().height > parseFloat(getComputedStyle(label).lineHeight) + 1) issues.push(label.textContent)
      }
      for (const node of document.querySelectorAll(".pupil-option, [data-stimulus], .pupil-tile, .reading-direction")) {
        const rect = node.getBoundingClientRect()
        const parent = node.parentElement.getBoundingClientRect()
        if (rect.width < 43 || rect.height < 43 || rect.left < parent.left - 1 || rect.right > parent.right + 1 ||
          rect.top < parent.top - 1 || rect.bottom > parent.bottom + 1 || node.scrollWidth > node.clientWidth + 1) {
          issues.push([node.getAttribute("class"), rect.width, rect.height])
        }
      }
      for (const img of document.querySelectorAll(".pupil-tile .reading-satin[data-presentation=scene]")) {
        const photo = img.getBoundingClientRect()
        const style = getComputedStyle(img)
        const radii = [style.borderTopLeftRadius, style.borderTopRightRadius, style.borderBottomLeftRadius, style.borderBottomRightRadius]
        const height = img.clientWidth * img.naturalHeight / img.naturalWidth
        if (Math.abs(img.clientHeight - height) > 1 || radii.some(radius => parseFloat(radius) < 8) ||
            (document.documentElement.dataset.pupilTheme === "dark" && parseFloat(style.borderLeftWidth) < 1)) {
          issues.push(["photo", img.src, img.clientHeight, height, radii])
        }
        const arrow = img.parentElement.querySelector(".reading-direction polygon")
        if (!arrow) continue
        const box = arrow.getBoundingClientRect()
        const offset = (box.top + box.bottom - photo.top - photo.bottom) / 2
        if (box.left - photo.right < 8 || Math.abs(offset) > 1 || box.width < 16 || box.height < 28 ||
            box.right > img.parentElement.getBoundingClientRect().right || getComputedStyle(arrow).fill !== style.color) {
          issues.push(["arrow", img.src, box.left - photo.right, offset, box.width, box.height])
        }
      }
      return issues
    })
    assert.deepEqual(issues, [], name + "-" + width + " " + JSON.stringify(issues))
    if (process.env.MEKA_CAPTURE_VOICE) {
      await page.screenshot({ path: process.env.MEKA_CAPTURE_VOICE + "/" + name + "-" + width + ".png", fullPage: true, animations: "disabled" })
    }
    totals.views++
  }
}

async function main() {
  const input = JSON.parse(readFileSync(0, "utf8"))
  const origin = "http://127.0.0.1:" + input.port
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking", "--mute-audio"] })
  const errors = []
  const totals = { views: 0, pictures: 0, slots: 0, arrows: 0 }
  try {
    for (const [index, name] of input.profiles.entries()) {
      const page = await browser.newPage({ locale: "fr-FR" })
      page.setDefaultTimeout(10000)
      page.on("pageerror", error => errors.push(error.message))
      page.on("console", event => { if (event.type() === "error") errors.push(event.text()) })
      page.on("response", response => {
        if (response.status() >= 400) errors.push(response.status() + " " + new URL(response.url()).pathname)
      })
      page.on("requestfailed", request => errors.push(request.failure().errorText + " " + new URL(request.url()).pathname))
      await page.route("**/*", route => route.request().url().startsWith(origin + "/") ? route.continue() : route.abort())
      await page.goto(origin + "/eleve/connexion")
      await page.getByLabel("Adresse e-mail").fill(input.email)
      await page.getByLabel("Mot de passe").fill(input.password)
      await page.getByRole("button", { name: "Se connecter" }).click()
      await page.getByRole("button", { name: name + " · CI" }).click()
      for (const theme of input.themes) {
        if (theme === "dark") await page.getByRole("button", { name: "Activer le thème sombre" }).click()
        for (const unit of input.units) {
          const card = unit.cards[index]
          if (!card) continue
          const response = await page.goto(origin + unit.path)
          assert.ok(response.ok(), card.code)
          await checkCard(page, card, theme, totals)
          if (input.playback && theme === "light" && ["R-CI-T03-E01", "R-CI-L01-E01", "R-CP2-C01-E01"].includes(card.code)) {
            await listen(page, page.locator("[data-stimulus]").first())
            if (card.code === "R-CP2-C01-E01") await listen(page, page.locator(".pupil-audio-option button").first())
          }
          assert.deepEqual(errors, [], card.code + " " + errors.join(" "))
        }
      }
      await page.close()
    }
    process.stdout.write(JSON.stringify(totals))
  } finally {
    await browser.close()
  }
}

main().catch(error => { process.stderr.write(error.stack); process.exitCode = 1 })
