// Static overlays for the 192 x 490 display. All event cards occupy y=106..385.
const fs=require('node:fs')
const rows=JSON.parse(fs.readFileSync('reactions/联动台词.json','utf8'))
// Sprite-sheet bounds [left,top,width,height] in pixels. The original art
// stays intact. Only the selected cell is visible through the portrait window.
const sheets={
 water1:[[94,7,436,595],[652,13,530,589],[77,640,514,599],[672,658,562,581]],
 water2:[[37,7,552,580],[706,1,490,588],[686,631,510,609]],
 end:[null,[711,13,447,597],[89,637,461,599],[710,642,444,594]],
 end1:[[22,77,1022,1347]],
 spring1:[[120,11,437,611],[643,11,553,604],[75,632,526,607],[696,643,482,603]],
 spring2:[[16,8,586,623]],
 spring4:[[151,4,472,616],[710,638,443,606]],
 rain1:[[32,16,535,629],[655,16,536,629],[35,652,538,602],[659,652,544,600]],
 rain2:[[8,8,590,605],[638,8,587,605],[8,640,585,594]],
 snow1:[[104,4,430,602],[677,8,525,598],[69,642,485,609],[699,651,487,598]],
 snow2:[[46,13,547,584],[713,2,472,595],[46,647,534,597]],
 xmas1:[[103,5,448,588],[666,4,518,593],[65,635,505,607],[714,641,489,601]],
 xmas2:[[57,6,504,600],[694,5,495,601],[73,632,489,612]],
 'moon-dance':[[0,0,1179,1334]],
 val1:[null,[638,8,556,607],[72,634,509,610],[662,651,555,593]],
 val2:[[64,18,536,585],[708,7,472,596],[73,645,478,591]],
 heat1:[[81,6,439,594],[660,10,540,596],[91,640,490,600],[651,662,567,575]],
 heat2:[[48,14,532,567],[720,7,464,574],[60,661,506,570]],
}
module.exports=function({svg,img,star,colors,ink,white,gold,input,sprites,usedLines,output}){
 const text=(s,x,y,size)=>`<text fill="#281f38" font-size="${size}" x="${x}" y="${y}" text-anchor="middle" font-family="Microsoft YaHei" font-weight="bold">${s}</text>`
 const pill=(s,c)=> {
   const size=s.length<8?18:s.length<10?16:14
   const w=Math.min(166,s.length*size+38)
   return `<rect x="${86-w/2}" y="1" width="${w}" height="30" rx="15" fill="${c}"/>`+
    text(s,86+(/[！？，。]$/.test(s)?3:0),22.5,size)+star(97-w/2,16,4.5,white)+star(75+w/2,16,4.5,white)
 }
 output('dot0',svg(10,10,'<circle cx="5" cy="5" r="3.25" stroke="#a59aba" stroke-width="1.45" fill="#1c192d"/>'))
 output('dot1',svg(10,10,'<circle cx="5" cy="5" r="4.9" fill="#f9a76d" opacity=".3"/><circle cx="5" cy="5" r="3.6" fill="#ffcf75"/>'+star(5,5,3,white)))
 ;['早上六至十点见','一分钟走二十步','完成步数目标','轻点人物打招呼','运动后双击星期','站立六次或三千步'].forEach((line,i)=>{
   output('goal'+(i+1),svg(172,32,pill(line,colors[i])))
 })
 const meta={}
 function cell(name,index,y,extent,shift=0) {
   const [x0,y0,w,h]=sheets[name][index], file='image/联动/'+name+'.png'
   if(!meta[name]){
     const p=fs.readFileSync(file)
     meta[name]=[p.readUInt32BE(16),p.readUInt32BE(20)]
   }
   const [sw,sh]=meta[name],k=extent/h, left=96+shift-w*k/2,top=y-extent
   if(x0<0||y0<0||w+x0>sw||h+y0>sh)throw Error('图集尺寸不符 '+name)
   return `<clipPath id="cell"><rect x="${left-1.5}" y="${top-1.5}" width="${w*k+3}" height="${extent+3}"/></clipPath><g clip-path="url(#cell)">`+
    img(file,left-x0*k,top-y0*k,sw*k,sh*k)+'</g>'
 }
 function art(day,id,height) {
   const pose=sprites.find(r=>r.day===day&&r.index===id)
   const w=pose.width*height/pose.height
   return img(input+'/'+pose.file,96-w/2,240-height,w,height)
 }
 function snow(x,y,r){
   return `<g stroke="white" stroke-width="1.45" stroke-linecap="round" transform="translate(${x} ${y}) scale(${r})">`+
     [0,60,120].map(a=>`<path transform="rotate(${a})" d="M0 -10V10M-3 -7L0 -4L3 -7M-3 7L0 4L3 7"/>`).join('')+'</g>'
 }
 function heart(x,y,r,angle){
   return `<path transform="translate(${x} ${y}) rotate(${angle}) scale(${r})" fill="#ff7297" stroke="#fff1ec" stroke-width="1.8" d="M0 9C-22 -6 -6 -14 0 -6C6 -14 22 -6 0 9Z"/>`
 }
 function party(){
   const flags=['#ff6381','#ffba52','#70dabc','#ac9aee','#ff8a61','#ef6e95','#65b9ed']
   return '<path d="M0 10 Q96 64 192 10" fill="none" stroke="#bc7585" stroke-width="1.6"/>'+
    flags.map((c,i)=>`<path transform="translate(${24+24*i} ${37-1.7*(i-3)**2}) rotate(${(3-i)*8})" d="M-8 0H8L0 14Z" fill="${c}" stroke="#fff9e4" stroke-width="1"/>`).join('')
 }
 function sun(){
   return '<g transform="translate(137 49)" stroke="#ef9141" stroke-width="2.5" stroke-linecap="round">'+Array.from({length:8},(_,i)=>`<path transform="rotate(${i*45})" d="M0 -14V-18"/>`).join('')+
    '<circle r="10.5" fill="#ffcc49" stroke="#fff5c9" stroke-width="2"/></g>'
 }
 function frame(body,front,top,base,caption,{hidden=false,ending=false,gift=false,night=false}={}){
   const h=hidden?202:219
   // Let the tip of Kotarou's red envelope overlap the frame without exposing the cut hem.
   const window='<rect x="6" y="18" width="180" height="'+h+'" rx="72"/>'
   const backdrop=`<defs>
    <linearGradient id="fade" x2="0" y2="1"><stop stop-color="${top}"/><stop offset="1" stop-color="${base}"/></linearGradient>
    <pattern id="dots" width="18" height="18" patternUnits="userSpaceOnUse"><circle cx="4" cy="4" r="${ending||night?1.2:2.3}" fill="#fff" opacity=".45"/><circle cx="13" cy="13" r="${ending||night ? .85 : 2.3}" fill="#fff" opacity=".45"/></pattern>
    <clipPath id="portrait">${window}</clipPath>
    ${gift?'<clipPath id="gift">'+window+'<path d="M98 209H168V244H110Z"/></clipPath>':''}</defs>
    <rect width="192" height="280" fill="${ink}"/>
    <g clip-path="url(#portrait)"><rect width="192" height="238" fill="url(#fade)"/><rect width="192" height="238" fill="url(#dots)"/>
    </g><g clip-path="url(#${gift?'gift':'portrait'})">${body}${front}</g>`
   const detail=ending||night?gold:top
   return svg(192,280,backdrop+star(24,24,10,detail)+star(169,h+14,8,detail)+star(175,36,5,white)+star(20,h+3,5,white)+
     (hidden?caption:`<g transform="translate(10 244)">${caption}</g>`))
 }
 function check(line,max=7) {
   if(typeof line!=='string'||!line||line.length>max||/[<&>]/.test(line)||usedLines.has(line))throw Error('联动台词有误 '+line)
   usedLines.add(line)
   return line
 }
 const themes=['下雨','下雪','高温','生日','圣诞','春节','情人节']
 const files=['rain','snow','heat',null,'xmas','spring','val']
 const tones=['#a3dbff','#c7e8ff','#ffdb85','#ffb7ca','#9ce6ca','#ffcb79','#ffb0cb']
 const bottoms=['#d9edff','#f3fcff','#fff4c1','#fff3d8','#ebffed','#ffe7b6','#fff0ec']
 // Full-bleed background halves. The rounded portrait mask crops the far edges.
 const stage=night=>img('image/联动/spring-stage.png',night?-180:4,17,368,368*2/3)
 function couplets(){
   const ink='font-family="KaiTi,Microsoft YaHei" text-anchor="middle" fill="#fff3a6" stroke="#fff3a6" stroke-width=".55" stroke-linejoin="round"'
   function scroll(x,line,tilt){
     const glyphs=[...line].map((c,i)=>`<text ${ink} font-size="20" y="${-36+i*21.5}">${c}</text>`).join('')
     return `<g transform="translate(${x} 129) rotate(${tilt})">
       <rect x="-13" y="-61" width="26" height="122" fill="#690c12" rx="1"/>
       <rect x="-11.7" y="-59.7" width="23.4" height="119.4" fill="#ce1224" stroke="#ffcb62" stroke-width="1"/>
       ${glyphs}</g>`
   }
   return scroll(23,'福到万家红',-2)+scroll(169,'春回千里绿',0)+
     `<rect x="51" y="28" width="90" height="28" rx="3" fill="#6b111a"/>
      <rect x="53" y="30" width="86" height="24" rx="1.5" fill="#c4111c" stroke="#ffd870" stroke-width="1.35"/>
      <text ${ink} x="96" y="48.5" font-size="19">迎春接福</text>`
 }
 const spring=[
   ['spring1',0,242,213,-8],['spring1',1,240,201,4],
   ['spring1',2,240,206,3],['spring1',3,240,203,1],
   ['spring2',0,240,188,-6],
   ['spring4',0,240,178,11],['spring4',1,242,167,-14]
 ]
 for(let d=1;d<=7;d++){
   const i=d-1, color=colors[i]
   // Use the glass of water (bottom right) for Kagari, not the coffee can.
   const sheet=d<=4?'water1':'water2', slot=i%4
   const [,,w,h]=sheets[sheet][slot]
   const drink=cell(sheet,slot,239,Math.min(211,185*h/w))
   output('drink'+d,frame(drink,'',color,'#fff4dd',pill(check(rows.喝水提醒[i]),'#a5e5ff')))
   for(let t=0;t<7;t++){
     const label=check(rows[themes[t]][i])
     if(d===1&&t===6){
       // The moon sits in the gap above Kagari's hair, away from both faces.
       const moon='<circle cx="142" cy="58" r="21" fill="#ffeda9" opacity=".13"/>'+
         '<path d="M145 42 A16 16 0 1 0 158 64 A14 14 0 0 1 145 42Z" fill="#fff3cd"/>'
       const sky=moon+star(117,42,5,white)+star(166,79,5,gold)+star(47,50,6,gold)
       const front=heart(30,70,.64,-20)+heart(159,193,.66,17)+star(26,130,5,white)
       output('s1_7',frame(sky+cell('moon-dance',0,240,193),front,'#332767','#f5adbf',pill(label,tones[t]),{night:true}))
       continue
     }
     if(t===5){
       const night=d===7,door=d===6
       const background=night||door?stage(night):''
       const front=door?couplets():night?'':star(37,62,6,'#fff3b2')+star(150,49,5,'#fff4bb')
       output('s'+d+'_6',frame(background+cell(...spring[i]),front,night?'#312665':'#ff9275',
          night?'#f6a9a1':bottoms[t],pill(label,tones[t]),{night,gift:d===1}))
       continue
     }
     let body,front='',top=color
     if(t===3){
       body=art(d,[4,18,17,9,11,11,'A05'][i],177)
       front=party()+star(43,67,7,white)+star(162,93,6,'#fff8d6')
     }else {
       const sheet=files[t]+(d<5?'1':'2')
       // Give the J handles some clearance at the lower corners of the mask.
       body=cell(sheet,i%4,t===0?239:241,[215,207,193,0,207,206,204][t])
       if(t===0)front='<path stroke="#fff" stroke-width="1.55" opacity=".81" stroke-linecap="round" d="M25 120l-4 11M16 150l-3 8M30 160l-5 15M170 130l-3 9M178 149l-5 13M163 184l-3 9"/>'
       if(t===1||t===4)front=snow(31,66,.82)+snow(156,189,.69)+snow(169,91,.54)
       if(t===2){front=sun();top='#ffa87c'}
       if(t===6)front=heart(35,81,.79,-18)+heart(157,171,.73,18)+heart(165,150,.43,15)
     }
     output('s'+d+'_'+(t+1),frame(body,front,top,bottoms[t],pill(label,tones[t])))
   }
 }
 for(let j=0;j<4;j++){
   const hidden=j===3, line=check(rows.周日结局[j],hidden?15:7)
   const c=['#c6c8eb','#ffccdf','#bbecff','#ffda95'][j]
   const top=['#878daa','#d5a5ea','#714394','#36296f'][j]
   const base=['#e3d6e3','#fff4d6','#a8e6fa','#ffb988'][j]
   const sparkles=[[38,61,7],[151,154,6],[29,167,5],[150,51,8],[165,121,5],[45,183,10],[61,37,6]]
      .slice(0,[1,3,6,7][j]).map(([x,y,r],i)=>star(x,y,r,i%2?gold:white)).join('')
   const split=line.indexOf('。')+1
   if(hidden&&(!split||split>6||line.length-split>9))throw Error('隐藏结局需要两句短台词')
   const caption=hidden?'<rect x="12" y="226" width="168" height="50" rx="19" fill="#ffdc95"/>'+
     text(line.slice(0,split),100,246,17)+text(line.slice(split),100,267,16)+star(37,242,6,white)+star(155,242,6,white):pill(line,c)
   const body=cell(j===0?'end1':'end',j,hidden?222:240,hidden?193:211)
   output('end'+(j+1),frame(body,sparkles,top,base,caption,{hidden,ending:true}))
 }
}
