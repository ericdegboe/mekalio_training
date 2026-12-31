const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")

const movements = {
  "M-CE1-M07": "Voir la petite aiguille",
  "M-CP2-G02": "Poser la règle",
  "M-CM1-N03": "Découper en 3 parts",
  "M-CM1-N07": "Marquer la graduation à 4 pas du début",
  "M-CE2-N08": "Placer le point sur le trait 2",
  "M-CE2-G02": "Marquer la graduation 2",
  "M-CE2-G04": "Poser l’équerre sur A",
  "M-CE2-G05": "Placer la pointe",
  "M-CE2-G06": "Montrer le pli proposé",
  "M-CM1-G01": "Glisser le même bord",
  "M-CM1-G03": "Ouvrir le compas à 6 cm",
  "M-CM1-G05": "Déplacer le fanion à gauche",
  "M-CM1-G06": "Fixer en haut",
  "M-CM1-G07": "Lundi · 2 pas",
  "M-CM2-G01": "Colonne de H · 4",
  "M-CM2-G03": "Arc depuis A"
}

async function checkLayout(page, theme, code) {
  assert.equal(await page.locator("html[data-pupil-theme=" + theme + "]").count(), 1, code)
  assert.equal(await page.locator("header.pupil-header").count(), 1, code)
  const style = await page.evaluate(() => {
    const body = getComputedStyle(document.body)
    return { background: body.backgroundColor, font: body.fontFamily }
  })
  assert.equal(style.background, theme === "dark" ? "rgb(20, 20, 20)" : "rgb(255, 255, 255)")
  assert.match(style.font, /Nunito/)
  await page.locator("main img").evaluateAll(elements => Promise.all(elements.map(image => image.decode())))
  for (const width of [1280, 768, 390]) {
    await page.setViewportSize({ width, height: 900 })
    const name = [code, theme, width].join("-")
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), name)
    if (code === "M-CI-M03") {
      const cups = page.locator(".m-cup")
      await cups.first().waitFor()
      const sizes = await cups.evaluateAll(nodes => nodes.map(cup => cup.getBoundingClientRect().width))
      assert.equal(sizes.length, 6, name)
      assert.ok(Math.min(...sizes) >= 44 && Math.max(...sizes) - Math.min(...sizes) < 1, name)
    }
    if (code === "M-CI-G03") {
      const spots = page.locator("[data-tool=look_around] .g-sensor")
      await spots.first().waitFor()
      const boxes = await spots.evaluateAll(nodes => nodes.map(node => node.getBoundingClientRect().toJSON()))
      assert.equal(boxes.length, 8)
      assert.ok(boxes.every((box, i) => boxes.slice(i + 1).every(other =>
        box.right <= other.left || box.left >= other.right || box.bottom <= other.top || box.top >= other.bottom)), name)
      await page.getByRole("button", { name: "Regard", exact: true }).click()
      assert.deepEqual(await spots.evaluateAll(nodes => nodes.filter(node => node.ariaPressed === "true").map(node => node.ariaLabel)), ["Regard"])
      await page.getByRole("button", { name: "Regard", exact: true }).click()
    }
    if (code === "M-CP2-C06") {
      const plates = page.locator('.pupil-plates[data-plates="4"]')
      assert.equal(await plates.locator("img:visible").count(), width === 390 ? 2 : 1, name)
      if (width === 390) assert.ok((await plates.boundingBox()).height >= 290, name)
    }
    if (code === "CT-CE2-O01") {
      const scenes = page.locator(".pupil-scenes")
      assert.equal(await scenes.locator("img").count(), 3)
      assert.ok((await scenes.boundingBox()).height < 290, name)
    }
    if (process.env.MEKA_CAPTURE_CAHIER) {
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))))
      await page.screenshot({ path: process.env.MEKA_CAPTURE_CAHIER + "/" + name + ".png", fullPage: true })
    }
  }
  return 3
}

async function checkGesture(page, code, theme) {
  const row = page.locator(".pupil-gestures")
  const gesture = row.getByRole("button", { name: movements[code], exact: true })
  assert.ok(await gesture.isEnabled(), code)
  assert.doesNotMatch(await row.innerText(), /vérifi|corrig|solution|réponse|valider|confirmer|indice/i)
  if (code === "M-CM1-G03" || code === "M-CE2-G02") {
    const compass = code === "M-CM1-G03"
    const group = row.getByRole("group", { name: compass ? "Compas" : "Graduation" })
    const pills = group.locator("button")
    assert.deepEqual(await pills.allTextContents(),
      Array.from({ length: compass ? 13 : 6 }, (_, i) => compass ? (i + 1) + " cm" : String(i)))
    const boxes = await pills.evaluateAll(nodes => nodes.map(node => node.getBoundingClientRect().toJSON()))
    assert.ok(boxes.every(box => box.width >= 44 && box.height >= 44), code)
    assert.equal(new Set(boxes.map(box => box.top)).size, compass ? 2 : 1, code)
  }
  if (theme !== "dark") return

  const picture = page.locator(".pupil-board img").first()
  const initial = await picture.getAttribute("src")
  if (code === "M-CE2-G05") {
    await row.getByLabel("Colonne").selectOption("5")
    await row.getByLabel("Ligne").selectOption("5")
  }
  await Promise.all([page.waitForNavigation(), gesture.click()])
  assert.ok(await picture.getAttribute("src") !== initial, code + " must change the figure")
  if (code === "M-CE1-M07" || code === "M-CM1-N03") {
    const after = await picture.getAttribute("src")
    const label = code === "M-CE1-M07" ? "Voir la grande aiguille" : "Colorier jusqu’à la part 1"
    await Promise.all([page.waitForNavigation(), row.getByRole("button", { name: label, exact: true }).click()])
    assert.ok(await picture.getAttribute("src") !== after, code + " must update the figure on the second gesture")
  }
  if (code === "M-CM1-G03") {
    for (const name of ["Piquer en A", "Piquer en B", "Annuler", "Recommencer"]) {
      assert.ok(await row.getByRole("button", { name, exact: true }).isEnabled(), name)
    }
  }
  assert.equal(await page.locator("form[data-grading-form]").count(), 1, code)
  assert.equal(await page.locator("[data-pupil-table]:visible").count(), 0, code)
}

async function checkStatement(page, code) {
  const statement = page.locator(".pupil-statement")
  assert.equal(await statement.locator("[data-speak]").count(), 1, code)
  assert.equal(await page.locator(".pupil-answer-guide [data-speak]").count(), 0, code)
  const fields = page.locator(".pupil-fieldset")
  if (await fields.count() === 1) {
    assert.equal(await fields.locator("legend.pupil-visually-hidden").count(), code === "M-CE1-M05" ? 0 : 1, code)
    assert.equal(await fields.locator("[data-speak]").count(), 0, code)
    if (await fields.locator("input[type=radio]").count()) {
      assert.equal(await fields.locator(".pupil-answer-guide").count(), 0, code)
    }
  }
  const expected = {
    "CT-CI-O01": "Cherche le panier sans anse rempli de mangues. Regarde bien.",
    "R-CI-D13": "Écoute la devinette. Choisis le bon mot. On joue avec des graines dans des trous. Quel mot choisir ?",
    "R-CE1-T04": "Combien de graines contient le bol à prendre ?",
    "R-CM1-T05": "Pour quelle étape faut-il regarder le modèle pour connaître la place du motif ?"
  }[code]
  if (!expected) return
  assert.deepEqual(await page.evaluate(() => window.spokenForTest), [expected], code)
  await statement.locator("[data-speak]").click()
  assert.deepEqual(await page.evaluate(() => window.spokenForTest), [expected, expected], code)
  if (code === "R-CE1-T04" || code === "R-CM1-T05") {
    assert.equal((await statement.innerText()).trim(), expected)
    assert.equal(await page.locator(".pupil-reading").count(), 0, code)
    assert.equal(await page.getByText("À toi", { exact: true }).count(), 0, code)
    assert.equal(await page.locator("main").evaluate((root, question) =>
      [...root.querySelectorAll("*:not(.pupil-visually-hidden)")].filter(node =>
        !node.children.length && node.textContent.trim() === question).length, expected), 1, code)
  }
}

async function checkCourse(page, code, theme) {
  const example = page.locator(".pupil-example")
  assert.equal(await example.locator("[data-speak]").count(), 1, code)
  const lines = await example.locator("[data-speak-text]").allTextContents()
  assert.ok(lines.length >= 2, code)
  const start = await page.evaluate(() => window.spokenForTest.length)
  await example.locator("[data-speak]").click()
  const readings = await page.evaluate(index => window.spokenForTest.slice(index), start)
  assert.equal(readings.length, 1, code)
  const speech = readings[0]
  if (code === "M-CP2-M03") {
    assert.equal(speech, "Rokia remplit la bassine vide avec toute cette eau. Combien de litres contient la bassine pleine ? " +
      "Je regarde la marque sur une bouteille. Chaque bouteille apporte 1 litre. Je compte 4 bouteilles pleines. " +
      "La bassine contient 4 litres.")
  }
  for (const line of lines) {
    const words = line.match(/\p{L}{3,}/gu)
    if (words) assert.ok(words.every(word => speech.includes(word)), code + " " + line)
  }
  if (code === "M-CE2-G04") assert.equal(await example.locator(".pupil-drawing").count(), 1)
  if (["M-CP2-M03", "M-CP2-C06", "CT-CE1-O01", "CT-CE2-O01"].includes(code)) {
    const pictures = await page.locator("#planche img").evaluateAll(elements => elements.map(el => el.src))
    assert.ok(pictures.length > 0, code)
    for (const src of pictures) {
      const svg = Buffer.from(src.split(",")[1], "base64").toString()
      assert.ok(svg.includes("pupil-satin-") && svg.includes("data:image/png;base64,"), code)
    }
  }
  const counts = { "M-CP2-N01": [35], "M-CM2-G12": [1, 6], "M-CM2-G13": [8, 8] }[code]
  if (counts) {
    for (const [step, expected] of counts.entries()) {
      if (step) {
        await page.getByRole("link", { name: "Voir la démarche" }).click()
        await page.getByRole("link", { name: "Revenir au départ" }).waitFor()
      }
      const drawing = page.locator("#planche img").first()
      const src = await drawing.getAttribute("src")
      const svg = Buffer.from(src.split(",")[1], "base64").toString()
      const objects = svg.match(/<use [^>]*href="#pupil-satin-[^>]+>/g) || []
      assert.equal(objects.length, expected, code)
      if (code === "M-CM2-G13") {
        assert.equal(objects.filter(tag => tag.includes("sepia(")).length, 1, code)
        assert.equal(svg.includes('r="31"'), Boolean(step), code)
      }
    }
  }
  if (code === "M-CM2-G03" && theme === "dark") {
    const figure = page.locator("#planche img").first()
    const first = await figure.getAttribute("src")
    await page.getByRole("link", { name: "Voir la construction" }).click()
    await page.getByRole("link", { name: "Revenir au départ" }).waitFor()
    assert.ok(first !== await figure.getAttribute("src"))
  }
}

async function main() {
  const input = JSON.parse(readFileSync(0, "utf8"))
  const origin = `http://127.0.0.1:${input.port}`
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  try {
    const page = await browser.newPage({ locale: "fr-FR" })
    page.setDefaultTimeout(10000)
    const errors = []
    page.on("pageerror", error => errors.push(error.message))
    await page.route("**/*", route => route.request().url().startsWith(origin + "/") ? route.continue() : route.abort())
    await page.addInitScript(() => {
      window.spokenForTest = []
      window.SpeechSynthesisUtterance = class { constructor(text) { this.text = text } }
      speechSynthesis.getVoices = () => [{ localService: true, lang: "fr-FR" }]
      speechSynthesis.speak = utterance => window.spokenForTest.push(utterance.text)
      if (location.search === "?decode-error") {
        const decode = HTMLImageElement.prototype.decode
        HTMLImageElement.prototype.decode = function() {
          return this.hasAttribute("data-pupil-repeats-table") ? Promise.reject(new Error("image")) : decode.call(this)
        }
      }
      window.tableFlash = false
      const checkTable = () => {
        const table = document.querySelector("[data-pupil-table]")
        if (table && getComputedStyle(table).display !== "none") window.tableFlash = true
        requestAnimationFrame(checkTable)
      }
      requestAnimationFrame(checkTable)
    })
    await page.goto(origin + "/eleve/connexion")
    await page.getByLabel("Adresse e-mail").fill(input.email)
    await page.getByLabel("Mot de passe").fill(input.password)
    await page.getByRole("button", { name: "Se connecter" }).click()
    await page.getByRole("button", { name: "Camille · CI" }).click()

    let checked = 0
    for (const theme of ["light", "dark"]) {
      if (theme === "dark") await page.getByRole("button", { name: "Activer le thème sombre" }).click()
      for (const unit of input.units) {
        const response = await page.goto(`${origin}${unit.path}`)
        assert.ok(response.ok(), unit.code)
        assert.equal(await page.locator("form[data-grading-form]").count(), 1, unit.code)
        assert.equal(await page.locator(".pupil-draft, [data-scratchpad], [data-draft-clear]").count(), 0, unit.code)
        const submit = unit.code === "M-CE1-M05" ? /^(Voir la mesure|Vérifier)$/ : "Vérifier"
        assert.equal(await page.getByRole("button", { name: submit, exact: true }).count(), 1, unit.code)
        checked += await checkLayout(page, theme, unit.code)
        await checkStatement(page, unit.code)

        if (unit.code === "M-CI-N03") {
          const bowl = page.getByRole("img", { name: "Un bol vide" })
          assert.ok((await bowl.boundingBox()).width >= 160)
          assert.equal(await page.locator("[data-pupil-native-board], [data-pupil-table], .pupil-gestures").count(), 0)
          assert.equal(await page.locator(".pupil-response input[inputmode=numeric]").inputValue(), "")
        } else if (unit.code === "M-CE1-C07") {
          assert.match(await page.locator(".pupil-statement").innerText(), /12 × 2/)
          assert.equal(await page.locator(".pupil-board, [data-pupil-table]").count(), 0)
          assert.match(await page.locator(".pupil-paper-note").innerText(), /cahier ou ton ardoise/)
        } else if (unit.code === "M-CE1-M05") {
          assert.equal(await page.locator("[data-pupil-table]").count(), 0)
        } else if (unit.code === "M-CM1-M01") {
          assert.match(await page.locator(".pupil-paper-note").innerText(), /tableau de conversion/)
          assert.equal(await page.locator(".pupil-exercise table, [data-comma]").count(), 0)
          assert.equal(await page.locator("[data-grading-form] input[name='answer[mesure]']").inputValue(), "")
        } else if (unit.subject !== "READ") {
          const table = page.locator("[data-pupil-table]")
          assert.equal(await table.count(), 1, unit.code)
          if (unit.code === "CT-CE1-A01" || unit.code === "CT-CE1-C02") {
            assert.ok(await table.isVisible(), unit.code)
            if (unit.code === "CT-CE1-C02") assert.equal(await page.locator(".pupil-board img").count(), 1)
          } else {
            await page.locator("[data-pupil-table-covered]").first().waitFor({ state: "attached" })
            assert.equal(await table.isVisible(), false, unit.code)
            assert.equal(await page.evaluate(() => window.tableFlash), false, unit.code)
          }
        }
        if (unit.code === "R-CI-D02" || unit.code === "R-CI-T02") {
          await page.locator(".pupil-choices svg").first().waitFor()
          assert.equal(await page.locator(".pupil-reading").count(), 0)
          if (unit.code === "R-CI-D02") {
            await page.locator(".pupil-letter-model svg path").waitFor()
            assert.equal(await page.locator(".pupil-choices svg").count(), 4)
          } else {
            assert.equal(await page.locator(".pupil-choices svg").count(), 8)
            assert.match(await page.locator(".pupil-statement").innerText(), /Je veux entendre la consigne/)
          }
        }
        if (unit.code === "M-CI-C05") {
          const fruit = page.locator('button[data-calc-action="strike"]')
          assert.equal(await fruit.count(), 15)
          assert.equal(await page.locator(".calc-rim:visible").count(), 0)
          await fruit.last().click()
          assert.equal(await fruit.last().getAttribute("aria-pressed"), "true")
        }
        if (unit.code === "M-CI-C07") {
          assert.equal(await page.locator(".calc-rim:visible").count(), 2)
          assert.equal(await page.locator(".calc-vessel:has(.calc-items.is-empty) .calc-rim:visible").count(), 1)
        }
        if (unit.code === "M-CI-M03") {
          await page.locator(".m-cup").last().click()
          assert.equal(await page.locator(".m-cup[aria-pressed=true]").count(), 1)
          await page.getByRole("button", { name: "Range les gobelets" }).click()
          assert.equal(await page.locator("[data-revealed=true] .m-cup:visible").count(), 6)
        }
        if (unit.code === "M-CM2-G05") {
          assert.equal(await page.locator(".pupil-board figcaption").innerText(), "Multiplie chaque longueur par 2.")
        }
        if (unit.code === "CT-CI-O01") {
          await page.locator("[data-pupil-native-board] [data-material-status=ready]").waitFor()
          const line = page.locator(".pupil-statement")
          await line.locator("[data-speak-text]").evaluateAll(nodes => {
            nodes.forEach(node => { node.textContent = "" })
            nodes[0].textContent = "16/14 · ★ ○ 2² 3³ 4 < 5 > 1"
          })
          await line.locator("[data-speak]").click()
          const spoken = await page.evaluate(() => window.spokenForTest.at(-1))
          assert.equal(spoken, "16 sur 14, étoile rond 2 au carré 3 au cube 4 est inférieur à 5 est supérieur à 1")
        }
        if (unit.code === "M-CE1-M05") {
          const measurement = page.locator(".pupil-measurement")
          if (!await measurement.count()) {
            assert.doesNotMatch(await page.locator(".pupil-exercise").innerHTML(), /17 cm/)
            await page.locator(".pupil-fieldset input[type=radio]").first().check()
            await page.getByRole("button", { name: "Voir la mesure" }).click()
          }
          assert.equal(await page.locator(".pupil-fieldset input[type=radio]").count(), 2)
          assert.equal(await page.locator(".pupil-fieldset input[type=radio]:checked").count(), 0)
          assert.ok(await measurement.isVisible())
          assert.match(await measurement.innerText(), /17 cm/)
        }
        if (movements[unit.code]) await checkGesture(page, unit.code, theme)
        if (unit.course) {
          const lesson = await page.goto(origin + unit.course)
          assert.ok(lesson.ok(), unit.code)
          checked += await checkLayout(page, theme, unit.code + "-course")
          await checkCourse(page, unit.code, theme)
        }
      }
    }
    const example = input.units.find(u => u.code === "M-CM2-G06")
    await page.goto(origin + example.path + "?decode-error")
    await page.locator("[data-pupil-board-failed] ~ [data-pupil-table]").waitFor()
    assert.deepEqual(errors, [])
    process.stdout.write(JSON.stringify({ checked }))
  } finally {
    await browser.close()
  }
}

main().catch(error => { process.stderr.write(error.stack); process.exitCode = 1 })
