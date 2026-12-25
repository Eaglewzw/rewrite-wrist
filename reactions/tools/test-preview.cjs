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
 for(let d=0;d<7;d++){
  await choose(d)
  for(const [g,ids] of list.entries()){
   await group(g)
   for(const i of ids){
    await click(i);await ready()
    const ok=await page.evaluate(([d,i])=>day===d&&selected===i&&$('#portrait').getAttribute('src')===asset('p'+(d+1)+'_'+poses[d][i])&&!badge.hidden&&badge.getAttribute('src')===asset('e'+(d+1)+'_'+(i+1))&&digits.slice(0,4).map(im=>im.src.slice(-5,-4)).join('')===(events[i][3]||[new Date().getHours(),new Date().getMinutes()]).map(n=>String(n).padStart(2,'0')).join(''),[d,i])
    assert(ok,d+' '+i)
    await page.clock.fastForward(9999)
    await status(i)
    await page.clock.fastForward(1)
    await status(-1)
   }
  }
 }
 await touch(1);await status(0);await touch(2);await status(13);await touch(2);await status(14)
 await page.clock.fastForward(4999);await touch(1);await status(14)
 await page.clock.fastForward(1);await touch(1);await status(0)
 await page.clock.fastForward(10000);await status(-1)
 await page.clock.setSystemTime(new Date(2026,11,15,1,12,0))
 await touch(1);await status(12)
 assert.deepStrictEqual(errors,[])
 console.log('PASS: 126 preview cases, images, sample times, expiry, taps, midnight, 7 viewport widths')
 }finally{await browser.close()}
})()
