param([switch]$WednesdayOnly)
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Part {
 public int l,t,r,b,n,key;
 public Part(int k,int x,int y){l=r=x;t=b=y;key=k;}
 public void add(int x,int y){l=Math.Min(l,x);r=Math.Max(r,x);t=Math.Min(t,y);b=Math.Max(b,y);n++;}
 public override string ToString(){return String.Format("{0}: {1},{2}..{3},{4} ({5})",key,l,t,r,b,n);}
}
public class Split{
 public int W,H;
 public int[] pix,map;
 public List<Part> parts=new List<Part>();
 public Split(IntPtr ptr,int w,int h,int threshold) {
  W=w;H=h;
  pix=new int[w*h];map=new int[w*h]; Marshal.Copy(ptr,pix,0,w*h);
  var queue=new int[w*h];int key=0;
  for(int i=0;i<w*h;i++){
   if(map[i]!=0 || (uint)pix[i]>>24 < threshold)continue;
   var p=new Part(++key,i%w,i/w);parts.Add(p);
   int a=0,b=1;queue[0]=i;map[i]=key;
   while(a<b){
    int u=queue[a++],x=u%w,y=u/w;
    p.add(x,y);
    for(int yy=Math.Max(0,y-1);yy<=Math.Min(h-1,y+1);yy++)
     for(int xx=Math.Max(0,x-1);xx<=Math.Min(w-1,x+1);xx++){
      int v=yy*w+xx;if(map[v]==0 && (uint)pix[v]>>24>=threshold){map[v]=key;queue[b++]=v;}
     }
   }
  }
 }
 public int Index(int day,int k,int x,int y){
  switch(day){
   case 1:return new int[]{0,1,3,4,2,8,5,7,6}[k];
   case 2:if(k==1)return y<635 || (y<637 && x<215) || (y<=649 && x>300)?1:4;
    return new int[]{0,0,2,3,6,5}[k];
   case 4:return new int[]{0,2,3,1,5,6,4}[k];
   case 5:
    if(k<4)return k==1?2:k==2?1:3;
    if(k==26)return 6;
    if(k==40)return 5;
    if(k==50)return 4;
    if(k==37){
     // Follow the shared edge between the two ponytails.
     int boundary=412;
     if(y>=842){
       int center=(int)Math.Round(404+8*Math.Pow((977-y)/135.0,2));
       int darkest=256;
       for(int xx=center-3;xx<=center+3;xx++){
          int red=(pix[y*W+xx]>>16)&255;
          if(map[y*W+xx]==37 && red<darkest){boundary=xx;darkest=red;}
       }
     }
     return x<boundary?4:5;
    }
    return 7;
   case 6:return new int[]{0,2,1,3,5,4,6,5,5}[k];
   case 7:return new int[]{0,1,2,3,6,4,5,5}[k];
  }throw new Exception("unexpected day");
 }
 public List<Part> sorted=new List<Part>();
 public void Group(int day){
  int count=day==1 ? 8:day==5 ? 7:6;
  for(int i=0;i<count;i++)sorted.Add(new Part(i+1,W,H){r=0,b=0});
  int total=0;
  for(int i=0;i<map.Length;i++){
   if(map[i]==0)continue;
   int j=Index(day,map[i],i%W,i/W);
   map[i]=j;sorted[j-1].add(i%W,i/W);total++;
  }
  int expected=0;foreach(Part p in parts)expected+=p.n;
  if(expected!=total)throw new Exception("pixel count mismatch");
 }
 public void CopyPart(int j,IntPtr dst){
  CopyRegion(sorted[j-1],dst);
 }
 public void CopyRegion(Part p,IntPtr dst){
  int j=p.key;int w=p.r-p.l+1,h=p.b-p.t+1;
  int[] output=new int[w*h];
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   int i=(p.t+y)*W+p.l+x;
   if(map[i]==j)output[y*w+x]=pix[i];
  }
  Marshal.Copy(output,0,dst,output.Length);
 }

}
'@
$ErrorActionPreference='Stop'
$folder=Join-Path (Resolve-Path .\image).Path '独立表情'
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$manifest=@()
$files=Get-ChildItem .\image -Filter '*_表情.png' | Sort-Object Name
if($WednesdayOnly){
 $manifest=@(Get-Content -LiteralPath "$folder/sprites.json" -Raw -Encoding UTF8 | ConvertFrom-Json | Where-Object day -ne 3)
 $files=@()
}
foreach($f in $files){
 $im=[Drawing.Bitmap]::new($f.FullName)
 $data=$im.LockBits([Drawing.Rectangle]::new(0,0,$im.Width,$im.Height),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $s=[Split]::new($data.Scan0,$im.Width,$im.Height,1)
 $im.UnlockBits($data); $im.Dispose()

 $day=[int]$f.Name.Substring(0,2)
 $s.Group($day)
 $name=$f.BaseName.Replace('_表情','')
 $outdir=Join-Path $folder $name
 New-Item -ItemType Directory -Path $outdir -Force | Out-Null
 $skip=if($day -eq 4){3}else{1}
 $sequence=0
 foreach($part in $s.sorted){
  if ($part.key -eq $skip){continue}
  $sequence++
  # A transparent gutter keeps interpolating renderers from repeating edge pixels.
  $part.l-=2; $part.t-=2; $part.r+=2; $part.b+=2
  $w=$part.r-$part.l+1;$h=$part.b-$part.t+1
  $png=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $dst=$png.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::WriteOnly,$png.PixelFormat)
  $s.CopyRegion($part,$dst.Scan0)
  $png.UnlockBits($dst)
  $fname=if($day -eq 5 -and $part.key -eq 7){'extra_whistle.png'}else{'{0:d2}.png' -f $part.key}
  $png.Save((Join-Path $outdir $fname),[Drawing.Imaging.ImageFormat]::Png)
  $png.Dispose()
  $manifest+=[pscustomobject][ordered]@{day=$day;index=$sequence;sourceIndex=$part.key;file="$name/$fname";left=$part.l;top=$part.t;width=$w;height=$h;pixels=$part.n}
 }
 "$name $sequence"
}
# Keep the six existing expressions. Two episode stills use native-pixel crops below.
$name='03_鳳 ちはや'
$outdir=Join-Path $folder $name
New-Item -ItemType Directory -Path $outdir -Force | Out-Null
foreach($source in @('立绘补绘.png')){
 $path=Join-Path (Resolve-Path .\image).Path "凤千早来源/$source"
 $im=[Drawing.Bitmap]::new($path)
 $data=$im.LockBits([Drawing.Rectangle]::new(0,0,$im.Width,$im.Height),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $s=[Split]::new($data.Scan0,$im.Width,$im.Height,40)
 $im.UnlockBits($data);$im.Dispose()
 $parts=@($s.parts | Where-Object n -gt 20000 | Sort-Object l)
 if($parts.Count -ne 8){throw "Unexpected sprite count in $source"}
 foreach($part in $parts){
  $i=1+[int][math]::Floor(4*$part.l/$s.W)+4*[int]($part.t -gt $s.H/2)
  if($i -in 3,8){continue}
  $sourceIndex=$i
  $part.l=[math]::Max(0,$part.l-2);$part.r=[math]::Min($s.W-1,$part.r+2)
  $part.t=[math]::Max(0,$part.t-2);$part.b=[math]::Min($s.H-1,$part.b+2)
  $w=$part.r-$part.l+1;$h=$part.b-$part.t+1
  $png=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $dst=$png.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::WriteOnly,$png.PixelFormat)
  $s.CopyRegion($part,$dst.Scan0)
  $png.UnlockBits($dst)
  $fname='{0:d2}.png' -f $i
  $png.Save((Join-Path $outdir $fname),[Drawing.Imaging.ImageFormat]::Png)
  $png.Dispose()
  $manifest+=[pscustomobject][ordered]@{day=3;index=$i;sourceIndex=$sourceIndex;source="凤千早来源/$source";file="$name/$fname";left=$part.l;top=$part.t;width=$w;height=$h;pixels=$part.n}
 }
}
$crops=& node "$PSScriptRoot/chihaya-crops.cjs"
if($LASTEXITCODE){throw 'Failed to extract episode stills'}
foreach($row in ($crops | ConvertFrom-Json)){
 $png=[Drawing.Bitmap]::new((Join-Path $folder $row.file))
 $original=[Drawing.Bitmap]::new((Join-Path (Resolve-Path .\image).Path $row.source))
 $n=0
 try {
  for($y=0;$y -lt $png.Height;$y++){
   for($x=0;$x -lt $png.Width;$x++){
    $pixel=$png.GetPixel($x,$y)
    if($pixel.A -gt 0){$n++}
    if($pixel.A -eq 255 -and $pixel.ToArgb() -ne $original.GetPixel($x+$row.left,$y+$row.top).ToArgb()){
     throw "Original pixels changed in $($row.file) at $x,$y"
    }
   }
  }
 }finally{$png.Dispose();$original.Dispose()}
 $row | Add-Member -NotePropertyName pixels -NotePropertyValue $n
 $manifest+=$row
}
if(@($manifest | Where-Object day -eq 3 | Select-Object -ExpandProperty index -Unique).Count -ne 8){throw 'Missing Wednesday sprites'}
$manifest | Sort-Object day,index | ConvertTo-Json | Set-Content -LiteralPath "$folder\sprites.json" -Encoding utf8
