const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")

const input = JSON.parse(readFileSync(0, "utf8"))
const origin = "http://127.0.0.1:" + input.port
const grades = ["CI (5–7 ans)", "CP2 (6–8 ans)", "CE1 (7–9 ans)", "CE2 (8–10 ans)", "CM1 (9–11 ans)", "CM2 (10–12 ans)"]
const capture = process.env.MEKA_CAPTURE_NAVIGATION
const results = { views: 0, illustrations: 0, errors: [] }

async function inspect(page, name, theme) {
  await page.waitForFunction(() => !document.querySelector('[data-material-status="loading"]'))
  await page.evaluate(async () => {
    await document.fonts.ready
    await Promise.all(Array.from(document.images, image => image.decode()))
  })
  assert.equal(await page.locator("html").getAttribute("data-pupil-theme"), theme, name)
  assert.equal(await page.locator(".pupil-header select, .pupil-tabs, [data-material-status=unavailable], #statut, [href*='statut=']").count(), 0)
  assert.equal(await page.locator("#classe").count(), await page.locator(".pupil-subjects").count())
  for (const width of [390, 768, 1280]) {
    const id = [name, theme, width].join("-")
    await page.setViewportSize({ width, height: 900 })
    await page.mouse.move(0, 0)
    const layout = await page.evaluate(async () => {
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
      const issues = []
      if (document.documentElement.scrollWidth > innerWidth) issues.push("page")
      const rows = ".pupil-category, .pupil-subject, .pupil-active-grade, .pupil-page-heading, .pupil-unit-title, .pupil-resume, .pupil-series, .pupil-profile-fields"
      for (const node of document.querySelectorAll(rows)) {
        const rect = node.getBoundingClientRect()
        if (rect.left < 0 || rect.right > innerWidth + 1 || node.scrollWidth > node.clientWidth + 1) issues.push(node.className)
      }
      const course = document.querySelector(".pupil-course")
      if (course) {
        const footer = course.querySelector("footer.pupil-actions")
        const button = footer.querySelector(".pupil-primary").getBoundingClientRect()
        const row = footer.getBoundingClientRect()
        if (document.querySelectorAll("main .pupil-surface").length !== 1 || footer !== course.lastElementChild)
          issues.push("lesson card")
        if (Math.abs(row.right - button.right) > 1 || (innerWidth < 760 && Math.abs(row.left - button.left) > 1))
          issues.push("lesson action")
      }
      const series = document.querySelector(".pupil-series")
      if (series) {
        const strip = series.getBoundingClientRect()
        const card = series.closest(".pupil-surface").getBoundingClientRect()
        if (["top", "left", "right"].some(edge => Math.abs(strip[edge] - card[edge]) > 1)) issues.push("progress edges")
        const steps = [...series.querySelectorAll("[data-step]")]
        const widths = steps.map(step => step.getBoundingClientRect().width)
        if (Math.max(...widths) - Math.min(...widths) > 1) issues.push("uneven segments")
        if (new Set(steps.map(step => getComputedStyle(step).backgroundColor)).size !== 3) issues.push("progress colors")
        const step = state => series.querySelector('[data-step="' + state + '"]')
        if (step("done").offsetHeight <= step("remaining").offsetHeight) issues.push("completed step")
        if (getComputedStyle(step("current"), "::after").content === "none") issues.push("current position")
      }
      const grid = document.querySelector(".pupil-categories")
      return { issues, columns: grid && getComputedStyle(grid).gridTemplateColumns.split(" ").length }
    })
    assert.deepEqual(layout.issues, [], id)
    if (layout.columns) assert.equal(layout.columns, width === 390 ? 1 : 2, id)
    if (capture) await page.screenshot({ path: capture + "/" + id + ".png", fullPage: true })
    results.views++
  }
}

async function checkImages(page) {
  // The phonemic category has no playable units yet. Check its cutout at
  // the authenticated artwork endpoint without showing an empty card.
  const images = await page.evaluate(async icons => Promise.all(icons.map(async ({ url }) => {
    const img = new Image()
    img.src = url
    await img.decode()
    const canvas = document.createElement("canvas")
    canvas.width = canvas.height = 128
    const ctx = canvas.getContext("2d")
    ctx.drawImage(img, 0, 0, 128, 128)
    const alpha = ctx.getImageData(0, 0, 128, 128).data.filter((_, i) => i % 4 === 3)
    return { art: img.naturalWidth, corners: [alpha[0], alpha[127], alpha.at(-128), alpha.at(-1)],
      clear: alpha.filter(a => a === 0).length, solid: alpha.filter(a => a > 250).length }
  })), input.artworks)
  for (const img of images) {
    assert.ok(img.art >= 256 && img.clear > 1500 && img.solid > 1000)
    assert.deepEqual(img.corners, [0, 0, 0, 0])
  }
  results.illustrations = images.length
}

async function visit(page, path) {
  const response = await page.goto(origin + path)
  assert.ok(response.ok(), path)
}

async function checkGrade(page, grade) {
  assert.equal(await page.getByLabel("Classe active").inputValue(), grade)
  assert.deepEqual(await page.locator("#classe option").allTextContents(), [...grades, "Tout le primaire"])
  assert.equal(await page.locator("#classe option:checked").count(), 1)
}

async function chooseGrade(page, grade) {
  await page.locator("[data-active-grade] button[hidden]").waitFor({ state: "attached" })
  await Promise.all([
    page.waitForResponse(res => new URL(res.url()).pathname === "/eleve/classe" && res.status() === 303),
    page.getByLabel("Classe active").selectOption(grade)
  ])
  await page.locator('#classe option[selected][value="' + grade + '"]').waitFor({ state: "attached" })
  await checkGrade(page, grade)
}

async function checkEarlySelection(page) {
  // Reproduce a fast choice on a slow connection, before the module is ready.
  let release
  const ready = new Promise(resolve => { release = resolve })
  const scripts = /\.js(?:\?.*)?$/
  const hold = async route => { await ready; await route.continue() }
  await page.route(scripts, hold)
  try {
    await page.goto(origin + "/eleve", { waitUntil: "commit" })
    await page.getByLabel("Classe active").selectOption("CE2")
  } finally {
    release()
    await page.unroute(scripts, hold)
  }
  await page.waitForLoadState()
  await page.getByRole("button", { name: "Changer de classe" }).click()
  await checkGrade(page, "CE2")
}

async function inspectSeries(page, retry) {
  const progress = page.getByRole("progressbar", { name: "Progression des exercices" })
  assert.equal(await progress.getAttribute("aria-valuetext"), "Exercice 2 sur 6")
  assert.equal(await progress.getAttribute("aria-valuenow"), "1")
  assert.equal(await progress.getAttribute("aria-valuemax"), "6")
  assert.doesNotMatch(await page.locator("main").innerText(), /Exercice 2 sur 6/)
  assert.equal(await page.getByText("Un nouvel essai", { exact: true }).count(), Number(retry))
  assert.deepEqual(await page.locator(".pupil-segments span").evaluateAll(nodes => nodes.map(n => n.dataset.step)),
    ["done", "current", "remaining", "remaining", "remaining", "remaining"])
  assert.equal(await page.getByRole("button", { name: "Vérifier", exact: true }).count(), 1)
}

async function signIn(browser, theme, email) {
  const page = await browser.newPage({ locale: "fr-FR" })
  page.setDefaultTimeout(10000)
  page.on("pageerror", error => results.errors.push(error.message))
  page.on("console", msg => { if (msg.type() === "error") results.errors.push(msg.text()) })
  page.on("response", res => { if (res.status() >= 400) results.errors.push([res.status(), new URL(res.url()).pathname]) })
  await page.route("**/*", route => route.request().url().startsWith(origin + "/") ? route.continue() : route.abort())
  await visit(page, "/eleve/connexion")
  await page.getByLabel("Adresse e-mail").fill(email)
  await page.getByLabel("Mot de passe").fill(input.password)
  await page.getByRole("button", { name: "Se connecter" }).click()
  if (theme === "dark") await page.getByRole("button", { name: "Activer le thème sombre" }).click()
  return page
}

async function checkDemo(browser, theme) {
  const page = await signIn(browser, theme, input.demo)
  assert.deepEqual(await page.locator(".pupil-profile-card strong").allTextContents(), grades)
  await inspect(page, "classes", theme)
  await page.getByRole("button", { name: grades[0] }).click()
  await checkGrade(page, "CI")
  for (const grade of ["CM2", "CE2", "CP2", "CM1", "CE1", "CI"]) {
    await chooseGrade(page, grade)
    assert.doesNotMatch(await page.locator("main").textContent(), /Démo/)
    assert.equal(await page.locator(".pupil-switch, #statut").count(), 0)
    if (grade === "CM2") await inspect(page, "classe-active", theme)
  }
  await page.close()
}

async function pathForTheme(browser, theme) {
  const page = await signIn(browser, theme, input.email)
  await page.getByRole("link", { name: "Espace parent" }).click()
  await page.locator(".pupil-parent-profile summary").first().click()
  await page.getByText("Ajouter un enfant", { exact: true }).click()
  assert.equal(await page.locator("[data-choose-grade]:visible").count(), 2)
  for (const field of await page.locator("[data-choose-grade]").all()) {
    assert.deepEqual(await field.locator("option").allTextContents(), grades)
  }
  await inspect(page, "parents", theme)
  await page.locator(".pupil-heading-back").click()
  await page.getByRole("button", { name: "Idriss · CP2" }).click()
  assert.equal(await page.locator(".pupil-resume").count(), 0)
  await checkGrade(page, "CP2")
  assert.equal(await page.locator(".pupil-subject progress[value='0']").count(), 3)
  await inspect(page, "accueil-vierge", theme)
  await page.locator(".pupil-subject").first().click()
  assert.equal(await page.locator(".pupil-current").innerText(), grades[1])
  assert.equal(await page.locator("select").count(), 0)
  await page.locator(".pupil-heading-back").click()
  await chooseGrade(page, "CM2")
  assert.equal(await page.locator(".pupil-switch summary").innerText(), "Idriss")
  await page.locator(".pupil-switch summary").click()
  await page.getByRole("button", { name: "Aminata · CI" }).click()
  await checkGrade(page, "CI")
  const resume = page.getByRole("link", { name: "Reprendre", exact: true })
  assert.equal(await resume.getAttribute("href"), input.resume)
  assert.match(await page.locator(".pupil-resume").innerText(), /3 \/ 6 exercices/)
  assert.deepEqual(await page.locator(".pupil-subject progress").evaluateAll(nodes => nodes.map(n => [n.value, n.max])),
    [[4, 34], [2, 30], [1, 10]])
  await inspect(page, "accueil", theme)
  await resume.click()
  assert.equal(await page.getByRole("progressbar").getAttribute("aria-valuetext"), "Exercice 4 sur 6")
  await page.locator(".pupil-wordmark").click()

  const shown = []
  for (const subject of ["READ", "CT", "MATH"]) {
    await page.locator('.pupil-subject[href*="matiere=' + subject + '"]').click()
    assert.equal(await page.locator(".pupil-unit-title").count(), 0)
    assert.equal(await page.locator(".pupil-current").innerText(), grades[0])
    assert.equal(await page.locator("select").count(), 0)
    const cards = page.locator(".pupil-category")
    assert.equal(await cards.count(), 5)
    for (const card of await cards.all()) {
      const domain = new URL(await card.getAttribute("href"), origin).searchParams.get("categorie")
      const icon = input.artworks.find(art => art.domain === domain)
      assert.equal(await card.locator("img").getAttribute("src"), icon.url)
      assert.equal(await card.locator("strong").innerText(), icon.title)
      shown.push(domain)
    }
    await inspect(page, subject, theme)
    if (subject !== "MATH") await page.locator(".pupil-heading-back").click()
  }
  assert.deepEqual(input.artworks.filter(a => !shown.includes(a.domain)).map(a => a.domain), ["phonological_awareness"])
  await checkImages(page)
  await page.locator('[href*="categorie=numbers_and_numeration"]').click()
  assert.equal(await page.locator(".pupil-unit").count(), 9)
  assert.equal(await page.locator(".pupil-category-heading .pupil-count").innerText(), "2 / 9 unités acquises")
  assert.equal(await page.locator(".pupil-continuity [rel=prev]").count(), 0)
  await inspect(page, "nombres-ci", theme)
  await page.locator(".pupil-continuity [rel=next]").click()
  assert.equal(new URL(page.url()).searchParams.get("classe"), "CP2")
  assert.equal(await page.locator(".pupil-unit").count(), 5)
  assert.equal(await page.locator(".pupil-continuity a").count(), 2)
  await inspect(page, "nombres-cp2", theme)
  await page.locator(".pupil-continuity [rel=prev]").click()
  assert.equal(await page.locator(".pupil-unit-status").filter({ hasText: "À revoir" }).count(), 1)
  assert.equal(await page.locator(".pupil-unit-status").filter({ hasText: "Acquise" }).count(), 2)
  await page.locator(".pupil-wordmark").click()
  await checkGrade(page, "CI")
  await chooseGrade(page, "tout")
  await page.locator(".pupil-subject").first().click()
  await page.locator('[href*="categorie=numbers_and_numeration"]').click()
  assert.equal(await page.locator(".pupil-unit").count(), 46)
  assert.equal(await page.locator(".pupil-continuity").count(), 0)
  await page.locator(".pupil-wordmark").click()
  await chooseGrade(page, "CI")
  await page.locator(".pupil-subject").first().click()
  await page.locator('[href*="categorie=numbers_and_numeration"]').click()
  await page.locator('.pupil-unit-title[href="' + input.course + '"]').click()
  await inspect(page, "cours", theme)
  // Check the intermediate width where a wrapped action used to fall back to the left.
  await page.setViewportSize({ width: 640, height: 900 })
  const start = page.getByRole("button", { name: "Reprendre les exercices" })
  const footer = await page.locator(".pupil-course footer").boundingBox()
  assert.ok(Math.abs((await start.boundingBox()).width - footer.width) < 1)
  await start.click()
  assert.equal(new URL(page.url()).pathname, input.exercise)
  await inspectSeries(page, false)
  await inspect(page, "exercice", theme)
  await page.locator(".pupil-heading-back").click()
  assert.equal(await page.locator("h1").innerText(), "Nombres et numération")
  await visit(page, input.retry)
  await inspectSeries(page, true)
  await inspect(page, "essai", theme)
  if (theme === "light") await checkEarlySelection(page)
  await page.close()
}

async function main() {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    for (const theme of ["light", "dark"]) {
      await checkDemo(browser, theme)
      await pathForTheme(browser, theme)
    }
    assert.deepEqual(results.errors, [])
    process.stdout.write(JSON.stringify(results))
  } finally {
    await browser.close()
  }
}

main().catch(error => { console.error(error); process.exitCode = 1 })
