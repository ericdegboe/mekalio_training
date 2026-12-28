'use strict'
const { chromium } = require('../../script/local_playwright.cjs')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const { port, email, password, ids } = JSON.parse(fs.readFileSync(0, 'utf8'))

async function verify() {
  const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--disable-extensions'] })
  try {
    const baseURL = 'http://127.0.0.1:' + port
    const page = await browser.newPage({ baseURL, viewport: { width: 1280, height: 960 } })
    const errors = []
    page.setDefaultTimeout(6500)
    page.on('pageerror', e => errors.push(e.message))
    page.on('response', r => { if (r.status() >= 400) errors.push(r.url() + ' ' + r.status()) })
    await page.route('**/*', route => route.request().url().startsWith(baseURL) ? route.continue() : route.abort())
    await page.goto('/login')
    await page.fill('#email', email)
    await page.fill('#password', password)
    await page.click('button[type=submit]')
    await page.waitForURL('**/admin')
    for (const theme of ['light', 'dark']) {
      async function inspect(name) {
        await page.evaluate(async () => { await document.fonts.ready; window.scrollTo({ top: 0, behavior: 'instant' }) })
        const issues = await page.evaluate(expected => {
          const bad = []
          if (innerWidth !== 1280 || document.documentElement.dataset.theme !== expected ||
            document.documentElement.scrollWidth > innerWidth) bad.push('viewport or theme')
          for (const el of document.querySelectorAll('.kb, .kb-sheet, .kb table, .kb td, .kb pre, .kb summary, .kb-body, .kb-fields')) {
            if (el.clientWidth && el.scrollWidth > el.clientWidth + 1) bad.push(el.tagName + '.' + el.className)
          }
          const search = document.querySelector('.kb-search input[type=search]')
          if (search && (search.clientWidth < 350 || document.querySelector('.kb-search a').clientHeight > 27)) bad.push('search controls')
          for (const hash of document.querySelectorAll('.kb-banks code')) {
            if (hash.textContent.length !== 64 || hash.clientHeight > 40) bad.push('hash wrapping')
          }
          return bad
        }, theme)
        assert.deepEqual(issues, [], name + ': ' + issues)
        if (name && process.env.KB_SCREENSHOTS) {
          fs.mkdirSync('tmp/konibench-desktop', { recursive: true })
          await page.screenshot({animations: 'disabled', path: 'tmp/konibench-desktop/' + name + '-' + theme + '.png', fullPage: false})
        }
      }
      await page.goto('/admin/konibench/banks')
      await page.click('.theme-switch [data-value=' + theme + ']')
      await page.waitForSelector('html[data-theme=' + theme + ']')
      assert.equal(await page.locator('.kb-banks code').count(), 8)
      await inspect('banques')
      await page.locator('.kb-bank').filter({ hasText: 'CM2' }).click()
      await page.getByRole('heading', { name: '40 fiches' }).waitFor()
      await page.getByText('Réinitialiser').click()
      await page.getByRole('heading', { name: '270 fiches' }).waitFor()
      await inspect('fiches')
      await page.locator('.kb-pages').first().getByText('Suivante').click()
      await page.getByText('Page 2 sur 14').first().waitFor()
      for (const [key, value] of Object.entries({grade: 'CM2', subject: 'MATH', bloc: 'seance_complete',
        exercise_format: 'ouvert_maths', split: 'test_reserve', program_track: 'west_african_core'})) {
        await page.selectOption('#' + key, value)
      }
      await page.fill('#q', 'pirogue')
      await page.click('input[type=submit]')
      await page.getByRole('heading', { name: '1 fiche', exact: true }).waitFor()
      assert.equal(await page.locator('.kb-open').count(), 1)
      await inspect('filtres')
      await page.click('.kb-open')
      await page.waitForSelector('.kb-private')
      assert.match(await page.innerText('.kb-kicker'), /Holdout/)
      assert.doesNotMatch(await page.innerText('.kb-common'), /27 km|verdict_deterministe/)
      assert.match(await page.innerText('.kb-private'), /27 km/)
      await page.locator('.kb-criterion summary').first().click()
      await inspect('fiche')
      await page.click('.kb-sim > summary')
      await page.click('.kb-app summary')
      await inspect()
      await page.getByText('Retour aux fiches').click()
      await page.getByRole('heading', { name: '1 fiche', exact: true }).waitFor()
      for (const [name, code] of Object.entries({
        tableau: 'KB2-M-CM2-M14-MULT', lecture: 'KB2-R-CM2-T09-EMOT', logique: 'KB2-CT-CM2-L04-EMOT',
        paire: 'KB2-CT-CM2-O02-PAIR-A', pilote: 'KB2-DEV-R-CM2-T02-EMOT'
      })) {
        await page.goto('/admin/konibench/scenarios/' + ids[code])
        assert.equal(await page.locator('.kb-common, .kb-app, .kb-private').count(), 3)
        if (name === 'tableau') assert.equal(await page.locator('.kb-common table').count(), 1)
        if (name === 'lecture') assert.match(await page.innerText('.kb-app'), /Partiel/)
        if (name === 'logique') assert.match(await page.innerText('.kb-app'), /Démontrer/)
        await inspect(name)
        if (name === 'paire') {
          await page.getByText('Voir la variante B').click()
          await page.getByText('Voir la variante A').waitFor()
        }
      }
    }
    const totals = await page.evaluate(async codes => {
      const counts = { cards: 0, criteria: 0, simulators: 0, tables: 0, reserved: 0 }
      for (const [code, id] of Object.entries(codes)) {
        const response = await fetch('/admin/konibench/scenarios/' + id, { cache: 'no-store', headers: { Accept: 'text/html' } })
        const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
        if (!response.ok || doc.querySelector('.breadcrumb .current')?.textContent.trim() !== code ||
          !['.kb-common', '.kb-app', '.kb-private'].every(selector => doc.querySelectorAll(selector).length === 1)) {
          throw new Error('Fiche incomplète : ' + code)
        }
        counts.cards++
        counts.criteria += doc.querySelectorAll('.kb-criterion').length
        counts.simulators += doc.querySelectorAll('.kb-sim').length
        counts.tables += doc.querySelectorAll('.kb-common table').length
        if (doc.querySelector('.kb-test_reserve')?.textContent.includes('Holdout')) counts.reserved++
      }
      return counts
    }, ids)
    assert.deepEqual(totals, { cards: 270, criteria: 1175, simulators: 41, tables: 11, reserved: 60 })
    assert.deepEqual(errors, [])
    console.log('Chrome 1280 × 960 · clair + sombre · filtres, navigation, accès aux trois panneaux et simulateur OK')
  } finally {
    await browser.close()
  }
}
verify().catch(e => { console.error(e); process.exitCode = 1 })
