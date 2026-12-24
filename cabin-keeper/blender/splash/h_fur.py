# ===== her neck carries the scarf; its ends swing behind
C4=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
def xm(k,t): a=XF[k][min(len(LID)-1,max(0,int(round(t*30))))]; return C4@Matrix((a[0:4],a[4:8],a[8:12],(0,0,0,1)))@C4.inverted()
B0i,H0i=xm('body',0).inverted(),xm('head',0).inverted(); n0=Vector((nc[0],nc[1],NZ_)); neck=bpy.data.objects.new('neck',None); sc.collection.objects.link(neck); neck.parent=croot; sw_=bpy.data.objects.new('swing',None); sc.collection.objects.link(sw_); sw_.parent=neck; kn=Vector((nc[0]+math.cos(1.05)*nk(1.05,.02),nc[1]+math.sin(1.05)*nk(1.05,.02),NZ_-.03)); sw_.location=kn
sc_=[o for o in croot.children if o.name.startswith('scarf')]; sc_.sort(key=lambda o:o.name)
for o in [q for q in croot.children if q.type=='MESH' and not q.name.startswith('B_')]:
    if o in sc_[2:4]: o.parent=sw_; o.location=-kn
    else: o.parent=neck
def nmat(t):
    b=xm('body',t)@B0i; h=xm('head',t)@H0i; q=b.to_quaternion().slerp(h.to_quaternion(),.42); p=(b@n0).lerp(h@n0,.35); return Matrix.Translation(p)@q.to_matrix().to_4x4()@Matrix.Translation(-n0)
SWG=[]; x_=v_=0.; px=None
for i in range(len(LID)):
    m=nmat(i/30); a=m.to_euler().y; p=(m@kn).x; tg=-(m.to_euler().y)*.9
    if px is None or i in(NS,NS+90): px=p; x_=tg if i!=NS+90 else SWG[122]; v_=0.
    acc=(p-px)*30; px=p
    for _ in range(4): v_+=((tg-x_)*120-v_*7-acc*22)/120; x_+=v_/120
    SWG.append(max(-.5,min(.35,x_)))
def neck_(t): neck.matrix_local=nmat(t); sw_.rotation_euler=(0,SWG[min(len(SWG)-1,max(0,int(round(t*30))))],0)
EXTRA.append(neck_)
# ===== her coat: short hairs, each the colour of the fur it grows from, combed along her body
NB=info[0]['n']; idx=np.array(info[0]['idx'],int).reshape(-1,3)[:,[0,2,1]]; UVV=np.array(info[0]['uv'],np.float32).reshape(-1,2).copy(); UVV[:,1]=1-UVV[:,1]
def Bv(f): v=cf[f][:NB]; return np.stack([v[:,0],-v[:,2],v[:,1]],1)
key_=np.round(V0,5); _,weld=np.unique(key_,axis=0,return_inverse=True); weld=weld.ravel(); nw=weld.max()+1
def vnorm(v):
    fn=np.cross(v[idx[:,1]]-v[idx[:,0]],v[idx[:,2]]-v[idx[:,0]]); o=np.zeros((nw,3))
    for k in range(3): np.add.at(o,weld[idx[:,k]],fn)
    o/=np.maximum(np.linalg.norm(o,axis=1),1e-9)[:,None]; return o[weld]
def pix(im_,uv): w_,h_=im_.size; a=np.empty(w_*h_*4,np.float32); im_.pixels.foreach_get(a); a=a.reshape(h_,w_,4); return a[np.clip((uv[:,1]%1*h_).astype(int),0,h_-1),np.clip((uv[:,0]%1*w_).astype(int),0,w_-1)]
rg=np.random.default_rng(3); v0=V0.astype(float); ar=np.linalg.norm(np.cross(v0[idx[:,1]]-v0[idx[:,0]],v0[idx[:,2]]-v0[idx[:,0]]),axis=1)
NH=int(os.environ.get('HAIRS','150000')); ft=rg.choice(len(idx),NH,p=ar/ar.sum()); a,b=rg.random(NH),rg.random(NH); s_=a+b>1; a[s_],b[s_]=1-a[s_],1-b[s_]; W3=np.stack([1-a-b,a,b],1)
mixv=lambda q:(q[idx[ft]]*W3[...,None]).sum(1); root=mixv(v0); huv=mixv(UVV); H0=(xm('head',0)).translation; col=pix(COAT,huv); la=pix(lidi,huv)[:,3]
hd=root[:,2]>NZ_+.035; hr=root-np.array(H0); front=hd&(hr[:,0]>.045); nose=hd&((col[:,0]>.5)&(col[:,1]<col[:,0]*.50)&(hr[:,0]>.05)); dark=col[:,:3].max(1)<.16
uu=np.linalg.norm(huv,axis=1); ln_h=np.where(hd,.0125,.0185); ln_h=np.where(front,.0065,ln_h); ln_h=np.where(root[:,2]<.10,.009,ln_h); ln_h=ln_h*rg.uniform(.65,1.15,NH)
# keep clear of her eyes, nose, inner ears and the scarf
eye=root[la>.02]; keep=(la<=.02)&~nose&~(dark&hd)
if len(eye):
    from mathutils.kdtree import KDTree
    kd=KDTree(len(eye)); [kd.insert(q,i) for i,q in enumerate(eye)]; kd.balance(); de=np.array([kd.find(q)[2] if h else 1. for q,h in zip(root,front)]); ln_h*=np.clip((de-.002)/.03,.12,1); keep&=de>.004
keep&=~((root[:,2]>NZ_-.052)&(root[:,2]<NZ_+.062)&(np.hypot(root[:,0]-nc[0],root[:,1]-nc[1])<.17)&~front)
ear=hd&(root[:,2]>root[hd,2].max()-.095)&(col[:,1]<col[:,0]*.55); keep&=~ear
ft,W3,huv,ln_h,hd,hr,root=[q[keep] for q in(ft,W3,huv,ln_h,hd,hr,root)]; NH=len(ft); print('HAIRS',NH)
jit=rg.normal(0,.20,(NH,3)); clump=np.stack([np.sin(root[:,0]*71+root[:,2]*43),np.sin(root[:,1]*83+root[:,0]*31),np.sin(root[:,2]*67-root[:,1]*59)],1)*.16
KS=4; hc=bpy.data.hair_curves.new('fur'); hc.add_curves([KS]*NH); ho=bpy.data.objects.new('fur',hc); sc.collection.objects.link(ho); ho.parent=croot
FU=bpy.data.materials.new('furhair'); FU.use_nodes=True; n=FU.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); at_=n.nodes.new('ShaderNodeAttribute'); at_.attribute_name='uvr'; ti=n.nodes.new('ShaderNodeTexImage'); ti.image=COAT; hi_=n.nodes.new('ShaderNodeHairInfo'); mr=n.nodes.new('ShaderNodeMapRange'); mr.inputs['To Min'].default_value=.62; mr.inputs['To Max'].default_value=1.18; hs=n.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=.94; n.links.new(at_.outputs['Vector'],ti.inputs[0]); n.links.new(ti.outputs[0],hs.inputs['Color']); n.links.new(hi_.outputs['Intercept'],mr.inputs[0]); n.links.new(mr.outputs[0],hs.inputs['Value']); n.links.new(hs.outputs[0],p.inputs['Base Color']); p.inputs['Roughness'].default_value=.62; p.inputs['Specular IOR Level'].default_value=.25; hc.materials.append(FU)
a_=hc.attributes.new('uvr','FLOAT_VECTOR','CURVE'); a_.data.foreach_set('vector',np.concatenate([huv,np.zeros((NH,1))],1).astype(np.float32).ravel())
ra=hc.attributes.get('radius') or hc.attributes.new('radius','FLOAT','POINT'); ra.data.foreach_set('value',np.tile(np.array([.00062,.00055,.00036,.00006],np.float32),NH)); pa=hc.attributes['position']
def fur_(t):
    f=min(len(cf)-1,max(0,int(round(t*30)))); v=Bv(f).astype(float); nn=vnorm(v); P0=(v[idx[ft]]*W3[...,None]).sum(1); N0=(nn[idx[ft]]*W3[...,None]).sum(1); N0/=np.maximum(np.linalg.norm(N0,axis=1),1e-9)[:,None]
    hm=xm('head',t).to_3x3()@xm('head',0).to_3x3().inverted(); bk=np.array(hm@Vector((-1,0,.25))); flow=np.where(hd[:,None],bk,np.array([-.75,0,-.85])); flow=flow-N0*(flow*N0).sum(1)[:,None]; flow/=np.maximum(np.linalg.norm(flow,axis=1),1e-6)[:,None]
    d=N0*.55+flow*.85+jit+clump; d/=np.linalg.norm(d,axis=1)[:,None]; out=np.empty((NH,KS,3))
    for k in range(KS): q=k/(KS-1); out[:,k]=P0-N0*.0008+d*(ln_h*q)[:,None]+(flow*.30-N0*.10)*(ln_h*q*q)[:,None]
    pa.data.foreach_set('vector',out.astype(np.float32).ravel()); hc.update_tag()
EXTRA.append(fur_)
