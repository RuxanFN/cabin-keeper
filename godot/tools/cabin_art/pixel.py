"""Renders -> pixel art at 384x176. Flat colours from one hand-picked ramp set, clean edges, no stray pixels."""
from PIL import Image
import numpy as np,json
from pathlib import Path
from scipy import ndimage as nd
S=str(Path(__file__).resolve().parent)+'/'
PW,PH=384,176
hx=lambda s:[tuple(int(v[i:i+2],16) for i in(0,2,4)) for v in s.split()]
RAMPS=hx('0b1230 131c44 1c2a5e 27397a 344c97 4661b2 5f7cca 6e8ad4 7d99de 8ea8e6 9fb7ee c2d4f8 e4eefe')\
 +hx('c9c6e4 e9d2c8 f3cf9f fbdfae ffecc4 fff7e2')\
 +hx('1f1118 361a1c 522722 73372a 974b2f b96437 d6843f eca553 f9c873 ffe6a0')\
 +hx('0a1c26 0f2c30 17423c 225a48 35785a 5a9c70')\
 +hx('4a1420 7e2029 b2332f')\
 +hx('20222f 343848 4c5266 6c748a 949db2')
PAL=np.array(RAMPS,float)
def lab(a):
    a=np.asarray(a,float)/255; a=np.where(a>.04045,((a+.055)/1.055)**2.4,a/12.92)
    M=np.array([[.4122,.5363,.0514],[.2119,.6807,.1074],[.0883,.2817,.6300]]); l=np.cbrt(a@M.T)
    return l@np.array([[.2105,.7936,-.0041],[1.978,-2.4286,.4506],[.0259,.7828,-.8087]]).T
PL=lab(PAL)
def load(r):
    a=np.asarray(Image.open(S+'renders/r%d.png'%r).convert('RGB'),float)
    return a
def convert(a,levels=1.0,sat=1.2,gain=1.12,gam=1.0):
    sky=(a[...,0]>200)&(a[...,1]<60)&(a[...,2]>200)
    L,n=nd.label(~sky); sz=nd.sum(~sky,L,range(1,n+1)); keep=np.zeros(n+1,bool); keep[1:]=sz>4000; sky=~keep[L]
    f=a.shape[1]//PW; g=a.mean(2,keepdims=True); c=np.clip(g+(a-g)*sat,0,255); c=255*np.clip(c/255*gain,0,1)**gam
    b=c[:PH*f,:PW*f].reshape(PH,f,PW,f,3).transpose(0,2,1,3,4).reshape(PH,PW,-1,3); s2=nd.binary_dilation(sky,iterations=2); m=s2[:PH*f,:PW*f].reshape(PH,f,PW,f).transpose(0,2,1,3).reshape(PH,PW,-1)
    w=(~m)[...,None]; cnt=np.maximum(w.sum(2),1); mean=(b*w).sum(2)/cnt
    # the sample nearest the block's own middle keeps edges crisp; lean to it, not to the mean
    d=np.abs(b-np.median(b,axis=2,keepdims=True)).sum(3)+m*9e3; pick=np.take_along_axis(b,d.argmin(2)[...,None,None],2)[:,:,0]
    o=pick*.75+mean*.25; skym=sky[:PH*f,:PW*f].reshape(PH,f,PW,f).transpose(0,2,1,3).reshape(PH,PW,-1).mean(2)>.5; bare=(~m).sum(2)==0; ix=nd.distance_transform_edt(bare,return_distances=False,return_indices=True); o=o[ix[0],ix[1]]
    # local contrast, a touch
    bl=nd.gaussian_filter(o,(1.2,1.2,0)); o=np.clip(o+(o-bl)*.55,0,255)
    R,G,Bc=o[...,0],o[...,1],o[...,2]; lum=o.mean(2); warm=np.clip((R/np.maximum(Bc,1)-.80)/.35,0,1)*np.clip((lum-95)/45,0,1)*(R<1.75*np.maximum(G,1))*(np.abs(o-nd.gaussian_filter(o,(1,1,0))).sum(2)<60)
    gold=np.stack([lum*1.22+10,lum*1.04+4,lum*.74],-1); o=np.clip(o+(gold-o)*(warm*.85)[...,None],0,255)
    # snow is smooth: quiet areas are evened out, so its shades lie in clean shapes
    lo=nd.gaussian_filter(o,(1.6,2.6,0)); act=nd.maximum_filter(np.abs(o-nd.gaussian_filter(o,(1,1,0))).sum(2),5); k=np.clip((46-act)/22,0,1)[...,None]; o=o*(1-k)+lo*k
    return o,skym
def snap(o,sky):
    q=lab(o); wt=np.array([1.,1.5,1.5]); D=(((q[:,:,None]-PL[None,None])*wt)**2).sum(3); grey=[i for i,v in enumerate(RAMPS) if v in hx('6c748a 949db2')]; D[:,:,grey]+=np.where(o.mean(2)>135,.03,0)[...,None]; red=[i for i,v in enumerate(RAMPS) if v in hx('4a1420 7e2029 b2332f')]; D[:,:,red]+=np.where((o[...,0]<3.0*o[...,1])|(o[...,0]<75),.02,0)[...,None]; idx=D.argmin(2)
    for _ in range(2):   # a lone pixel joins its neighbours
        p=np.pad(idx,1,mode='edge'); nb=np.stack([p[:-2,1:-1],p[2:,1:-1],p[1:-1,:-2],p[1:-1,2:]],-1); lone=(nb!=idx[...,None]).all(-1)
        near=np.take_along_axis(D,nb,2).argmin(2); best=np.take_along_axis(nb,near[...,None],2)[...,0]
        cost=np.take_along_axis(D,best[...,None],2)[...,0]-np.take_along_axis(D,idx[...,None],2)[...,0]; idx=np.where(lone&(cost<.006),best,idx)
    return PAL[idx].astype('uint8')
