'use strict'
const { chromium } = require('../../script/local_playwright.cjs')
const { readFileSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')
const assert = require('node:assert/strict')
const data = JSON.parse(readFileSync(0, 'utf8'))
const origin = 'http://127.0.0.1:' + data.port
const path = name => join(data.dir, name)
const errors = []
const report = []
let phase = 'Connexion'
const check = (text, code) => {
  assert.doesNotMatch(text, /Sinon, vérifie si|Objet à rendre|Premier détail|Second détail|Conditions de départ/)
  if (code === 'CT-CE2-I02') {
    for (const line of ['change seulement la voile', 'moins de temps', 'La voile', 'La charge', 'Comparaison A', 'Comparaison B']) assert.ok(text.includes(line), line)
  }
  if (code === 'CT-CE2-A02') {
    for (const line of ['cahier', 'Fatou', 'Issa', 'Safi']) assert.ok(text.includes(line), line)
  }
}
async function run() {
  const browser = await chromium.launch({ channel: 'chrome', args: ['--disable-extensions', '--disable-background-networking'] })
  async function open() {
    const page = await browser.newPage({ locale: 'fr-FR', viewport: { width: 1280, height: 940 } })
    page.setDefaultTimeout(9000)
    await page.route('**/*', route => new URL(route.request().url()).origin === origin ? route.continue() : route.abort())
    page.on('pageerror', err => errors.push(phase + ' ' + err.message))
    page.on('response', r => { if (r.status() >= 400) errors.push(phase + ' HTTP ' + r.status() + ' ' + new URL(r.url()).pathname) })
    return page
  }
  async function inspect(page, row, course, theme) {
    phase = [row.code, course ? 'cours' : 'exercice', theme].join('-')
    assert.equal((await page.goto(origin + (course ? row.course : row.path))).status(), 200)
    assert.equal(await page.locator('html').getAttribute('data-theme'), theme)
    const image = page.locator('.source-panel .pdf-frame img').first()
    await image.waitFor({ state: 'visible' })
    await page.waitForFunction(() => document.querySelector('.source-panel .pdf-frame img')?.naturalWidth >= 200)
    const source = await page.locator('.source-panel').boundingBox()
    const body = await page.locator('.review-content').boundingBox()
    assert.ok(source.x >= body.x + body.width - 1 && Math.abs(source.y - body.y) <= 120)
    assert.equal(await page.locator('.private-answer[open]').count(), 0)
    const panel = page.locator(course ? '#cours' : '.resolved-task')
    const frame = panel.locator('.sealed-reader iframe, iframe.sealed-reader')
    let text
    if (row.route) {
      await frame.first().scrollIntoViewIfNeeded()
      const reader = frame.first().contentFrame().locator('main').last()
      await reader.waitFor({ state: 'visible' })
      const view = await reader.evaluate(main => ({
        route: location.hash.slice(1), width: document.documentElement.scrollWidth, space: innerWidth,
        dark: matchMedia('(prefers-color-scheme: dark)').matches, text: main.innerText
      }))
      assert.ok(view.width <= view.space + 2)
      assert.equal(view.dark, theme === 'dark')
      if (!course) assert.equal(view.route, row.route)
      text = view.text
      if (!course && row.uid === 'CT-CE2-I02') {
        assert.equal(await reader.locator('.ce2-factor [data-row]').count(), 4)
        await reader.locator('.ce2-factor [data-row="1"]').click()
        await reader.getByRole('button', { name: 'Le tableau' }).click()
        const grid = reader.locator('.ce2-factor table.chart')
        await grid.waitFor({ state: 'visible' })
        assert.deepEqual(await grid.locator('thead th').allTextContents(), ['Essai', 'La voile', 'La charge'])
        assert.equal(await grid.locator('tbody tr').count(), 4)
        assert.equal(await grid.locator('tbody tr.traced th').innerText(), 'Comparaison A après le changement')
        await reader.getByRole('button', { name: 'Le tableau' }).click()
      }
      if (row.uid.startsWith('CT-')) {
        const item = !course && row.uid === 'CT-CE2-I02' ? reader.locator('.ce2-factor') : reader
        await item.screenshot({ path: path(phase + '.png'), animations: 'disabled' })
      }
    } else if (!course && row.uid === 'R-CE1-C07') {
      const drawing = panel.locator('img.sealed-reading-face')
      await drawing.scrollIntoViewIfNeeded()
      await drawing.evaluate(img => img.decode())
      assert.ok(await drawing.evaluate(img => img.naturalWidth > 100))
      text = await drawing.getAttribute('alt')
      await page.locator('.private-answer summary').click()
      const answer = page.locator('.private-answer')
      assert.ok((await answer.innerText()).includes('Je cherche ce que ces deux gestes ont en commun.'))
      await answer.screenshot({ path: path(phase + '.png'), animations: 'disabled' })
    } else text = await panel.innerText()
    assert.ok(text.length > 30, text)
    if (!course) check(text, row.uid)
    report.push({ phase, texte: text })
  }
  try {
    const admin = await open()
    await admin.goto(origin + '/login')
    await admin.locator('#email').fill(data.email)
    await admin.locator('#password').fill(data.password)
    await admin.getByRole('button', { name: 'Se connecter' }).click()
    await admin.waitForURL(url => /^\/admin\/?$/.test(url.pathname))
    for (const [theme, label] of [['light', 'Clair'], ['dark', 'Sombre']]) {
      await admin.getByRole('group', { name: 'Thème de l’interface' }).getByRole('button', { name: label }).click()
      for (const row of data.tasks) for (const course of [true, false]) await inspect(admin, row, course, theme)
    }
    await admin.close()
    const page = await open()
    phase = 'Cahier'
    await page.goto(origin + '/eleve/connexion')
    await page.getByLabel('Adresse e-mail').fill(data.child)
    await page.getByLabel('Mot de passe').fill(data.password)
    await page.getByRole('button', { name: 'Se connecter' }).click()
    await page.getByRole('button', { name: 'Camille · CI' }).click()
    async function capture(row, area) {
      const panel = page.locator('.pupil-' + area)
      await panel.waitFor({ state: 'visible' })
      for (const theme of ['light', 'dark']) {
        phase = [row.code, area, theme].join('-')
        if (theme === 'dark') await page.getByRole('button', { name: 'Activer le thème sombre' }).click()
        const text = await panel.innerText()
        report.push({ phase, texte: text })
        await panel.screenshot({ path: path(phase + '.png'), animations: 'disabled' })
        if (area === 'exercise') check(text, row.uid)
        else {
          assert.ok(text.includes('Je repère les deux gestes'))
          assert.ok(text.includes('Je cherche ce que ces deux gestes ont en commun.'))
          assert.equal(text.split('Fati aide les plus petits').length - 1, 1)
        }
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= 1282))
        if (theme === 'dark') await page.getByRole('button', { name: 'Activer le thème clair' }).click()
      }
    }
    for (const row of data.tasks) {
      phase = row.code + ' cahier'
      assert.equal((await page.goto(origin + row.pupil)).status(), 200)
      await capture(row, 'exercise')
      if (row.uid !== 'R-CE1-C07') continue
      for (let i = 0; i < 3; i++) {
        const area = page.locator('.pupil-exercise')
        await area.locator('input[type=radio]').first().check()
        await Promise.all([page.waitForNavigation(), area.locator('input[type=submit]').click()])
      }
      await capture(row, 'summary')
    }
    assert.deepEqual(errors, [])
    console.log(report.length + ' écrans · 1280 px · aucun incident')
  } finally {
    writeFileSync(path('lecture.json'), JSON.stringify({ phase, report, errors }, null, 2))
    await browser.close()
  }
}
run().catch(err => { console.error(phase, err); process.exitCode = 1 })
