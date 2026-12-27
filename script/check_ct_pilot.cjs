'use strict'
// Uniquement par le test Rails transactionnel. Les trois documents du lecteur sont
// comparés hors ligne. Dans /admin, seules les ressources de Puma sont admises.
const {readFileSync}=require('node:fs')
const {join}=require('node:path')
const {homedir}=require('node:os')
const assert=require('node:assert/strict')
const {chromium}=require(require.resolve('playwright',{paths:[
  __dirname,join(homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node')]}))
const local=require('../../audit_documentaire_meka/etape_2/catalogue_critique/tools/check_ci_v2.cjs')
const {viewport}=local
const themes={light:'Clair',dark:'Sombre'}
const stats={width:viewport.width,themes:2,courses:0,listTasks:0,tasks:0,courseStages:0,tabs:0}
const errors=[],pages=new Set()
const main='.material-preview[data-subject="CT"][data-rendered="true"]'
const visible='.source-body section:not([hidden])'
const assertClean=()=>assert.deepEqual(errors.slice(0,3),[])

async function sources(page,unit,visitAll=false) {
  const panel=page.locator('.source-panel')
  const tabs=panel.locator('.src-tab')
  assert.equal(await tabs.count(),unit.pages.length)
  assert.equal(await panel.locator('.legal-banner').getAttribute('data-policy'),'INTERNAL_REVIEW_ONLY')
  assert.match(await panel.locator('.legal-banner').innerText(),/source_reuse: BLOCKED/)
  const more=panel.locator('.src-more:not([open]) > summary')
  if(visitAll&&await more.count())await more.click()
  for(let i=0;i<(visitAll?unit.pages.length:1);i++){
    if(visitAll){
      await tabs.nth(i).click()
      stats.tabs++
    }
    const img=page.locator(visible+' .pdf-frame img')
    await img.waitFor({state:'visible'})
    const result=await img.evaluate(async image=>{
      await image.decode()
      const section=image.closest('section')
      const note=section.querySelector('.src-note')
      return {path:new URL(image.src).pathname,loaded:image.naturalWidth>0&&image.naturalHeight>0,
        below:image.getBoundingClientRect().bottom<=note.getBoundingClientRect().top,
        note:note.innerText.includes('Constat')&&note.innerText.includes('Adaptation MEKA')&&!note.innerText.includes('Non renseigné')}
    })
    assert.deepEqual(result,{path:unit.pages[i],loaded:true,below:true,note:true},unit.code+' · PDF '+(i+1))
    pages.add(result.path)
  }
  if(visitAll)await tabs.first().click()
}

async function layout(page,mode,where){
  const problems=await page.evaluate(mode=>{
    const failures=[]
    const rect=el=>el.getBoundingClientRect()
    const check=el=>{
      if(el.clientWidth&&el.scrollWidth>el.clientWidth+2)failures.push('dépassement · '+el.className)
    }
    const panel=document.querySelector('.source-panel'),grid=document.querySelector('.review-grid')
    const left=rect(grid.querySelector('.review-content')),right=rect(panel)
    if(innerWidth!==1280||document.documentElement.scrollWidth>1280||document.documentElement.dataset.theme!==mode)failures.push('fenêtre ou thème')
    if(!left.width||!right.width||left.right>=right.left||panel.hidden)failures.push('PDF côte à côte')
    if(document.body.innerText.includes('Énoncé résolu')||document.querySelector('.material-fallback,[data-rendered=false],audio'))failures.push('texte technique ou média')
    for(const el of document.querySelectorAll('.review-grid,.review-content,.unit-nav,.source-panel,.src-tab,.unit-task,.record-title,.record-title h1'))check(el)
    for(const canvas of document.querySelectorAll('.material-preview[data-subject=CT] [data-exercise-material-target=canvas]')){
      if(!rect(canvas).width)continue
      const shadow=canvas.shadowRoot
      const art=shadow?.querySelector('.ci-stage')
      if(!art||rect(art).width<275){failures.push('planche absente ou trop petite');continue}
      if(!art.getAttribute('aria-label')||art.querySelector('image,foreignObject,script'))failures.push('accessibilité')
      for(const text of art.querySelectorAll('text')){
        const b=rect(text),a=rect(art)
        if(b.x<a.x-1||b.right>a.right+1||b.y<a.y-1||b.bottom>a.bottom+1)failures.push('libellé coupé')
      }
      for(const el of shadow.querySelectorAll('.ci-material,.ci-story,.ci-fields,.ci-field,.ci-choices,.ci-choice,.ci-ask,legend'))check(el)
      for(const choice of shadow.querySelectorAll('.ci-choice')){
        if(rect(choice).height<44||rect(choice).width<44)failures.push('surface du bouton')
      }
    }
    return failures
  },mode)
  assert.deepEqual(problems,[],where+' · '+mode+' · '+problems.join(', '))
  assertClean()
}
async function taskAt(card,task,proof) {
  const reference=proof.references[task.code]
  const actual=await local.card(card,reference.face)
  assert.equal(actual.svg,reference.svg,task.code+' · planche')
  assert.equal(actual.card,reference.card,task.code+' · consigne et choix')
  const fields=card.locator('fieldset')
  assert.equal(await fields.count(),2)
  for(let i=0;i<2;i++){
    const buttons=fields.nth(i).locator('.ci-choice')
    await buttons.first().click()
    assert.equal(await buttons.first().getAttribute('aria-pressed'),'true')
    await buttons.last().press('Space')
    assert.equal(await buttons.first().getAttribute('aria-pressed'),'false')
    assert.equal(await buttons.last().getAttribute('aria-pressed'),'true')
    await buttons.last().press('Enter')
    assert.equal(await buttons.last().getAttribute('aria-pressed'),'false')
  }
}
async function visit(page,href){
  const started=Date.now()
  await page.goto(href,{waitUntil:'domcontentloaded'})
  await page.locator(main+':visible .ci-stage').first().waitFor({state:'visible',timeout:6000})
  await page.locator(visible+' .pdf-frame img').evaluate(image=>image.decode())
  const time=Date.now()-started
  stats.slowestMs=Math.max(stats.slowestMs||0,time)
}
async function checkCourse(page,origin,mode,u,proof) {
  await visit(page,origin+u.path+'#cours')
  await page.locator('#tab-cours[aria-selected=true]').waitFor()
  assert.equal(await page.locator('h1').innerText(),u.title)
  if(u.code.endsWith('I01'))assert.match(await page.locator('.record-tags').innerText(),/Enrichissement facultatif/)
  assert.ok((await page.locator('.ci-course-prompt').innerText()).includes('?'))
  await layout(page,mode,u.code)
  await sources(page,u,true)
  for(const s of await page.locator('.lesson-content .lesson-fold > summary').all())await s.click()
  const stages=page.locator('#cours '+main+' .ci-stage')
  assert.equal(await stages.count(),8)
  for(let i=0;i<8;i++){
    const scene=stages.nth(i)
    assert.ok(await scene.isVisible(),u.code+' · dessin '+i)
    assert.equal(await local.stage(scene),proof.lessons[u.code][i])
    stats.courseStages++
  }
  await layout(page,mode,u.code+' paliers')
  stats.courses++
  await page.locator('#tab-voix').click()
  assert.match(await page.locator('#voix > .subdued').innerText(),/Audio non enregistré/)
  assert.ok(await page.locator('.source-panel').isHidden())
  await page.locator('#tab-exercices').click()
  await page.locator('#tab-exercices[aria-selected=true]').waitFor()
  await layout(page,mode,u.code+' exercices')
  assert.equal(await page.locator('#exercices .support-table').count(),0)
  assert.equal(await page.locator('#exercices .unit-task').count(),6)
  assert.deepEqual((await page.locator('#exercices .unit-task a.row-link').allTextContents()).map(s=>s.trim()),
    u.tasks.map(t=>t.code))
  for(const task of u.tasks){
    const entry=page.locator('#exercices .unit-task').filter({has:page.locator('a.row-link[href="'+task.path+'"]')})
    await taskAt(entry.locator(main+' .ci-story'),task,proof)
    stats.listTasks++
  }
  await page.locator('#tab-sources-pdf').click()
  assert.ok(await page.locator('.source-panel').isVisible())
  assert.ok(await page.locator('#exercices').isHidden())
}

async function checkTask(page,origin,mode,u,t,proof){
  await visit(page,origin+t.path)
  await layout(page,mode,t.code)
  const card=page.locator('.resolved-task')
  assert.equal(await card.locator('h2').innerText(),'Ce que voit l’élève')
  assert.equal(await card.locator('.support-table').count(),0)
  const stage=card.locator(main+' .ci-story')
  const inView=await stage.evaluate(el=>{
    const s=el.querySelector('.ci-stage').getBoundingClientRect(),prompt=el.querySelector('.ci-ask').getBoundingClientRect()
    const pdf=document.querySelector('.source-body section:not([hidden]) .pdf-frame img').getBoundingClientRect()
    return s.width>280&&s.bottom<=innerHeight&&prompt.top>=0&&s.right<pdf.left&&pdf.top<innerHeight&&pdf.bottom>0
  })
  assert.ok(inView,'La demande, la scène et la page doivent être visibles ensemble · '+t.code)
  await sources(page,u)
  const answer=page.locator('.private-answer .expected-answer')
  assert.ok(await answer.isHidden())
  await taskAt(stage,t,proof)
  const answerTab=page.locator('.ci-answer > summary')
  await answerTab.click()
  assert.ok(await answer.isVisible())
  await answerTab.click()
  assert.ok(await answer.isHidden())
  const table=page.locator('.technical-section .support-table')
  assert.equal(await table.count(),1)
  assert.ok(await table.isHidden())
  await page.locator('.technical-section > summary').click()
  assert.ok(await table.isHidden())
  await page.getByText('Tableau descriptif de la planche',{exact:true}).click()
  assert.ok(await table.isVisible())
  assert.deepEqual(await table.locator('th').allTextContents(),proof.references[t.code].face.support.columns)
  stats.tasks++
}
async function run() {
  const data=JSON.parse(readFileSync(0,'utf8'))
  assert.equal(data.scope,'ci-v2-pilote')
  assert.deepEqual(data.units.map(u=>u.code),['CT-CI-A01','CT-CI-I01'])
  assert.deepEqual(data.units.map(u=>u.pages.length),[5,4])
  assert.ok(Number.isInteger(data.port)&&data.port>0&&data.port!==3001)
  const origin='http://127.0.0.1:'+data.port
  const browser=await chromium.launch({channel:'chrome',headless:true,args:['--disable-extensions','--disable-background-networking']})
  try{
    const proof=await local.collect(browser)
    stats.dom=proof.hash
    const context=await browser.newContext({viewport,locale:'fr-FR',serviceWorkers:'block'})
    await context.route('**/*',route=>{
      const target=new URL(route.request().url())
      if(target.origin===origin)return route.continue()
      errors.push('Ressource externe refusée')
      return route.abort()
    })
    const page=await context.newPage()
    page.setDefaultTimeout(7000)
    page.on('pageerror',e=>errors.push(e.message.slice(0,200)))
    page.on('console',msg=>{if(msg.type()==='error')errors.push(msg.text().slice(0,210))})
    page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+new URL(r.url()).pathname)})
    await page.goto(origin+'/login')
    await page.fill('#email',data.email)
    await page.fill('#password',data.password)
    await page.getByRole('button',{name:'Se connecter'}).click()
    await page.waitForURL(url=>url.origin===origin&&/^\/admin\/?$/.test(url.pathname))
    for(const [mode,label] of Object.entries(themes)){
      await page.getByRole('group',{name:'Thème de l’interface'}).getByRole('button',{name:label}).click()
      for(const u of data.units){
        await checkCourse(page,origin,mode,u,proof)
        for(const t of u.tasks)await checkTask(page,origin,mode,u,t,proof)
      }
    }
    assertClean()
    console.log(JSON.stringify({...stats,distinctPages:pages.size,errors:errors.length}))
  }finally{await browser.close()}
}
run().catch(error=>{console.error(error,errors.slice(0,3));process.exitCode=1})
