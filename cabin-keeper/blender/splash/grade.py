import numpy as np
from PIL import Image,ImageFilter
def grade(im):
    """Soft glow round the lights, a little richer colour, a gentle vignette."""
    a=np.asarray(im.convert('RGB')).astype(np.float32)/255; h,w=a.shape[:2]; lum=a.max(2); m=np.clip((lum-.80)/.2,0,1)*np.clip((a[...,0]-a[...,2])*3.2+.12,0,1); src=Image.fromarray(np.uint8(np.clip(a*m[...,None],0,1)*255)); g=np.zeros_like(a)
    for r,k in((.004,.40),(.014,.42),(.045,.55)): g+=np.asarray(src.filter(ImageFilter.GaussianBlur(w*r))).astype(np.float32)/255*k
    a=1-(1-a)*(1-np.clip(g*np.array([1.,.72,.42]),0,1)); l=(a@np.array([.3,.59,.11]))[...,None]; a=l+(a-l)*1.12; a=a+np.clip(1-l*2.2,0,1)**2*np.array([.000,.006,.020]); a=np.clip(a,0,1); a=a*(1+.10*(a-.5)*2*(1-a)*2)
    y,x=np.mgrid[0:h,0:w]; v=1-.30*np.clip(np.hypot((x/w-.5)*1.15,(y/h-.52))*1.5-.45,0,1)**1.6; return Image.fromarray(np.uint8(np.clip(a*v[...,None],0,1)*255+.5))
if __name__=='__main__':
    import sys
    for p in sys.argv[1:]: grade(Image.open(p)).save(p.replace('.png','_g.png'))
