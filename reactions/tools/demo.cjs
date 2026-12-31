// Capture the README directly from the offline preview. Run from the repo root.
const {chromium}=require('../../.local/node_modules/playwright-core')
const {execFileSync}=require('node:child_process')
const fs=require('node:fs'),path=require('node:path'),os=require('node:os')
const {pathToFileURL}=require('node:url')
const assert=require('node:assert/strict')

async function capture(){
 const browser=await chromium.launch({executablePath:process.env.EDGE||'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true})
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'wrist-demo-'))
 try{
  const page=await browser.newPage({viewport:{width:922,height:620},reducedMotion:'reduce'})
  await page.clock.install({time:new Date(2026,11,20,18,29)})
  await page.clock.pauseAt(new Date(2026,11,20,18,30))
  await page.goto(pathToFileURL(path.resolve('reactions/事件预览.html')).href+'#sun')
  const groups=['日常互动','一日作息','状态提醒']
  assert.deepEqual(await page.locator('#groups button:visible').allTextContents(),groups)
  const scenes=[
   ['周二',2,'闹钟到点'],
   ['周五',1,'午饭时间'],
   ['周一',0,'万步达成'],
   ['周日',0,'喝水提醒'],
   ['周四',0,'连续点击'],
   ['周三',2,'电量偏低'],
   ['周六',2,'电量偏低'],
   ['周二',1,'晚安'],
   ['周日',1,'深夜轻点','P13']
  ]
  for(const [i,[day,g,event,pose]] of scenes.entries()){
   await page.getByRole('button',{name:day,exact:true}).click()
   await page.locator('#groups button').nth(g).click()
   const button=page.locator('#tray button:visible').filter({hasText:event})
   await button.click()
   const portrait=page.locator('#portrait')
   if(pose){
    const expected='assets/p7_'+pose+'.png'
    if(await portrait.getAttribute('src')!==expected)await button.click()
    assert.equal(await portrait.getAttribute('src'),expected)
   }
   await page.mouse.move(0,0)
   await page.evaluate(async()=>{
    await document.fonts.ready
    await Promise.all(Array.from(document.images,im=>im.decode()))
    if(document.documentElement.scrollHeight>innerHeight)throw Error('Preview clipped')
   })
   await page.screenshot({path:path.join(dir,i+'.png')})
  }
  execFileSync('ffmpeg',['-v','error','-framerate','1/3','-i',path.join(dir,'%d.png'),
   '-filter_complex','split[a][b];[a]palettegen=stats_mode=single[p];[b][p]paletteuse=new=1:dither=none',
   '-loop','0','-final_delay','300',path.join(dir,'demo.gif')])
  fs.copyFileSync(path.join(dir,'demo.gif'),'image/demo.gif')
 }finally{
  fs.rmSync(dir,{recursive:true,force:true,maxRetries:3})
  await browser.close()
 }
}
capture().catch(e=>{console.error(e);process.exitCode=1})
