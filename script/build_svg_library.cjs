'use strict'

const { chromium } = require('./local_playwright.cjs')
const { createHash } = require('node:crypto')
const { mkdirSync, readFileSync, writeFileSync } = require('node:fs')
const { pathToFileURL } = require('node:url')
const path = require('node:path')
const rules = require('./svg_inventory_rules.cjs')
const { icons: lucide } = require('../vendor/lucide/icons.json')

const build = process.argv[2]
const plan = JSON.parse(readFileSync(path.join(build, 'plan.json'), 'utf8'))
const origin = 'http://meka-svg.invalid'
const modules = path.resolve(__dirname, '../app/javascript/meka_renderers')
const styles = path.resolve(__dirname, '../app/assets/stylesheets')

function installCollector(rules) {
  const paintProperties = ['color', 'fill', 'fill-opacity', 'fill-rule', 'stroke', 'stroke-width', 'stroke-opacity',
    'stroke-linecap', 'stroke-linejoin', 'stroke-miterlimit', 'stroke-dasharray', 'stroke-dashoffset',
    'paint-order', 'vector-effect', 'opacity', 'clip-path', 'clip-rule', 'mask', 'filter',
    'marker-start', 'marker-mid', 'marker-end', 'font-family', 'font-size', 'font-weight', 'font-style',
    'text-anchor', 'dominant-baseline', 'letter-spacing', 'text-decoration']
  const objectClasses = new Set(rules.objects)
  const teachingIndicators = new Set(rules.teachingIndicators)
  const orderNames = new Set(rules.orderNames)
  const diagramArtwork = new Set(rules.diagramArtwork)
  const geometricChoices = /^(?:Rond|Carré|Triangle|Cercle|Rectangle|Losange|Ovale|Case|Croisement|Dedans|Dehors|Dessin plat|Sur le bord|Vrai objet|Autant)$/i

  function control(svg, d, drawableCount) {
    if (svg.closest('.reading-tile[data-kind="audio"]')) return 'volume-2'
    if (svg.matches('.cm2-art') && Object.hasOwn(rules.sourceIndicators, d)) {
      return rules.sourceIndicators[d]
    }
    if (drawableCount !== 1 || !d) return
    if (svg.matches('.icon, .cp-icon, .e-ico')) return rules.controls[d]
    if (svg.matches('.g-icon')) {
      if (d !== 'M-13 0H13M2-11 13 0 2 11') return rules.gameControls[d]

      const rotation = svg.querySelector('g > g')?.getAttribute('transform')?.match(/rotate\((\d+)\)/)?.[1]
      return { 0: 'arrow-right', 90: 'arrow-down', 180: 'arrow-left', 270: 'arrow-up' }[rotation]
    }
  }

  function classify(svg, label, geometry) {
    if (svg.matches('.icon') && rules.positions[geometry]) {
      return { category: 'icones-hors-pack', label: rules.positions[geometry] }
    }
    if (svg.matches('.g-rule-icon')) return { category: 'icones-hors-pack', label }
    const caption = label || ''
    const names = caption.split(/,\s*|\s+puis\s+/)
    const nameOrder = svg.matches('.ci-mini-strip') && names.length > 1 && names.every(name => orderNames.has(name))
    const teachingDiagram = svg.matches('.ci-stage') && diagramArtwork.has(svg.dataset.art)
    const comparisonIndicator = svg.matches('.ci-mini-sample') && /^C’est (pareil|différent)\.$/.test(caption)
    const documentIndicator = (!caption || caption === 'Illustration réutilisée') &&
      svg.matches('.ci-upper-object, .ci-upper-small, .ci-upper-tiny') &&
      !!svg.querySelector('path[d="M-17 -22h34"]') && !!svg.querySelector('path[d="M-17 30h20"]')
    const musicIndicator = svg.matches('.ci-upper-tiny') && geometry === 'M-25 21V-22L24 -33V12M-25 -13L24 -24'
    if (nameOrder || teachingDiagram || comparisonIndicator || documentIndicator || musicIndicator || teachingIndicators.has(caption)) {
      return { category: 'schemas', label }
    }
    if (svg.matches('.ci-upper-avatar, .ci-portrait')) {
      return { category: 'objets', label: ownLabel(svg) || 'Portrait d’enfant' }
    }
    if (svg.matches('.ci-upper-small, .ci-upper-tiny') &&
      svg.querySelector('path[d^="M-32 39 Q-31 23 -8 22 L8 22"]')) {
      return { category: 'objets', label: 'Portrait d’enfant' }
    }
    if (svg.matches('.m-glyph') && (/^M1[57] 6a2|^M20 6a2|^M14 3a6/.test(geometry))) {
      const actions = {
        'M15 6a2 2 0 1 0 0-4 2 2 0 1 0 0 4M14 9l-2 8-5 8m5-8 6 3 1 5M5 15l4-5 5-1 3 5 5 1': 'Enfant qui court',
        'M15 6a2 2 0 1 0 0-4 2 2 0 1 0 0 4M4 6q9 8 19-3M14 9l-3 6 8 1-5-7M12 16l-6 9m11-9 3 5 5-4': 'Enfant qui saute'
      }
      return { category: 'objets', label: actions[geometry] || 'Silhouette d’enfant' }
    }
    const viewBox = svg.getAttribute('viewBox')
    const readingScene = svg.closest('.reading-tile') || viewBox === '0 0 240 200'
    const scene = /^(?:Vue du haut\. Cherche le visage|Vue de face\. Il y a un banc)/.test(label || '')
    const illustratedChoice = svg.matches('.g-icon:not(.sp-icons)') && !geometricChoices.test(label || '')
    const illustratedDetail = svg.matches('.ci-mini-side') && !/\b(?:rond|carré)\.?$/i.test(label || '')
    const basket = svg.matches('.calc-rim:not(.is-plate), .cm2-art[data-art="basket"]')
    const object = [...svg.classList].some(name => objectClasses.has(name)) ||
      readingScene || scene || illustratedChoice || illustratedDetail || basket || (viewBox === '0 0 48 48' && !!label)
    return { category: object ? 'objets' : 'schemas', label }
  }

  function ownLabel(svg) {
    return svg.getAttribute('aria-label') || svg.querySelector(':scope > title')?.textContent
  }

  function previewTone(graphics) {
    const luminances = graphics.flatMap(node => {
      if (node.closest('defs, mask, clipPath, pattern, marker, symbol')) return []

      const style = getComputedStyle(node)
      if (style.visibility !== 'visible' || Number(style.opacity) === 0) return []

      const properties = node.localName === 'line' ? ['stroke'] : ['fill', 'stroke']
      return properties.flatMap(property => {
        if (Number(style.getPropertyValue(property + '-opacity')) === 0) return []

        const paint = style.getPropertyValue(property).match(/^rgba?\((\d+), (\d+), (\d+)(?:, ([\d.]+))?\)$/)
        if (!paint || Number(paint[4] ?? 1) < 0.15) return []

        const [r, g, b] = paint.slice(1, 4).map(value => {
          const channel = Number(value) / 255
          return channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4
        })
        return [0.2126 * r + 0.7152 * g + 0.0722 * b]
      })
    })
    return luminances.length && luminances.every(value => value > 0.48) ? 'dark' : 'light'
  }

  function freezePaint(svg, copy) {
    const originals = [svg, ...svg.querySelectorAll('*')]
    const clones = [copy, ...copy.querySelectorAll('*')]
    const localIds = new Set(originals.map(node => node.id).filter(Boolean))

    for (const [index, node] of originals.entries()) {
      if (!(node instanceof SVGElement)) continue

      const style = getComputedStyle(node)
      const properties = node.localName === 'stop' ? ['stop-color', 'stop-opacity'] : paintProperties
      for (const property of properties) {
        const value = style.getPropertyValue(property)
        const references = [...value.matchAll(/url\(["']?[^)]*?#([^"')]+)["']?\)/g)]
        if (value.includes('url(') && (!references.length || references.some(match => !localIds.has(match[1])))) continue

        const localValue = references.reduce((result, match) => result.replace(match[0], `url(#${match[1]})`), value)
        if (localValue) clones[index].style.setProperty(property, localValue)
      }
    }
  }

  function collect(svg) {
    const graphics = [...svg.querySelectorAll('path, rect, circle, line, ellipse, polyline, polygon, text, use, image')]
    const identity = window.mekaSvgSignature(svg)
    if (!graphics.length) return { signature: identity, empty: true }

    const geometry = graphics[0]?.getAttribute('d') || ''
    const standard = control(svg, geometry, graphics.length)
    if (standard) return { signature: identity, standard }

    const context = ownLabel(svg) ||
      svg.closest('button')?.getAttribute('aria-label') || svg.closest('button')?.textContent ||
      svg.closest('[role=img]')?.getAttribute('aria-label')
    const label = context?.replace(/\s+/g, ' ').trim().slice(0, 140)
    const metadata = classify(svg, label, geometry)
    const copy = svg.cloneNode(true)
    copy.removeAttribute('xmlns')
    if (copy.hasAttribute('viewBox')) {
      copy.removeAttribute('width')
      copy.removeAttribute('height')
    }
    freezePaint(svg, copy)
    copy.querySelectorAll('script, iframe, object, embed').forEach(node => node.remove())
    for (const node of [copy, ...copy.querySelectorAll('*')]) {
      for (const attr of [...node.attributes]) {
        if (/^on/i.test(attr.name) ||
          (/^(href|xlink:href)$/i.test(attr.name) && !/^(#|data:image\/)/i.test(attr.value))) {
          node.removeAttribute(attr.name)
        }
      }
    }
    return { signature: identity, svg: new XMLSerializer().serializeToString(copy),
      ...metadata, tone: previewTone(graphics) }
  }

  function displayed(root) {
    const drawings = [...root.querySelectorAll('svg')].filter(svg =>
      !svg.parentElement?.closest('svg') && svg.getClientRects().length &&
      svg.checkVisibility({ visibilityProperty: true, opacityProperty: true }))
    return drawings.map(collect).concat([...root.querySelectorAll('*')].flatMap(node => node.shadowRoot ? displayed(node.shadowRoot) : []))
  }

  window.svgCollector = { displayed }
}

const assets = new Map()
const maskedControls = new Map()
const emptyDrawings = new Set()
const processed = new Set()
const illustrated = new Set()
mkdirSync(path.join(build, 'assets'))

function record(ids, drawings) {
  for (const id of ids) processed.add(id)
  for (const { signature, svg, label, category, tone, standard, empty } of drawings) {
    const digest = createHash('sha256').update(signature).digest('hex')
    if (empty) {
      emptyDrawings.add(digest)
      continue
    }
    if (standard) {
      if (!Object.hasOwn(lucide, standard)) throw new Error(`Icône Lucide manquante · ${standard}`)
      maskedControls.set(digest, standard)
      continue
    }
    let entry = assets.get(digest)
    if (!entry) {
      entry = { id: digest, label, category, tone, exercises: new Set() }
      assets.set(digest, entry)
      writeFileSync(path.join(build, 'assets', digest + '.svg'), svg)
    }
    entry.label ||= label
    for (const id of ids) {
      entry.exercises.add(id)
      illustrated.add(id)
    }
  }
}

async function run() {
  const browser = await chromium.launch({ channel: 'chrome', args: ['--disable-background-networking'] })
  try {
    const context = await browser.newContext({ viewport: { width: 1280, height: 960 } })
    const { svgSignature } = await import(pathToFileURL(path.join(modules, 'svg_signature.js')).href)
    await context.addInitScript({
      content: `window.mekaSvgSignature = ${svgSignature.toString()}; (${installCollector.toString()})(${JSON.stringify(rules)});`
    })
    const failures = []
    await context.route('**/*', route => {
      const url = new URL(route.request().url())
      const name = url.pathname
      if (url.origin === origin && /^\/(?:page-\d+|catalogue_[a-z0-9_]+)\.html$/.test(name)) {
        return route.fulfill({ path: path.join(build, name), contentType: 'text/html; charset=utf-8' })
      }
      if (url.origin === origin && /^\/modules\/[a-z0-9_\/]+\.js$/.test(name)) {
        return route.fulfill({ path: path.join(modules, name.slice('/modules/'.length)), contentType: 'text/javascript' })
      }
      if (url.origin === origin && /^\/css\/[a-z0-9_]+\.css$/.test(name)) {
        return route.fulfill({ path: path.join(styles, name.slice('/css/'.length)), contentType: 'text/css' })
      }
      if (url.origin === origin && (name === '/' || name === '/favicon.ico')) {
        return route.fulfill({ status: 200, contentType: 'text/html', body: '' })
      }
      failures.push(`Ressource inattendue · ${url.origin}${name}`)
      return route.abort()
    })
    const pageFor = async () => {
      const page = await context.newPage()
      page.on('pageerror', error => failures.push(`${page.url()} · ${error.message}`))
      return page
    }
    await Promise.all([
      (async () => {
        const page = await pageFor()
        for (const name of plan.pages) {
          await page.goto(`${origin}/${name}`)
          await page.waitForFunction(() => window.materialsReady !== undefined)
          const results = await page.evaluate(async () => {
            await window.materialsReady
            return [...document.querySelectorAll('[data-exercise-id]')].map(article => {
              const drawings = window.svgCollector.displayed(article)
              for (const node of article.querySelectorAll('[data-exercise-material-target=canvas]')) {
                const switcher = node.shadowRoot?.querySelector('.material-switch button[aria-pressed=false]')
                if (switcher) {
                  switcher.click()
                  drawings.push(...window.svgCollector.displayed(node.shadowRoot))
                }
              }
              return [Number(article.dataset.exerciseId), drawings]
            })
          })
          for (const [id, drawings] of results) record([id], drawings)
        }
        console.log(`Fiches natives · ${plan.pages.length} pages de rendu`)
        await page.close()
      })(),
      ...Object.entries(plan.readers).map(async ([name, exercises]) => {
        const page = await pageFor()
        for (const { route, id, displayCode } of exercises) {
          await page.goto(`${origin}/${name}?theme=light#${route}`, { waitUntil: 'load' })
          const expected = { route, code: plan.exercises[id].code, displayCode: displayCode || plan.exercises[id].code }
          try {
            await page.waitForFunction(expected => {
              const main = [...document.querySelectorAll('main')].findLast(area => area.checkVisibility())
              if (decodeURIComponent(location.hash.slice(1)) !== expected.route || !main) return false
              return expected.code.startsWith('M-')
                ? main.querySelector('[data-exercise]')?.dataset.exercise === expected.displayCode
                : main.querySelector('[data-case]')?.dataset.case === expected.route
            }, expected, { timeout: 7000 })
          } catch (error) {
            throw new Error(`Référence du lecteur absente · ${expected.code} · ${expected.route}`, { cause: error })
          }
          const details = await page.evaluate(() => {
            const main = [...document.querySelectorAll('main')].findLast(area => area.checkVisibility())
            return window.svgCollector.displayed(main)
          })
          record([id], details)
        }
        console.log(`${name} · ${exercises.length} exercices`)
        await page.close()
      })
    ])
    if (failures.length) throw new Error(failures.slice(0, 12).join('\n'))
    const reviewPreviews = Object.values(plan.review_previews)
    for (const ids of reviewPreviews) record(ids, [])
    const controls = {}
    for (const [id, name] of maskedControls) {
      if (assets.has(id)) throw new Error(`Visuel collecté et masqué · ${id}`)
      controls[name] = (controls[name] || 0) + 1
    }
    const order = (a, b) => plan.exercises[a].code.localeCompare(plan.exercises[b].code, 'fr')
    const entries = [...assets.values()].map(entry => {
      const exercises = [...entry.exercises].sort(order)
      const fallback = entry.category === 'objets' ? 'Illustration réutilisée' : 'Schéma réutilisé'
      return { ...entry, label: entry.label || (exercises.length > 1 ? fallback : plan.exercises[exercises[0]].title), exercises }
    })
    entries.sort((a, b) => b.exercises.length - a.exercises.length || a.label.localeCompare(b.label, 'fr') || a.id.localeCompare(b.id))
    writeFileSync(path.join(build, 'result.json'), JSON.stringify({
      assets: entries, processed: [...processed], illustrated_exercises: illustrated.size,
      excluded: { standard_ui: controls, review_previews: reviewPreviews.length, empty_drawings: emptyDrawings.size }
    }))
  } finally {
    await browser.close()
  }
}

run().catch(error => { console.error(error); process.exitCode = 1 })
