"""Splits the splash's sound into the pieces the game plays: a fire that loops, the story, the dive. Same mix as KC_splash2.wav."""
import os,re
S=os.path.dirname(os.path.abspath(__file__)); d=open(S+'/sound2.py').read()
i=d.index('m=lambda n:'); j=d.index('# one warm room'); k=d.index("w=wave.open(S+'/KC_splash2.wav'")
ns={'__file__':S+'/sound2.py'}
split='''
D={q:[np.zeros((N,2)),np.zeros((N,2))] for q in('fire','story','dive')}; _p=put; CUR=['']
def put(x,t,g=1.,rev=0.,pan=0.):
    q=CUR[0] or('story' if t<4.05 else 'dive'); a,b=dry.copy(),wet.copy(); _p(x,t,g,rev,pan); D[q][0]+=dry-a; D[q][1]+=wet-b
'''
fi=d[i:j].replace("put(fire*env(","CUR[0]='fire'; put(fire*env(").replace("# paw on glass","CUR[0]=''\n# paw on glass",1)
exec(d[:i]+split+fi+d[j:k].replace("; x*=.066/np.sqrt((x[:int(6.4*SR)]**2).mean())","; sc=.066/np.sqrt((x[:int(6.4*SR)]**2).mean()); x*=sc"),ns)
np,N,SR,D,ir,n,g,sc,x,filt,nrm,rd,env=[ns[q] for q in('np','N','SR','D','ir','n','g','sc','x','filt','nrm','rd','env')]
import wave
def save(name,q):
    p=np.abs(q).max(); assert p<.95,p; w=wave.open(OUT+'/'+name,'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((q*32767).astype('<i2').tobytes()); w.close(); print(name,round(len(q)/SR,2),'s peak',p.round(3),'ends',np.abs(q[-10:]).max().round(5))
soft=lambda q:np.where(np.abs(q)>.28,np.sign(q)*(.28+.17*np.tanh((np.abs(q)-.28)/.17)),q)
import sys; OUT=sys.argv[1]
st={}
for q in('fire','story','dive'):
    a,b=D[q]; r=np.fft.irfft(np.fft.rfft(b,n,axis=0)*np.fft.rfft(ir,n,axis=0),n,axis=0)[:N]; st[q]=(a+r*.30)*g[:,None]*sc
tl=env([(0,1),(7.4,1),(8.2,0)])[:,None]
save('splash_story.wav',soft(st['story']*tl)[int(0*SR):]); T=int(122/30*SR); save('splash_dive.wav',soft(st['dive']*tl)[T-int(.02*SR):])
# the fire: 14 s, its end crossfaded into its start
L,X=14*SR,2*SR; f=nrm(rd('fireplace.mp3',12,17)); f=nrm(filt(f,30,140)*.10+filt(f,140,1200)*.8+filt(f,1200,16000)*2.2); lv=np.sqrt(np.convolve((f**2).mean(1),np.hanning(2400)/1200,'same'))+1e-4; f=f*(np.maximum(lv,np.median(lv)*.5)**-.62)[:,None]
f*=.030/np.sqrt((f**2).mean()); f=.13*np.tanh(f/.13); f=f[SR//2:]; w=np.sqrt(np.linspace(0,1,X))[:,None]; o=f[:L].copy(); o[:X]=f[:X]*w+f[L:L+X]*w[::-1]
a,b=int(.4*SR),int(1.1*SR); lo=np.sqrt((st['fire'][a:b]**2).mean()); hi=np.sqrt((st['fire'][int(2*SR):int(4*SR)]**2).mean()); print('fire alone / under the tune',lo.round(4),hi.round(4)); o*=((lo+hi)/2)/np.sqrt((o**2).mean()); save('splash_fire.wav',o)
print('sum vs mix',round(float(np.abs(sum(st.values())*tl-x)[:6*SR].mean()/np.abs(x[:6*SR]).mean()),4))
