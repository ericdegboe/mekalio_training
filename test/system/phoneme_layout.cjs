'use strict'
const { chromium } = require('../../script/local_playwright.cjs')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const rows = JSON.parse(fs.readFileSync(0,'utf8'))
const plans = { '06-E06':[5,6], '07-E06':[6,2], '08-E05':[9], '08-E06':[6,6], '09-E04':[10], '09-E05':[12], '10-E06':[4,4] }
const css = fs.readFileSync('app/assets/stylesheets/eleve.css','utf8')
const viewport = {width:1280,height:960}
const escape = s => s.replaceAll('&','&amp;').replaceAll('<','&lt;')
const documentFor = row => '<!doctype html><html lang="fr" data-pupil-theme="light"><meta charset="utf-8"><title>MEKA · Aperçu interne</title><style>'+css+
  'main{padding:36px 0}.notice{margin-bottom:16px;color:var(--quiet);font-size:15px}h2{font-size:21px;margin:0 0 20px}.pupil-space [aria-disabled=true]{cursor:default}</style>'+
  '<body class="pupil-space"><main class="pupil-main"><div class="notice">MEKA &nbsp; / &nbsp; Lecture CI &nbsp; / &nbsp; '+row.code+' · '+row.seed+
  ' &nbsp; · &nbsp; Aperçu interne sans lecture audio</div><article class="pupil-surface pupil-exercise pupil-listening"><h2>'+escape(row.prompt)+
  '</h2><div class="pupil-form">'+row.html+'</div></article></main></body></html>'
;(async()=>{
  const browser=await chromium.launch({channel:'chrome',args:['--disable-background-networking']})
  const issues=[]
  try {
    const page=await browser.newPage({viewport,colorScheme:'light',offline:true})
    page.on('pageerror',err=>issues.push(err.message))
    page.on('console',m=>{if(m.type()==='error')issues.push(m.text())})
    page.on('request',r=>issues.push(r.url()))
    const results=[]
    for (const row of rows) {
      const id=row.code.slice(-6), html=documentFor(row)
      const file='tmp/'+row.code+'-'+row.seed
      fs.writeFileSync(file+'.html',html)
      await page.goto('about:blank')
      await page.setContent(html)
      const data=await page.evaluate(()=>{
        const all=(el,s)=>Array.from(el.querySelectorAll(s))
        return {width:document.documentElement.scrollWidth,groups:all(document,'.phoneme-panel').map(panel=>({
          slots:all(panel,'button').map(b=>b.innerText.trim()),
          cards:all(panel,'.phoneme-card').map(c=>all(c,'button').map(b=>b.innerText.trim())),
          answers:all(panel,'label').map(l=>l.innerText.trim()), boxes:all(panel,'.phoneme-boxes').length,
          order:all(panel,'.phoneme-cue,button,input').map(t=>t.tagName)
        })), invisible:all(document,'button, input').filter(el=>el.getBoundingClientRect().width===0).length}
      })
      assert.equal(data.width,1280);assert.equal(data.invisible,0)
      const counts=row.code.endsWith('10-E06') && row.seed===36 ? [5,4] : plans[id]
      assert.deepEqual(data.groups.map(g=>g.slots.length),counts,row.code)
      const numbered=(label,n)=>Array.from({length:n},(_,i)=>label+' '+(i+1))
      const expectedFocus=[]
      for(const [i,g] of data.groups.entries()){
        const two=counts.length===2
        const choices=id==='07-E06' && i===1?['Début','Milieu','Fin']:numbered(id==='10-E06'?'Rangée':'Carte',id==='09-E04'?3:4)
        assert.deepEqual(g.answers,choices)
        assert.deepEqual(g.order,[...(two?['P']:[]),...g.slots.map(()=>'BUTTON'),...choices.map(()=>'INPUT')])
        if(id==='06-E06' && i===1)assert.equal(g.slots[1],'Syllabe à ajouter')
        if(id==='08-E05')assert.deepEqual(g.cards,Array(4).fill(['Avant','Après']))
        if(id==='09-E05')assert.deepEqual(g.cards,Array(4).fill(['Son 1','Son 2','Mot']))
        if(id==='09-E04'){assert.equal(g.slots[0],'Mot modèle');assert.deepEqual(g.cards,Array(3).fill(['Son 1','Son 2','Son 3']))}
        if(id==='10-E06')assert.equal(g.boxes,4)
        // Native radio groups have one Tab stop and use the arrow keys inside.
        expectedFocus.push(...(two?['cue'+i]:[]),...g.slots.map((_,k)=>'clip'+(k+(i?counts[0]:0))), 'answer'+i)
      }
      if(counts.length===2){
        for (const focus of expectedFocus){
          await page.keyboard.press('Tab')
          const actual=await page.evaluate(()=>{
            const t=document.activeElement
            const i=Array.from(document.querySelectorAll('.phoneme-panel')).indexOf(t.closest('fieldset'))
            return t.tagName==='BUTTON'?'clip'+t.dataset.slot:(t.tagName==='P'?'cue':'answer')+i
          })
          assert.equal(actual,focus,row.code+' '+row.seed)
          if(focus.startsWith('answer')){
            const panel=page.locator('fieldset').nth(+focus.slice(-1))
            for (let k=1;k<await panel.locator('input').count();k++) {
              await page.keyboard.press('ArrowRight')
              assert.equal(await panel.locator('input:focus').getAttribute('value'),String(k))
            }
          }
        }
      }
      if(row.seed==='référence'||(id==='10-E06'&&row.seed===36)){
        await page.setContent(html)
        await page.screenshot({path:file+'.png',fullPage:true})
      }
      results.push([row.code,row.seed,counts])
    }
    assert.deepEqual(issues,[])
    console.log(JSON.stringify({pages:results.length,viewport,mode:'clair',issues,tests:results}))
  } finally { await browser.close() }
})().catch(err=>{console.error(err);process.exitCode=1})
