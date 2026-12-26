// The device and HTML layer the same 18 sprites over y=106..385. No device
// fonts are required. The four calendar indicators reuse the weekly dots.
module.exports=function({svg,star,ink,output}){
 const dark='#282440'
 const label=(s,x,y,size,color=dark,anchor='middle',font='Microsoft YaHei')=>
  `<text x="${x}" y="${y}" text-anchor="${anchor}" fill="${color}" font-family="${font}" font-weight="bold" font-size="${size}">${s}</text>`
 const rect=(x,y,w,h,r,c)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${c}"/>`
 let panel=rect(0,0,192,280,0,ink)+rect(6,4,180,272,24,'#e5ddff')
 panel+=label('联动诊断',96,30,19)+star(38,23,8,'#9266cd')+star(154,23,8,'#9266cd')
 panel+=rect(10,38,172,156,16,'#fffaf3')
 ;['日期','蓝牙','天气码','温度','接收时间'].forEach((name,i)=>{
  const y=43+i*31
  panel+=label(name,19,y+17,16,'#55496f','start')
  if(i)panel+=rect(19,y-5,154,1,0,'#eae2ee')
 })
 panel+=label(':',148,183,18,dark,'middle','Arial')
 panel+=rect(10,198,172,73,17,dark)
 ;['生日','圣诞','春节','情人节'].forEach((s,i)=>{
  panel+=label(s,38+(i%2)*76,222+Math.floor(i/2)*28,16,'#fff7ed','start')
 })
 output('diag',svg(192,280,panel))
 for(let i=0;i<10;i++)output('diag'+i,svg(11,22,label(i,5.5,17,18,dark,'middle','Arial')))
 output('diagDash',svg(11,22,rect(2,10,7,2,1,dark)))
 for(const unit of ['C','F'])output('diag'+unit,svg(24,22,label('°'+unit,12,17,18,dark,'middle','Arial')))
 for(const [name,s,c] of [['On','已连接','#9ce9c9'],['Off','已断开','#ffb8b2'],['NA','未知','#e8e3f3'],['Old','已过期','#ffdc92']]){
  output('diag'+name,svg(66,22,rect(0,0,66,22,11,c)+label(s,33,17,15)))
 }
}
