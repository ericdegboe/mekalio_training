"use strict"

const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")
const data = JSON.parse(readFileSync(0, "utf8"))
const baseURL = "http://127.0.0.1:" + data.port
const capture = process.env.MEKA_CAPTURE_SUPPORTS
const limits = { P03: 4, P06: 3, P11: 4, P18: 3, P22: 4, P29: 3, P35: 2, P38: 3, P44: 2, P50: 3, P57: 3, P60: 3 }
const finalText = { P03: /10 \+ 2 = 12/, P06: /« la »/, P11: /64 bâtonnets/, P18: /prendre le cahier → ouvrir le sac/,
  P22: /8 jours/, P29: /L’avis de Moussa/, P35: /6 cm > 4 cm/, P38: /prénom Amadou/, P44: /n’est pas isocèle/,
  P50: /contredit le fait/, P57: /Seule Mariama/, P60: /les Aigles ont fait environ dix passages/ }
const choices = { P03: ["s1", "s3"], P06: ["s2"], P11: ["s1"], P18: ["s2"], P22: ["s1"], P29: ["s1"],
  P35: ["s1"], P38: ["s2"], P44: ["s1"], P50: ["keep", "s2"], P57: ["s2"], P60: ["s2", "s1"] }
const errors = []
let demonstrations = 0
let stage

async function verify() {
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    for (const [mode, email] of Object.entries(data.users)) {
      const page = await browser.newPage({ baseURL, viewport: { width: 1280, height: 940 } })
      page.setDefaultTimeout(8000)
      page.on("pageerror", error => errors.push(error.message))
      await page.route("**/*", route => route.request().url().startsWith(baseURL + "/") ? route.continue() : route.abort())
      page.on("response", r => { if (r.status() >= 400) errors.push(r.url() + " " + r.status()) })
      const click = name => page.getByRole("button", { name, exact: true }).click()
      const form = page.locator("[data-grading-form]")
      const board = page.locator("[data-adaptive-board]")
      const check = async (shot, small = false) => {
        stage = shot + " " + mode
        await page.waitForLoadState("load")
        await page.evaluate(async () => {
          await document.fonts.ready
          window.scrollTo(0, 0)
          await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
        })
        assert.equal(await page.locator("html").getAttribute("data-pupil-theme"), mode)
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), stage + " déborde")
        assert.ok(await page.evaluate(() => [...document.images].every(i => i.complete && i.naturalWidth > 0)), stage + " image absente")
        assert.deepEqual(errors, [])
        if (capture) await page.screenshot({ path: capture + "/" + shot + "-" + mode + ".png", fullPage: true })
        if (small && shot.startsWith("enfant-")) {
          await page.setViewportSize({ width: 375, height: 812 })
          await check(shot + "-mobile")
          await page.setViewportSize({ width: 1280, height: 940 })
        }
      }
      async function gesture(pattern) {
        const token = form.locator("input[name=turn], input[name=trace]")
        const previous = await token.inputValue()
        const action = board.getByRole("button", { name: pattern }).first()
        await action.click()
        await page.waitForFunction(old => document.querySelector(
          "[data-grading-form] input:is([name=turn],[name=trace])")?.value !== old, previous)
        assert.equal(await page.locator(".pupil-notice").count(), 0)
      }
      await page.goto("/login")
      await page.fill("#email", data.admin)
      await page.fill("#password", data.password)
      await page.click("button[type=submit]")
      await click(mode === "dark" ? "Sombre" : "Clair")
      await page.locator('a[href="/admin/supports"]').click()
      if (mode === "dark") await click("Activer le thème sombre")
      for (const lab of [true, false]) {
        if (!lab) {
          await page.goto("/eleve/connexion")
          await page.getByLabel("Adresse e-mail").fill(email)
          await page.getByLabel("Mot de passe").fill(data.password)
          await click("Se connecter")
          await click("Maya · CI")
          if (mode === "dark") await click("Activer le thème sombre")
        }
        for (const id of Object.keys(data.paths)) {
          const name = (lab ? "atelier-" : "enfant-") + id
          const path = lab ? data.pilots[id] + "?theme=" + mode : data.paths[id]
          stage = name + " " + mode + " démarrage"
          assert.equal((await page.goto(path)).status(), 200)
          await board.waitFor()
          assert.equal(await board.locator(".is-marked,.is-match,.adaptive-result").count(), 0, stage)
          assert.equal(await form.locator("input:checked").count(), 0)
          if (lab) assert.equal(await page.locator(".adaptive-tabs a").count(), 12)
          await check(name + "-initial", true)
          if (capture && lab) {
            const source = await page.locator('a[target="_blank"].adaptive-note').getAttribute("href")
            assert.ok(source.startsWith("/admin/"))
            assert.equal((await page.goto(source)).status(), 200)
            await page.waitForFunction(() => document.querySelector(".source-panel .pdf-frame img")?.naturalWidth >= 200)
            const left = await page.locator(".review-content").boundingBox()
            const right = await page.locator(".source-panel").boundingBox()
            assert.ok(right.x >= left.x + left.width - 1)
            assert.equal(await page.locator(".private-answer[open]").count(), 0)
            assert.equal(await page.locator("html").getAttribute("data-theme"), mode)
            await page.screenshot({ path: capture + "/catalogue-" + id + "-" + mode + ".png" })
            assert.equal((await page.goto(path)).status(), 200)
          }
          if (id === "P03" && lab) {
            await form.locator("#agrees_option_0").check()
            await form.locator("input[type=text]").fill("21")
            await click("Vérifier")
            await page.locator('.adaptive-decisions button[value="s2"]').click()
            assert.equal(await board.locator(".adaptive-blocks").first().locator("i").count(), 10)
            assert.equal(await board.locator(".adaptive-blocks").last().locator("i").count(), 2)
            await check(name + "-barres")
            assert.equal((await page.goto(path)).status(), 200)
          }
          for (let i = 1; i <= limits[id]; i++) {
            stage = [name, mode, i].join(" ")
            assert.equal(await page.locator("[data-adaptive-demo]").count(), 0)
            if (id === "P03") {
              await form.locator("#agrees_option_0").check()
              await form.locator("input[type=text]").fill("3")
            }
            if (id === "P06") await form.locator("#join_option_2").check()
            if (id === "P11") await form.locator("input[type=text]").fill("54")
            if (id === "P18") {
              await form.locator("#pick_option_2").check()
              await form.locator("#pick_option_3").check()
            }
            if (id === "P22") {
              const first = form.locator('input[name="answer[premier]"]')
              if (lab && i > 1) assert.equal(await first.inputValue(), "6")
              else await first.fill(lab ? "6" : "5")
              await form.locator('input[name="answer[jours]"]').fill("9")
            }
            if (id === "P29") {
              await form.locator("#event_option_1").check()
              await form.locator("#judgement_option_0").check()
              await form.locator("#owner_option_0").check()
            }
            if (id === "P35") {
              if (i > 1) assert.ok(await form.locator("input[name=repere][value=support]").isChecked())
              await form.locator("#ruban_option_1").check()
            }
            if (id === "P38" || id === "P57") await form.locator("#response_option_1").check()
            if (id === "P44") {
              if (i > 1) await form.locator('input[name=repere][value=support]').check()
              await form.locator("#isocele_option_0").check()
            }
            if (id === "P50") {
              if (i === 1) await form.locator("#broken_step_option_1").check()
              else assert.ok(await form.locator("#broken_step_option_1").isChecked())
              await form.locator("#problem_option_1").check()
            }
            if (id === "P60") {
              await form.locator("#quantity_kind_option_0").check()
              await form.locator("#reference_group_option_0").check()
              await form.locator("#reference_day_option_0").check()
            }
            await click("Vérifier")
            if (i === limits[id]) break
            if (lab) {
              await page.locator(".adaptive-decisions").waitFor()
              if (i === 1) await check(name + "-decision", true)
              const pick = choices[id][i - 1] || "keep"
              await page.locator('.adaptive-decisions button[value="' + pick + '"]').click()
            }
            await form.waitFor()
            if (i === 1 || choices[id][i - 1]) await check(name + "-aide" + i, true)
            if (id === "P03" && i === 2) {
              await gesture(/Délier/)
              assert.equal(await board.locator(".adaptive-loose i").count(), 12)
              await check(name + "-geste", true)
              await gesture(/Refaire le paquet/)
              assert.equal(await board.locator(".adaptive-pack").count(), 1)
            }
            if (i === 1 && id === "P06") {
              if (lab) {
                assert.equal(await board.locator(".is-masked").count(), 1)
                assert.doesNotMatch(await board.locator(".adaptive-letters").innerText(), /\bL\b/)
                await gesture(/Découvrir/)
                assert.equal(await board.locator(".is-masked").count(), 0)
              } else {
                await gesture(/Placer le repère/)
                await gesture(/Suivre la flèche/)
                assert.equal(await board.locator(".adaptive-letter.is-focused").innerText(), "A")
              }
              await check(name + "-geste")
            }
            if (i === 1 && id === "P11") {
              const field = form.locator("input[type=text]")
              await field.fill("5")
              for (const step of [/réunis/, /attache/, /Annuler/, /attache/]) await gesture(step)
              assert.equal(await field.inputValue(), "5")
              assert.equal(await page.locator("details.adaptive-previous:not([open])").count(), 1)
              assert.equal(await board.locator(".adaptive-pack").count(), 6)
              assert.equal(await board.locator(".adaptive-loose i").count(), 4)
              await check(name + "-geste", true)
            }
            if (i === 1 && id === "P18") {
              await form.locator("#pick_option_2").check()
              await gesture(/Ligne 2/)
              assert.ok(await form.locator("#pick_option_2").isChecked())
              assert.match(await board.locator(".is-marked").innerText(), /montre la boîte/)
              await check(name + "-geste", true)
            }
            if (i === 1 && id === "P22") {
              await gesture(/Avancer/)
              assert.equal(await board.locator(".is-pointed").innerText(), "6")
              await gesture(/Reculer/)
              assert.equal(await board.locator(".is-pointed").innerText(), "5")
            }
            if (i === 1 && id === "P29") {
              await gesture(/Afi/)
              assert.match(await board.locator("tr.is-marked").innerText(), /danseurs/)
            }
            if (i === 1 && id === "P35") {
              await form.locator("input[name=repere][value=support]").check()
              await gesture(/ruban A/)
              await gesture(/ruban B/)
              assert.equal(await board.locator(".adaptive-ribbon.is-cut").count(), 2)
              assert.equal(await board.locator(".adaptive-band span").count(), 5)
              await check(name + "-geste", true)
            }
            if (i === 1 && id === "P38") {
              if (lab) {
                await gesture(/mardi/)
                assert.match(await board.locator(".is-marked").innerText(), /Fatou/)
              } else {
                await gesture(/Ligne chant/)
                await gesture(/Colonne vendredi/)
                assert.equal(await board.locator(".is-match").innerText(), "Saliou")
              }
              await check(name + "-geste", true)
            }
            if (i === 1 && id === "P44") {
              const proof = form.locator('input[name=repere][value=support]')
              await proof.check()
              await gesture(/à 5 cm$/)
              assert.equal(await board.locator(".adaptive-opening").innerText(), "5")
              assert.equal(await board.locator(".adaptive-ruler button").count(), 12)
              await check(name + "-ouverture", true)
              for (const step of [/Piquer en A/, /à 4 cm$/, /Piquer en B/, /Relier/]) await gesture(step)
              assert.ok(await proof.isChecked())
              await check(name + "-geste", true)
            }
            if (id === "P50" && i === 2) {
              await gesture(/Observer l’étape 1/)
              assert.equal(await board.locator(".is-focused").count(), 2)
              await check(name + "-geste", true)
            }
            if (i === 1 && id === "P57") {
              await gesture(/Djeneba/)
              assert.match(await board.locator(".is-marked").innerText(), /enveloppe/)
              assert.match(await board.locator(".adaptive-quote").innerText(), /Elle lève un timbre/)
              await check(name + "-geste", true)
            }
            if (i === 2 && id === "P60") {
              if (lab) assert.equal(await board.locator(".adaptive-checklist").count(), 1)
              await gesture(/Groupe/)
              assert.match(await board.locator(".is-marked").innerText(), /Les Aigles/)
              await check(name + "-geste", true)
            }
          }
          const frames = page.locator("[data-adaptive-frame]:visible")
          await page.locator('.adaptive-player:not([hidden])').waitFor()
          await frames.first().waitFor()
          assert.equal(await form.count(), 0)
          for (let i = 1; i <= 3; i++) {
            assert.equal(await frames.count(), 1)
            assert.match(await frames.innerText(), new RegExp("Étape " + i + " sur 3"))
            if (!lab) assert.equal(await page.getByText("Essayer sur un nouvel exercice").isVisible(), i === 3)
            await check(name + "-demo" + i, i === 3)
            if (i < 3) await click("Suite")
          }
          assert.match(await frames.innerText(), finalText[id])
          await click("Revoir")
          assert.match(await frames.innerText(), /Étape 1 sur 3/)
          demonstrations++
          if (capture && !lab) {
            assert.equal((await page.goto(data.courses[id])).status(), 200)
            await page.locator(".pupil-course .pupil-course-copy").waitFor()
            await check(name + "-cours")
          }
        }
      }
      await page.close()
    }
    assert.deepEqual(errors, [])
    process.stdout.write(JSON.stringify({ demonstrations }))
  } finally {
    await browser.close()
  }
}

verify().catch(error => { console.error(stage, error); process.exitCode = 1 })
