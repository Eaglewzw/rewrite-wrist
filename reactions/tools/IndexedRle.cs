using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;

namespace Rewrite {
    public static class IndexedRle {
        // Color differences are measured on premultiplied components; on disk the
        // palette is straight BGRA. Fully transparent pixels always use slot zero.
        class Sample {
            public int B,G,R,A;
            public int count;
            public byte slot;
            public Sample(int color) {
                A = (int)((uint)color >> 24);
                B = ((color & 255)*A + 127)/255;
                G = ((color >> 8 & 255)*A + 127)/255;
                R = ((color >> 16 & 255)*A + 127)/255;
            }
            public int Channel(int c) { return c==0 ? B : c==1 ? G : c==2 ? R : A; }
        }

        // Split the cluster with greatest remaining squared error along its
        // highest-variance axis. No dithering, to keep solid areas compressible.
        class Cluster {
            public List<Sample> colors;
            public int axis;
            public double error;
            public int[] center = new int[4];
            public Cluster(List<Sample> samples) {
                colors = samples;
                for(int c=0; c<4; c++) {
                    double sum=0, squares=0, n=0;
                    foreach(Sample s in colors) {
                        double v = s.Channel(c);
                        sum += v*s.count;
                        squares += v*v*s.count;
                        n += s.count;
                    }
                    center[c] = (int)(sum/n + 0.5);
                    double variance = (squares - sum*sum/n) * (c==1 || c==3 ? 2 : 1);
                    if(variance>error) { error=variance; axis=c; }
                }
            }
            public int Distance(Sample s) {
                int b=center[0]-s.B, g=center[1]-s.G, r=center[2]-s.R, a=center[3]-s.A;
                return b*b+2*g*g+r*r+2*a*a;
            }
        }

        static byte[] Index(int[] pixels) {
            var histogram = new Dictionary<int,Sample>();
            var pal = new List<Sample>();
            byte[] raw = new byte[1024+pixels.Length];
            foreach(int color in pixels) {
                if((color >> 24)==0) continue;
                Sample s;
                if(!histogram.TryGetValue(color,out s)) {
                    s=new Sample(color);
                    histogram.Add(color,s);
                    pal.Add(s);
                }
                s.count++;
            }
            if(pal.Count==0) return raw;
            var groups = new List<Cluster>{new Cluster(pal)};
            while(groups.Count<255) {
                int best=0;
                for(int j=1;j<groups.Count;j++)
                    if(groups[j].error>groups[best].error) best=j;
                Cluster g=groups[best];
                if(g.error<0.00001) break;
                var lo=new List<Sample>();
                var hi=new List<Sample>();
                int min=255;
                foreach(Sample s in g.colors) min=Math.Min(min,s.Channel(g.axis));
                int cut=Math.Max(min+1,g.center[g.axis]);
                foreach(Sample s in g.colors)
                    (s.Channel(g.axis)<cut ? lo : hi).Add(s);
                groups[best]=new Cluster(lo);
                groups.Add(new Cluster(hi));
            }
            // Use nearest center and average original unpremultiplied colors
            // by frequency and coverage, preserving exact low-color sprites.
            long[,] sums=new long[256,5];
            foreach(var item in histogram) {
                Sample s=item.Value;
                int best=0, dist=int.MaxValue;
                for(int i=0;i<groups.Count;i++) {
                    int d=groups[i].Distance(s);
                    if(d<dist) {dist=d; best=i;}
                    if(d==0) break;
                }
                int slot=best+1;
                s.slot=(byte)slot;
                long weight=(long)s.A*s.count;
                for(int c=0;c<3;c++) sums[slot,c]+=((item.Key>>(8*c)) & 255)*weight;
                sums[slot,3]+=weight;
                sums[slot,4]+=s.count;
            }
            for(int slot=1;slot<=groups.Count;slot++) {
                if(sums[slot,4]==0) continue;
                for(int c=0;c<4;c++) {
                    long n=sums[slot,c==3 ? 4 : 3];
                    raw[4*slot+c]=(byte)((sums[slot,c]+n/2)/n);
                }
            }
            for(int i=0;i<pixels.Length;i++)
                if((pixels[i]>>24)!=0) raw[1024+i]=histogram[pixels[i]].slot;
            return raw;
        }

        static int Run(byte[] a,int at) {
            int n=1;
            while(n<127 && at+n<a.Length && a[at+n]==a[at]) n++;
            return n;
        }

        public static byte[] Encode(IntPtr address, int stride, int w, int h) {
            if(w<1 || h<1 || w>2047 || h>2047) throw new ArgumentException("Invalid LVGL dimensions");
            int[] pixels=new int[w*h];
            for(int y=0;y<h;y++) Marshal.Copy(IntPtr.Add(address,y*stride),pixels,y*w,w);
            byte[] raw=Index(pixels);
            using(var stream=new MemoryStream())
            using(var writer=new BinaryWriter(stream)) {
                writer.Write(10 | w<<10 | h<<21); // LV_IMG_CF_INDEXED_8BIT
                writer.Write(0x5AA521E0);
                writer.Write(raw.Length<<4 | 1);
                int i=0;
                while(i<raw.Length) {
                    int n=Run(raw,i);
                    if(n>=3) {
                        writer.Write((byte)n);
                        writer.Write(raw[i]);
                        i+=n;
                    } else {
                        int start=i++;
                        while(i<raw.Length && i-start<127 && Run(raw,i)<3) i++;
                        writer.Write((byte)(128+i-start));
                        writer.Write(raw,start,i-start);
                    }
                }
                byte[] packed=stream.ToArray();
                byte[] decoded=Decode(packed);
                for(int p=0;p<raw.Length;p++)
                    if(raw[p]!=decoded[p]) throw new InvalidDataException("RLE round-trip failed");
                return packed;
            }
        }

        // Decode the palette and pixel indices from a native LVGL asset.
        public static byte[] Decode(byte[] data) {
            uint header=BitConverter.ToUInt32(data,0);
            int n=1024+(int)(((header>>10)&2047)*(header>>21));
            if((header&1023)!=10 || BitConverter.ToUInt32(data,4)!=0x5AA521E0 ||
               BitConverter.ToInt32(data,8)!=((n<<4)|1))
                throw new InvalidDataException("Invalid indexed LVGL header");
            byte[] result=new byte[n];
            int at=0;
            for(int i=12;i<data.Length;) {
                int op=data[i++], len=op&127;
                if(len==0 || at+len>n) throw new InvalidDataException("Invalid RLE run");
                if(op<128) {
                    byte value=data[i++];
                    for(int j=0;j<len;j++) result[at++]=value;
                } else {
                    Array.Copy(data,i,result,at,len);
                    at+=len;
                    i+=len;
                }
            }
            if(at!=n) throw new InvalidDataException("Incomplete RLE data");
            return result;
        }
    }
}
