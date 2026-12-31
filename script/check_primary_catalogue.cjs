'use strict'

const { chromium } = require('./local_playwright.cjs')
const assert = require('node:assert/strict')
const { readFileSync, mkdirSync } = require('node:fs')
const { join } = require('node:path')

async function run() {
  const data = JSON.parse(readFileSync(0, 'utf8'))
  assert.ok(Number.isInteger(data.port) && data.port > 0)
  const origin = `http://127.0.0.1:${data.port}`
  const viewport = { width: 1280, height: 960 }
  const browser = await chromium.launch({ channel: 'chrome', args: ['--disable-extensions', '--disable-background-networking'] })
  const issues = []
  const visited = []
  let phase = 'connexion'
  try {
    const context = await browser.newContext({ viewport, locale: 'fr-FR' })
    await context.route('**/*', route => {
      const url = new URL(route.request().url())
      if (url.origin === origin) return route.continue()
      issues.push(`${phase} · Requête hors origine · ${url.origin}`)
      return route.abort()
    })
    const page = await context.newPage()
    page.setDefaultTimeout(10000)
    page.on('pageerror', error => issues.push(`${phase} · ${error.message}`))
    page.on('console', message => { if (message.type() === 'error') issues.push(`${phase} · ${message.text()}`) })
    page.on('response', response => {
      if (response.status() >= 400) issues.push(`${phase} · HTTP ${response.status()} · ${new URL(response.url()).pathname}`)
    })
    page.on('requestfailed', request => {
      if (request.failure()?.errorText !== 'net::ERR_ABORTED') {
        issues.push(`${phase} · ${request.failure()?.errorText} · ${new URL(request.url()).pathname}`)
      }
    })

    await page.goto(origin + '/login')
    await page.locator('#email').fill(data.email)
    await page.locator('#password').fill(data.password)
    await page.getByRole('button', { name: 'Se connecter' }).click()
    await page.waitForURL(url => url.origin === origin && /^\/admin\/?$/.test(url.pathname))

    const go = async (path, label, theme, check) => {
      phase = `${theme} · ${label}`
      try {
        assert.equal((await page.goto(origin + path, { waitUntil: 'domcontentloaded' })).status(), 200)
        assert.equal(await page.locator('html').getAttribute('data-theme'), theme)
        await check()
        const fits = await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1)
        assert.ok(fits, 'débordement de la page')
        visited.push(phase)
      } catch (error) {
        issues.push(`${phase} · ${error.message.split('\n')[0]}`)
      }
    }

    const checkSource = async () => {
      const image = page.locator('.source-panel .pdf-frame img').first()
      await image.waitFor({ state: 'visible' })
      await page.waitForFunction(() => document.querySelector('.source-panel .pdf-frame img')?.naturalWidth >= 200, null, { timeout: 7000 })
      const coordinates = await page.evaluate(() => {
        const source = document.querySelector('.source-panel').getBoundingClientRect()
        const task = document.querySelector('.review-content').getBoundingClientRect()
        return source.left >= task.right - 1 && Math.abs(source.top - task.top) <= 120
      })
      assert.ok(coordinates, 'page PDF à côté de la fiche')
    }

    const checkFrame = async (frame, expected) => {
      await frame.scrollIntoViewIfNeeded()
      const content = frame.contentFrame().locator('main').last()
      await content.waitFor({ state: 'visible' })
      const face = await content.evaluate(main => ({
        text: main.innerText,
        route: location.hash.slice(1),
        width: document.documentElement.scrollWidth,
        viewport: innerWidth,
        dark: matchMedia('(prefers-color-scheme: dark)').matches,
        elements: main.querySelectorAll('svg, button, input, .sheet, table').length
      }))
      assert.equal(face.route, expected, 'référence du lecteur')
      assert.ok(face.text.trim().length > 30 && face.elements > 0, 'planche du lecteur')
      assert.ok(face.width <= face.viewport + 2, `débordement du lecteur (${face.width}/${face.viewport})`)
      assert.doesNotMatch(face.text, /\b(?:sound_[a-f0-9]+|math_declarative|reference_seed)\b/)
      return face
    }

    for (const [theme, label] of [['light', 'Clair']]) {
      await page.getByRole('group', { name: 'Thème de l’interface' }).getByRole('button', { name: label }).click()
      for (const [name, path] of Object.entries(data.pages)) {
        await go(path, name, theme, async () => {
          if (name === 'Synthèse') assert.equal(await page.locator('.matrix-cell').count(), 18)
          if (name === 'Validations') {
            const obsolete = data.obsolete || []
            assert.deepEqual(await page.locator('.review-issues article a.row-link').allTextContents(), obsolete)
            assert.equal(await page.locator('.review-issues article').count(), obsolete.length)
            assert.equal(await page.locator('.review-counts a').count(), 4)
            if (obsolete.length === 0) assert.match(await page.locator('#reserves').innerText(), /Aucune réserve/)
            else assert.deepEqual(await page.locator('.review-issues article p').allTextContents(),
              [101, 103, 105, 106, 108, 107, 111].map(id => `Écoute humaine en attente · réserve nº ${id}.`))
            assert.equal(await page.locator('.review-total strong').first().innerText().then(value => value.replace(/\s/g, '')), String(3294 - obsolete.length))
          }
          if (name === 'Brouillons') assert.equal(await page.locator('td[data-label="Statut"]').count(), 40)
          if (name === 'Réserve audio' || name === 'Pilote suspendu') {
            const proof = await page.locator('.review-proof[open]').innerText()
            assert.match(proof, /coeur-609-rc7/)
            assert.match(proof, name === 'Réserve audio' ? /Écoute humaine en attente · réserve nº 111/ : /révision modifiée, nouvelle validation requise/)
            assert.doesNotMatch(proof, /Entraînement autorisé/)
          }
          if (name === 'Justificatif') {
            await page.waitForFunction(() => document.querySelector('.source-panel .pdf-frame img')?.naturalWidth >= 200, null, { timeout: 7000 })
            await page.locator('.review-proof[open]').waitFor({ state: 'visible' })
            await page.locator('.review-proof').evaluate(node => node.scrollIntoView({ behavior: 'instant', block: 'center' }))
            assert.match(await page.locator('.review-proof').innerText(), /Astra a contrôlé séparément/)
          }
          if (data.screenshots && ['Validations', 'Brouillons', 'Justificatif'].includes(name)) {
            mkdirSync(data.screenshots, { recursive: true })
            await page.screenshot({ path: join(data.screenshots, `${theme}-${name}.png`), mask: [page.locator('.pdf-paper')], maskColor: '#dfe7ec' })
          }
          if (name.startsWith('Graphe')) {
            assert.equal(await page.locator('[data-count="nodes"]').textContent(), '549')
            assert.equal(await page.locator('.v2-map').getAttribute('data-view'), name.endsWith('3D') ? '3d' : '2d')
            const filter = page.locator('select[name="grade"]')
            await filter.selectOption('CM2')
            await page.locator('input[name="subject"][value="CT"]').uncheck()
            await page.locator('input[name="subject"][value="READ"]').uncheck()
            await page.waitForFunction(() => document.querySelector('[data-count="nodes"]').textContent === '61')
          }
        })
      }
      for (const row of data.records) {
        await go(row.unit, row.code, theme, async () => {
          await checkSource()
          assert.deepEqual(await page.locator('#exercices .unit-task > a').allTextContents(), row.order)
          if (row.optional) assert.match(await page.locator('.record-title').innerText(), /☆ Facultatif/)
          if (row.hold) assert.match(await page.locator('.record-title').innerText(), /Préparation orale[\s\S]*Hold strict/)
          if (row.course) {
            const holder = page.locator('#cours .sealed-reader')
            const frame = holder.locator('iframe')
            const face = await checkFrame(frame, row.course)
            assert.equal(face.dark, theme === 'dark', 'thème du lecteur')
            const levels = holder.locator('select')
            const next = await levels.locator('option').nth(1).getAttribute('value')
            await levels.selectOption(next)
            await frame.contentFrame().locator('html').evaluate((html, value) => new Promise((resolve, reject) => {
              let checks = 0
              const timer = setInterval(() => {
                if (html.ownerDocument.location.hash === '#' + value || ++checks > 100) {
                  clearInterval(timer)
                  if (checks > 100) reject(new Error('Palier non chargé'))
                  else resolve()
                }
              }, 20)
            }), next)
            await checkFrame(frame, next)
          }
        })
        await go(row.exercise, row.exerciseCode, theme, async () => {
          await checkSource()
          assert.equal(await page.locator('.private-answer[open]').count(), 0)
          assert.match(await page.locator('.resolved-task h2').innerText(), /Ce que voit l’élève/)
          const task = page.locator('.resolved-task')
          assert.doesNotMatch(await task.innerText(), /\b(?:sound_[a-f0-9]+|math_declarative|reference_seed)\b/)
          if (row.route) {
            const face = await checkFrame(task.locator('iframe'), row.route)
            assert.equal(face.dark, theme === 'dark', 'thème du lecteur')
          }
          if (row.drawing || row.hold) {
            const drawing = task.locator('img.sealed-reading-face')
            await drawing.scrollIntoViewIfNeeded()
            await page.waitForFunction(() => document.querySelector('.sealed-reading-face')?.naturalWidth > 0)
          }
          if (data.screenshots && row.capture) {
            mkdirSync(data.screenshots, { recursive: true })
            await page.screenshot({ path: join(data.screenshots, `${theme}-${row.code}.png`), mask: [page.locator('.pdf-paper')], maskColor: '#dfe7ec' })
          }
        })
      }
    }
    console.log(JSON.stringify({ passed: visited.length, issues, viewport, themes: 1 }))
    assert.deepEqual(issues, [])
  } finally {
    await browser.close()
  }
}

run().catch(error => { console.error(error.message); process.exitCode = 1 })
