"""python pack.py <story dir> <rest loop dir> <look loop dir> <out.bin> [fill]: grades the rendered frames and packs them as JPEGs for boot.gd.
Order: 90 rest-loop frames, 90 look-loop frames, the 192 story frames. A loop's last 15 frames fade into its lead-in (rendered as f0085-f0099),
so it repeats without a jump. `fill` lets a half-finished render stand in for itself (nearest earlier frame)."""
import io,os,struct,sys,numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
from grade import grade
story,rest,look,out=sys.argv[1:5]; fill='fill' in sys.argv
def rd(d,i):
    p='%s/f%04d.png'%(d,i)
    while fill and not os.path.exists(p) and i>0: i-=1; p='%s/f%04d.png'%(d,i)
    return np.asarray(grade(Image.open(p))).astype(np.float32)/255
e=lambda t,a,d:(lambda x:x*x*(3-2*x))(min(1,max(0,(t-a)/d))); NIGHT=np.array([.035,.070,.215])
def loop(d,i):
    f=rd(d,i)
    if i>=75 and not fill: k=(i-74)/16; lead=np.asarray(grade(Image.open(LEAD[d]%(i+10)))).astype(np.float32)/255; f=f*(1-k)+lead*k
    return f
LEAD={rest:rest+'_lead/f%04d.png',look:look+'_lead/f%04d.png'}
def tale(i):
    f=rd(story,i); t=i/30; lum=f.mean(2,keepdims=True); c=e(t,5.56,.36); f=f*(1-c)+(lum*np.array([.42,.62,1.25]))*c; m=.72*e(t,5.72,.30); return f*(1-m)+NIGHT*m      # the room's warmth drains to moonlight
def jpg(j):
    k,i=j; f=tale(i) if k=='t' else loop(rest if k=='r' else look,i); b=io.BytesIO(); Image.fromarray(np.uint8(np.clip(f,0,1)*255+.5)).save(b,'JPEG',quality=79,subsampling=1,optimize=True); return b.getvalue()
with ThreadPoolExecutor(8) as ex: J=list(ex.map(jpg,[('r',i) for i in range(90)]+[('l',i) for i in range(90)]+[('t',i) for i in range(192)]))
open(out,'wb').write(b'KCSP'+struct.pack('<I',len(J))+struct.pack('<%dI'%len(J),*map(len,J))+b''.join(J)); print(len(J),'frames',round(os.path.getsize(out)/1e6,1),'MB')
