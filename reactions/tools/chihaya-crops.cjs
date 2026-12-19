// Apertures in the 800 x 450 originals, specified on a 4x inspection grid.
// The bitmap remains at native resolution. SVG supplies only the alpha matte.
const fs=require('fs'),path=require('path'),cp=require('child_process')
const {pathToFileURL}=require('url')
const dir=fs.mkdtempSync(path.join(require('os').tmpdir(),'chihaya-'))
const input='image/凤千早来源', output='image/独立表情/03_鳳 ちはや'
const shots=[
 {ep:'10',event:3,origin:[270,160],left:279,top:156,width:188,height:219,
  mask:`M 36 -16 H 788 V 228 L 664 230
  L 643 239 L 603 251 L 602 258 Q 627 275 627 284
  L 606 324 L 598 342
  C 603 449 642 519 701 573 Q 778 649 762 706
  Q 761 670 734 648 Q 779 716 722 787
  C 742 694 665 647 609 572
  C 652 660 729 727 685 841 Q 698 772 646 715
  Q 688 832 614 879 Q 637 837 618 795 Q 611 884 557 900
  H 211 L 235 849 L 192 853 Q 168 854 131 819
  L 157 753 Q 74 690 158 469 Q 101 394 145 300
  L 136 294 L 97 340 Q 118 278 160 244 L 125 235 L 36 235 Z
  M 143 437 Q 142 417 152 404 L 162 449 L 157 469 Z
  M 524 861 L 570 847 L 558 865 L 522 889 Z`},
 {ep:'06',event:8,origin:[350,180],left:370,top:190,width:169,height:207,
  mask:`M 96 868 C 95 804 130 734 134 668 C 138 581 136 493 135 421 Q 128 365 139 320
  Q 120 345 102 396 Q 103 297 165 194
  Q 130 171 149 163 Q 118 129 141 120 L 153 120
  Q 99 59 176 87 Q 186 33 243 133 L 263 137
  C 234 71 201 42 153 54 Q 222 19 271 117
  Q 405 45 553 126 L 564 121 Q 640 35 646 55
  Q 677 51 648 103 Q 701 92 644 150 Q 668 145 655 168
  C 727 298 679 427 719 680 L 740 866
  L 741 869 L 708 870 L 695 890 L 667 893 L 644 870 L 622 883
  L 567 882 L 543 889 L 520 877 L 460 878 L 421 890 L 351 880
  L 318 881 L 303 891 L 264 885 L 215 887 L 160 875 L 126 888 L 95 879 Z`}
]
fs.mkdirSync(output,{recursive:true})
const rows=[]
for(const r of shots){
 const {left,top,width,height,event,origin:[x,y]}=r
 const src='第'+r.ep+'集官方剧照.png',file='0'+event+'.png'
 const uri=pathToFileURL(path.resolve(input,src)).href
 const bitmap=fs.readFileSync(path.join(input,src))
 if(bitmap.readUInt32BE(16)!==800||bitmap.readUInt32BE(20)!==450)throw Error(src)
 const svg=path.join(dir,event+'.svg')
 const dest=path.resolve(output,file)
 fs.writeFileSync(svg,`<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
 width="${width}" height="${height}" viewBox="${left} ${top} ${width} ${height}">
 <defs><clipPath id="alpha"><path transform="translate(${x},${y}) scale(.25)" clip-rule="evenodd" d="${r.mask}"/></clipPath></defs>
 <image clip-path="url(#alpha)" xlink:href="${uri}" width="800" height="450"/></svg>`)
 cp.execFileSync('inkscape',[svg,'--export-filename='+dest])
 rows.push({day:3,index:event,sourceIndex:1,source:'凤千早来源/'+src,file:'03_鳳 ちはや/'+file,left,top,width,height})
}
console.log(JSON.stringify(rows))
