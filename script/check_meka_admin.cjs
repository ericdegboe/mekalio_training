// Admin only. Run through test/system/meka_v2_admin_test.rb, never against a live server.
'use strict'
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const viewport = { width: 1280, height: 960 }
const themes = { light: 'Clair', dark: 'Sombre' }
const scope = process.env.MEKA_MATH_SCOPE
const counters = { width: viewport.width, themes: 2, courses: 0, tasks: 0, drawings: 0, tabs: 0 }
const errors = []
const pages = new Set()

async function inspect(page, count) {
  const stages = page.locator('.material-preview[data-rendered=true]:visible [data-mode=collection] .mp-stage')
  await stages.nth(count - 1).waitFor({ state: 'visible' })
  assert.equal(await stages.count(), count)
  const problems = await page.evaluate(() => {
    const errors = []
    const measure = element => {
      if (element.clientWidth && element.scrollWidth > element.clientWidth + 1) {
        errors.push(element.tagName + '.' + element.className)
      }
    }
    if (innerWidth !== 1280 || document.documentElement.scrollWidth > innerWidth) errors.push('page')
    const trail = document.querySelector('.topbar .record-path')
    if (!trail || document.querySelector('main .record-path') ||
        trail.querySelector('[aria-current="page"]')?.innerText !== document.querySelector('h1').innerText) {
      errors.push('fil d’Ariane')
    }
    if (trail) measure(trail)
    for (const node of document.querySelectorAll('.record-title,.record-title h1,.exercise-path > :is(a, span)')) measure(node)
    for (const node of document.querySelectorAll('.review-grid,.review-content,.unit-nav,.source-panel,.src-tab,.unit-task,.collection-task,.collection-answers *,.scene,.prompt')) measure(node)
    for (const canvas of document.querySelectorAll('.material-preview [data-mode]')) {
      if (canvas.closest('[role="tabpanel"][hidden]')) continue
      const board = canvas.shadowRoot?.querySelector('.mp-stage')
      if (!board?.clientWidth || canvas.dataset.mode !== 'collection') errors.push('dessin')
      else {
        measure(board)
        for (const element of board.querySelectorAll('*:not(svg,svg *)')) measure(element)
        for (const compare of board.querySelectorAll('.mp-compare')) {
          const [a, gap, b] = Array.from(compare.children, e => e.getBoundingClientRect())
          if (a.right > gap.left + 0.5 || gap.right > b.left + 0.5 || Math.abs(a.y - b.y) > 1) errors.push('paniers')
        }
      }
    }
    if (document.body.innerText.includes('Énoncé résolu')) errors.push('jargon')
    return errors
  })
  assert.deepEqual(problems, [], page.url() + ' · ' + problems.join(', '))
  counters.drawings += count
}

async function checkLayout(page, id) {
  const ok = await page.locator('.review-grid').evaluate((grid, id) => {
    const box = grid.getBoundingClientRect()
    const main = grid.querySelector('.review-content').getBoundingClientRect()
    const pdf = grid.querySelector('.source-panel').getBoundingClientRect()
    if (grid.scrollWidth > grid.clientWidth + 1 || document.documentElement.scrollWidth > innerWidth) return false
    if (id === 'sources-pdf') return main.width === 0 && Math.abs(pdf.width - box.width) < 1
    if (id === 'exercices') return main.width > 0 && pdf.width > 0 && main.right < pdf.left
    return pdf.width === 0 && Math.abs(main.width - box.width) < 1
  }, id)
  assert.ok(ok, 'Disposition · ' + page.url())
}

async function source(page, { requireAdaptation = true } = {}) {
  const section = page.locator('.source-body section:not([hidden])')
  const img = section.locator('.pdf-frame img')
  await img.waitFor({ state: 'visible' })
  const pathname = await img.evaluate(async (image, requireAdaptation) => {
    await image.decode()
    const target = image.closest('section')
    const note = target.querySelector('.src-note')
    const legal = document.querySelector('.legal-banner')
    if (!image.naturalWidth || image.getBoundingClientRect().bottom > note.getBoundingClientRect().top ||
        !note.innerText.includes('Constat') || !note.innerText.includes('Adaptation MEKA') ||
        note.innerText.includes('Constat Non renseigné') || (requireAdaptation && note.innerText.includes('Non renseigné')) ||
        legal.dataset.policy !== 'INTERNAL_REVIEW_ONLY' || !legal.innerText.includes('source_reuse: BLOCKED')) {
      throw Error('Vignette, droits ou note · ' + location.pathname + ' · ' + note.innerText.slice(-120))
    }
    return new URL(image.src).pathname
  }, requireAdaptation)
  pages.add(pathname)
  return pathname
}

async function interact(page, task) {
  const card = page.locator('.resolved-task')
  const board = card.locator('.mp-stage')
  assert.equal(await board.getAttribute('data-matching'), task.family)
  assert.equal(await card.locator('h2').innerText(), 'Ce que voit l’élève')
  assert.equal(await card.locator('.prompt').textContent(), task.prompt)
  assert.doesNotMatch(await card.innerText(), /En haut|En bas|Nulle part|Feuille|math_declarative|undefined|NaN/)
  if (task.code.startsWith('M-CI-P01-')) {
    assert.match(task.prompt, /^Sans calculer,/)
    assert.match(await card.locator('.story-question').innerText(), /^Combien .+\?$/)
  }
  const nodes = board.locator('[data-match=pair]')
  if (await nodes.count()) {
    for (const row of [1, 0]) await board.locator('[data-row="' + row + '"][data-match=pair]').first().click()
    assert.equal(await board.locator('.mp-links line').count(), 1)
    await board.locator('[data-match=undo]').click()
    assert.equal(await board.locator('.mp-links line').count(), 0)
  }
  if (task.family === 'number_order') {
    const cards = board.locator('[data-number]')
    const order = []
    for (const slot of [2, 1, 0, 3]) {
      order.push(await cards.nth(slot).getAttribute('data-number'))
      await cards.nth(slot).click()
    }
    assert.deepEqual(await board.locator('.mp-order span').allTextContents(), order)
  } else if (task.family === 'neighbours') {
    const strip = board.locator('.mp-strip b')
    const center = Number(await strip.nth(1).textContent())
    await card.getByLabel('Juste avant').fill(String(center - 1))
    await card.getByLabel('Juste après').fill(String(center + 1))
    assert.deepEqual(await strip.allTextContents(), [center - 1, center, center + 1].map(String))
  } else {
    const choice = card.locator('[data-choice]').first()
    if (await choice.count()) {
      await choice.click()
      assert.equal(await choice.getAttribute('aria-pressed'), 'true')
      if (task.family === 'quantity_sign') assert.equal(await board.locator('.mp-sign').innerText(), '<')
    }
  }
}

async function checkGallery(page, mode) {
  await page.locator('#admin-nav').getByRole('link', { name: 'Bibliothèque SVG' }).click()
  const gallery = page.locator('.svg-library')
  const cards = gallery.locator('.svg-card')
  const inspectTiles = async () => {
    await cards.first().waitFor()
    assert.equal(await page.locator('html').getAttribute('data-theme'), mode)
    const broken = await cards.evaluateAll(async nodes => {
      const errors = []
      for (const card of nodes) {
        const image = card.querySelector('img')
        image.loading = 'eager'
        try { await image.decode() } catch { errors.push(card.innerText) }
        if (!image.naturalWidth || card.scrollWidth > card.clientWidth + 1) errors.push(card.innerText)
      }
      if (document.documentElement.scrollWidth > innerWidth) errors.push('page')
      return errors
    })
    assert.deepEqual(broken, [])
  }
  await inspectTiles()
  const search = gallery.getByRole('searchbox')
  await search.fill('mangue')
  assert.equal(await cards.count(), 5)
  await cards.first().click()
  const dialog = gallery.getByRole('dialog')
  assert.match(await dialog.innerText(), /Collections/)
  await page.keyboard.press('ArrowRight')
  assert.match(await dialog.innerText(), /Problèmes/)
  await page.keyboard.press('Escape')
  await gallery.getByLabel('Matière', { exact: true }).selectOption({ label: 'Lecture' })
  assert.equal(await cards.count(), 2)
  await gallery.getByRole('button', { name: 'Réinitialiser les filtres' }).click()
  assert.equal(await search.inputValue(), '')
  for (const name of ['Icônes', 'Historique']) {
    await gallery.getByRole('link', { name, exact: true }).click()
    await gallery.locator('a[aria-current=page]').filter({ hasText: name }).waitFor()
    await inspectTiles()
  }
  await gallery.getByRole('link', { name: 'Planches du catalogue' }).click()
  await gallery.getByLabel('Unité illustrée').selectOption('CT-CI-A01')
  await gallery.locator('[data-subject=CT][data-rendered=true]').nth(5).waitFor()
  assert.equal(await gallery.locator('.support-table, .private-answer').count(), 0)
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
}

async function checkReviewRecords(page, origin, records, mode) {
  for (const [code, path] of Object.entries(records)) {
    await page.goto(origin + path)
    assert.equal(await page.locator('html').getAttribute('data-theme'), mode)
    if (code === 'CT-CI-A01') {
      assert.equal(await page.locator('h1').innerText(), 'Ce que l’on cherche')
      await page.locator('#tab-voix').click()
      assert.equal(await page.locator('#voix > .subdued').innerText(), 'Audio non enregistré')
      await page.locator('#tab-exercices').click()
      await page.locator('#exercices [data-rendered=true][data-subject=CT]').nth(5).waitFor()
      assert.equal(await page.locator('#exercices .support-table').count(), 0)
    } else {
      assert.equal(await page.locator('.record-title').innerText(), code)
      if (code === 'R-CI-D07-E01') {
        assert.match(await page.locator('.speech-locks').innerText(), /Audio non enregistré\s+Texte masqué à l’élève \(relecture adulte\)/)
      } else {
        const board = page.locator('.resolved-task [data-rendered=true][data-subject=CT]')
        await board.waitFor()
        const table = page.locator('.technical-section .support-table')
        if (code === 'CI-CT-SEARCH') {
          assert.equal(await board.locator('.ci-stage').count(), 1)
          assert.equal(await board.locator('.ci-field').count(), 2)
          assert.equal(await board.locator('.ci-choice').count(), 6)
          assert.equal(await page.locator('.resolved-task .support-table').count(), 0)
          assert.ok(await table.isHidden())
          await page.locator('.technical-section > summary').click()
          assert.ok(await table.isHidden())
          await page.getByText('Tableau descriptif de la planche', { exact: true }).click()
          assert.deepEqual(await table.locator('th').allTextContents(), ['Emplacement', 'Prénom', 'Objet'])
          assert.ok(await table.isVisible())
        } else {
          assert.equal(code, 'CE2-CT-ACCOUNTSA')
          assert.equal(await board.locator('svg').count(), 0)
          assert.ok(await page.locator('.resolved-task .support-table table').isVisible())
          assert.equal(await table.count(), 0)
        }
      }
    }
    await checkLayout(page, 'exercices')
    // Reading sources can have a finding but no recorded adaptation.
    await source(page, { requireAdaptation: code !== 'R-CI-D07-E01' })
    assert.ok(await page.evaluate(() => innerWidth === 1280 &&
      document.documentElement.scrollWidth <= document.documentElement.clientWidth &&
      [...document.querySelectorAll('h1, .support-table, .task-support, .record-title')].every(e => e.scrollWidth <= e.clientWidth + 1)), code)
    counters.records = (counters.records || 0) + 1
  }
}

async function run() {
  const data = JSON.parse(readFileSync(0, 'utf8'))
  assert.equal(scope, 'V2-2')
  assert.equal(data.scope, scope)
  if (!data.records) assert.deepEqual(data.units.map(u => u.code), ['M-CI-N01','M-CI-N05','M-CI-P01','M-CI-P05'])
  assert.ok(Number.isInteger(data.port) && data.port > 0)
  const origin = 'http://127.0.0.1:' + data.port
  const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--disable-extensions'] })
  try {
    const context = await browser.newContext({ viewport, locale: 'fr-FR', serviceWorkers: 'block' })
    await context.route('**/*', route => {
      const target = new URL(route.request().url())
      if (target.origin === origin) return route.continue()
      errors.push('Hors origine · ' + target.origin)
      return route.abort()
    })
    const page = await context.newPage()
    page.setDefaultTimeout(9000)
    page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()) })
    page.on('pageerror', e => errors.push(e.message))
    page.on('response', r => { if (r.status() >= 400) errors.push(r.status() + ' ' + new URL(r.url()).pathname) })
    await page.goto(origin + '/login')
    await page.fill('#email', data.email)
    await page.fill('#password', data.password)
    await page.getByRole('button', { name: 'Se connecter' }).click()
    await page.waitForURL(url => url.origin === origin && /^\/admin\/?$/.test(url.pathname))
    for (const [mode, label] of Object.entries(themes)) {
      await page.getByRole('group', { name: 'Thème de l’interface' }).getByRole('button', { name: label }).click()
      if (data.records) {
        await checkGallery(page, mode)
        await checkReviewRecords(page, origin, data.records, mode)
        continue
      }
      const sidebar = page.locator('#admin-nav')
      await sidebar.getByRole('link', { name: 'Bibliothèque SVG' }).click()
      await page.getByRole('link', { name: 'Planches du catalogue' }).click()
      const mathBoards = page.locator('.svg-boards [data-subject=MATH][data-rendered=true]')
      await mathBoards.nth(13).waitFor()
      assert.equal(await mathBoards.count(), 14)
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      await sidebar.getByRole('link', { name: 'Catalogue', exact: true }).click()
      await page.locator('.catalogue-grades').waitFor()
      assert.equal(await sidebar.locator('a[href*="/admin/classes/"]').count(), 0)
      assert.equal(await sidebar.locator('a.is-active').innerText(), 'Catalogue')
      assert.equal(await sidebar.getByRole('link', { name: 'Graphe des connaissances' }).count(), 1)
      const cards = page.locator('.grade-card')
      assert.deepEqual(await cards.locator('h2').allTextContents(), ['CI', 'CP2', 'CE1', 'CE2', 'CM1', 'CM2'])
      assert.deepEqual(await cards.first().locator('dd').allTextContents(), ['34', '4', '24'])
      assert.ok(await cards.evaluateAll(nodes => new Set(nodes.map(node => node.offsetTop)).size === 2 &&
        nodes.every(node => node.scrollWidth <= node.clientWidth) && document.documentElement.scrollWidth <= innerWidth))
      await cards.first().click()
      await page.locator('.classroom[data-grade=CI]').waitFor()
      assert.equal(await page.locator('.hub-tabs [aria-current=page]').innerText(), 'Programme')
      assert.equal(await page.locator('.hub-tabs [data-tab=lessons]').count(), 0)
      const programme = page.locator('.units-table')
      assert.deepEqual(await programme.locator('th').allTextContents(),
        ['Unité', 'Domaine', 'Statut', 'Prérequis', 'Cours', 'Exercices', 'Erreurs'])
      assert.equal(await programme.locator('a[href*="/graphe"]').count(), 0)
      assert.ok(await programme.evaluate(table => table.offsetWidth <= table.parentElement.clientWidth + 1 &&
        [...table.tBodies[0].rows].every(row => row.cells.length === 7 && row.cells[1].innerText.trim() &&
          [...row.cells].slice(-2).every(cell => /^\d+$/.test(cell.innerText)))))
      const availability = page.getByRole('navigation', { name: 'Disponibilité du cours' })
      for (const [filter, total] of [['Sans cours', 30], ['Avec cours', 4], ['Toutes les unités', 34]]) {
        await availability.getByRole('link', { name: filter + ' (' + total + ')', exact: true }).click()
        await availability.locator('[aria-current=page]').filter({ hasText: filter }).waitFor()
        assert.deepEqual(await availability.locator('a').allTextContents(), ['Toutes les unités (34)', 'Avec cours (4)', 'Sans cours (30)'])
        assert.equal(await page.locator('.v2-section-head .count-pill').innerText(), String(total))
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
        if (total === 4) {
          assert.deepEqual(await page.locator('.units-table tr[data-code]').evaluateAll(rows => rows.map(r => r.dataset.code)),
            data.units.map(unit => unit.code))
          assert.equal(await page.locator('.unit-link[href*="course=with"]').count(), 4)
        } else if (total === 30) {
          assert.equal(await page.locator('.units-table .has-content').count(), 0)
          assert.equal(await page.locator('.v2-pagination [rel=next][href*="course=without"]').count(), 1)
        }
      }
      await page.locator('.hub-tabs [data-tab=exercises]').click()
      const exercisesTable = page.locator('.exercises-table')
      await exercisesTable.waitFor()
      assert.deepEqual((await exercisesTable.locator('th').allTextContents()).slice(0, 3), ['Exercice', 'Unité', 'Consigne'])
      assert.equal(await exercisesTable.locator('.tag-list').count(), 0)
      assert.equal(await exercisesTable.locator('a[href*="edit=1"]').count(), 0)
      assert.ok(await exercisesTable.evaluate(table => table.offsetWidth <= table.parentElement.clientWidth + 1 &&
        [...table.tBodies[0].rows].every(row => row.cells[0].querySelector('a.row-link') &&
          row.cells[1].querySelector('a.unit-link') && row.cells[1].scrollWidth <= row.cells[1].clientWidth + 1)))
      for (const tab of ['errors', 'scripts', 'variables', 'dialogues']) {
        await page.locator('.hub-tabs [data-tab=' + tab + ']').click()
        await page.locator('.hub-tabs [data-tab=' + tab + '][aria-current=page]').waitFor()
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth &&
          [...document.querySelectorAll('.hub-table')].every(t => t.offsetWidth <= t.parentElement.clientWidth + 1)))
        if (tab === 'scripts') {
          const scripts = page.locator('.scripts-table')
          assert.doesNotMatch(await scripts.innerText(), /lesson_|media_available|course_voice/)
          assert.equal(await scripts.locator('.audio-status').innerText(), 'Audio non généré')
          assert.ok(await scripts.locator('.unit-link[href$="#cours"]').count() > 0)
          await page.locator('.source-picker a[href*="source=exercises"]').click()
          await scripts.locator('[data-source=exercises] .row-link').first().waitFor()
          assert.equal(await scripts.locator('[data-source=lessons]').count(), 0)
        }
        if (tab === 'errors') assert.ok(await page.locator('.errors-table a[href*="/errors/"]').count() > 0)
        if (tab === 'variables') assert.ok(await page.locator('.hub-table a[href*="edit=1"]').count() > 0)
        if (tab === 'dialogues') assert.match(await page.locator('.empty-state').innerText(), /Dialogues en pause/)
      }
      await page.locator('.topbar').getByRole('link', { name: 'Catalogue' }).click()
      await page.getByRole('link', { name: 'Toutes les unités' }).click()
      await page.locator('.v2-filter select[name=grade]').waitFor()
      assert.equal(await page.locator('.data-table tbody tr').count(), 40)
      await page.goto(origin + data.lists[mode])
      await page.locator('tbody a').filter({ hasText: 'M-CI-N01' }).click()
      await page.locator('#tab-exercices').click()
      const nextUnit = page.locator('.unit-header a[rel=next]')
      assert.match(await nextUnit.innerText(), /M-CI-P01\s+Ce que l’on cherche/)
      const nextURL = new URL(await nextUnit.getAttribute('href'), origin)
      assert.equal(nextURL.hash, '#exercices')
      assert.equal(nextURL.searchParams.get('q'), '01')
      assert.equal(nextURL.searchParams.get('grade'), 'CI')
      assert.equal(nextURL.searchParams.get('subject'), 'MATH')
      await nextUnit.click()
      await page.waitForURL(nextURL.href)
      await page.locator('#tab-exercices[aria-selected=true]').waitFor()
      assert.equal(await page.locator('.unit-reference').innerText(), 'M-CI-P01')
      assert.match(await page.locator('.unit-header a[rel=prev]').innerText(), /M-CI-N01/)
      await page.locator('h1').click()
      await page.keyboard.press('ArrowLeft')
      await page.locator('.unit-reference').filter({ hasText: 'M-CI-N01' }).waitFor()
      await page.locator('#tab-exercices[aria-selected=true]').waitFor()
      await page.keyboard.press('ArrowRight')
      await page.locator('.unit-reference').filter({ hasText: 'M-CI-P01' }).waitFor()
      await page.locator('#tab-exercices[aria-selected=true]').waitFor()
      for (const unit of data.units) {
        const courseAnchor = mode === 'light' ? 'cours' : 'objectif'
        const unitURL = new URL(unit.path, origin)
        unitURL.hash = courseAnchor
        await page.goto(unitURL.href)
        assert.equal(await page.locator('html').getAttribute('data-theme'), mode)
        const checkPanel = async (id, anchor = id) => {
          await page.locator('#tab-' + id + '[aria-selected=true]').waitFor()
          assert.deepEqual(await page.getByRole('tabpanel').evaluateAll(nodes => nodes.map(n => n.id)), [id])
          assert.equal(new URL(page.url()).hash, '#' + anchor)
          await checkLayout(page, id)
        }
        await checkPanel('cours', courseAnchor)
        assert.equal(await page.locator('.unit-nav [role=tab]').count(), 6)
        assert.ok(await page.locator('#cours > #objectif + .lesson-content').isVisible())
        const heading = page.locator('.unit-header')
        assert.ok(await heading.evaluate(node => {
          const box = node.getBoundingClientRect()
          const title = node.querySelector('.record-title').getBoundingClientRect()
          return Math.abs(title.left + title.right - box.left - box.right) < 1 && node.scrollWidth <= node.clientWidth
        }))
        assert.equal(await heading.locator('.unit-reference').innerText(), unit.code)
        const unitTitle = await heading.locator('h1').innerText()
        if (unit.code === 'M-CI-P01') {
          assert.equal(unitTitle, 'Ce que l’on cherche')
          assert.ok(await heading.locator('h1').evaluate(title => title.clientHeight <= parseFloat(getComputedStyle(title).lineHeight) + 1))
        }
        const cards = page.locator('.representations > div')
        if (unit.code === 'M-CI-P01') assert.equal(await cards.count(), 4)
        if (await cards.count() === 4) {
          assert.ok(await cards.evaluateAll(items => {
            const [a, b, c, d] = items.map(item => item.getBoundingClientRect())
            return a.top === b.top && c.top === d.top && a.left === c.left && b.left === d.left &&
              a.right < b.left && a.bottom < c.top
          }), unit.code)
        }
        const [title, code, status, course] = await heading.locator('h1, .unit-reference, .record-tags > *').evaluateAll(items =>
          items.map(item => {
            const rect = item.getBoundingClientRect()
            const style = getComputedStyle(item)
            return { ...rect.toJSON(), centerY: rect.top + rect.height / 2, font: [style.fontFamily, style.fontSize, style.fontWeight] }
          }))
        assert.deepEqual(title.font, code.font)
        assert.ok(Math.abs(title.centerY - code.centerY) < 1 && title.right < code.left, unit.code)
        assert.ok(Math.abs(status.centerY - course.centerY) < 1 && status.right < course.left, unit.code)
        assert.ok(Math.max(title.bottom, code.bottom) < Math.min(status.top, course.top), unit.code)
        assert.ok(Math.abs(title.left + code.right - status.left - course.right) < 1, unit.code)
        for (const fold of await page.locator('.lesson-fold > summary').all()) await fold.click()
        await inspect(page, 8)
        await page.locator('#tab-cours').press('ArrowRight')
        await checkPanel('relations')
        await page.locator('#tab-relations').press('ArrowRight')
        await checkPanel('exercices')
        const openPreviews = page.locator('.unit-preview[open]')
        assert.equal(await openPreviews.count(), 6)
        assert.equal(await page.locator('.unit-task a[href*="edit=1"]').count(), 0)
        assert.deepEqual(await page.locator('.unit-task .row-link').allTextContents(), unit.tasks.map(task => task.code))
        assert.ok(await openPreviews.evaluateAll(items => items.every(item =>
          Math.abs(item.clientWidth - item.closest('.unit-task').clientWidth) <= 1)))
        await inspect(page, 6)
        const firstPreview = page.locator('.unit-preview > summary').first()
        await firstPreview.click()
        assert.equal(await openPreviews.count(), 5)
        await firstPreview.click()
        assert.equal(await openPreviews.count(), 6)
        assert.equal(await source(page), unit.pages[0])
        for (const id of ['erreurs', 'voix', 'relations', 'cours']) {
          await page.locator('#tab-' + id).click()
          await checkPanel(id)
          const graph = page.getByRole('link', { name: 'Voir dans le graphe', exact: true })
          if (id === 'voix') {
            assert.equal(await page.locator('#voix > .subdued').innerText(), 'Audio non enregistré')
            assert.doesNotMatch(await page.locator('#voix').innerText(), /media_available|transcript_visible/)
          }
          assert.equal(await graph.count(), id === 'relations' ? 1 : 0)
          if (id === 'relations') {
            const url = new URL(await graph.getAttribute('href'), origin)
            assert.equal(url.searchParams.get('unite'), unit.code)
          }
        }
        assert.equal(await page.locator('.lesson-fold[open]').count(), 2)
        counters.courses++
        await page.locator('#tab-sources-pdf').click()
        await checkPanel('sources-pdf')
        const more = page.locator('.src-more summary')
        if (await more.count()) await more.click()
        const tabs = page.locator('.src-tab')
        assert.equal(await tabs.count(), unit.pages.length)
        for (const [i, url] of unit.pages.entries()) {
          await tabs.nth(i).click()
          assert.equal(await source(page), url)
          counters.tabs++
        }
        await page.locator('#tab-exercices').click()
        await checkPanel('exercices')
        assert.equal(await source(page), unit.pages.at(-1))
        assert.equal(await page.locator('.unit-preview[open]').count(), 6)
        assert.equal(unit.tasks.length, 6)
        for (const [index, task] of unit.tasks.entries()) {
          assert.ok(task.code.startsWith(unit.code + '-'))
          if (!index) {
            await page.locator('.unit-task .row-link').first().click()
          } else {
            await page.locator('.record-navigation a[rel=next]').click()
          }
          await page.waitForURL(origin + task.path)
          await page.getByRole('heading', { name: task.code, exact: true }).waitFor()
          const nav = page.locator('.record-navigation')
          for (const [direction, neighbor] of [['prev', unit.tasks[index - 1]], ['next', unit.tasks[index + 1]]]) {
            const link = nav.locator('a[rel=' + direction + ']')
            assert.equal(await link.count(), neighbor ? 1 : 0)
            if (neighbor) {
              assert.equal(await link.getAttribute('href'), neighbor.path)
              assert.equal(await link.locator('small').innerText(), neighbor.code)
            }
          }
          if (index === 1 && unit === data.units[0]) {
            await page.locator('h1').click()
            await page.keyboard.press('ArrowLeft')
            await page.waitForURL(origin + unit.tasks[0].path)
            await page.locator('h1').click()
            await page.keyboard.press('ArrowRight')
            await page.waitForURL(origin + task.path)
          }
          assert.equal(await page.locator('html').getAttribute('data-theme'), mode)
          assert.equal(await page.locator('h1').innerText(), task.code)
          assert.equal(await nav.locator('a[href*="edit=1"]').count(), 0)
          assert.equal(await nav.locator('.record-title').innerText(), task.code)
          const trail = page.locator('.topbar .exercise-path')
          assert.deepEqual(await trail.locator('a, [aria-current=page]').allTextContents(),
            ['Catalogue', 'CI', 'Mathématiques', unitTitle, task.code])
          assert.ok(await trail.evaluate(node => node.getBoundingClientRect().right <
            document.querySelector('.topbar-right').getBoundingClientRect().left))
          assert.ok(await page.locator('#edition > summary').isVisible())
          const remediation = page.locator('.private-answer + .exercise-remediation')
          assert.equal(await remediation.locator('h2').innerText(), 'Erreurs possibles et remédiation')
          assert.equal(await remediation.locator('.error-guide[open]').count(), 1)
          for (const guide of await remediation.locator('.error-guide').all()) {
            const summary = guide.locator('summary')
            if (!(await guide.evaluate(node => node.open))) await summary.click()
            assert.ok(await guide.locator('.guiding-question').isVisible())
            assert.ok(await guide.evaluate(node => node.scrollWidth <= node.clientWidth + 1))
            await summary.click()
            assert.ok(await guide.locator('.guiding-question').isHidden())
          }
          await remediation.locator('summary').first().click()
          const analogueCode = await remediation.locator('.exercise-analogue a').innerText()
          assert.ok(unit.tasks.some(other => other.path !== task.path &&
            other.code === analogueCode), task.code)
          await checkLayout(page, 'exercices')
          assert.ok(unit.pages.includes(await source(page)))
          await interact(page, task)
          await inspect(page, 1)
          counters.tasks++
        }
      }
    }
    await context.close()
    assert.deepEqual(errors, [])
    process.stdout.write(JSON.stringify({ ...counters, distinctPages: pages.size, errors: errors.length }))
  } finally {
    await browser.close()
  }
}
run().catch(error => { console.error(error, errors.slice(0, 3)); process.exitCode = 1 })
