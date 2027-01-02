// Optional browser test from repo root: npm install --prefix .local playwright-core@1.66.1
const {chromium}=require('../../.local/node_modules/playwright-core'), {pathToFileURL}=require('url'),path=require('path'),assert=require('node:assert/strict')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.EDGE||'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true,args:['--disable-background-networking','--no-first-run']})
 try{
 const page=await browser.newPage({viewport:{width:1024,height:650},reducedMotion:'reduce'})
 const errors=[]
 page.on("pageerror",e=>errors.push(e.message))
 page.on("requestfailed",r=>errors.push([page.url(),r.url(),r.failure()?.errorText]))
 await page.clock.install({time:new Date(2026,11,14,10,7,0)})
 await page.clock.pauseAt(new Date(2026,11,14,10,8,0))
 const url=pathToFileURL(path.resolve('reactions/事件预览.html')).href
 await page.goto(url+'#sun')
 const ready=async()=>page.evaluate(()=>Promise.all(Array.from(document.images).filter(im=>im.src).map(im=>im.decode())))
 const choose=async d=>{await page.locator('nav button').nth(d).click();await ready()}
 const group=async n=>page.locator('#groups button').nth(n).click()
 const click=async i=>page.locator('#tray button').nth(i).click()
 const status=async i=>assert.equal(await page.evaluate(()=>selected),i)
 const touch=async n=>{for(let j=0;j<n;j++)await page.locator('#tap').click()}
 await group(1); await click(11); await ready()
 await choose(4);await click(8)
 for(const width of [390,320,701,768,900,480,1024]){
  await page.setViewportSize({width,height:width<600?720:650})
  await ready()
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'overflow '+width)
 }
 const list=await page.evaluate(()=>groups)
 assert.equal(new Set(list.flat()).size,18)
 assert.equal(list.flat().length,18)
 await group(0)
 assert.equal(await page.locator('#tray button:visible').count(),6)
 assert.equal(await page.locator('#tray button:visible').filter({hasText:'连续点击'}).count(),1)
 assert.doesNotMatch(await page.locator('#tray').innerText(),/连点三次|连点五次/)
 const captions=new Set()
 for(let d=0;d<7;d++){
  await choose(d)
  for(const [g,ids] of list.entries()){
   await group(g)
   for(const i of ids){
    await click(i);await ready()
    const ok=await page.evaluate(([d,i])=>day===d&&selected===i&&badge.hidden===(i===17)&&digits.slice(0,4).map(im=>im.src.slice(-5,-4)).join('')===(events[i][3]||[new Date().getHours(),new Date().getMinutes()]).map(n=>String(n).padStart(2,'0')).join(''),[d,i])
    assert(ok,d+' '+i)
    const pool=await page.evaluate(()=>poses[day][selected].map(c=>asset(c.picture)))
    const slot=i<14?i+1:i+2
    if(i===17){
     assert.deepEqual(pool,['assets/drink'+(d+1)+'.png'])
     assert.equal(await page.locator('#portrait').getAttribute('src'),pool[0])
     assert(!captions.has(pool[0]))
     captions.add(pool[0])
     await page.clock.fastForward(5999);await status(i)
     await page.clock.fastForward(1);await status(-1)
     continue
    }
    if(i===13)assert.deepEqual(pool,(d===6?['R04','R05','S05']:[14,15]).map(k=>'assets/p'+(d+1)+'_'+k+'.png'))
    else if(d<6)assert.deepEqual(pool,['assets/p'+(d+1)+'_'+slot+'.png'])
    const portrait=()=>page.locator('#portrait').getAttribute('src')
    const first=await portrait()
    assert(pool.includes(first))
    const caption=()=>page.evaluate(()=>badge.getAttribute('src'))
    const alternatives={A01:'e7_1_A01',A05:'e7_1_A05',A02:'e7_8_A02',A03:'e7_13_A03',S05:'e7_15_S05',D06:'e7_18_D06'}
    for(let j=0;j<pool.length;j++){
     if(j){await click(i);await ready()}
     const src=await portrait()
     assert.equal(src,pool[(pool.indexOf(first)+j)%pool.length])
     const id=src.match(/^assets\/p7_(\w+)\.png$/)?.[1]
     const second=i===13 && (id==='R05'||src.endsWith('_15.png'))
     const name=alternatives[id] || 'e'+(d+1)+'_'+(second?15:slot)
     assert.equal(await caption(),'assets/'+name+'.png')
     assert(!captions.has(name),'Repeated line: '+name)
     captions.add(name)
    }
    const line=await caption()
    const still=await portrait()
    const clicked=[0,12,13].includes(i)
    assert.equal(await page.locator('#tray button').nth(i).getAttribute('data-mode'),clicked?'点击':'自动')
    await page.clock.fastForward(clicked?9999:5999)
    await status(i)
    assert.equal(await portrait(),still)
    assert.equal(await caption(),line)
    await page.clock.fastForward(1)
    await status(-1)
   }
  }
 }
 assert.equal(captions.size,139)
 // Switching days mid-reaction must preserve the event and switch both layers.
 await choose(1);await group(2);await click(4)
 for(const [d,e] of [[2,5],[3,16],[6,16]]){
  if(e===16 && d===3)await click(14)
  await choose(d-1);await ready()
  await status(e===16?14:e-1)
  assert.equal(await page.locator('#portrait').getAttribute('src'),'assets/p'+d+'_'+e+'.png')
  assert.equal(await page.evaluate(()=>badge.getAttribute('src')),'assets/e'+d+'_'+e+'.png')
 }
 await group(0)
 await touch(1);await status(0);await touch(2);await status(13);await touch(2);await status(13)
 await page.clock.fastForward(4999);await touch(1);await status(13)
 await page.clock.fastForward(1);await touch(1);await status(0)
 await page.clock.fastForward(10000);await status(-1)
 // The physical target chooses once on tap 3. More taps in this burst can
 // neither replace its art and line nor restart the ten-second display.
 for(let d=0;d<7;d++){
  await choose(d)
  await touch(2);await status(0)
  await page.clock.fastForward(1000);await touch(1);await status(13)
  const pair=()=>page.evaluate(()=>[$('#portrait').src,badge.src])
  const combo=await pair()
  await page.clock.fastForward(1000);await touch(5);await status(13)
  assert.deepEqual(await pair(),combo)
  await page.clock.fastForward(8999);await status(13)
  await page.clock.fastForward(1);await status(-1)
  if(d===6)await page.clock.fastForward(10000)
  await ready()
 }
 await page.locator('#more').click();await page.locator('#reset').click();await page.locator('#more').click()
 await choose(1)
 await page.clock.setSystemTime(new Date(2026,11,15,1,12,0))
 await touch(1);await status(12)

 // The week simulator is independent of direct event previews.
 const press=async id=>page.locator('#'+id).click()
 const portrait=()=>page.locator('#portrait').getAttribute('src')
 const frame=async name=>{
  await ready()
  assert.equal(await portrait(),'assets/'+name+'.png')
  assert(await page.evaluate(()=>badge.hidden&&$('#portrait').naturalWidth===192&&$('#portrait').naturalHeight===280))
 }
 const lights=async (saved,shown=saved)=>{
  await ready()
  const state=await page.evaluate(()=>({
   saved:Array.from(nav.children).reduce((m,b,i)=>m+(b.hasAttribute('data-lit')?1<<i:0),0),
   total:$('#total').textContent,
   dots:dots.map(im=>[im.getAttribute('src'),im.naturalWidth,im.naturalHeight,im.offsetLeft,im.offsetTop])
  }))
  assert.equal(state.saved,saved)
  assert.equal(state.total,saved.toString(2).replaceAll('0','').length+'/7')
  assert.deepEqual(state.dots,Array.from({length:7},(_,i)=>['assets/dot'+(shown&(1<<i)?1:0)+'.png',10,10,55+12*i,468]))
 }
 await page.clock.setSystemTime(new Date(2026,11,15,10,8,0))
 await page.goto(url+'?panel=week#fri')
 assert(await page.locator('#week').isVisible())
 assert.equal(await page.locator('nav [aria-pressed=true]').textContent(),'周五')
 await page.goto(url+'?v=0.5.4&panel=seasons#tue')
 assert(await page.locator('#seasons').isVisible())
 assert.equal(await page.locator('nav [aria-pressed=true]').textContent(),'周二')
 // The overlay should use the selected weekday and consume the exit tap.
 await page.clock.setSystemTime(new Date(2026,1,17,10,8))
 for(let i=0;i<6;i++){
  await press('key');await page.clock.fastForward(400)
  await frame('p2_0')
 }
 await press('key')
 await frame('diag');await lights(0)
 assert.match(await page.locator('#tap').getAttribute('aria-label'),/2026-02-17.*天气码8.*生日，春节/)
 assert.deepEqual(await page.evaluate(()=>diagnosticLayers.slice(-4).map(im=>im.getAttribute('src'))),
  [1,0,1,0].map(n=>'assets/dot'+n+'.png'))
 await press('key');await press('key');await frame('diag')
 await page.clock.fastForward(9999);await frame('diag')
 await page.clock.fastForward(1);await frame('p2_0')
 assert.equal(await page.evaluate(()=>diagnosticLayers.length),0)
 assert.equal(await page.locator('#tap').getAttribute('aria-label'),'和角色打招呼')
 await page.clock.setSystemTime(new Date(2026,11,15,10,8,0))
 await page.goto(url+'?panel=seasons&scene=diagnostics#sun')
 await frame('diag');await touch(1);await frame('p7_0');await lights(0)
 assert.equal(await page.evaluate(()=>diagnosticLayers.length),0)
 await page.goto(url+'#sun')
 assert.equal(await page.locator('header a').getAttribute('href'),'output/RewriteReact.face')
 assert.deepEqual(await page.locator('#groups button:visible').allTextContents(),['日常互动','一日作息','状态提醒'])
 await lights(0)
 await choose(6);await click(0);await page.clock.fastForward(10000)
 await frame('p7_0');await lights(0)
 await press('stamp');await frame('end1')
 await page.clock.fastForward(10000);await frame('p7_0')
 for(let d=0;d<6;d++){
  await choose(d);await press('stamp');await ready()
  assert.equal(await page.evaluate(()=>badge.getAttribute('src')),'assets/goal'+(d+1)+'.png')
  assert(await page.evaluate(()=>!badge.hidden&&badge.naturalWidth===172&&badge.naturalHeight===32))
  await page.clock.fastForward(10000);await frame('p'+(d+1)+'_0')
 }
 await lights(0)
 await press('more')
 for(let d=0;d<3;d++){
  await choose(d);await press('goal');await press('goal')
  await lights((1<<(d+1))-1)
 }
 await choose(3);await touch(1);await lights(15)
 await choose(4);await press('stamp');await lights(15)
 await page.clock.fastForward(3000);await press('stamp');await lights(15)
 await page.clock.fastForward(2999);await press('stamp');await lights(31)
 await choose(5);await press('goal');await lights(63)
 await choose(6);await press('stamp');await frame('end3')
 await touch(1);await status(0);await lights(127)
 await page.clock.fastForward(1000);await touch(2);await status(13)
 await page.clock.fastForward(9999);await status(13)
 await page.clock.fastForward(1);await frame('end4')
 await page.clock.fastForward(9999);await frame('end4')
 await page.clock.fastForward(1);await frame('p7_0')
 await touch(1);await page.clock.fastForward(10000);await frame('p7_0')
 await press('stamp');await frame('end4')
 await page.reload();await lights(127)
 // The keyboard-accessible slider temporarily replaces the dots without overwriting the week.
 await press('more');await choose(1)
 for(const [n,ending] of [1,1,1,2,2,2,3,4].entries()){
  await page.locator('#score').press(n?'ArrowRight':'Home')
  await frame('end'+ending);await lights(127,(1<<n)-1)
  assert.equal(await page.locator('nav [aria-pressed=true]').textContent(),'周日')
 }
 await page.locator('#score').press('Home')
 await press('play');await frame('end1')
 await page.clock.fastForward(10000);await frame('p7_0');await lights(127)
 await page.reload();await lights(127)
 await press('more');await press('reset');await lights(0)
 await page.reload();await lights(0)

 // Check the two secondary panels at phone, tablet and desktop sizes.
 await choose(0);await press('more')
 for(const tab of ['memories','occasions']){
  await press(tab)
  for(const width of [320,390,480,701,768,900,922,1024]){
   await page.setViewportSize({width,height:width<600?720:620})
   await ready()
   assert(await page.evaluate(()=>{
    const body=document.documentElement
    return body.scrollWidth<=innerWidth&&body.scrollHeight<=innerHeight&&
     Array.from(document.querySelectorAll('button,input')).filter(b=>b.offsetWidth).every(b=>{
      const r=b.getBoundingClientRect()
      return r.left>=0&&r.right<=innerWidth&&b.scrollWidth<=b.clientWidth
     })
   }),'overflow '+tab+' '+width)
  }
 }
 assert.equal(await page.locator('#seasons button:visible').count(),7)
 for(let d=0;d<7;d++){
  await choose(d)
  for(let i=0;i<7;i++){
   await page.locator('#seasons button').nth(i).click()
   const name='s'+(d+1)+'_'+(i+1)
   if(i===5&&d>=5){
    await frame(name)
    await page.clock.fastForward(9999);await frame(name)
    await page.locator('#seasons button').nth(i).click()
    assert.equal(await page.locator('#count').textContent(),'春节')
    assert((await page.locator('#tip').textContent()).includes(d===5?'春回千里绿，福到万家红':'烟花'))
   }
   await frame(name)
   assert.equal(await page.locator('#seasons [aria-pressed=true]').count(),1)
   if(i===3)assert.equal(await page.locator('#count').textContent(),d===6?'纪念日':'生日')
   await page.clock.fastForward(9999);await frame(name)
   await page.clock.fastForward(1);await frame('p'+(d+1)+'_0')
  }
 }
 await press('more');await choose(0)
 for(const n of [1,2,3,1]){
  const previous=await portrait()
  await press('key');await page.clock.fastForward(2999)
  assert.equal(await portrait(),previous)
  await page.clock.fastForward(1);await frame('s1_'+n)
 }
 await choose(1);await frame('s2_1')
 await page.clock.fastForward(10000);await choose(6)
 for(const n of [1,2,3,4]){
  const previous=await portrait()
  for(let i=0;i<(n===4?4:1);i++){
   await press('key');assert.equal(await portrait(),previous)
  }
  await page.clock.fastForward(3000);await frame('s7_'+n)
 }
 await lights(0)
 await press('memories')
 await choose(3);await press('goal')
 await choose(5);await press('goal');await lights(40)
 await choose(6);await press('goal');await lights(104)
 await page.clock.fastForward(3000);await press('key');await page.clock.fastForward(3000);await frame('s7_1')
 await page.clock.fastForward(9999);await frame('s7_1')
 await page.clock.fastForward(1);await frame('end2')
 await page.reload();await lights(104)

 // Local Monday midnight, including a single week spanning two calendar years.
 await page.clock.setSystemTime(new Date(2026,11,20,23,59,59))
 await page.clock.fastForward(1000);await lights(0)
 await page.clock.setSystemTime(new Date(2026,11,28,8))
 await choose(0);await press('more');await press('goal')
 await page.clock.setSystemTime(new Date(2027,0,3,12))
 await page.reload();await lights(1)
 await page.clock.setSystemTime(new Date(2027,0,4,0))
 await page.reload();await lights(0)
 // Actual New Year dates on both weekend days. Every replay stays on the chosen card.
 // The Sunday meet still queues the weekly finale.
 for(const [y,dd,weekday] of [[2027,6,6],[2034,19,7]]){
  // Use a new document for each date. A hash-only navigation retains JS state.
  await page.goto(url+'?panel=seasons&scene=spring&case='+y+'#'+(weekday===6?'sat':'sun'))
  const name='s'+weekday+'_6'
  await frame(name)
  await page.clock.setSystemTime(new Date(y,1,dd,10))
  await page.clock.fastForward(10000)
  assert.deepEqual(await page.evaluate(()=>[previewDate().getFullYear(),previewDate().getMonth(),previewDate().getDate()]),[y,1,dd])
  for(const first of [true,false]){
    await page.evaluate(s=>{Math.random=()=>s ? 0.95 : 0.05},first)
    await touch(2);await frame(name)
    await page.clock.fastForward(9999);await frame(name)
    await page.clock.fastForward(1)
    if(weekday===7&&first){await frame('end1');await page.clock.fastForward(10000)}
    await frame('p'+weekday+'_0')
  }
 }
 // A Valentine's Day on Monday plays the moonlit dance, including on replay.
 await page.goto(url+'?panel=seasons&scene=valentine#mon')
 await frame('s1_7')
 assert.match(await page.locator('#tip').textContent(),/瑚太朗.*篝.*舞/)
 await page.clock.setSystemTime(new Date(2028,1,14,10))
 await page.clock.fastForward(10000)
 await touch(2);await frame('s1_7')
 await page.clock.fastForward(9999);await frame('s1_7')
 await page.clock.fastForward(1);await frame('p1_0')
 await page.goto(url+'#mon')
 // A Valentine's Day replay can still upgrade to the single combo.
 await page.clock.setSystemTime(new Date(2027,1,14,9))
 await choose(5);await touch(2);await status(0)
 await choose(6);await touch(2);await frame('s7_7');await lights(64)
 await touch(1);await status(13);await touch(2);await status(13)
 await page.locator('#more').press('Enter')
 assert(await page.locator('#memories').evaluate(b=>document.activeElement===b))
 await page.clock.fastForward(10000);await frame('end1')
 await choose(0)
 // Rejected data, corrupt JSON, write errors and blocked storage must all remain playable.
 for(const value of ['{','128','-1','1.5','"2"']){
  await page.evaluate(v=>localStorage.setItem(storageKey,v==='{'?v:JSON.stringify({week,mask:JSON.parse(v)})),value)
  await page.reload();await lights(0)
 }
 await press('more');await press('goal');await lights(1)
 await page.evaluate(()=>{Storage.prototype.setItem=()=>{throw Error('quota exceeded')}})
 await choose(2);await press('goal');await lights(5)
 assert.match(await page.locator('#saved').textContent(),/仅本页/)
 await page.addInitScript(()=>Object.defineProperty(window,'localStorage',{get(){throw Error('storage blocked')}}))
 await page.reload();await lights(0)
 await press('more');await press('goal');await lights(4)
 assert.match(await page.locator('#saved').textContent(),/仅本页/)
 await press('reset');await lights(0)
 // Check each prefix in every tab, portrait variant, goal and ending.
 // Include the previous panel and preview cursor as well as image URLs.
 await page.goto(url+'?keys=all#sun')
 await ready()
 const direct=await page.evaluate(async()=>{
  let count=0
  const variants=new Set()
  const state=()=>[panel,group,selected,occasion,weather,mask,$('#portrait').src,badge.src,badge.hidden,$('#count').textContent].join('|')
  const decoded=()=>Promise.all(Array.from(document.images).filter(im=>im.src).map(im=>im.decode()))
  async function verify(){
   await decoded()
   const before=state(),previous=panel,oldWeather=weather
   for(let k=1;k<=6;k++){
    $('#key').click()
    if(state()!==before)throw Error('Unexpected screen on tap '+k+' from '+before)
   }
   $('#key').click()
   await decoded()
   if(!diagnosticLayers.length||$('#portrait').getAttribute('src')!==asset('diag')||
      panel!==previous||weather!==oldWeather)throw Error('Indirect diagnostic from '+before)
   count++
   tap.click()
   await decoded()
  }
  const original=Math.random
  try{
   for(let d=0;d<7;d++){
    setDay(d)
    switchPanel('tray')
    for(let g=0;g<3;g++){category(g);show();await verify()}
    for(let i=0;i<events.length;i++){
     const choices=poses[d][i]
     for(let j=0;j<choices.length;j++){
      Math.random=()=>(j+0.5)/choices.length
      show(i);variants.add(badge.hidden?$("#portrait").src:badge.src);await verify()
     }
    }
    switchPanel('week');show();await verify()
    if(d<6){showGoal();await verify()}
    else for(const n of [0,3,6,7]){playEnding(n);await verify()}
    switchPanel('seasons');show();await verify()
    for(let i=0;i<7;i++){showOccasion(i);await verify()}
   }
  }finally{Math.random=original}
  return [count,variants.size]
 })
 assert.deepEqual(direct,[233,139])
 await ready()
 await page.goto(url+'?keys=expiry#sun')
 await ready()
 await group(0);await click(0);await ready()
 const held=await portrait()
 await page.clock.fastForward(9500)
 for(let i=0;i<6;i++){
  await press('key');await page.clock.fastForward(350)
  assert.equal(await portrait(),held)
  assert(await page.locator('#tray').isVisible())
 }
 await press('key');await frame('diag')
 await page.clock.fastForward(4000);await frame('diag')
 for(let i=0;i<7;i++){await press('key');await frame('diag')}
 await page.clock.fastForward(8000);await frame('diag')
 await touch(1);await frame('p7_0')
 await press('key');await choose(2);await page.clock.fastForward(4000)
 await frame('p3_0')
 assert(await page.locator('#tray').isVisible())
 // No button presses for fixed times. Check both sides of the boundaries
 // and the real clock during a catch-up instead of the preview sample time.
 const setLocal=(h,m,s=0)=>page.clock.setSystemTime(new Date(2026,11,15,h,m,s))
 const timeShown=()=>page.evaluate(()=>digits.slice(0,4).map(im=>im.src.slice(-5,-4)).join(''))
 await setLocal(8,29,59)
 await page.goto(url+'?test=live#tue')
 await status(-1)
 const slots=[[8,30,3],[9,0,17],[11,0,17],[11,11,15],[12,0,8],[13,0,17],
  [14,0,9],[15,0,17],[17,0,17],[17,30,10],[19,0,17],[23,30,11]]
 for(const [hour,minute,i] of slots){
  await setLocal(hour,minute,-1);await page.clock.runFor(1000)
  await status(i);await page.clock.runFor(5999);await status(i)
  await page.clock.runFor(1);await status(-1)
  await page.clock.runFor(4000);await status(-1)
 }
 await touch(1);await status(12);assert.equal(await timeShown(),'2330')
 await page.clock.runFor(9999);await status(12);await page.clock.runFor(1);await status(-1)
 await setLocal(23,59,59);await page.clock.runFor(2000);await status(-1)
 await touch(1);await status(12);assert.equal(await timeShown(),'0000')
 await setLocal(5,59,59);await page.goto(url+'?test=night#tue')
 await status(-1);await page.clock.runFor(1000);await touch(1);await status(0)
 await setLocal(12,0,59);await page.goto(url+'?test=catch-up#tue')
 await status(8);assert.equal(await timeShown(),'1200')
 await setLocal(12,1);await page.goto(url+'?test=skip#tue');await status(-1)
 await setLocal(11,11);await page.goto(url+'?test=priority#tue')
 await status(15);await page.clock.runFor(6000);await status(-1)
 await page.clock.runFor(3000);await status(-1);assert.equal(await timeShown(),'1111')
 await setLocal(17,29,58);await page.goto(url+'?test=manual#tue')
 await touch(1);await page.clock.runFor(9000);await status(0)
 await page.clock.runFor(2000);await status(10)
 await setLocal(10,0);await page.goto(url+'?test=tour#tue');await press('demo')
 for(const i of [3,17,1,2,15,8,9,10,16,11]){
  await status(i);await page.clock.runFor(5999);await status(i)
  const shown=await timeShown()
  await page.clock.runFor(1);await status(-1);assert.equal(await timeShown(),shown)
  await page.clock.runFor(3000)
 }
 await status(-1);await lights(0);assert.equal(await timeShown(),'2340')
 await touch(1);await status(12);await page.clock.runFor(10000);await status(-1)
 await press('demo');await status(3);await press('demo');await status(-1)
 await page.clock.runFor(12000);await status(-1)
 await page.goto(url+'?demo=night#tue');await ready();await status(11)
 assert.equal(await portrait(),'assets/p2_12.png')
 assert.equal(await page.evaluate(()=>!badge.hidden&&badge.getAttribute('src')),'assets/e2_12.png')
 await page.clock.runFor(1000);await touch(1);await status(12)
 await page.clock.runFor(9999);await status(12);await page.clock.runFor(1);await status(-1)
 console.log('PASS: automatic local time, 60-second window, 23:30 to 06:00, idle gaps, tour and tap override')
 assert.deepStrictEqual(errors,[])
 console.log('PASS: 233 direct seven-tap diagnostic paths, delayed single tap, held frame, cancelled tap and trailing taps')
 console.log('PASS: 18 events on 7 days, all 139 pairs, locked combos, 6s/10s expiry, cooldown, midnight, 7 viewport widths')
 console.log('PASS: 7 memory tasks, 8 scores, 4 endings, 49 weather and holiday cards, fixed Lunar New Year scenes and gesture replay, 8 responsive widths, reset and storage fallback')
 }finally{await browser.close()}
})()
