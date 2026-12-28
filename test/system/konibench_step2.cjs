'use strict'
const { chromium } = require('../../script/local_playwright.cjs')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const { port, emails, password, run, execution, blind } = JSON.parse(fs.readFileSync(0, 'utf8'))
const baseURL = 'http://127.0.0.1:' + port
const base = '/admin/konibench'
const errors = []

async function login(browser, role) {
  const page = await browser.newPage({ baseURL, viewport: { width: 1280, height: 960 } })
  page.setDefaultTimeout(7000)
  page.on('pageerror', e => errors.push(e.message))
  page.on('response', r => { if (r.status() >= 400) errors.push(r.url() + ' ' + r.status()) })
  await page.route('**/*', route => route.request().url().startsWith(baseURL) ? route.continue() : route.abort())
  await page.goto('/login')
  await page.fill('#email', emails[role])
  await page.fill('#password', password)
  await page.click('button[type=submit]')
  await page.waitForURL('**/admin')
  return page
}

async function check(page, theme, name, url) {
  if (url) {
    const response = await page.goto(base + url)
    assert.equal(response.status(), 200)
    assert.match(response.headers()['cache-control'], /no-store/)
  }
  await page.click('.theme-switch [data-value=' + theme + ']')
  await page.waitForSelector('html[data-theme=' + theme + ']')
  const issues = await page.evaluate(async () => {
    await document.fonts.ready
    window.scrollTo({ top: 0, behavior: 'instant' })
    const bad = []
    if (innerWidth !== 1280 || document.documentElement.scrollWidth > innerWidth) bad.push('viewport')
    for (const el of document.querySelectorAll('.kb, .kb-sheet, .kb table, .kb td, .kb pre, .kb summary, .kb-body, .kb-fields, .kb-vote-row, .kb-tutor')) {
      if (el.clientWidth && el.scrollWidth > el.clientWidth + 1) bad.push(el.tagName + '.' + el.className)
    }
    return bad
  })
  assert.deepEqual(issues, [], name + ': ' + issues)
  if (name && process.env.KB_SCREENSHOTS) {
    const dir = 'tmp/konibench-step2/'
    fs.mkdirSync(dir, { recursive: true })
    await page.screenshot({ animations: 'disabled', path: dir + name + '-' + theme + '.png', fullPage: true })
  }
}

async function runCheck() {
  const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--disable-extensions'] })
  try {
    const admin = await login(browser, 'admin')
    const teacher = await login(browser, 'reviewer')
    for (const theme of ['light', 'dark']) {
      await check(admin, theme, 'campagnes', '/runs')
      assert.equal(await admin.locator('.kb-history .kb-open').count(), 1)
      await admin.click('.kb-history .kb-open')
      await admin.waitForURL('**/runs/' + run)
      await check(admin, theme, 'campagne')
      assert.equal(await admin.locator('.kb-executions tbody tr').count(), 20)
      await admin.selectOption('#opus', 'yes')
      await admin.click('.kb-filter input[type=submit]')
      await admin.waitForURL(/opus=yes/)
      assert.equal(await admin.locator('.kb-executions tbody tr').count(), 4)
      await admin.locator('.kb-open[href$="/executions/' + execution + '"]').click()
      await admin.waitForURL('**/executions/' + execution)
      await check(admin, theme, 'execution')
      assert.equal(await admin.locator('.kb-turn').count(), 3)
      assert.equal(await admin.locator('.kb-diff').count(), 1)
      assert.equal(await admin.locator('.kb-traces[open]').count(), 0)
      await admin.click('.kb-traces > summary')
      await admin.locator('.kb-traces details > summary').last().click()
      await check(admin, theme)
      await check(teacher, theme, 'relecture', '/blind_reviews/' + blind)
      assert.doesNotMatch(await teacher.content(), /mistral|qwen|gemma|\bastra\b|\bopus\b|76[.,]9\s*%|test_reserve|hidden_holdout/i)
      assert.equal(await teacher.locator('.kb-vote-row').count(), 8)
    }
    for (const choice of await teacher.locator('.kb-choice [value=yes]').all()) await choice.check()
    await teacher.fill('#review_comment', 'Une explication adaptée.')
    await teacher.click('.kb-vote button[type=submit]')
    await teacher.waitForURL('**/blind_reviews')
    await teacher.getByText('1 / 14 fiches relues').waitFor()
    await teacher.reload()
    await teacher.getByText('1 / 14 fiches relues').waitFor()
    await teacher.click('.kb-progress summary')
    await teacher.click('.kb-revisions a')
    await teacher.waitForURL('**/blind_reviews/' + blind)
    assert.equal(await teacher.locator('.kb-choice input:checked').count(), 8)
    assert.deepEqual(errors, [])
    console.log('Chrome ' + browser.version() + ' · 1280 px · 4 vues × 2 thèmes · sauvegarde et reprise vérifiées')
  } finally {
    await browser.close()
  }
}

runCheck().catch(error => { console.error(error); process.exitCode = 1 })
