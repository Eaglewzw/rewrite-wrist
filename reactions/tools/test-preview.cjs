// Optional browser test from repo root: npm install --prefix .local playwright-core@1.66.1
const {chromium}=require('../../.local/node_modules/playwright-core'), {pathToFileURL}=require('url'),path=require('path'),assert=require('node:assert/strict')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.EDGE||'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true,args:['--disable-background-networking','--no-first-run']})
 try{
 const page=await browser.newPage({viewport:{width:1024,height:650},reducedMotion:'reduce'})
 const errors=[]
 page.on("pageerror",e=>errors.push(e.message))
 page.on("requestfailed",r=>errors.push(r.url()))
 await page.clock.install({time:new Date(2026,11,14,10,7,0)})
 await page.clock.pauseAt(new Date(2026,11,14,10,8,0))
 await page.goto(pathToFileURL(path.resolve('reactions/事件预览.html')).href+'#sun')
 const ready=async()=>page.evaluate(()=>Promise.all(Array.from(document.images).filter(im=>im.src).map(im=>im.decode())))
 const choose=async d=>page.locator('nav button').nth(d).click()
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
 const captions=new Set()
 for(let d=0;d<7;d++){
  await choose(d)
  for(const [g,ids] of list.entries()){
   await group(g)
   for(const i of ids){
    await click(i);await ready()
    const ok=await page.evaluate(([d,i])=>day===d&&selected===i&&!badge.hidden&&digits.slice(0,4).map(im=>im.src.slice(-5,-4)).join('')===(events[i][3]||[new Date().getHours(),new Date().getMinutes()]).map(n=>String(n).padStart(2,'0')).join(''),[d,i])
    assert(ok,d+' '+i)
    const pool=await page.evaluate(()=>[poses[day][selected]].flat().map(k=>asset('p'+(day+1)+'_'+k)))
    if(d<6)assert.deepEqual(pool,['assets/p'+(d+1)+'_'+(i+1)+'.png'])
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
     const name=alternatives[id] || 'e'+(d+1)+'_'+(i+1)
     assert.equal(await caption(),'assets/'+name+'.png')
     assert(!captions.has(name),'Repeated line: '+name)
     captions.add(name)
    }
    const line=await caption()
    const still=await portrait()
    await page.clock.fastForward(9999)
    await status(i)
    assert.equal(await portrait(),still)
    assert.equal(await caption(),line)
    await page.clock.fastForward(1)
    await status(-1)
   }
  }
 }
 assert.equal(captions.size,132)
 // Switching days mid-reaction must preserve the event and switch both layers.
 await choose(1);await group(2);await click(4)
 for(const [d,e] of [[2,5],[3,16],[6,16]]){
  if(e===16 && d===3)await click(15)
  await choose(d-1);await ready()
  await status(e-1)
  assert.equal(await page.locator('#portrait').getAttribute('src'),'assets/p'+d+'_'+e+'.png')
  assert.equal(await page.evaluate(()=>badge.getAttribute('src')),'assets/e'+d+'_'+e+'.png')
 }
 await group(0)
 await touch(1);await status(0);await touch(2);await status(13);await touch(2);await status(14)
 await page.clock.fastForward(4999);await touch(1);await status(14)
 await page.clock.fastForward(1);await touch(1);await status(0)
 await page.clock.fastForward(10000);await status(-1)
 await page.clock.setSystemTime(new Date(2026,11,15,1,12,0))
 await touch(1);await status(12)
 assert.deepStrictEqual(errors,[])
 console.log('PASS: 126 preview cases + 6 alternatives with captions, images, sample times, expiry, taps, midnight, 7 viewport widths')
 }finally{await browser.close()}
})()
