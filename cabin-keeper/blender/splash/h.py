import bpy,sys,os,math,random
from mathutils import Vector,noise,Matrix
A=sys.argv[sys.argv.index('--')+1:]; OUT=A[0]; W,H,SPP=int(A[1]),int(A[2]),int(A[3]); FR=A[4] if len(A)>4 else 'still'
M=os.path.abspath('godot/assets/models'); random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def imp(f):
    a=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M+'/'+f); return [o for o in bpy.data.objects if o not in a]
def mat(name,col,rough=.8,sss=0,bump=None,emit=0,ecol=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); p.inputs['Base Color'].default_value=(*col,1); p.inputs['Roughness'].default_value=rough
    if sss: p.inputs['Subsurface Weight'].default_value=sss; p.inputs['Subsurface Radius'].default_value=(.25,.35,.5); p.inputs['Subsurface Scale'].default_value=.12
    if emit: p.inputs['Emission Color'].default_value=(*ecol,1); p.inputs['Emission Strength'].default_value=emit
    if bump:
        t=n.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=bump[0]; t.inputs['Detail'].default_value=6; b=n.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=bump[1]; b.inputs['Distance'].default_value=bump[2]
        c=n.nodes.new('ShaderNodeTexCoord'); n.links.new(c.outputs['Object'],t.inputs['Vector']); n.links.new(t.outputs['Fac'] if 'Fac' in t.outputs else t.outputs[0],b.inputs['Height']); n.links.new(b.outputs['Normal'],p.inputs['Normal'])
    return m
SNOW=mat('snow',(.84,.90,.97),.62,.35,(9,.35,.03))
import json,numpy as np
HERE=os.path.dirname(OUT) if FR=='still' else os.path.dirname(OUT.rstrip('/')); EXTRA=[]; t_=0
def L(kind,loc,e,col,size=.1,rot=None,name='l'):
    d=bpy.data.lights.new(name,kind); d.energy=e; d.color=col
    if kind=='SUN': d.angle=size
    elif kind=='AREA': d.size=size
    else: d.shadow_soft_size=size
    o=bpy.data.objects.new(name,d); o.location=loc; sc.collection.objects.link(o)
    if rot: o.rotation_euler=rot
    return o
WARM=(1,.50,.16)
def lump(name,pts,r,m,vox=.045):
    """Snow from overlapping balls, melted together."""
    bpy.ops.object.select_all(action='DESELECT'); os_=[]
    me=bpy.data.metaballs.new(name); me.resolution=.06; me.render_resolution=.05; me.threshold=.35
    for p,q,fl in pts:
        e=me.elements.new(type='ELLIPSOID'); e.co=p; e.radius=q*1.9; e.size_x=1;e.size_y=1;e.size_z=fl
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); me.materials.append(m); return o
def mesh(name,v,f,m,smooth=True):
    me=bpy.data.meshes.new(name); me.from_pydata(v,[],f); me.materials.append(m); me.polygons.foreach_set('use_smooth',[smooth]*len(f)); o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); return o
SM=bpy.data.materials.new('smoke'); SM.use_nodes=True; n=SM.node_tree; n.nodes.clear(); v=n.nodes.new('ShaderNodeVolumePrincipled'); v.inputs['Color'].default_value=(.93,.95,1,1); v.inputs['Emission Color'].default_value=(.35,.45,.65,1); v.inputs['Emission Strength'].default_value=.05; ou=n.nodes.new('ShaderNodeOutputMaterial'); n.links.new(v.outputs[0],ou.inputs['Volume']); oi=n.nodes.new('ShaderNodeObjectInfo'); mu=n.nodes.new('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=2.2; n.links.new(oi.outputs['Alpha'],mu.inputs[0]); n.links.new(mu.outputs[0],v.inputs['Density'])
WARM=(1,.50,.16)
PL=mat('plank',(.20,.095,.045),.75); n=PL.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); c=n.nodes.new('ShaderNodeTexCoord'); mp=n.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.9,6,11); tx=n.nodes.new('ShaderNodeTexNoise'); tx.inputs['Scale'].default_value=2.0; tx.inputs['Detail'].default_value=5; tx.inputs['Distortion'].default_value=1.1; rp_=n.nodes.new('ShaderNodeValToRGB'); rp_.color_ramp.elements[0].position=.34; rp_.color_ramp.elements[0].color=(.10,.040,.017,1); rp_.color_ramp.elements[1].position=.68; rp_.color_ramp.elements[1].color=(.27,.125,.054,1); b=n.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.55; b.inputs['Distance'].default_value=.014
for q,w_ in((c.outputs['Object'],mp.inputs[0]),(mp.outputs[0],tx.inputs['Vector']),(tx.outputs[0],rp_.inputs[0]),(rp_.outputs[0],p.inputs['Base Color']),(tx.outputs[0],b.inputs['Height']),(b.outputs[0],p.inputs['Normal'])): n.links.new(q,w_)
def box(loc,size,m,bev=.03,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=size; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(m); q=o.modifiers.new('b','BEVEL'); q.width=bev; q.segments=5; bpy.ops.object.shade_smooth(); return o
info=json.load(open(HERE+'/cat_act.json')); raw=open(HERE+'/cat_act.bin','rb').read(); import numpy as np
tot=sum(i['n'] for i in info); cf=np.frombuffer(raw,np.float32).reshape(-1,tot,3); CATS=2.0
kc=imp('cat_tripo.glb'); km=next(o for o in kc if o.name.startswith('CatTorso')).data.materials[0]; kb=next(q for q in km.node_tree.nodes if q.type=='BSDF_PRINCIPLED')
def img_(sock):
    q=sock.links[0].from_node
    while q.type!='TEX_IMAGE': q=next(i.links[0].from_node for i in q.inputs if i.is_linked)
    return q.image
COAT=img_(kb.inputs['Base Color']); print('COAT',COAT.name,tuple(COAT.size)); [setattr(o,'hide_render',True) for o in kc]
fur=bpy.data.materials.new('fur'); fur.use_nodes=True; n=fur.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); im=n.nodes.new('ShaderNodeTexImage'); im.image=COAT; im.image.alpha_mode='CHANNEL_PACKED'; n.links.new(im.outputs[0],p.inputs['Base Color']); rm=n.nodes.new('ShaderNodeTexImage'); rm.image=bpy.data.images.load(M+'/cat_tripo_cute_orange_tabby_cat_3d_model_rm.png'); rm.image.colorspace_settings.name='Non-Color'; rm.image.alpha_mode='CHANNEL_PACKED'; sg=n.nodes.new('ShaderNodeSeparateColor'); n.links.new(rm.outputs[0],sg.inputs[0]); n.links.new(sg.outputs[1],p.inputs['Roughness']); p.inputs['Sheen Weight'].default_value=.25; p.inputs['Sheen Tint'].default_value=(1,.75,.5,1)
nm=n.nodes.new('ShaderNodeTexImage'); nm.image=bpy.data.images.load(M+'/cat_tripo_cute_orange_tabby_cat_3d_model_normal.png'); nm.image.colorspace_settings.name='Non-Color'; nn=n.nodes.new('ShaderNodeNormalMap'); n.links.new(nm.outputs[0],nn.inputs['Color']); n.links.new(nn.outputs[0],p.inputs['Normal'])
whm=mat('whisk',(.95,.93,.9),.6); lidi=bpy.data.images.load(M+'/cat_tripo_cute_orange_tabby_cat_3d_model_basecolor.png'); lidi.alpha_mode='CHANNEL_PACKED'; n=fur.node_tree; ln_=n.links.new; li=n.nodes.new('ShaderNodeTexImage'); li.image=lidi; lv=n.nodes.new('ShaderNodeValue'); lv.outputs[0].default_value=0
at_=n.nodes.new('ShaderNodeMapRange'); at_.inputs['From Min'].default_value=.2; at_.inputs['From Max'].default_value=1; ln_(li.outputs[1],at_.inputs[0]); has=n.nodes.new('ShaderNodeMath'); has.operation='GREATER_THAN'; has.inputs[1].default_value=.02; ln_(li.outputs[1],has.inputs[0]); cv=n.nodes.new('ShaderNodeMath'); cv.operation='LESS_THAN'; ln_(at_.outputs[0],cv.inputs[0]); ln_(lv.outputs[0],cv.inputs[1]); cm=n.nodes.new('ShaderNodeMath'); cm.operation='MULTIPLY'; ln_(has.outputs[0],cm.inputs[0]); ln_(cv.outputs[0],cm.inputs[1]); on_=n.nodes.new('ShaderNodeMath'); on_.operation='GREATER_THAN'; on_.inputs[1].default_value=.001; ln_(lv.outputs[0],on_.inputs[0]); c2=n.nodes.new('ShaderNodeMath'); c2.operation='MULTIPLY'; ln_(cm.outputs[0],c2.inputs[0]); ln_(on_.outputs[0],c2.inputs[1])
lm=n.nodes.new('ShaderNodeMath'); lm.operation='SUBTRACT'; ln_(lv.outputs[0],lm.inputs[0]); ln_(at_.outputs[0],lm.inputs[1]); lash=n.nodes.new('ShaderNodeMapRange'); lash.inputs['From Min'].default_value=.0; lash.inputs['From Max'].default_value=.07; lash.inputs['To Min'].default_value=.85; lash.inputs['To Max'].default_value=0; ln_(lm.outputs[0],lash.inputs[0])
def mix_(f,a,b):
    q=n.nodes.new('ShaderNodeMix'); q.data_type='RGBA'; cs=[k for k in q.inputs if k.type=='RGBA']
    for s_,v_ in((q.inputs[0],f),(cs[0],a),(cs[1],b)):
        if isinstance(v_,tuple): s_.default_value=v_
        else: ln_(v_,s_)
    return next(k for k in q.outputs if k.type=='RGBA')
va=n.nodes.new('ShaderNodeAttribute'); va.attribute_name='body'; lg=n.nodes.new('ShaderNodeMix'); lg.data_type='RGBA'; lg.blend_type='LIGHTEN'; cs=[k for k in lg.inputs if k.type=='RGBA']; cs[1].default_value=(.40,.155,.045,1); ln_(va.outputs['Fac'],lg.inputs[0]); ln_(im.outputs[0],cs[0]); CLEAN=next(k for k in lg.outputs if k.type=='RGBA')      # the odd black fleck in her coat, never her eyes
pp=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); ln_(mix_(c2.outputs[0],CLEAN,mix_(lash.outputs[0],li.outputs[0],(.075,.028,.014,1))),pp.inputs['Base Color']); ge_=n.nodes.new('ShaderNodeNewGeometry'); bm_=n.nodes.new('ShaderNodeMath'); bm_.operation='MULTIPLY'; bm_.inputs[1].default_value=.42; ln_(ge_.outputs['Backfacing'],bm_.inputs[0]); ln_(bm_.outputs[0],pp.inputs['Emission Strength']); ln_(CLEAN,pp.inputs['Emission Color']); XF=json.load(open(HERE+'/cat_act_x.json')); LID=XF['lid']; eg=n.nodes.new('ShaderNodeMath'); eg.operation='SUBTRACT'; eg.use_clamp=True; ln_(has.outputs[0],eg.inputs[0]); ln_(c2.outputs[0],eg.inputs[1]); ln_(eg.outputs[0],pp.inputs['Coat Weight']); pp.inputs['Coat IOR'].default_value=1.28; pp.inputs['Coat Roughness'].default_value=.04
XL=json.load(open(HERE+'/cat_loops_x.json')); NS=len(LID); [XF[k_].extend(XL[k_]) for k_ in('lid','body','head')]; LID=XF['lid']; cf=np.concatenate([cf,np.fromfile(HERE+'/cat_loops.bin',np.float32).reshape(-1,tot,3)])      # 0-199 the story, 200-289 loop 1, 290-379 loop 2
cats=[]; off=0; croot=bpy.data.objects.new('biscuit',None); sc.collection.objects.link(croot)
for i in info:
    ix=[int(q) for q in i['idx']]; f=[(ix[k],ix[k+2],ix[k+1]) for k in range(0,len(ix),3)]; o=mesh('B_'+i['name'],[(0,0,0)]*i['n'],f,fur if i['name']=='CatTorso' else whm)
    at0=o.data.attributes.new('body','FLOAT','POINT'); at0.data.foreach_set('value',(cf[0][off:off+i['n'],1]<.36).astype(np.float32))
    if i['uv']:
        uv=o.data.uv_layers.new(name='u'); L_=np.empty(len(o.data.loops),int); o.data.loops.foreach_get('vertex_index',L_); u=np.array(i['uv'],np.float32).reshape(-1,2)[L_]; u[:,1]=1-u[:,1]; uv.data.foreach_set('uv',u.ravel())
    o.parent=croot; cats.append((o,off,i['n'])); off+=i['n']
def cat_(t):
    F_=cf[min(len(cf)-1,max(0,int(round(t*30))))]
    q_=LID[min(len(LID)-1,max(0,int(round(t*30))))]; lv.outputs[0].default_value=q_ if q_>.002 else 0
    for o,a,k in cats:
        v=F_[a:a+k]; w_=np.stack([v[:,0],-v[:,2],v[:,1]],1); o.data.vertices.foreach_set('co',w_.ravel()); o.data.update()
cat_(0); print('CAT bounds',cf[0].min(0),cf[0].max(0))

def knit(name,col,sc_=95,wh=None):
    """Knitted wool: rows of little V stitches, as height and as shade."""
    m=mat(name,col,.95); n=m.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); p.inputs['Sheen Weight'].default_value=.25; new=n.nodes.new; ln=n.links.new
    def M_(op,a,b=None):
        q=new('ShaderNodeMath'); q.operation=op
        for k,v in enumerate((a,b)):
            if v is None: continue
            if isinstance(v,(int,float)): q.inputs[k].default_value=v
            else: ln(v,q.inputs[k])
        return q.outputs[0]
    uv=new('ShaderNodeUVMap'); s=new('ShaderNodeSeparateXYZ'); ln(uv.outputs[0],s.inputs[0]); u=M_('MULTIPLY',s.outputs[1],sc_*.5); v=M_('MULTIPLY',s.outputs[0],sc_*.55)
    f=M_('FRACT',u); a=M_('ABSOLUTE',M_('SUBTRACT',f,.5)); w=M_('FRACT',M_('ADD',v,M_('MULTIPLY',a,1.3))); row=M_('SINE',M_('MULTIPLY',w,math.pi)); leg=M_('SINE',M_('MULTIPLY',M_('MULTIPLY',a,2.),math.pi)); h=M_('MULTIPLY',M_('POWER',row,.6),M_('ADD',M_('MULTIPLY',M_('POWER',M_('MAXIMUM',leg,.0001),.6),.8),.2))
    b=new('ShaderNodeBump'); b.inputs['Strength'].default_value=1.; b.inputs['Distance'].default_value=.55/sc_; ln(h,b.inputs['Height']); ln(b.outputs[0],p.inputs['Normal'])
    mx=new('ShaderNodeMix'); mx.data_type='RGBA'; cs=[q for q in mx.inputs if q.type=='RGBA']; cs[0].default_value=(*[c*.42 for c in col],1); cs[1].default_value=(*[min(1,c*1.12) for c in col],1); ln(h,mx.inputs[0]); ln(next(q for q in mx.outputs if q.type=='RGBA'),p.inputs['Base Color']); return m
RED,CRM=knit('scarf',(.62,.060,.035),150),knit('scarfc',(.90,.78,.58),150)
def strip(path,width,th,stripes=()):
    """A thick soft ribbon along (point, side, out) frames; ribbed like knitting."""
    v=[];f=[];uv=[]; n=len(path); K=20; ln=0
    for i,(p,s,o) in enumerate(path):
        if i: ln+=(p-path[i-1][0]).length
        for k in range(K):
            a=2*math.pi*k/K; x=math.copysign(abs(math.cos(a))**.6,math.cos(a)); z=math.copysign(abs(math.sin(a))**.8,math.sin(a)); rib=1+.16*math.cos(x*width*42)
            v.append(p+s*(x*width/2)+o*(z*th/2*rib)); uv.append((ln,x*width))
    for i in range(n-1):
        for k in range(K): f.append((i*K+k,i*K+(k+1)%K,(i+1)*K+(k+1)%K,(i+1)*K+k))
    f+=[tuple(range(K))[::-1],tuple(range((n-1)*K,n*K))]; o=mesh('scarf',v,f,RED); o.data.materials.append(CRM); u=o.data.uv_layers.new(name='UVMap')
    for q in o.data.polygons:
        i=min(q.vertices)//K
        if any(a<=i/(n-1)<b for a,b in stripes): q.material_index=1
        for l,vi in zip(q.loop_indices,q.vertices): u.data[l].uv=uv[vi]
    return o
V0=cf[0][:info[0]['n']]; V0=np.stack([V0[:,0],-V0[:,2],V0[:,1]],1); NZ_=.355
sl_=V0[(np.abs(V0[:,2]-NZ_)<.014)]; print('NECK',sl_.min(0),sl_.max(0)); nc=(sl_.min(0)+sl_.max(0))/2; ang=np.arctan2(sl_[:,1]-nc[1],sl_[:,0]-nc[0]); rad=np.hypot(sl_[:,0]-nc[0],sl_[:,1]-nc[1])
def nr(a):
    q=np.abs((ang-a+np.pi)%(2*np.pi)-np.pi)<.35; return float(rad[q].max()) if q.any() else float(rad.mean())
rr=[nr(2*math.pi*i/48-math.pi) for i in range(48)]; rr=[sum(rr[(i+k)%48] for k in range(-4,5))/9 for i in range(48)]
def nk(a,o_=0): return rr[int(round((a+math.pi)/(2*math.pi)*48))%48]+o_
def scarf_():
    for dz,ex,ph_ in((-.012,.012,0),(.026,.004,1.6)):
        P_=[]
        for i in range(49):
            a=2*math.pi*i/48-math.pi; o_=Vector((math.cos(a),math.sin(a),0)); P_.append((Vector((nc[0],nc[1],NZ_+dz-.022*math.cos(a)+.004*math.sin(3*a+ph_)))+o_*nk(a,ex),(Vector((0,0,1))+o_*.25).normalized(),o_))
        strip(P_,.052,.034).parent=croot
    f_=nk(1.05,.02)
    for a0,ln in((.92,.15),(1.17,.11)):
        o_=Vector((math.cos(a0),math.sin(a0),0)); si=Vector((-math.sin(a0),math.cos(a0),0)); P_=[(Vector((nc[0],nc[1],NZ_-.03-ln*q/16))+o_*(nk(a0,.028)+.012*math.sin(q/16*3)),si,o_) for q in range(17)]; strip(P_,.046,.016,((.60,.70),(.80,.90))).parent=croot
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.027,location=(nc[0]+math.cos(1.05)*f_,nc[1]+math.sin(1.05)*f_,NZ_-.03),segments=20,ring_count=12); k_=bpy.context.object; k_.data.materials.append(RED); bpy.ops.object.shade_smooth(); k_.parent=croot
scarf_()
exec(open(HERE+'/h_fur.py').read())
#SCENE
exec(open(HERE+'/h_scene.py').read())
#MUG
MG=mat('mug',(.10,.23,.30),.25); CO=mat('cocoa',(.10,.04,.018),.3); mx,my,mz=MUG
def lathe(pr,m,loc,n=40):
    v=[(r_*math.cos(2*math.pi*k/n),r_*math.sin(2*math.pi*k/n),z) for r_,z in pr for k in range(n)]; f=[(i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k) for i in range(len(pr)-1) for k in range(n)]; o=mesh('lathe',v,f,m); o.location=loc; return o
lathe([(0,0),(.085,0),(.097,.012),(.10,.05),(.10,.19),(.103,.20),(.097,.205),(.088,.20),(.086,.165)],MG,(mx,my,mz)); lathe([(0,.168),(.087,.168)],CO,(mx,my,mz))
bpy.ops.mesh.primitive_torus_add(major_radius=.058,minor_radius=.014,location=(mx+.115,my-.02,mz+.105),rotation=(math.radians(90),0,math.radians(-12)),major_segments=28,minor_segments=12); bpy.context.object.data.materials.append(MG); bpy.ops.object.shade_smooth()
MW=mat('marsh',(.95,.92,.88),.8)
for a,b,c in((-.03,-.02,.3),(.035,.01,1.1),(-.005,.04,2.)): bpy.ops.mesh.primitive_cylinder_add(radius=.024,depth=.034,location=(mx+a,my+b,mz+.180),rotation=(.35,.2,c),vertices=20); o=bpy.context.object; o.data.materials.append(MW); m_=o.modifiers.new('b','BEVEL'); m_.width=.007; m_.segments=3; bpy.ops.object.shade_smooth()
ST=SM.copy(); ST.name='steam'; next(q for q in ST.node_tree.nodes if q.type=='MATH').inputs[1].default_value=9.; stm=[]
for i in range(9):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=1); o=bpy.context.object
    for vv in o.data.vertices: vv.co*=1+.35*noise.noise(vv.co*1.4+Vector((i*3,1,0)))
    o.data.materials.append(ST); stm.append(o)
def steam_(t):
    for i,o in enumerate(stm):
        a=(t*.22+i/9)%1; s=.022+.05*a; o.scale=(s,s,s*1.8); o.location=(mx+.045*math.sin(a*6+i),my,mz+.21+.42*a); o.color=(1,1,1,min(1,a*6)*(1-a)**1.5*min(1,max(0,t-1.5)))
EXTRA.append(steam_)
exec(open(HERE+'/h_end.py').read())
