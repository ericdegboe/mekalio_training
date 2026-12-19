// These are original exercises from the internal preview only. The trusted
// references stay in the test process and never enter the page's initial state.
const assert = require("node:assert/strict")
const path = require("node:path")
const {exercises, supports} = require("../config/meka/examples.json")

function checkProjection(state) {
  assert.equal(state.schema, "meka.exercise/2")
  assert.equal(state.interaction.kind, "fields")
  assert.equal(state.phase, "answer")
  assert.match(state.revision, /^[a-f0-9]{64}$/)
  const privateKeys = new Set(["source", "private", "expected", "reference", "answer", "controls", "solution",
    "steps", "explanation", "evidence", "printed", "correction", "student_work", "pedagogy", "model", "formula"])
  function visit(item) {
    if (!item || typeof item !== "object") return
    for (const [key, value] of Object.entries(item)) {
      assert.equal(privateKeys.has(key), false, state.code + " · propriété privée " + key)
      visit(value)
    }
  }
  visit(state)
}

async function checkSize(page, width, name) {
  await page.evaluate(() => document.fonts.ready)
  await page.locator(".practice-actions .primary").evaluate(el => el.scrollIntoView({block:"nearest"}))
  const sizes = await page.evaluate(() => {
    const selectors = "#lesson,.practice-frame,.practice-panel,.practice-field,.practice-actions,.practice-grid,.practice-table-wrap"
    const submit = document.querySelector(".practice-actions .primary").getBoundingClientRect()
    const panel = document.querySelector("#lesson").getBoundingClientRect()
    const coach = document.querySelector("#coach").getBoundingClientRect()
    const reachable = submit.top >= panel.top - 1 && submit.bottom <= coach.top + 1 && submit.left >= 0 && submit.right <= innerWidth
    return {width:innerWidth, reachable, overflow:[document.documentElement,...document.querySelectorAll(selectors)]
      .filter(el => el.scrollWidth > el.clientWidth + 1).map(el => [el.className, el.scrollWidth, el.clientWidth])}
  })
  assert.deepEqual(sizes,{width,reachable:true,overflow:[]}, name + " · " + JSON.stringify(sizes))
  if (process.env.MEKA_SCREENSHOTS) {
    await page.screenshot({path:path.join(process.env.MEKA_SCREENSHOTS, name + "-" + width + ".png")})
  }
}

async function inspect(browser, source, width, height) {
  const url = new URL(source.url())
  url.search = "?exemples_v2=1"
  const mobile = width <= 360
  const context = await browser.newContext({
    viewport:{width, height}, isMobile:mobile, hasTouch:mobile, locale:"fr-FR",
    serviceWorkers:"block", storageState:await source.context().storageState()
  })
  try {
    await context.route("**/*", route => new URL(route.request().url()).origin === url.origin ? route.continue() : route.abort())
    const page = await context.newPage()
    page.setDefaultTimeout(8000)
    const errors = []
    page.on("pageerror", e => errors.push(e.message))
    const click = locator => mobile ? locator.tap() : locator.click()
    const action = page.locator(".practice-actions .primary")
    const getResponse = () => page.waitForResponse(r => new URL(r.url()).pathname.endsWith("/programme/CM2-V2/pratique"))
    async function step(gesture, expectedStatus = 200) {
      const [response] = await Promise.all([getResponse(),gesture()])
      assert.equal(response.status(), expectedStatus, await response.text().then(s => s.slice(0,230)))
      if (expectedStatus === 422) {
        await page.locator(".practice-error").waitFor({ state:"visible" })
        return
      }
      const data = await response.json()
      await page.locator(".practice-frame:not([aria-busy]) .practice-title").waitFor()
      assert.equal(await page.locator(".practice-title").textContent(), data.prompt)
      return data
    }

    let state = await step(() => page.goto(url.href))
    assert.equal(await page.getByText("Vérifier mes acquis").count(),0)
    const seen = new Set()
    for (let i=0; i<exercises.length; i++) {
      checkProjection(state)
      const item = exercises.find(e => e.id === state.code)
      assert.ok(item && !seen.has(item.id), state.code)
      seen.add(item.id)
      const specs = state.interaction.fields
      const support = supports.find(s => s.id === item.support)
      const names = specs.map(f => f.id)
      assert.deepEqual(await page.locator(".practice-field").evaluateAll(nodes => nodes.map(n => n.dataset.field)), names)
      assert.ok(await action.isDisabled())
      if (support?.type === "texte_partage") {
        assert.equal(await page.locator(".practice-reading p").innerText(), support.text)
      }
      if (support?.type === "tableau") {
        assert.equal(await page.locator(".practice-cell").count(), support.missing_cells.length)
      }
      if (support?.type === "grille") {
        assert.equal(await page.locator(".practice-square.filled").count(), support.squares.length)
        assert.equal(await page.locator("button.practice-square").count(), support.columns * support.rows - support.squares.length)
      }
      const textInputs = item.private.controls.filter(c => c.mode === "revue")
      for (const spec of specs) {
        const control = item.private.controls.find(c => c.field === spec.id)
        const block = page.locator('[data-field="' + spec.id + '"]')
        const input = block.locator(".practice-input")
        const value = control.reference
        if (spec.type === "case_grille") {
          const [x,y] = value.at(mobile ? -1 : 0)
          const square = block.locator('button[data-x="' + x + '"][data-y="' + y + '"]')
          await click(square)
          assert.equal(await square.getAttribute("aria-pressed"),"true")
        } else if (spec.options.length) {
          if (spec.type === "choix" && specs.length === 1 && control.rule === "choix_unique") {
            const cards = block.locator(".practice-card")
            const wrong = spec.options.findIndex(label => label !== value)
            assert.ok(wrong >= 0)
            await click(cards.nth(wrong))
            const retry = await step(() => click(action))
            assert.equal(retry.status, "incorrect")
            assert.deepEqual(retry.interaction.fields, specs)
            assert.equal(await cards.nth(wrong).getAttribute("aria-pressed"), "true")
            const resumed = await step(() => page.reload())
            assert.deepEqual(resumed.interaction.fields, specs)
            assert.deepEqual(await cards.evaluateAll(nodes => nodes.map(n => n.getAttribute("aria-label"))), spec.options)
          }
          const sequence = [].concat(value)
          for (const [rank, entry] of sequence.entries()) {
            const pos = spec.indexing === "position_zero" ? entry : spec.options.indexOf(entry)
            const card = block.locator(".practice-card").nth(pos)
            await click(card)
            if (spec.type === "ordre" || spec.type === "passage") {
              assert.equal(await card.locator(".practice-rank").textContent(), String(rank+1))
              if (rank+1 < sequence.length) assert.ok(await action.isDisabled())
            }
          }
        } else {
          if (spec.cell) {
            const target = page.getByRole("button",{ name:"Remplir la case " + spec.label })
            await click(target)
            assert.ok(await input.evaluate(n => n === document.activeElement))
          }
          if (spec.type === "date_calendaire") {
            await input.fill("31/02/2024")
            await step(() => click(action),422)
            assert.equal(await input.inputValue(),"31/02/2024")
            const date = mobile ? value.replace(/(^|\/)0(\d)(?=\/)/g,"$1$2") : value
            await input.fill(date.replaceAll("/", " / "))
          } else if (spec.type === "expression") {
            await input.fill(value.replace("FCFA","F CFA"))
          } else if (spec.type === "fraction") {
            const [a,b] = value.split("/")
            await input.fill(a)
            await click(block.getByRole("button",{name:"Fraction",exact:true}))
            await input.pressSequentially(b)
          } else if (control.mode === "revue") {
            await input.fill(control === textInputs[0] ? "Une personne a arrosé la cour." : "Je cherche le tuyau et ses traces.")
          } else await input.fill(String(value).replace(".",","))
        }
      }
      await checkSize(page,width,state.code)
      const strict = specs.find(f => f.type === "fraction" && f.irreducible)
      const expression = specs.find(f => f.type === "expression")
      if (strict || expression) {
        const input = page.locator('[data-field="' + (strict || expression).id + '"] .practice-input')
        const correct = await input.inputValue()
        const wrong = strict ? correct.split("/").map(n => Number(n)*2).join("/") : correct.replace("×","+")
        await input.fill(wrong)
        const retry = await step(() => click(action))
        checkProjection(retry)
        assert.equal(retry.status,"incorrect")
        assert.equal(retry.errors,1)
        assert.equal(await input.inputValue(),wrong)
        await input.fill(correct)
      }
      const result = await step(() => click(action))
      assert.equal(result.phase,"complete",state.code)
      assert.equal(result.status,textInputs.length ? "review" : "correct",state.code)
      assert.deepEqual(result.interaction.fields, specs)
      if (specs.some(field => field.type === "date_calendaire")) assert.equal(result.errors, 0)
      assert.equal(await page.locator(".practice-field").count(),0)
      assert.equal(await page.locator(".practice-note").count() > 0,true)
      for (const spec of specs) assert.ok(await page.locator(".practice-note").first().innerText().then(t=>t.includes(spec.label)))
      if (support?.type === "tableau") {
        const resumed = await step(() => page.reload())
        assert.equal(resumed.code,result.code)
        assert.equal(resumed.phase,"complete")
        assert.deepEqual(resumed.submitted,result.submitted)
      }
      state = await step(() => click(action))
    }
    assert.equal(seen.size,exercises.length)
    assert.equal(state.index,1)
    assert.deepEqual(errors,[])
    console.log("OK · V2 · " + width + " × " + height + " · " + seen.size + " fiches, corrections, reprise et retour au début")
  } finally { await context.close() }
}

module.exports = async (browser,page) => {
  assert.ok(exercises.length >= 10 && exercises.length <= 15)
  for (const [width,height] of [[1280,860],[320,568],[360,640]]) await inspect(browser,page,width,height)
}
