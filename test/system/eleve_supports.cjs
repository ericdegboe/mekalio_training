const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")

async function main() {
  const input = JSON.parse(readFileSync(0, "utf8"))
  const origin = "http://127.0.0.1:" + input.port
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  let checked = 0
  const errors = []
  try {
    for (const trial of input.trials) {
      const page = await browser.newPage({ locale: "fr-FR", viewport: { width: 1280, height: 900 } })
      page.setDefaultTimeout(8000)
      page.on("pageerror", error => errors.push(error.message))
      await page.route("**/*", route => route.request().url().startsWith(origin + "/") ? route.continue() : route.abort())
      await page.goto(origin + "/eleve/connexion")
      await page.getByLabel("Adresse e-mail").fill(trial.email)
      await page.getByLabel("Mot de passe").fill(input.password)
      await page.getByRole("button", { name: "Se connecter" }).click()
      await page.getByRole("button", { name: "Camille · CI" }).click()
      const save = async name => {
        if (process.env.MEKA_CAPTURE_SUPPORTS)
          await page.screenshot({ path: process.env.MEKA_CAPTURE_SUPPORTS + "/" + name + ".png", fullPage: true })
      }
      for (const theme of ["light", "dark"]) {
        if (theme === "dark") await page.getByRole("button", { name: "Activer le thème sombre" }).click()
        for (const { code, ref, path, course } of trial.units) {
          for (const url of [path, course].filter(Boolean)) {
            const name = ref + (url === course ? "-cours-" : "-") + theme
            const response = await page.goto(origin + url)
            assert.ok(response.ok(), name + " " + response.status())
            await page.locator("main img").evaluateAll(imgs => Promise.all(imgs.map(image => image.decode())))
            assert.equal(await page.locator("html[data-pupil-theme=" + theme + "]").count(), 1, name)
            assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), name)
            const scope = page.locator(url === course ? ".pupil-example" : ".pupil-exercise")
            assert.equal(await scope.count(), 1, name)
            await save(name)
            if (code === "M-CI-C05") {
              const button = scope.locator("[data-calc-action=ten]")
              await button.waitFor()
              const initial = await scope.locator(".calc-story").innerText()
              for (const action of ["Vers 10", "Continuer", "Recommencer"]) {
                assert.equal(await button.innerText(), action)
                await button.click()
                assert.equal(await scope.locator(".calc-hole").innerText(), "?")
                assert.match(await scope.locator(".calc-sum").getAttribute("aria-label"), /= case à compléter/)
                assert.doesNotMatch(await scope.locator(".calc-help").innerText(), /[+=−]/)
                assert.equal(await scope.locator("input:checked").count(), 0)
                const story = await scope.locator(".calc-story").innerText()
                assert.equal(story === initial, action === "Recommencer")
                if (action === "Continuer") await save(name + "-fin")
              }
            } else if (code === "M-CE1-M04") {
              assert.equal(await scope.locator("[data-pupil-table]").count(), 0)
              assert.match(await scope.locator("img").first().getAttribute("alt"), /Poids en grammes, aucun/)
              assert.doesNotMatch(await scope.innerHTML(), /g à l’équilibre/)
            } else if (code === "CT-CM1-O01") {
              assert.equal(await scope.locator(".pupil-delivery img").count(), 1, name)
              assert.doesNotMatch(await scope.innerText(), /Ce que je vois|Parole entendue|Règle connue|Le sac est bleu/i)
              assert.match(await scope.innerText(), /Awa dit.*Le sac contient du riz/)
            } else if (code === "R-CI-D08") {
              assert.deepEqual(await scope.locator(".case-value").allTextContents(), ["L’", "enfant", "écoute", "l’", "histoire."])
              assert.equal(await scope.locator("input[type=checkbox]").count(), 5)
            } else if (code === "R-CP2-T03") {
              const count = url === course || ref.endsWith("E01") ? 1 : 2
              assert.equal(await scope.locator("img.pupil-drawing").count(), count, name)
              assert.doesNotMatch(await scope.innerText(), /[↙↘]/)
            } else if (["R-CM1-T03", "R-CM2-T02"].includes(code)) {
              assert.equal(await scope.locator("thead tr").count(), 2, name)
              assert.equal(await scope.locator("tbody td").count(), 16, name)
            } else {
              assert.equal(await scope.locator(".pupil-documents article").count(), 4, name)
              if (code === "R-CM1-T07" && url === course) {
                const copy = await scope.innerText()
                assert.match(copy, /À l’atelier » pose la bonne question\. Comment fermer un vêtement \?/)
                assert.doesNotMatch(copy, /À l’atelier » pose la bonne question\. Comment payer/)
              }
            }
            checked += 1
          }
        }
      }
      await page.close()
    }
    assert.deepEqual(errors, [])
    console.log(JSON.stringify({ checked }))
  } finally {
    await browser.close()
  }
}
main().catch(err => { console.error(err); process.exitCode = 1 })
