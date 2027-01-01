const assert = require("node:assert/strict")
const { readFileSync } = require("node:fs")
const { chromium } = require("../../script/local_playwright.cjs")

const drawingSteps = {
  "M-CE1-P02": ["Faire un tour de partage", "Faire un tour de partage"],
  "M-CE2-M08": ["Replacer le coin", "Couvrir la surface"],
  "M-CE2-P09": ["+ Un banc", "+ Un banc", "− Retirer"],
  "M-CM1-M05": ["Découper la pointe", "Faire glisser la pointe"],
  "M-CM1-M07": ["Prolonger le rayon", "Dérouler le fil", "Reporter un diamètre"],
  "M-CM1-M08": ["Cocher la rangée 1", "Soulever la couche"],
  "M-CM1-M11": ["Grouper 60 s", "Grouper 60 min"],
  "M-CM2-C03": ["À gauche × 10", "À droite × 10"],
  "M-CM2-G14": ["Tracer la base", "Tracer le cercle en A", "Tracer le cercle en B"],
  "M-CM2-M05": ["Trait A", "Accoler une copie"],
  "M-CM2-M10": ["+ 1 en largeur", "+ 1 en hauteur"],
  "M-CM2-M11": ["Parois", "Fond", "Dessus"],
  "M-CM2-M12": ["Trait B", "Soulever une couche"],
  "M-CM2-M13": ["Trait A", "Soulever un disque"],
  "M-CM2-M15": ["Bande", "Suivre le tour"],
  "M-CM2-M16": ["Trait B", "Écarter une couche"]
}

async function checkDrawing(page, key, form, noScript, save) {
  const board = page.locator("[data-inline-board]")
  const area = board.locator(".pupil-gestures")
  const image = () => board.locator(".pupil-drawing").first().getAttribute("src")
  const token = () => form.locator("input[name=turn]").inputValue()
  const initial = await image()
  const entry = form.locator("input[type=text]").first()
  if (key === "M-CM1-M11") assert.match(await page.locator(".pupil-statement").innerText(), /au moins 60/)
  if (!noScript) await entry.fill("9")

  async function move(name) {
    const before = await token()
    const button = area.getByRole("button", { name, exact: true })
    const result = page.waitForResponse(r => r.request().method() === "POST")
    await button.click()
    const response = await result
    assert.equal(response.status(), noScript ? 303 : 200, key + " " + name)
    assert.doesNotMatch(response.request().postData(), /answer(\[|%5B)/)
    if (!noScript) {
      await page.waitForFunction(old => document.querySelector("form[data-grading-form] input[name=turn]").value !== old, before)
      assert.equal(await entry.inputValue(), "9")
    }
    assert.notEqual(await token(), before)
    assert.equal(await form.locator("input[type=submit]:enabled").count(), 1)
    assert.equal(await page.locator(".pupil-guidance, .pupil-notice, .pupil-field-result").count(), 0)
    return image()
  }

  assert.doesNotMatch(await area.innerText(), /vérifi|corrig|solution|réponse|brouillon/i)
  if (key === "M-CM2-G14") {
    assert.equal(await area.getByRole("button", { name: /cercle/ }).count(), 0)
    await area.getByRole("combobox", { name: "Base en cm" }).selectOption("5")
  }
  const pictures = [initial]
  for (const name of drawingSteps[key]) {
    const updated = await move(name)
    assert.notEqual(updated, pictures.at(-1), key + " " + name)
    pictures.push(updated)
  }
  if (key === "M-CM2-G14") {
    assert.equal(await area.getByRole("combobox").inputValue(), "5")
    if (!noScript) assert.equal(await page.evaluate(() => document.activeElement.textContent.trim()), "Effacer le cercle en B")
    assert.match(await board.locator("figcaption").innerText(), /Distance AB 5 cm.*A 3 cm.*B 4 cm/)
  }
  if (key === "M-CM1-M08" || key === "M-CM2-M11") {
    assert.ok(await area.locator("button[aria-pressed=true]:enabled").count())
  }
  await save(key + "-gestes")
  assert.equal(await move("Annuler"), pictures.at(-2), key)
  assert.equal(await move("Recommencer"), initial, key)
}

async function main() {
  const input = JSON.parse(readFileSync(0, "utf8"))
  const origin = "http://127.0.0.1:" + input.port
  const browser = await chromium.launch({ channel: "chrome", args: ["--disable-background-networking"] })
  const errors = []
  let checked = 0
  try {
    for (const { mode, email, paths } of input.trials) {
      const noScript = mode === "nojs"
      const page = await browser.newPage({ locale: "fr-FR", viewport: { width: 1280, height: 900 }, javaScriptEnabled: !noScript })
      page.setDefaultTimeout(9000)
      page.on("pageerror", error => errors.push(error.message))
      page.on("response", response => { if (response.status() >= 400) errors.push(response.status() + " " + response.url().split("?")[0]) })
      page.on("console", message => { if (message.type() === "error") errors.push(message.text()) })
      await page.route("**/*", route => route.request().url().startsWith(origin + "/") ? route.continue() : route.abort())
      await page.goto(origin + "/eleve/connexion")
      await page.getByLabel("Adresse e-mail").fill(email)
      await page.getByLabel("Mot de passe").fill(input.password)
      const click = name => page.getByRole("button", { name, exact: true }).click()
      await click("Se connecter")
      await click("Maya · CI")
      if (mode === "dark") await click("Activer le thème sombre")
      const save = async name => {
        if (process.env.MEKA_CAPTURE_INSTRUMENTS)
          await page.screenshot({ path: process.env.MEKA_CAPTURE_INSTRUMENTS + "/" + name + "-" + mode + ".png", fullPage: true })
      }
      for (const [key, path] of Object.entries(paths)) {
        const paper = ["M-CE1-C09", "M-CE2-M01", "M-CE2-C04", "M-CM2-N06"].includes(key)
        if (noScript && !paper && !["M-CE1-M05", "M-CM2-G14", "R-CI-L01", "R-CI-T02"].includes(key)) continue
        const response = await page.goto(origin + path)
        assert.ok(response.ok(), key)
        await page.evaluate(() => document.fonts.ready)
        assert.equal(await page.locator("html").getAttribute("data-pupil-theme"), mode === "dark" ? "dark" : "light")
        const tool = page.locator(".pupil-tool")
        const form = page.locator("form[data-grading-form]")
        const answers = () => form.evaluate(el => [...new FormData(el)])
        assert.equal(await page.locator("[data-scratchpad], .pupil-draft, [data-draft-clear]").count(), 0)
        if (paper) {
          assert.match(await page.locator(".pupil-paper-note [data-speak-text]").innerText(), /cahier .*ardoise/)
          assert.equal(await form.locator("[type=submit]").count(), 1)
          assert.equal(await page.locator(".pupil-exercise input:not([type=hidden])").evaluateAll(inputs =>
            inputs.filter(input => !input.closest("[data-grading-form]")).length), 0)
        }
        if (drawingSteps[key]) {
          await checkDrawing(page, key, form, noScript, save)
        } else if (paper && noScript) {
          assert.ok(await form.isVisible())
          assert.equal(await page.locator(".pupil-tool:visible").count(), 0)
        } else if (key === "M-CE1-M05") {
          assert.doesNotMatch(await page.content(), /17\s*cm/)
          assert.equal(await form.locator("input[type=radio]").count(), 2)
          const drawing = await page.locator("img.pupil-drawing").getAttribute("src")
          assert.doesNotMatch(Buffer.from(drawing.split("base64,")[1], "base64").toString("utf8"), />A\s*·\s*15 cm|17\s*cm/)
          await form.locator("input[type=radio]").first().check()
          await click("Voir la mesure")
          await page.locator(".pupil-measurement").waitFor()
          assert.match(await form.innerText(), /Mon estimation · A[\s\S]*17\s*cm/)
          assert.equal(await form.locator("input[type=radio]").count(), 2)
          assert.equal(await form.locator("input[type=radio]:checked").count(), 0)
          assert.equal(await form.locator("input[name='answer[ecart]']").count(), 1)
          assert.equal(await form.getByRole("button", { name: "Vérifier" }).count(), 1)
        } else if (key.startsWith("R-")) {
          const example = page.locator(".pupil-example")
          const tiles = example.locator(".pupil-tile")
          assert.equal(await tiles.count(), 4)
          if (key === "R-CI-L01") {
            const scenes = tiles.locator("svg.reading-satin")
            assert.equal(await scenes.count(), 4)
            await scenes.evaluateAll(nodes => Promise.all(nodes.map(svg => {
              const picture = new Image()
              picture.src = svg.querySelector("image").getAttribute("href")
              return picture.decode()
            })))
            const player = noScript ? "audio[controls]" : "button[data-stimulus]"
            assert.equal(await example.locator(player).count(), 1)
          } else if (noScript) {
            await tiles.locator("img").evaluateAll(list => Promise.all(list.map(img => img.decode())))
            assert.equal(await tiles.locator("img").count(), 4)
          } else {
            await tiles.first().locator("svg").waitFor()
            assert.equal(await tiles.locator("svg").count(), 4)
          }
        } else if (key === "CT-CE1-O02") {
          const intersection = page.locator(".pupil-intersection")
          await form.locator('input[data-option="Terrain"]').check()
          assert.equal(await intersection.count(), 0)
          await form.locator('input[data-option="Soir"]').check()
          assert.equal(await intersection.innerText(), "Un ballon")
          await form.locator('input[data-option="Cour"]').check()
          assert.equal(await intersection.innerText(), "Un sifflet")
          assert.equal(await form.locator("input:checked").count(), 2)
        } else if (key === "M-CE2-G02" || key === "M-CE2-G05") {
          const image = () => page.locator("img.pupil-drawing").first().getAttribute("src")
          const initial = await image()
          if (key === "M-CE2-G02") {
            const label = "Marquer la graduation 2"
            await click(label)
            const selected = page.getByRole("button", { name: label, exact: true, pressed: true })
            await selected.waitFor()
            assert.equal(await selected.isEnabled(), false)
          } else {
            for (let i = 0; i < 2; i++) {
              await page.getByRole("combobox", { name: "Colonne" }).selectOption("1")
              await page.getByRole("combobox", { name: "Ligne" }).selectOption("1")
              await click("Placer la pointe")
              if (i === 0) await page.getByRole("button", { name: "Annuler" }).waitFor()
            }
            await page.getByText("Ton tracé est déjà à cet endroit.", { exact: false }).waitFor()
          }
          assert.notEqual(await image(), initial)
          await click("Annuler")
          await page.getByRole("button", { name: "Annuler" }).waitFor({ state: "detached" })
          assert.equal(await image(), initial)
        } else if (key === "M-CM2-G06") {
          const image = () => page.locator("img.pupil-drawing").first().getAttribute("src")
          const initial = await image()
          assert.equal(await page.getByRole("button", { name: "Tracer les trajets" }).count(), 0)
          await page.getByRole("combobox", { name: "Colonne" }).selectOption("12")
          await page.getByRole("combobox", { name: "Ligne" }).selectOption("3")
          await click("Placer A′")
          await page.getByRole("button", { name: "Tracer les trajets" }).waitFor()
          const active = page.locator(".pupil-gestures button[aria-pressed=true]")
          const contrast = await active.evaluate(button => {
            const style = getComputedStyle(button)
            const lightness = rgb => {
              const [r, g, b] = rgb.match(/\d+/g).map(Number).map(n => n <= 10 ? n / 3294.6 : ((n / 255 + .055) / 1.055) ** 2.4)
              return .2126 * r + .7152 * g + .0722 * b
            }
            const [dark, light] = [style.color, style.backgroundColor].map(lightness).sort((a, b) => a - b)
            return (light + .05) / (dark + .05)
          })
          assert.ok(contrast >= 4.5, key + " " + mode)
          const point = await image()
          assert.notEqual(point, initial)
          await click("Tracer les trajets")
          await page.getByRole("button", { name: "Masquer les trajets" }).waitFor()
          assert.notEqual(await image(), point)
          await save(key + "-trace")
          await click("Annuler")
          await page.getByRole("button", { name: "Tracer les trajets" }).waitFor()
          assert.equal(await image(), point)
          await click("Recommencer")
          await page.getByRole("button", { name: "Annuler" }).waitFor({ state: "detached" })
          assert.equal(await image(), initial)
        } else {
          const before = await answers()
          const requests = []
          const track = req => { if (req.method() === "POST" || req.resourceType() === "document") requests.push(req.method()) }
          page.on("request", track)
          if (key === "M-CE2-M01" || key === "M-CM2-N06") {
            assert.equal(await tool.count(), 0)
            assert.equal(await form.locator("input[name='answer[mesure]']").inputValue(), "")
          } else if (key === "M-CE1-C09") {
            await click("Passer aux unités")
            assert.equal(await tool.locator("output").innerText(), "À partager · 42 unités")
            await click("Annuler")
            await click("Faire un tour")
            await click("Faire un tour")
            assert.ok(await tool.getByRole("button", { name: "Faire un tour" }).isDisabled())
            await click("Passer aux unités")
            assert.equal(await tool.locator("output").innerText(), "À partager · 2 unités")
            await click("Recommencer")
            assert.equal(await tool.locator("output").innerText(), "À partager · 4 dizaines")
          } else if (key === "M-CE2-C04") {
            await click("Première partie · ajouter 10")
            await click("Deuxième partie · ajouter 1")
            const expression = tool.locator("output")
            assert.equal(await expression.innerText(), "2 × 10 + 2 × 1")
            await click("Annuler")
            assert.equal(await expression.innerText(), "2 × 10 + 2 × 0")
            await click("Recommencer")
            assert.equal(await expression.innerText(), "Ajoute des dizaines ou des unités.")
          } else {
            await tool.waitFor()
            if (key === "M-CM1-C01") {
              assert.equal(await page.locator("img.pupil-drawing").count(), 0)
              assert.match(await form.innerText(), /A · 64 \+ 28[\s\S]*B · 64 − 28/)
              const keys = tool.locator(".tool-calculator button")
              assert.equal(await keys.count(), 18)
              assert.ok(await keys.evaluateAll(keys => keys.every(k => k.offsetWidth >= 44 && k.offsetHeight >= 44)))
              const box = key => tool.locator('[data-key="' + key + '"]').boundingBox()
              assert.equal((await box("1")).x, (await box("0")).x)
              assert.equal((await box("3")).x, (await box(",")).x)
              assert.equal((await box("+")).x, (await box("=")).x)
              const output = tool.locator("output").first()
              assert.equal(await output.textContent(), "")
              await tool.getByRole("button", { name: "7", exact: true }).focus()
              await page.keyboard.type("36+28=/2=")
              assert.match(await output.textContent(), /64 ÷ 2 = 32/)
              await page.keyboard.type("7/0=")
              assert.match(await output.textContent(), /impossible/)
              await page.keyboard.type("0,2+0,1=")
              assert.match(await output.textContent(), /= 0,3$/)
            } else if (key === "M-CE2-M05") {
              assert.equal(await tool.locator(".tool-clock button").count(), 10)
              assert.ok(await tool.locator(".tool-clock button").evaluateAll(list => list.every(node => {
                const style = getComputedStyle(node)
                return ![style.borderTopColor, style.backgroundColor].includes("rgba(0, 0, 0, 0)") && node.offsetHeight >= 44
              })))
              await click("+ 10 s")
              assert.match(await tool.locator("output").innerText(), /9 h 9 min 53 s/)
              await click("− 10 s")
              const hands = () => tool.locator("svg line").evaluateAll(lines => lines.slice(60).map(l => l.getAttribute("transform")))
              const a = await hands()
              assert.equal(a.length, 3)
              await click("+ 1 s")
              const b = await hands()
              assert.ok(a.every((x, i) => x !== b[i]))
              await click("Annuler")
              assert.deepEqual(await hands(), a)
              await click("+ 1 min")
            } else if (key === "M-CE2-N08") {
              await click("Partager chaque bande en dix")
              assert.equal(await tool.locator(".is-cut span").count(), 50)
              await click("Ajouter une unité")
              await click("Ajouter un dixième")
              assert.equal(await tool.locator(".painted").count(), 11)
              await click("Recommencer")
              assert.equal(await tool.locator(".painted").count(), 0)
            } else if (key === "M-CM2-N03") {
              await click("Ligne 10, case 10")
              await tool.getByRole("button", { name: "Colorier une part" }).evaluate(btn => {
                for (let i = 0; i < 101; i++) btn.click()
              })
              const painted = tool.locator("button[aria-pressed=true]")
              assert.equal(await painted.count(), 100)
              await click("Retirer une part")
              assert.equal(await painted.count(), 99)
              await click("Annuler")
              assert.equal(await painted.count(), 100)
            }
          }
          assert.deepEqual(await answers(), before)
          page.off("request", track)
          assert.deepEqual(requests, [])
        }
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), key)
        await save(key)
        checked++
      }
      await page.close()
    }
    assert.deepEqual(errors, [])
    console.log(JSON.stringify({ checked }))
  } finally {
    await browser.close()
  }
}

main().catch(error => { console.error(error.message.slice(0, 1100), error.stack?.split("\n").slice(-3)); process.exitCode = 1 })
