"""Finishes the pixel art by hand: sky, moon, smoke, glow, window light, bulbs, star, fireworks. frame(rank, t, have) -> Image 384x176"""
from pixel import *
import math,random,functools
P=json.load(open(S+'renders/P.json')); sc=lambda q:(q[0]/4,q[1]/4)
B4=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16
Y,X=np.mgrid[0:PH,0:PW]; DI=B4[Y%4,X%4]
LOOP=32; WV=math.tau/LOOP   # frames till every moving thing is back where it was
c3=lambda s:np.array(hx(s)[0],float)
def inpoly(pts):
    from PIL import ImageDraw
    m=Image.new('L',(PW*4,PH*4)); ImageDraw.Draw(m).polygon([tuple(v*4 for v in p) for p in pts],fill=255); return np.asarray(m.resize((PW,PH),Image.BOX))>127
def patch(o):   # snow over the bare boards
    m=(o[...,0]>o[...,2]*.92)&(Y>56)&(Y<75)&(X>115)&(X<160)
    return m
@functools.lru_cache(None)
def base(r):
    o,sky=convert(load(r))
    side=inpoly([(232,92),(262,48),(287,76),(279,117),(232,135)])&(o.sum(-1)<250)&(o[...,0]>o[...,2]*.9)
    o=np.where(side[...,None],o*1.75+np.array([10,5,6]),o)
    if r<6:   # untrodden snow: no stray scratches
        q=nd.gaussian_filter(o,(3,9,0)); m=(X>290)&(X<364)&(Y>108)&(o[...,2]>o[...,0]*1.15)&(o.sum(-1)>330); o=np.where(m[...,None],q,o)
    if r>=2:   # the roof is mended: snow lies over it, its light taken from beside it
        m=inpoly([(114,63),(154,61),(151,69),(140,74),(118,74)])
        ok=~m; idx=nd.distance_transform_edt(m,return_distances=False,return_indices=True); f=o[idx[0],idx[1]]; f=nd.gaussian_filter(f,(3,8,0)); o=np.where(m[...,None],f,o)
    if r>=2:
        for x0,x1,y0,y1 in WIN:
            for y in range(y0,y1+1):
                for x in range(x0,x1+1):
                    k=(y-y0)/(y1-y0); o[y,x]=c3('fff3bd')*(1-k)+c3('ffb44e')*k
                    if y==(y0+y1)//2+1: o[y,x]=c3('974b2f')
    return o,sky
ROOFBOX=None
def ROOFM(o): return (o[...,0]>o[...,2]*.9)&ROOFBOX
def setup(box):
    global ROOFBOX; ROOFBOX=(X>=box[0])&(X<=box[2])&(Y>=box[1])&(Y<=box[3])
def glow(o,x,y,r,col,k,ry=None):
    q=np.clip(1-np.hypot((X-x)/r,(Y-y)/(ry or r)),0,1); q=np.floor(q*5+DI)/5*k; return o+(255-o)*(q[...,None]*col/255)
def put(a,x,y,col):
    x,y=int(round(x)),int(round(y))
    if 0<=x<PW and 0<=y<PH: a[y,x]=col
def sky_(t,r,moon=True):
    top,bot=(c3('0a1136'),c3('2c3f86')) if r>1 else (c3('0a0f26'),c3('23315f'))
    k=np.floor(np.clip(Y/70,0,1)*9+DI)/9; a=top+(bot-top)*k[...,None]
    if r>=8:
        for (col,base_,amp,ph) in ((c3('54e0ac'),40,9,0),(c3('6fb4ff'),24,7,2.1),(c3('b48cff'),14,5,4)):
            yb=base_+amp*np.sin(X*.021+ph+t*WV)+3*np.sin(X*.06+t*WV+ph); d=yb-Y
            q=np.where(d>=0,np.exp(-d/13),0)*np.clip(d/3+.3,0,1)*(.72+.28*np.sin(X*.16+ph+t*WV)); q=np.floor(q*6+DI)/6*.62; a=a+(col-a)*q[...,None]
    rn=random.Random(5)
    for i in range(150 if r>1 else 60):
        x,y=rn.randrange(PW),int(rn.random()**1.3*80); b=(i*7+t//4)%8; col=c3('ffffff') if b==0 or i%13==0 else c3('a9bcf0') if i%3 else c3('6d83c8'); put(a,x,y,col)
        if i%25==0:
            for dx,dy in((1,0),(-1,0),(0,1),(0,-1)): put(a,x+dx,y+dy,c3('7f95d8'))
    return a
def mountains(a,r):
    pk=[(20,40,.6),(74,30,.62),(122,44,.6),(168,24,.6),(232,46,.5),(282,27,.6),(330,42,.55),(376,30,.6)]
    jag=np.array([2.2*math.sin(i*.9)+1.6*math.sin(i*2.3+1)+1.1*math.sin(i*.37) for i in range(PW)])
    h_=np.min([y+np.abs(np.arange(PW)-x)*s for x,y,s in pk],axis=0)+jag*.7; near=np.argmin([y+np.abs(np.arange(PW)-x)*s for x,y,s in pk],axis=0)
    lit=np.array([np.arange(PW)[i]<pk[near[i]][0]+2*math.sin(i) for i in range(PW)])
    D=Y-h_[None]; snow=D<(7+4*np.sin(X*.8+Y*.5)+3*np.sin(X*.31))
    cs,cl=('7d95d6','4c63a8') if r>1 else ('56689c','36467a'); rl,rd=('33488c','23336c') if r>1 else ('26345f','1b264c')
    col=np.where(snow[...,None],np.where(lit[None,:,None],c3(cs),c3(cl)),np.where(lit[None,:,None],c3(rl),c3(rd)))
    hz=np.floor(np.clip((Y-60)/40,0,1)*5+DI)/5*.6; col=col+(c3('3a4f97' if r>1 else '2a3866')-col)*hz[...,None]
    return np.where((D>=0)[...,None],col,a)
def moon(a,sky):
    b=glow(a.copy(),MOON[0],MOON[1],34,c3('9fb6ff'),.34); d=np.hypot(X-MOON[0],Y-MOON[1]); b[d<8.3]=c3('f4f1e4'); b[(d<8.3)&(np.hypot(X-MOON[0]+2.5,Y-MOON[1]+2)>8)]=c3('cfd3ea')
    for x,y,q in((-3,-2,1.8),(2,2,2.2),(1,-4,1.2),(-3,4,1.1)): b[np.hypot(X-MOON[0]-x,Y-MOON[1]-y)<q]=c3('d9dbec')
    a=a.copy(); a[sky]=b[sky]; return a
WIN=[(125,133,89,101),(142,147,91,103)]; MOON=(104,20); BANK=None
def smoke(a,t):
    x0,y0=sc(P['chim'][0]); ov=a.copy()
    for k in range(15,-1,-1):
        g=k+(t%16)/16; rr=2.0+g*.62; x=x0+g*g*.26+2.2*math.sin(g*.75); y=y0-g*1.9+1.2*math.sin(g*1.1); al=max(0,.9-g*.058)
        for (dx,dy,s) in((0,0,1),(rr*.7,-rr*.25,.72),(-rr*.55,rr*.15,.66)):
            d=np.hypot(X-x-dx,(Y-y-dy)*1.08)/(rr*s); m=d<1; lt=((X-x-dx)+(Y-y-dy)*1.3)/(rr*s)
            col=np.where((lt<-.35)[...,None],c3('dfe6fb'),np.where((lt<.5)[...,None],c3('a9b7e4'),c3('7386c4'))); e=np.clip((1-d)*3.5,0,1); ov=np.where((m&(e>DI*.9))[...,None],ov+(col-ov)*al*.8,ov)
    return ov
BC=[c3('ffd36b'),c3('ffe9a8'),c3('ffb04e')]
def bank(a,r):   # snow drifted up against the side wall's foot
    x0,y0,x1,y1=BANK
    for x in range(x0,x1+1):
        k=(x-x0)/(x1-x0); y=y0+(y1-y0)*k-1.6*math.sin(k*math.pi*3+.5)-1.2
        for j in range(int(y),int(y)+15):
            if 0<=j<PH and (a[j,x].sum()<330 or j<y+4): a[j,x]=c3('9fb7ee') if j<y+1 else c3('7d99de') if j<y+4 else c3('5f7cca')
    return a
def bulbs(a,pts,t,wire=True,ph=0,on=None):
    pts=[sc(p) for p in pts]
    if wire:
        for p,q in zip(pts,pts[1:]):
            n=int(max(abs(q[0]-p[0]),abs(q[1]-p[1])))+1
            for i in range(n+1): put(a,p[0]+(q[0]-p[0])*i/n,p[1]+(q[1]-p[1])*i/n-1,c3('1f1118'))
    for i,(x,y) in enumerate(pts):
        lit=(i+ph+t//4)%4!=0; col=BC[i%3]; x,y=round(x),round(y); a[:]=glow(a,x,y,5 if lit else 3,col,.5 if lit else .2); put(a,x,y,c3('fff6d2') if lit else col); put(a,x,y+1,col if lit else c3('b9723a'))
ALL={2:['warm'],3:['porch'],4:['string','snowman'],5:['swing','folk'],6:['fence'],7:['fire'],8:['legend']}
G_=[c3(v).tolist() for v in ('20222f','343848','4c5266','6c748a')]
def line(y0,x0,y1,x1,x): return y0+(y1-y0)*(x-x0)/(x1-x0)
def gable(a,r):
    '''The porch gable, drawn by hand from the real truss: upright boards, rafter, post, two braces, tie beam.'''
    lit=r>=2
    dk,bd,bl,sm=[c3(v) for v in (('361a1c','522722','63301f','2a1418') if lit else ('1f1118','361a1c','432122','170c13'))]
    t_hi,t_md,t_lo=[c3(v) for v in (('d6843f','b96437','7e4029') if lit else ('974b2f','73372a','4a2320'))]
    lo_=lambda x: line(87,129,92,197,x)                          # top of the tie beam
    up=lambda x: line(87,129,71,162,x) if x<=162 else line(71,162,91,197,x)   # under the eaves
    for x in range(130,197):
        for y in range(int(round(up(x))),int(round(lo_(x)))+1):
            d=y-up(x); a[y,x]=dk if d<2.2 else sm if x%5==1 else bl if x%5==2 else bd
    for x in range(160,207):   # the eave board's underside, clean green
        for y in range(60,97):
            if a[y,x].tolist() in G_ and y<up(min(x,197))+2.5: a[y,x]=c3('0f2c30')
    for y in range(155,PH):   # Biscuit is ginger all over
        for x in range(166,192):
            v=a[y,x].tolist()
            if v==c3('b2332f').tolist(): a[y,x]=c3('b96437')
            elif v==c3('7e2029').tolist(): a[y,x]=c3('974b2f')
    if r<6:   # the gate is brown wood, not grey
        for y in range(140,PH):
            for x in range(50,94):
                if a[y,x].tolist() in G_: a[y,x]=c3({0:'2a1418',1:'361a1c',2:'522722',3:'73372a'}[G_.index(a[y,x].tolist())])
    def bar(x0,y0,x1,y1,w):   # a timber: light top edge, shaded underside, shadow on the boards
        n=int(max(abs(x1-x0),abs(y1-y0))*3)+1; steep=abs(y1-y0)>abs(x1-x0)
        cells={}
        for i in range(n+1):
            x=x0+(x1-x0)*i/n; y=y0+(y1-y0)*i/n
            for k in range(w+1):
                c=(round(x)+k,round(y)) if steep else (round(x),round(y)+k); v=dk if k==w else t_hi if k==0 else t_lo if k==w-1 else t_md
                if k<w or c not in cells: cells.setdefault(c,v) if k==w else cells.__setitem__(c,v)
        for (x,y),v in cells.items():
            if 130<=x<=199 and y>=up(min(max(x,130),196))-.5: a[y,x]=v
    bar(153,79,158,88,3); bar(184,84,177,91,3)
    bar(165,73,165,89,4)
    bar(130,86,163,70,4)
    for x in range(127,203):
        y=int(round(line(86,129,91,197,x)))
        if x<129: y+=1
        if x>197 and y+1<line(66,162,95,206,x): continue
        for k in range(5): 
            if y+k>=line(66,162,95,206,x)+2.5 or x<190: a[y+k,x]=t_hi if k==0 else t_lo if k==4 else t_md
    for x in (167,): 
        for y in (87,90): a[y+2,x]=t_lo   # pegs
    return a
W2=None
def inpoly2(x,y):
    global W2
    if W2 is None: W2=inpoly([sc(p) for p in P['win2']])
    return W2[y,x]
def frame(r,t=0,strings=True):
    o,sky=base(r); o=o.copy()
    if r>=2:
        for p in P['lan']: x,y=sc(p); o=glow(o,x,y+6,24,c3('ff9a3c'),.20,11)
    a=snap(o,sky).astype(float); bg=mountains(sky_(t,r),r); a[sky]=bg[sky]
    a=gable(a,r)
    if r>=2:
        for y in range(86,100):
            for x in range(264,273):
                if inpoly2(x,y): a[y,x]=c3('ffd98a') if y<92 else c3('f9b85e')
    if r>=8:   # fireworks, behind the trees
        s2=a.copy()
        for (x,y,col,ph,R) in((70,22,'ffd36b',0,15),(300,20,'ff7f78',8,16),(182,16,'9fe6ff',15,12),(345,40,'c9a0ff',21,11)):
            g=((t+ph)%32)/32; rr=R*(1-(1-g)**3); fade=1-g; col=c3(col)
            if g<.9:
                s2=glow(s2,x,y,R*1.5,col,.35*fade)
                for k in range(22):
                    an=k*math.tau/22+(k%2)*.1
                    for j,m in enumerate((1,.86,.7)):
                        q=rr*m*(1 if k%2 else .68); 
                        if fade>.25 or (k+j)%2: put(s2,x+math.cos(an)*q,y+math.sin(an)*q*.95+g*g*7,c3('fffbe8') if j==0 and g<.6 else col)
        a[sky]=s2[sky]
    a=moon(a,sky)
    if BANK: a=bank(a,r)
    if r>=2: a=smoke(a,t)
    if r>=2:
        xs=[p[0]/4 for p in P['win']]; ys=[p[1]/4 for p in P['win']]; a=glow(a,sum(xs)/4,sum(ys)/4,20,c3('ffb04a'),.34,15)
        x,y=sc(P['door'][0])
        for p in P['lan']: x,y=sc(p); a=glow(a,x,y,8,c3('ffb850'),.42); put(a,x,y,c3('fff3c4')); put(a,x,y+1,c3('ffd36b')); put(a,x,y-1,c3('ffd36b'))
    if r>=4 and strings:
        for i,l in enumerate(P['porch']): bulbs(a,l,t,True,i*2)
    if r>=5: bulbs(a,P['swing'][0],t,False,1); x,y=sc(P['swl'][0]); a=glow(a,x,y,7,c3('ffb850'),.4)
    if r>=6:
        for i,l in enumerate(P['fence']): bulbs(a,l,t,False,i)
        x,y=sc(P['arch'][0]); a=glow(a,x,y,10,c3('ffb850'),.45)
    if r>=7:
        for i,l in enumerate(P['firel']): bulbs(a,l,t,True,i)
        x,y=sc(P['fire'][0]); a=glow(a,x,y-2,24,c3('ff8a2e'),.55,15); rn=random.Random(t//2)
        for j in range(9):
            w=[1,1,2,2,3,3,3,2,2][j]
            for i in range(-w,w+1): put(a,x+i+(rn.choice((-1,0,1)) if j<4 else 0),y-8+j,c3('fff0a8') if abs(i)<w-1 and j>3 else c3('ffb23e') if j>2 else c3('ff7a2a'))
        for k in range(5): put(a,x+rn.uniform(-5,5),y-10-((t+k*5)%16),c3('ffb04e'))
    for er,L,key in P['eyes']:
        if r>=er:
            pts=sorted({(round(x/4),round(y/4)) for x,y in L}); 
            if pts:
                xs=[p[0] for p in pts]; y=round(sum(p[1] for p in pts)/len(pts))
                for x in {min(xs),max(xs)}: put(a,x,y,c3('1f1118')); put(a,x,y+1,c3('1f1118'))
    if r>=8:
        edge=EAVES
        for s_ in edge:
            pts=[]
            for p,q in zip(s_,s_[1:]):
                n=max(1,int(math.hypot(q[0]-p[0],q[1]-p[1])/6)); pts+=[((p[0]+(q[0]-p[0])*i/n)*4,(p[1]+(q[1]-p[1])*i/n)*4) for i in range(n)]
            bulbs(a,pts,t,False)
        x,y=STAR; a=glow(a,x,y,24,c3('ffdf80'),.6)
        st=['......g......','......g......','.....gGg.....','.....gGg.....','ggggGGHGGgggg','.ggGGHHHGGgg.','...gGHHHGg...','...gGHHHGg...','..gGGHGHGGg..','..gGGg.gGGg..','.ggg.....ggg.','.g.........g.']
        for j,l in enumerate(st):
            for i,ch in enumerate(l):
                if ch!='.': put(a,x-6+i,y-6+j,c3({'g':'d98a2b','G':'ffd05a','H':'fff8d6'}[ch]))
    rn=random.Random(11)
    for i in range(36):   # columns of flakes: each takes the place of the one under it when the loop comes round
        n,sp=((2,1),(3,2),(4,3))[i%3]; x0=rn.randrange(PW); y0=rn.randrange(PH); ph=rn.random()*math.tau
        for k in range(n):
            x=(x0+2.5*math.sin(t*WV+ph))%PW; y=(y0+(k+t/LOOP)*PH/n)%PH
            if 75<x<287 and 60<y<146 and y>line(80,75,67,162,x): continue   # the eaves keep the snow off the walls
            put(a,x,y,c3('ffffff') if sp>1 else c3('b4c4f2'))
            if sp==3: put(a,x+1,y,c3('dfe8ff'))
    return Image.fromarray(np.clip(a,0,255).astype('uint8'))
setup((110,55,165,78)); BANK=(229,133,268,117); STAR=(162,54)
EAVES=[[(75,80),(122,87),(162,67),(206,96),(260,49),(284,73)],[(141,41),(258,41)]]


def sheet(r):
    im=Image.new('RGB',(PW*4,PH*8))
    for t in range(LOOP): im.paste(frame(r,t),(t%4*PW,t//4*PH))
    im.save(Path(S).parents[1]/('assets/ui/rank/cabin_%d.png'%r),optimize=True)
if __name__=='__main__':
    import sys
    from multiprocessing import Pool
    with Pool(5) as q: q.map(sheet,[int(v) for v in sys.argv[1:]] or range(1,9))
