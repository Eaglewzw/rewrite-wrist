const fs=require('fs'),path=require('path'),{pathToFileURL}=require('url'),cp=require('child_process')
const folder=fs.mkdtempSync(path.join(require("os").tmpdir(),"dialogue-check-"))
process.once('exit',()=>fs.rmSync(folder,{recursive:true,force:true,maxRetries:3}))
const lines=JSON.parse(fs.readFileSync('reactions/角色台词.json','utf8'))
const xml=(w,h,s)=>'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="'+w+'" height="'+h+'">'+s+'</svg>'
const img=(file,x,y,w,h)=>'<image xlink:href="'+pathToFileURL(path.resolve('reactions/assets',file+'.png')).href+'" x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'"/>'
const txt=(t,x,y,size,fill)=>'<text text-anchor="middle" x="'+x+'" y="'+y+'" font-family="Microsoft YaHei" font-weight="bold" font-size="'+size+'" fill="'+fill+'">'+t+'</text>'
const write=(name,w,h,s)=>{const f=path.join(folder,path.basename(name)+'.svg');fs.writeFileSync(f,xml(w,h,s));cp.execFileSync('inkscape',[f,'--export-filename='+path.resolve('image',name+'.png')])}
const sunday=JSON.parse(fs.readFileSync('image/独立表情/07_篝/事件/layout.json','utf8'))
const extras=sunday.filter(r=>r.line)
const sheetHeight=110+52*Object.keys(lines[0]).length+Math.ceil(extras.length/3)*60
let sheet='<rect width="1416" height="'+sheetHeight+'" fill="#161624"/>',faces='<rect width="1512" height="538" fill="#edf0f5"/>'
const names=Object.keys(lines[0]).slice(1)
const colors=['#ffb77f','#94e7c0','#ff966e','#ffaeb5','#ffde80','#a9baff','#d8b5ff']
const lua=fs.readFileSync('reactions/app/lua/main.lua','utf8')
const table=lua.match(/^local sundayFrames = (.*)$/m)[1]
const sundayPoses=JSON.parse(table.replaceAll('{','[').replaceAll('}',']'))
// The watch embeds the caption on Sunday too. The browser shares the original
// p7_3 PNG across "shake" and "alarm", using a separate caption overlay.
if(sundayPoses[4]!=='alarm')throw Error('缺少周日闹钟的独立手环资源')
sundayPoses[4]=3
const frames=lines.map((_,d)=>d===6?sundayPoses:names.map((_,i)=>i+1))
const html=fs.readFileSync('reactions/事件预览.html','utf8')
const holidays=lua.match(/^local newYear=\{(.+)\}$/m)[1]
if(holidays!==html.match(/^const lunarDates=\[(.+)\]$/m)[1])
 throw Error('春节日期在手环和预览中不一致')
const poses=JSON.parse(html.match(/^const sundayFrames=(.*)$/m)[1])
const eventNames=Array.from(html.split('const events=[')[1].split('\n]')[0].matchAll(/\['([^']+)'/g),m=>m[1])
const slots=JSON.parse(html.match(/^const slots=(.*)$/m)[1])
const combo=JSON.parse(lua.match(/^local comboFrames = (.*)$/m)[1].replace('{','[').replace('}',']'))
const slotNames=eventNames.flatMap((name,i)=>slots[i]==='drink'?[]:Array.isArray(slots[i])?[name+' A',name+' B']:name)
if(JSON.stringify(poses)!==JSON.stringify(sundayPoses)||names.join()!==slotNames.join()||
   slots.length!==eventNames.length||slots.flat().filter(id=>id!=='drink').some((id,i)=>id!==i+1)||
   slots[eventNames.indexOf('喝水提醒')]!=='drink'||
   JSON.stringify(slots[eventNames.indexOf('连续点击')])!==JSON.stringify(combo))
 throw Error('HTML 预览的表情或台词顺序与手环不一致')
const sundayFrames=frames[6].flatMap((f,i)=>[f].flat().map(k=>[names[i],k]))
const mapped=sundayFrames.filter(([,id])=>typeof id==='string')
if(JSON.stringify(mapped)!==JSON.stringify(sunday.map(r=>[r.event,r.file.split('_')[0]])))
 throw Error('篝的事件映射与审阅稿不一致')
const alternatives=frames[6].flatMap((f,i)=>[f].flat().slice(1).map(id=>[names[i],id]))
if(JSON.stringify(alternatives)!==JSON.stringify(extras.map(r=>[r.event,r.file.split('_')[0]])))
 throw Error('每个事件的第一张图使用基础台词，其余每张都需要单独的 line')
const sundayBadge=(e,id)=>'e7_'+e+([frames[6][e-1]].flat()[0]===id?'':'_'+id)
const memories=n=>Array.from({length:7},(_,i)=>img(i<n?'dot1':'dot0',55+12*i,468,10,10)).join('')
function dial(d,frame,score,id,monthDay='12'+(13+d),time='1008'){
 const digits=time+monthDay
 let s=img('top',0,0,192,106)+img('bottom',0,386,192,104)+img(frame,0,106,192,280)+img('label'+d,36,435,120,30)+memories(score)
 ;[26,57,104,135,45,65,107,127].forEach((x,i)=>s+=img((i<4?'hours':'month')+digits[i],x,i<4?40:394,i<4?31:20,i<4?58:34))
 return '<clipPath id="dial'+id+'"><rect width="192" height="490" rx="96"/></clipPath><g clip-path="url(#dial'+id+')">'+s+'</g>'
}
// Refresh the installer's existing 122 x 310 thumbnail, including the seven dots.
write('../reactions/images/preview',122,310,'<g transform="scale('+122/192+' '+310/490+')">'+dial(2,'p2_0',1,'thumb')+'</g>')
const board=(w,h)=>'<rect width="'+w+'" height="'+h+'" fill="#f4f1fa"/>'
let week=board(1512,538),rain=week,water=week,finale=board(904,584)
for(let d=1;d<=7;d++){
 const group='<g transform="translate('+(24+212*(d-1))+' 24)">'
 week+=group+dial(d,'p'+d+'_0',d-1,d)+'</g>'
 rain+=group+dial(d,'s'+d+'_1',d-1,d)+'</g>'
 water+=group+dial(d,'drink'+d,d-1,d,undefined,'1500')+'</g>'
}
;[2,4,6,7].forEach((score,i)=>{
 const title=['0–2 枚 · 空白页','3–5 枚 · 微笑','6 枚 · 书中星光','7 枚 · 最美好的回忆'][i]
 finale+='<g transform="translate('+(26+220*i)+' 24)">'+dial(7,'end'+(i+1),score,i)+txt(title,96,532,18,'#312341')+'</g>'
})
write('一周预览',1512,538,week)
write('雨天预览',1512,538,rain)
write('喝水提醒',1512,538,water)
write('周日结局',904,584,finale)
// Real Lunar New Year examples: Saturday 2027-02-06 and Sunday 2034-02-19.
let pair='<rect width="466" height="642" rx="28" fill="#fff3e5"/>'
pair+=txt('春联与烟花',233,48,24,'#842d2b')
;[6,7].forEach((d,i)=>{
 const x=28+218*i
 pair+='<g transform="translate('+x+' 73)">'+dial(d,'s'+d+'_6',d-1,'spring'+i,d===6?'0206':'0219')+
  txt(d===6?'露西娅 · 贴春联':'篝 · 仰望烟花',96,536,18,'#7c3024')+'</g>'
})
write('春联与烟花',466,642,pair)
// 2028-02-14 is a Monday.
write('月下共舞',192,490,dial(1,'s1_7',0,'valentine','0214'))
let spring='<rect width="904" height="762" rx="26" fill="#fff5e4"/>'
spring+=txt('腕上七日  ·  新春拜年',452,52,27,'#842d2b')
lines.forEach(({角色},i)=>{
 const x=26+220*(i%4)+(i<4?0:110), y=i<4?80:418
 spring+='<clipPath id="cny'+i+'"><rect x="'+x+'" y="'+y+'" width="192" height="280" rx="25"/></clipPath><g clip-path="url(#cny'+i+')">'+img('s'+(i+1)+'_6',x,y,192,280)+'</g>'
 spring+=txt(角色,x+96,y+312,18,'#63282a')
})
write('春节预览',904,762,spring)
let scenes=board(1512,2132)
for(let d=1;d<=7;d++){
 const x=24+212*(d-1)
 scenes+=txt(lines[d-1].角色,x+96,47,20,'#312341')
 for(let j=1;j<=7;j++){
  const y=70+(j-1)*294
  const id='season'+d+j
  scenes+='<clipPath id="'+id+'"><rect x="'+x+'" y="'+y+'" width="192" height="280" rx="26"/></clipPath><g clip-path="url(#'+id+')">'+img('s'+d+'_'+j,x,y,192,280)+'</g>'
 }
}
write('天气与节日',1512,2132,scenes)
names.concat('喝水提醒').forEach((n,i)=>sheet+=txt(n,68,132+i*52,17,'#dbdcea'))
const waterY=109+52*names.length
for(let d=1;d<=7;d++){
 const cx=226+181*(d-1),c=colors[d-1]
 sheet+=txt('周'+'一二三四五六日'[d-1],cx,39,15,c)+txt(lines[d-1].角色,cx,74,20,'#fffaf6')
 names.forEach((n,i)=>sheet+=img('e'+d+'_'+(i+1),cx-86,109+i*52,172,32))
 sheet+='<clipPath id="drink'+d+'"><rect x="'+(cx-86)+'" y="'+waterY+'" width="172" height="32"/></clipPath><g clip-path="url(#drink'+d+')">'+img('drink'+d,cx-96,waterY-244,192,280)+'</g>'
 const e=2, k=frames[d-1][e-1]
 faces+='<g transform="translate('+(24+212*(d-1))+' 24)"><clipPath id="w'+d+'"><rect width="192" height="490" rx="96"/></clipPath><g clip-path="url(#w'+d+')">'+img('top',0,0,192,106)+img('bottom',0,386,192,104)+img('p'+d+'_'+k,0,106,192,280)+img('label'+d,36,435,120,30)+img('e'+d+'_'+e,10,350,172,32)
 const digits='100812'+(13+d)
 ;[26,57,104,135,45,65,107,127].forEach((x,i)=>faces+=img((i<4?'hours':'month')+digits[i],x,i<4?40:394,i<4?31:20,i<4?58:34))
 faces+=memories(d-1)+'</g></g>'
}
sheet+=txt('篝 · 其他动作',93,waterY+53+31,18,colors[6])
extras.forEach(({event,file},i)=>{
 const [id,action]=path.basename(file,'.png').split('_')
 const x=298+(i%3)*405,y=waterY+53+Math.floor(i/3)*60
 sheet+=txt(event+' · '+action,x,y+31,16,'#dbdcea')+img(sundayBadge(names.indexOf(event)+1,id),x+106,y+9,172,32)
})
write('角色台词总览',1416,sheetHeight,sheet)
write('互动预览',1512,538,faces)
let wed='<rect width="900" height="1160" fill="#edf0f5"/>'
let portraits=''
for(let i=0;i<8;i++){
 const x=24+219*(i%4),y=24+573*Math.floor(i/4)
 const e=i+1, k=frames[2][i]
 wed+='<g transform="translate('+x+' '+y+')"><clipPath id="event'+e+'"><rect width="192" height="490" rx="96"/></clipPath><g clip-path="url(#event'+e+')">'+img('top',0,0,192,106)+img('bottom',0,386,192,104)+img('p3_'+k,0,106,192,280)+img('label3',36,435,120,30)+img('e3_'+e,10,350,172,32)
 ;[26,57,104,135,45,65,107,127].forEach((a,j)=>wed+=img((j<4?'hours':'month')+'10081216'[j],a,j<4?40:394,j<4?31:20,j<4?58:34))
 wed+=memories(2)+'</g>'+txt(names[i],96,528,20,'#242235')+'</g>'
 portraits+=img('../../image/独立表情/03_鳳 ちはや/0'+e,(i%4)*340+10,Math.floor(i/4)*406+8,320,390)
}
write('凤千早事件预览',900,1160,wed)
// Include the original poses as well as the approved additions.
const sunHeight=24+340*5
let sun='<rect width="1104" height="'+sunHeight+'" fill="#f5f1fc"/>'
sundayFrames.push(['喝水提醒','drink'])
sundayFrames.forEach(([event,id],i)=>{
 const e=names.indexOf(event)+1
 const x=24+216*(i%5),y=24+340*Math.floor(i/5)
 sun+='<g transform="translate('+x+' '+y+')"><clipPath id="s'+i+'"><rect width="192" height="280" rx="30"/></clipPath><g clip-path="url(#s'+i+')">'+
  (id==='drink'?img('drink7',0,0,192,280):img('p7_'+id,0,0,192,280)+img(sundayBadge(e,id),10,244,172,32))+'</g>'+txt(event,96,310,19,'#312341')+'</g>'
})
write('篝事件预览',1104,sunHeight,sun)
write('03_鳳 ちはや_补绘',1360,812,portraits)
const rows=JSON.parse(fs.readFileSync('image/独立表情/sprites.json','utf8'))
let grid='<rect width="1396" height="1298" fill="#f0ede8"/>'
for(const r of rows){
 const x=24+(r.index-1)*170, y=12+(r.day-1)*182
 const caption=r.file.includes('extra_')?'EXTRA':r.file.slice(0,2)+' / '+path.basename(r.file,'.png')
 grid+='<rect x="'+x+'" y="'+y+'" width="158" height="171" rx="14" fill="white"/>'
 grid+=img('../../image/独立表情/'+r.file.slice(0,-4),x+5,y+6,148,143)+txt(caption,x+79,y+165,13,'#39405c')
}
write('独立表情/表情总览',1396,1298,grid)
