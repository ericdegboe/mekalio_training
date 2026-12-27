'use strict'
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const viewport = { width: 1280, height: 960 }
const themes = { light: 'Clair', dark: 'Sombre' }
async function run() {
  const data = JSON.parse(readFileSync(0, 'utf8'))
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
    page.on('requestfailed', r => {
      if (r.failure()?.errorText !== 'net::ERR_ABORTED') errors.push([r.failure(), new URL(r.url()).pathname])
    })
    assert.equal((await page.goto(origin + '/login')).status(), 200)
    await page.fill('#email', data.email)
    await page.fill('#password', data.password)
    await page.getByRole('button', { name: 'Se connecter' }).click()
    await page.waitForURL(url => url.origin === origin && /^\/admin\/?$/.test(url.pathname))
    for (const [mode, label] of Object.entries(themes)) {
      await page.getByRole('group', { name: 'Thème de l’interface' }).getByRole('button', { name: label }).click()
      for(const [code,path] of Object.entries(data.records)){
        const response=await page.goto(origin+path,{waitUntil:'domcontentloaded'})
        assert.equal(response.status(),200,code)
        await page.waitForFunction(()=>document.querySelector('.pdf-frame img')?.naturalWidth>0&&
          [...document.querySelectorAll('[data-controller=exercise-material]')].every(e=>e.dataset.rendered),null,{timeout:15000})
        const issue=await page.evaluate(({mode,code})=>{
          const issues=[]
          if(document.documentElement.dataset.theme!==mode||innerWidth!==1280||document.documentElement.scrollWidth>1280)issues.push('layout')
          const task=document.querySelector('.resolved-task')||document.querySelector('#exercices')
          const pdf=document.querySelector('.pdf-frame img'), note=pdf.closest('section').querySelector('.src-note')
          const rect=pdf.getBoundingClientRect()
          if(!rect.width||rect.left<task.getBoundingClientRect().right-1||rect.bottom>note.getBoundingClientRect().top+1)issues.push('pdf')
          if([...document.images].some(img=>img.complete&&!img.naturalWidth))issues.push('image')
          if(document.querySelector('[data-rendered=false]')) issues.push('rendu')
          if (/sound_[0-9a-f]+|Décor ·|cadre rectangulaire|médaillon rond/.test(task.innerText)) issues.push('texte technique')
          for (const el of task.querySelectorAll('.reading-cases,.reading-case,.reading-choices,.spoken-content')) {
            if (el.scrollWidth > el.clientWidth + 1) issues.push('largeur ' + el.className)
          }
          for (const group of task.querySelectorAll('.reading-cases')) {
            const digits = [...group.querySelectorAll('.reading-case small')].map(n=>n.textContent)
            if (!digits.length || digits.some((n,i)=>n!==String(i+1))) issues.push('cases Lecture')
          }
          if(!code.startsWith('R-') && task.querySelector('table'))issues.push('table')
          if(!code.startsWith('R-') && task.querySelectorAll('.material-preview').length !== (task.id === 'exercices' ? 6 : 1)) issues.push('planches')
          for(const el of task.querySelectorAll('.material-preview')){
            const root=el.querySelector('[data-exercise-material-target=canvas]').shadowRoot
            // The signed N05 reader uses HTML ten-frames and a number strip.
            if (code === 'M-CI-N05' && root?.querySelector('[data-matching=number_order]')) {
              const cards = [...root.querySelectorAll('.mp-card')]
              if (cards.length !== 4 || cards.some(card =>
                card.querySelectorAll('.mp-dots i').length !== 10 ||
                card.querySelectorAll('.mp-on').length !== Number(card.dataset.number))) issues.push('cartes')
            } else if (root?.querySelector('[data-matching=neighbours]')) {
              const cells = [...root.querySelectorAll('.graduated .tick b')].map(cell => cell.textContent)
              const axis = root.querySelector('.graduated')
              if (!axis || getComputedStyle(axis).display !== 'flex' ||
                  getComputedStyle(axis, ':before').height !== '3px' || cells.length !== 11 || cells.filter(v => v === '?').length !== 2 ||
                  cells.some((v,i) => v !== '?' && v !== String(i))) issues.push('droite 0 à 10')
            } else if (!root?.querySelector('svg,.word-pair,.number-dialog')) issues.push('support visuel')
            const count = selector => root.querySelectorAll(selector).length
            const values = selector => [...root.querySelectorAll(selector)].map(node => node.textContent.trim()).join('|')
            if (code === 'M-CI-C02-VIDE1' && (count('[data-calc-action=strike]') !== 3 ||
                /Après/.test(values('.calc-story')) || count('.is-crossed'))) issues.push('retrait')
            if (code === 'M-CI-C04-PARTS1' && (!count('.calc-branches') || count('.calc-pair .basket-box') !== 2)) issues.push('parties')
            if (code.startsWith('M-CI-C05-DIX') && (count('.calc-frame .calc-cell') !== 10 || count('.is-crossed'))) issues.push('dix')
            if (code === 'M-CI-N03-BOITES' && !/zéro.*neuf/s.test(values('.word-pair'))) issues.push('mots')
            if (code === 'M-CI-N04-TRAIN' && values('.entry .key') !== '1er|2e|3e|4e|5e|6e|7e|8e|9e') issues.push('rangs')
            if (code === 'M-CI-N06-BOURSE' && !values('.decade-caption').includes('1 dizaine (10)')) issues.push('dizaine')
            if (code === 'M-CI-N08-TRACE' && (values('.graduated.twenty .tick b') !== Array.from({length:21},(_,i)=>i).join('|') ||
                !count('.comparison') || !count('.order-guide'))) issues.push('droite 0 à 20')
            if (code === 'M-CI-P03-BASKET1' && !values('.mp-label').includes('Changement') && !values('.story-board').includes('Changement')) issues.push('changement')
            if (code === 'M-CI-P04-FRUIT1' && values('.entry legend') !== 'En tout') issues.push('champ')
            if (code === 'M-CI-P05-EQUALIZE1' && count('.mp-hole')) issues.push('indices')
            if (code === 'M-CI-M03-COUNTCUPS1' && (count('.water-pot [fill="#40bdf0"]') !== 2 || !count('.water-cup'))) issues.push('eau')
            if (code === 'M-CI-M05-FINDWEEKDAY1' && (count('.m-day') !== 7 || count('.vignette') !== 1)) issues.push('semaine')
            if (code === 'M-CI-G02-CROSSCHECK1' && [...root.querySelectorAll('.g-cell')].map(n => n.ariaLabel.slice(-1)).join('') !== 'ABCD') issues.push('cases')
            if (code === 'M-CI-G03-RELATIVESIDE1' && !values('.support-title').includes('vers le haut de la feuille')) issues.push('orientation')
            if (code === 'M-CI-G06-NODETRIP1' && (!count('.sp-lattice') || !count('.sp-count') || count('.sp-direction') !== 4)) issues.push('quadrillage')
            if (['CI-CT-TWIN','CI-CT-REQUEST','CI-CT-DISCS','CI-CT-SPOTDISC'].includes(code)) {
              const fields = root.querySelectorAll('.ci-field')
              const twin = code === 'CI-CT-TWIN'
              if (fields.length !== (twin ? 2 : 1) || fields[0].querySelectorAll('.ci-choice').length !== 4 ||
                  (twin && fields[1].querySelectorAll('.ci-zoom-pair').length !== 3)) issues.push('choix et gros plans')
            }
            for(const n of root?.querySelectorAll('.pupil,.ci-story,.ci-art,.board,.collection-stage,.ci-choices,.entry')||[]){
              if(n.clientWidth&&n.scrollWidth>n.clientWidth+1)issues.push(n.className+' '+n.scrollWidth+'/'+n.clientWidth)
            }
          }
          return issues
        },{mode,code})
        if(process.env.CI_CAPTURE==='yes'&& !path.includes('/units/')) await page.screenshot({path:'tmp/ci-check/'+mode+'-'+code+'.png'})
        if(issue.length)errors.push([code,mode,issue])
        if (path.includes('/units/')) {
          assert.deepEqual(await page.locator('#exercices .unit-task > a.row-link').allInnerTexts(), data.order[code], code)
        } else {
          const summary = page.locator('details.private-answer > summary')
          const answer = page.locator('.private-answer .expected-answer')
          assert.match(await summary.innerText(), /Corrigé privé · Relecture adulte/)
          assert.equal(await answer.isVisible(), false, code)
          await summary.click()
          assert.equal(await answer.isVisible(), true, code)
          await summary.click()
          assert.equal(await answer.isVisible(), false, code)
        }
        if (data.numbered[code]) {
          const labels = await page.locator('.resolved-task .task-field').evaluateAll(fields => fields.map(field =>
            [...field.querySelectorAll('.choice-list li, .reading-choices strong, .ink-label')].map(item => item.textContent.trim())
          ).filter(options => options.includes('Case 4')))
          assert.deepEqual(labels, data.numbered[code], code)
        }
        if (code === 'R-CI-D01-E02') {
          assert.deepEqual(await page.locator('.reading-case small').allInnerTexts(), ['1','2','3','4'])
          assert.deepEqual(await page.locator('.case-value').allInnerTexts(), ['h','u','n','m'])
        }
        if (['R-CI-L01-E01','R-CI-C02-E01'].includes(code)) {
          assert.equal(await page.locator('.reading-choices .reading-tile svg').count(), code.includes('L01') ? 4 : 2)
          assert.doesNotMatch(await page.locator('.reading-choices').innerText(), /mangue|tomate|seau|sac|bol/i)
        }
        if (['R-CI-C03-E01','R-CI-T05-E01'].includes(code)) {
          assert.equal(await page.locator('.spoken-choice').count(), 4)
          assert.deepEqual(await page.locator('.spoken-content li[data-stimulus^=audio_] strong').allInnerTexts(),
            [code.includes('T05') ? 'But' : 'Histoire'])
        }
        if (code === 'R-CI-P01-E01') {
          assert.equal(await page.locator('.spoken-content .phonetics').count(), 2)
          assert.match(await page.locator('.exercise-speech details:not([open])').textContent(), /sound_/)
        }
        if(code==='R-CI-T02-E04')assert.match(await page.locator('.spoken-content').innerText(),/Je veux tracer un dessin/)
        if(code==='R-CI-T02-E06'){
          assert.match(await page.locator('[data-stimulus=writing]').innerText(),/montre le mot écrit/)
          assert.match(await page.locator('[data-stimulus=action]').innerText(),/Je veux entendre la consigne/)
        }
        if(code.includes('LIGNE'))assert.ok(await page.locator('.ci-object svg').count())
        if(code.includes('PICKPOINT'))assert.equal(await page.locator('[data-badge-for]').count(),3)
        if(code.includes('SOLIDORFLAT'))assert.deepEqual((await page.locator('.entry .key').allInnerTexts()).map(s=>s.trim()).sort(),['Dessin plat','Vrai objet'])
        if (code === 'M-CI-C02-VIDE1') {
          const orange = page.locator('[data-calc-action=strike]').first()
          await orange.click()
          assert.equal(await orange.getAttribute('aria-pressed'), 'true')
          assert.equal(await orange.evaluate(el => getComputedStyle(el, '::after').height), '4px')
          await page.locator('[data-calc-action=clear-strikes]').click()
          assert.equal(await orange.getAttribute('aria-pressed'), 'false')
        }
        if (code.startsWith('M-CI-C05-DIX')) {
          const ten = page.locator('[data-calc-action=ten]')
          for (const label of ['Continuer','Recommencer','Vers 10']) {
            await ten.click()
            assert.equal(await ten.innerText(), label)
          }
        }
        if(code.startsWith('CI-CT-')){
          const choice=page.locator('.ci-choices button').first()
          await choice.click()
          assert.equal(await choice.getAttribute('aria-pressed'),'true')
        }
        checked++
        console.log(mode,code,issue.join(','))
      }
      for(const view of ['2d','3d']){
        assert.equal((await page.goto(origin+data.graph+'?vue='+view,{waitUntil:'networkidle'})).status(),200)
        assert.equal(await page.locator('[data-map-action="'+view+'"]').getAttribute('aria-pressed'),'true')
        assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=1280))
        await page.waitForSelector('[data-map-world] circle')
        assert.equal(await page.locator('.space-controls').isVisible(), view === '3d')
        const graph=JSON.parse(await page.locator('[data-knowledge-admin] script[type="application/json"]').textContent())
        assert.equal(Object.keys(graph.nodes).length,86)
        assert.deepEqual(graph.grades,['CI'])
        for(const r of [...graph.relations,...graph.bridges])assert.ok(graph.nodes[r.source]&&graph.nodes[r.target])
      }
      assert.equal((await page.goto(origin+data.library,{waitUntil:'networkidle'})).status(),200)
      await page.waitForFunction(()=>document.querySelector('.svg-paper img')?.naturalWidth>0)
      await page.locator('.svg-card').first().click()
      await page.waitForFunction(()=>document.querySelector('dialog[open] img')?.naturalWidth>0)
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=1280))
      await page.keyboard.press('Escape')
      for (const unit of ['CT-CI-A02','M-CI-G03']) {
        const url = origin+data.library+'?vue=planches&unite='+unit
        assert.equal((await page.goto(url,{waitUntil:'networkidle'})).status(),200)
        assert.equal(await page.locator('.svg-boards .row-link').count(),6)
        assert.ok(await page.locator('.svg-boards [data-rendered=true]').count() >= 6)
        assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=1280))
      }
    }
    assert.deepEqual(errors,[])
    console.log(JSON.stringify({checked,width:1280,errors:0}))
  } finally {await browser.close()}
}
const errors=[]
let checked=0
run().catch(e=>{console.error(errors,e);process.exitCode=1})
