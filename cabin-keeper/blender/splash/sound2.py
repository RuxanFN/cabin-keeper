"""The splash's sound: the game's own fire and wind, her purr, and a small music-box tune. Writes KC_splash2.wav (48 kHz stereo)."""
import numpy as np,wave,subprocess,imageio_ffmpeg as ff,os
SR=48000; S=os.path.dirname(os.path.abspath(__file__)); G=S+'/../../../godot/assets/sfx/'; DUR=8.2; N=int(DUR*SR); dry=np.zeros((N,2)); wet=np.zeros((N,2)); rg=np.random.default_rng(4)
def rd(p,ss=0,d=None):
    c=[ff.get_ffmpeg_exe(),'-v','error','-ss',str(ss)]+(['-t',str(d)] if d else [])+['-i',G+p,'-f','f32le','-ac','2','-ar',str(SR),'-']; return np.frombuffer(subprocess.run(c,capture_output=True,check=True).stdout,np.float32).reshape(-1,2).astype(float)
def put(x,t,g=1.,rev=0.,pan=0.):
    x=np.asarray(x); x=np.stack([x,x],1) if x.ndim==1 else x; i=int(t*SR); x=x[:max(0,N-i)]*g*np.array([min(1,1-pan),min(1,1+pan)]); dry[i:i+len(x)]+=x; wet[i:i+len(x)]+=x*rev
def env(pts,n=N): t=np.arange(n)/SR; return np.interp(t,*zip(*pts))
def filt(x,lo,hi):
    f=np.fft.rfft(x,axis=0); q=np.fft.rfftfreq(len(x),1/SR); m=1/(1+(q/hi)**4)*(1-1/(1+(q/max(lo,1))**4)); return np.fft.irfft(f*(m[:,None] if x.ndim>1 else m),len(x),axis=0)
def nrm(x): return x/np.abs(x).max()
def box(f,d=2.6,v=1.):
    """One tooth of a music box: a warm body, a glassy upper mode, a soft tick."""
    t=np.arange(int(d*SR))/SR; x=sum(a*np.sin(2*np.pi*f*r*t+p)*np.exp(-t*k) for r,a,k,p in((1,1,2.3,0),(2.0,.16,3.6,0),(3.0,.07,5.5,0),(5.42,.11,11,0),(8.93,.05,19,0),(13.3,.022,34,0))); x*=np.minimum(1,t/.0025); x+=.035*filt(rg.normal(0,1,len(t)),2500,14000)*np.exp(-t*260); return x*v
def pad(fs,d,a,r):
    t=np.arange(int(d*SR))/SR; x=np.zeros((len(t),2))
    for f in fs:
        for c in(0,1):
            for dt in(-.13,.09,.21): x[:,c]+=np.sin(2*np.pi*(f+dt*(1 if c else -1))*t+rg.uniform(0,6))+.18*np.sin(4*np.pi*(f+dt)*t)
    return x/len(fs)*np.minimum(1,t/a)[:,None]*np.minimum(1,(d-t)/r)[:,None]
m=lambda n:440*2**((n-69)/12)
# room: the real fire recording, there from the first frame, gone once we are in the snow
fire=nrm(rd('fireplace.mp3',12,DUR)); fire=nrm(filt(fire,30,140)*.10+filt(fire,140,1200)*.8+filt(fire,1200,16000)*2.2); lv=np.sqrt(np.convolve((fire**2).mean(1),np.hanning(2400)/1200,'same'))+1e-4; fire=fire*(np.maximum(lv,np.median(lv)*.5)**-.62)[:,None]; fire*=.030/np.sqrt((fire**2).mean()); fire=.13*np.tanh(fire/.13); put(fire*env([(0,0),(.35,1),(4.3,1),(5.9,.10),(6.6,0),(DUR,0)],len(fire))[:,None],0,1.,.03)
# paw on glass: a soft pad, then the globe rings
t=np.arange(int(1.6*SR))/SR; put(np.sin(2*np.pi*(150*t-60*t*t))*np.exp(-t*38)*np.minimum(1,t/.002),1.135,.34); ring=sum(a*np.sin(2*np.pi*f*t)*np.exp(-t*k) for f,a,k in((1568,1,9.),(1573,.5,8.),(3890,.34,15),(6930,.16,24),(10100,.07,36)))*np.minimum(1,t/.0012); put(ring,1.14,.075,.35)
sn=filt(rg.normal(0,1,(int(2.4*SR),2)),5000,16000); u=np.arange(len(sn))/SR; put(nrm(sn)*(np.minimum(1,u/.12)*np.exp(-u*1.9)*(1+.4*np.sin(u*21)))[:,None],1.16,.035,.5)
# the lights come on: a run up the comb, spreading left and right with the bulbs
for i,(n,v) in enumerate(((74,.55),(78,.5),(81,.55),(86,.6),(90,.5),(93,.42))): put(box(m(n),2.4,v),1.37+i*.105,.115,.75,(-.3,.25,-.4,.4,-.5,.5)[i])
# the tune: five notes while she looks at you
for tt,n,v in((2.42,81,.9),(2.72,78,.75),(3.02,83,.9),(3.42,81,1.),(4.02,74,.8),(4.02,86,.35)): put(box(m(n),3.4,v),tt,.15,.8,.06)
put(pad([m(50),m(57),m(66)],3.3,.9,1.3),1.35,.050,.5); put(pad([m(55),m(59),m(62),m(66)],2.0,.7,1.1),2.95,.040,.5)
# her purr under the slow blink
pu=nrm(filt(rd('baked/purr_0.wav'),30,1400)); 0 and put(pu*np.interp(np.arange(len(pu))/SR,[0,.35,1.3,1.9],[0,1,1,0])[:,None],2.75,.13)
# the dive: wind opening up, a rising chord, and out into the night
Lw=int(4.1*SR); tw=np.arange(Lw)/SR; ns=rg.normal(0,1,(Lw,2)); ns=ns*.8+ns[:,::-1]*.2
for lo_,hi_,a_,pk,wd in((90,420,.60,1.55,.95),(350,1300,.42,1.66,.62),(1100,4200,.24,1.74,.40),(3500,13000,.13,1.80,.30)): put(nrm(filt(ns,lo_,hi_))*(a_*np.where(tw<pk,np.exp(-((tw-pk)/wd)**2),np.exp(-((tw-pk)/(wd*1.5))**2))*(1+.12*np.sin(tw*5.3+lo_)))[:,None],4.05,.55,.10)
put(pad([m(50),m(57),m(62),m(66),m(69),m(76)],4.0,1.7,2.0),4.1,.070,.6)
for i,n in enumerate((78,81,86,90,93,98)): put(box(m(n),2.6,.35+.06*i),4.75+i*.145,.075,.9,(-.2,.2)[i%2])
put(box(m(74),3.,1.),5.82,.12,.9); put(box(m(86),3.,.7),5.82,.12,.9); put(np.sin(2*np.pi*m(38)*np.arange(2*SR)/SR)*np.exp(-np.arange(2*SR)/SR*2.2)*np.minimum(1,np.arange(2*SR)/SR/.02),5.82,.12)
# one warm room for all of it
L=int(1.9*SR); q_=np.arange(L)/SR; ir=np.zeros((L,2))
for lo_,hi_,k_,a_ in((160,900,4.2,.8),(900,3500,4.8,1.),(3500,12000,8.,.9)): ir+=filt(rg.normal(0,1,(L,2)),lo_,hi_)*(a_*np.exp(-q_*k_))[:,None]
ir*=np.minimum(1,np.maximum(0,q_-.018)/.03)[:,None]
for ms,g,c in((11,.9,0),(17,.8,1),(23,.6,0),(31,.5,1)): ir[int(ms*48),c]+=g*6
ir/=np.sqrt((ir**2).sum(0)); n=N+L; rv=np.fft.irfft(np.fft.rfft(wet,n,axis=0)*np.fft.rfft(ir,n,axis=0),n,axis=0)[:N]
x=dry+rv*.30; x*=env([(0,1),(6.6,1),(DUR,0)])[:,None]; x-=x.mean(0); lv=np.sqrt(np.convolve((x**2).mean(1),np.hanning(19200)/9600,'same'))+1e-6      # ride the level: loud parts down, quiet parts up a little
g=(np.maximum(lv,.02)/.07)**-.55; x*=g[:,None]; x*=env([(0,1),(6.6,1),(DUR,0)])[:,None]; x*=.066/np.sqrt((x[:int(6.4*SR)]**2).mean()); x=np.where(np.abs(x)>.28,np.sign(x)*(.28+.17*np.tanh((np.abs(x)-.28)/.17)),x)
w=wave.open(S+'/KC_splash2.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
r=lambda a,b:round(20*np.log10(np.sqrt((x[int(a*SR):int(b*SR)]**2).mean())+1e-9),1); print('peak',np.abs(x).max().round(2),'rms per half second',[r(k/2,k/2+.5) for k in range(16)])

print('dry',r(0,8),'reverb rms',round(20*np.log10(np.sqrt((rv**2).mean())*.30),1)); f=np.abs(np.fft.rfft(x.mean(1)))**2; h=np.fft.rfftfreq(N,1/SR); print({a:round(100*f[(h>=a)&(h<b)].sum()/f.sum(),2) for a,b in((0,200),(200,1000),(1000,4000),(4000,8000),(8000,16000))})
