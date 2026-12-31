// Run with node from the Miband9 project root. Inkscape renders the device assets.
const fs=require("node:fs"),path=require("node:path"),{pathToFileURL}=require("node:url")
const {execFileSync}=require("node:child_process")
const promo=process.argv.includes('--promo')
const memoriesOnly=process.argv.includes('--memories-only')
const input="image/独立表情", assets=promo?"宣传视频/制作/高清图层":"reactions/assets"
if(promo)fs.mkdirSync(assets,{recursive:true})
const rows=JSON.parse(fs.readFileSync(input+"/sprites.json","utf8"))
const dir=fs.mkdtempSync(path.join(require("node:os").tmpdir(),"rw-sprites-"))
process.once('exit',()=>fs.rmSync(dir,{recursive:true,force:true,maxRetries:3}))
const write=(f,s)=>fs.writeFileSync(f,promo?s.replace(/width="(\d+)" height="(\d+)" viewBox/,(_,w,h)=>'width="'+w*4+'" height="'+h*4+'" viewBox'):s)
const svg=(w,h,s)=>'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="'+w+'" height="'+h+'" viewBox="0 0 '+w+' '+h+'">'+s+'</svg>'

const img=(f,x,y,w,h)=>'<image xlink:href="'+pathToFileURL(path.resolve(f)).href+'" x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'"/>'
const star=(x,y,r,c)=>'<path transform="translate('+x+' '+y+') scale('+r+')" fill="'+c+'" d="M0 -1Q.1 -.1 .82 0Q.1 .1 0 1Q-.1 .1 -.82 0Q-.1 -.1 0 -1Z"/>'
const gold='#ffda95', white='#fff7e8',ink='#0c0c19'

const colors=['#ffb77f','#94e7c0','#ff966e','#ffaeb5','#ffde80','#a9baff','#d8b5ff']
// Clock, full-length portraits and weekday layers are source PNGs in assets.
const people=['天王寺瑚太朗','神户小鸟','凤千早','千里朱音','中津静流','此花露西娅','篝']
const events=['轻点人物','晃动手腕','走路','早晨见面','闹钟到点','心率较快','心率较慢','元气值较低',
  '午饭时间','午后小憩','放学回家','晚安','深夜轻点','连续点击 A','连续点击 B','电量偏低','许愿时刻','万步达成']
const lines=JSON.parse(fs.readFileSync('reactions/角色台词.json','utf8'))
const matrix=people.map(name=>events.map(key=>lines.find(r=>r.角色===name)?.[key]))
if(lines.length!==7 || lines.some((r,i)=>r.角色!==people[i]||Object.keys(r).slice(1).join()!==events.join()) ||
   matrix.flat().some(s=>!s||[...s].length>7||/[<&>]/.test(s)) || new Set(matrix.flat()).size!==people.length*events.length)
 throw Error('请核对角色、事件顺序及台词，每句一到七字且不重复。')
// For Monday–Saturday image IDs match the event IDs. Only render the approved
// sources, not every crop in the source archive.
const sprites=rows.filter(r=>r.day===7)
const batteries=new Set()
for(let day=1;day<=6;day++){
 const folder=path.posix.dirname(rows.find(r=>r.day===day).file)+'/事件/'
 const layout=JSON.parse(fs.readFileSync(input+'/'+folder+'layout.json','utf8'))
 if(layout.length!==events.length||new Set(layout.map(r=>r.file)).size!==events.length)throw Error('检查第 '+day+' 天的表情数量或重复文件')
 layout.forEach((r,i)=>{
  if(r.event!==events[i])throw Error('第 '+day+' 天的事件顺序有误 '+r.event)
  const file=path.posix.normalize(folder+r.file),png=fs.readFileSync(input+'/'+file)
  if(r.battery){
   if(r.event!=='电量偏低')throw Error('电池图标与事件不匹配')
   batteries.add('e'+day+'_'+(i+1))
  }
  sprites.push({...r,day,index:i+1,file,width:png.readUInt32BE(16),height:png.readUInt32BE(20),
   original:r.file.startsWith('../')&&!r.transform})
 })
}
// Sunday cutouts use the same bottom-centred 176 × 211 box as the review page.
// Offsets are relative to the 180 × 219 window. P13 includes a wide light panel.
const sunday='07_篝/事件/'
for(const r of JSON.parse(fs.readFileSync(input+'/'+sunday+'layout.json','utf8'))){
 const file=sunday+r.file
 const png=fs.readFileSync(input+'/'+file)
 sprites.push({...r,day:7,index:r.file.split('_')[0],file,width:png.readUInt32BE(16),height:png.readUInt32BE(20)})
}
if(promo){
 const full=JSON.parse(fs.readFileSync('image/角色索引.json','utf8'))
 const bounds=[[199,163,615,1377],[104,208,885,1331],[199,215,669,1325],[201,271,665,1268],[77,283,914,1256],[204,184,704,1355],[130,280,849,1260]]
 full.forEach(({body},i)=>{
  const c=colors[i],[x,y,w,h]=bounds[i],k=Math.min(180/w,268/h)
  const backdrop=`<defs><linearGradient id="glow" x2="0" y2="1"><stop stop-color="${c}"/><stop offset="1" stop-color="#fff4dc"/></linearGradient>
  <pattern id="dots" width="18" height="18" patternUnits="userSpaceOnUse"><circle cx="4" cy="4" r="2.7" fill="white" opacity=".44"/><circle cx="13" cy="13" r="2.7" fill="white" opacity=".44"/></pattern></defs>
  <rect width="192" height="280" fill="${ink}"/>
  <path d="M11 77Q17 57 35 42M157 42Q175 57 181 77M11 209Q18 230 35 244M157 244Q175 230 181 209" fill="none" stroke="${c}" stroke-width="1.1"/>
  <rect x="10" y="25" width="172" height="236" rx="86" fill="url(#glow)"/>
  <rect x="10" y="25" width="172" height="236" rx="86" fill="url(#dots)"/>`
  write(path.join(dir,'p'+(i+1)+'_0.svg'),svg(192,280,backdrop+star(26,23,10,c)+star(173,36,6,white)+star(18,239,5,white)+star(161,254,9,c)+img('image/'+body,96-(x+w/2)*k,140-(y+h/2)*k,1072*k,1540*k)))
 })
}
for(const r of sprites){
 const {day,index,width:w,height:h}=r, f=input+'/'+r.file,c=colors[day-1]
 const native=day===3 && (index===3 || index===8)
 const [dx,dy,zoom]=r.transform||[0,0,1]
 const k=Math.min(176/w,211/h)*zoom
 // Keep the two colour-corrected episode stills at their original resolution.
 const hd='image/凤千早来源/宣传片高清/0'+index+'.png'
 const source=promo && native && fs.existsSync(hd) ? hd : f
 const [x,y,width,height]=r.box||[90+dx-w*k/2,(r.original||!r.event?220:219)+dy-h*k,w*k,h*k]
 const artwork=native ? img(source,Math.round(96-w/2),237-h,w,h) : img(f,6+x,18+y,width,height)
 const s=`<defs><pattern id="dots" width="18" height="18" patternUnits="userSpaceOnUse"><circle cx="4" cy="4" r="2.7" fill="#fff" opacity=".43"/><circle cx="13" cy="13" r="2.7" fill="#fff" opacity=".43"/></pattern>
 <linearGradient id="light" x2="0" y2="1"><stop stop-color="${c}"/><stop offset="1" stop-color="#fff4dd"/></linearGradient>
 <clipPath id="portrait"><rect x="6" y="18" width="180" height="219" rx="72"/></clipPath></defs>
 <rect width="192" height="280" fill="${ink}"/>
 <g clip-path="url(#portrait)"><rect width="192" height="238" fill="url(#light)"/><rect width="192" height="238" fill="url(#dots)"/>
 ${artwork}</g>
 ${star(24,24,10,c)}${star(169,233,8,c)}${star(175,36,5,white)}${star(20,222,5,white)}`
 write(path.join(dir,'p'+day+'_'+index+'.svg'),svg(192,280,s))
}

const tones=['#ffb4cb','#dcc2ff','#85e8bf','#ffdf8d','#ffbd8a','#ff9baf','#b6d5ff','#bce6a0',
 '#ffcb90','#a9dffa','#ffb29d','#c5b6ff','#abbcff','#ffb4d3','#ff9988','#ffe181','#ffeaa2','#8ceccf']
function badge(file,t,c){
 if(batteries.has(file)){
  const s=`<rect x="5" y="1" width="162" height="30" rx="15" fill="${c}"/>
   <rect x="15" y="10" width="19" height="12" rx="3" stroke="#482945" stroke-width="2" fill="#fff7ea"/>
   <rect x="35" y="13" width="2.7" height="6" rx="1.3" fill="#482945"/>
   <rect x="17" y="12" width="4" height="8" rx="1.3" fill="#ef4f5a"/>
   <text x="101" y="23" text-anchor="middle" font-size="18" font-family="Microsoft YaHei" font-weight="bold" fill="#251a32">${t}</text>`
  write(path.join(dir,file+'.svg'),svg(172,32,s))
  return
 }
 const end=/[！？，。]$/.test(t), half=22+9*t.length-(end?3:0)
 const s=`<rect x="${86-half}" y="1" width="${2*half}" height="30" rx="15" fill="${c}"/><text x="${end?90:86}" y="23" text-anchor="middle" font-size="18" font-family="Microsoft YaHei" font-weight="bold" fill="#251a32">${t}</text>${star(98-half,16,5,'#fffaf1')}${star(74+half,16,5,'#fffaf1')}`
 write(path.join(dir,file+'.svg'),svg(172,32,s))
}
matrix.forEach((labels,d)=>labels.forEach((t,i)=>badge('e'+(d+1)+'_'+(i+1),t,tones[i])))
const usedLines=new Set(matrix.flat())
for(const {event,index,line} of sprites.filter(r=>r.line!==undefined)){
 const i=events.indexOf(event)
 if(i<0 || typeof line!=='string' || !line || [...line].length>7 || /[<&>]/.test(line) || usedLines.has(line))
  throw Error('请核对篝的动作台词 '+index)
 usedLines.add(line)
 badge('e7_'+(i+1)+'_'+index,line,tones[i])
}
;['写入已验证','本次已写入','读到旧标记','存储不可用','标记异常'].forEach((t,i)=>
 badge('probe'+(i+1),t,i<3?'#85e8bf':'#ffb4cb'))
require('./memories.cjs')({svg,img,star,colors,ink,white,gold,input,sprites,usedLines,
  output:(name,markup)=>write(path.join(dir,name+'.svg'),markup)})
require('./diagnostics.cjs')({svg,star,ink,output:(name,markup)=>write(path.join(dir,name+'.svg'),markup)})
const files=fs.readdirSync(dir).filter(n=>n.endsWith('.svg')&&(!memoriesOnly||/^(goal|dot|end|s\d_|diag|drink)/.test(n)))
const commands=files.map(n=>'file-open:'+n+';export-filename:'+n.replace('.svg','.png')+';export-do;file-close').join('\n')
execFileSync('inkscape',['--shell'],{cwd:dir,input:commands+'\nquit\n',timeout:120000,stdio:['pipe','ignore','inherit']})
for(const f of files){const n=f.replace('.svg','.png');fs.copyFileSync(path.join(dir,n),assets+'/'+n)}
