# ===== the snow globe on the table
R0=.60; GZ=.40+.365; boop=1.15; boop2=4.10; DIVE=4.12
def ez(t,a,d): x=min(1,max(0,(t-a)/d)); return x*x*(3-2*x)
globe=bpy.data.objects.new('globe',None); sc.collection.objects.link(globe)
def hang(o): o.parent=globe; return o
def lathe0(pr,m,n=96):
    v=[(r*math.cos(2*math.pi*k/n),r*math.sin(2*math.pi*k/n),z) for r,z in pr for k in range(n)]; f=[(i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k) for i in range(len(pr)-1) for k in range(n)]; return mesh('lathe',v,f,m)
def soft(pts,r=.02,k=6):
    """Round the corners of a turned profile."""
    o=[pts[0]]
    for a,b,c in zip(pts,pts[1:],pts[2:]):
        A_,B_,C_=map(Vector,(a,b,c)); u=(A_-B_); w=(C_-B_); q=min(r,u.length*.45,w.length*.45); p=B_+u.normalized()*q; s=B_+w.normalized()*q
        for i in range(k+1): t=i/k; z=p*(1-t)**2+B_*2*t*(1-t)+s*t*t; o.append((z.x,z.y))
    return o+[pts[-1]]
WAL=mat('walnut',(.2,.09,.04),.32); n=WAL.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); p.inputs['Coat Weight'].default_value=.35; p.inputs['Coat Roughness'].default_value=.18; c=n.nodes.new('ShaderNodeTexCoord'); mp=n.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.,1.,14); tx=n.nodes.new('ShaderNodeTexNoise'); tx.inputs['Scale'].default_value=2.4; tx.inputs['Detail'].default_value=5; tx.inputs['Distortion'].default_value=.9; rp_=n.nodes.new('ShaderNodeValToRGB'); rp_.color_ramp.elements[0].position=.32; rp_.color_ramp.elements[0].color=(.075,.028,.012,1); rp_.color_ramp.elements[1].position=.70; rp_.color_ramp.elements[1].color=(.25,.105,.045,1)
for q,w_ in((c.outputs['Object'],mp.inputs[0]),(mp.outputs[0],tx.inputs['Vector']),(tx.outputs[0],rp_.inputs[0]),(rp_.outputs[0],p.inputs['Base Color'])): n.links.new(q,w_)
BR=mat('brass',(.80,.48,.17),.26); next(q for q in BR.node_tree.nodes if q.type=='BSDF_PRINCIPLED').inputs['Metallic'].default_value=1
hang(lathe0(soft([(0,.0),(.63,.0),(.66,.035),(.66,.085),(.60,.115),(.575,.135),(.555,.30),(.565,.335),(.60,.36),(.60,.40),(.565,.425),(0,.425)],.022),WAL))
hang(lathe0(soft([(.50,.42),(.567,.42),(.573,.435),(.573,.462),(.560,.475),(.50,.475)],.007),BR))
# name on the base, letter by letter round the curve
FO=bpy.data.fonts.load(os.path.abspath('godot/assets/fonts/nunito-latin-800-normal.woff2'))
GOLD=mat('gold',(.98,.80,.48),.38,emit=.5,ecol=(1,.60,.22)); ge=next(q for q in GOLD.node_tree.nodes if q.type=='BSDF_PRINCIPLED').inputs['Emission Strength']
def glyph(ch,size,ex,bev,m,off=0):
    cu=bpy.data.curves.new('w','FONT'); cu.body=ch; cu.font=FO; cu.size=size; cu.align_x='CENTER'; cu.align_y='BOTTOM_BASELINE'; cu.extrude=ex; cu.bevel_depth=bev; cu.bevel_resolution=5; cu.offset=off; cu.materials.append(m); o=bpy.data.objects.new('w',cu); sc.collection.objects.link(o); return o
nm='INTERACTIVE'; ws=[]
for ch in nm: o=glyph(ch,.150,.006,.004,GOLD); bpy.context.view_layer.update(); ws.append((o,o.dimensions.x))
gap=.026; tot=sum(w for _,w in ws)+gap*(len(ws)-1); x=-tot/2; rr_=.569
for o,w in ws:
    a=(x+w/2)/rr_; x+=w+gap; o.location=(rr_*math.sin(a),-rr_*math.cos(a),.165); o.rotation_euler=(math.radians(86.5),0,a); hang(o)
# the glass: a real shell that bends light, and lets the fire through
GL=bpy.data.materials.new('glass'); GL.use_nodes=True; n=GL.node_tree; n.nodes.clear(); ou=n.nodes.new('ShaderNodeOutputMaterial'); tr=n.nodes.new('ShaderNodeBsdfTransparent'); gs=n.nodes.new('ShaderNodeBsdfGlass'); gs.inputs['Roughness'].default_value=0; gs.inputs['IOR'].default_value=1.47; gs.inputs['Color'].default_value=(.985,.993,1,1); lp=n.nodes.new('ShaderNodeLightPath'); mx=n.nodes.new('ShaderNodeMixShader'); mxm=n.nodes.new('ShaderNodeMath'); mxm.operation='MAXIMUM'; n.links.new(lp.outputs['Is Shadow Ray'],mxm.inputs[0]); n.links.new(lp.outputs['Is Diffuse Ray'],mxm.inputs[1]); n.links.new(mxm.outputs[0],mx.inputs[0]); n.links.new(gs.outputs[0],mx.inputs[1]); n.links.new(tr.outputs[0],mx.inputs[2]); n.links.new(mx.outputs[0],ou.inputs[0])
for rr,fl_n in((R0,False),(R0-.012,True)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=rr,location=(0,0,GZ),segments=192,ring_count=96); o=bpy.context.object; o.data.materials.append(GL); bpy.ops.object.shade_smooth()
    if fl_n: o.data.flip_normals()
    hang(o)
# snow floor inside, drifting up at the back
FZ=-.27; v=[];f=[]; NR,NA=36,96
def fh(x,y): return FZ+.05*noise.noise(Vector((x*3.1,y*3.1,4.)))+.16*max(0,y)**1.3+.045*math.exp(-((x+.30)**2+(y+.2)**2)/.02)+.04*math.exp(-((x-.33)**2+(y+.14)**2)/.02)
for j in range(NR+1):
    for i in range(NA):
        r=j/NR; a=2*math.pi*i/NA; rm=.525
        for _ in range(4): z=fh(rm*math.cos(a),rm*math.sin(a)); rm=math.sqrt(max(.01,(R0-.0125)**2-z*z))
        x,y=r*rm*math.cos(a),r*rm*math.sin(a); v.append((x,y,GZ+fh(x,y)))
f=[(j*NA+i,(j+1)*NA+i,(j+1)*NA+(i+1)%NA,j*NA+(i+1)%NA) for j in range(NR) for i in range(NA)]; hang(mesh('floor',v,f,SNOW))
hang(lathe0([(math.sqrt(.588**2-(.415+.01*i-GZ)**2),.415+.01*i) for i in range(9)],SNOW))
# KC: big soft letters standing in the snow, with snow on their shoulders
KCM=mat('kc',(.50,.028,.018),.30,emit=.35,ecol=(1,.07,.02)); ke=next(q for q in KCM.node_tree.nodes if q.type=='BSDF_PRINCIPLED').inputs['Emission Strength']
for ch,x,tilt,s in(('K',-.205,-3,1),('C',.205,3,1)): o=glyph(ch,.70,.040,.030,KCM,.002); o.location=(x,-.10,GZ-.265); o.rotation_euler=(math.radians(90),math.radians(tilt),0); hang(o)
RS=random.Random(3); dg=None; bpy.context.view_layer.update(); caps=[]
from mathutils.bvhtree import BVHTree
dg=bpy.context.evaluated_depsgraph_get()
for o in [q for q in bpy.data.objects if q.type=='FONT' and q.data.body in('K','C') and q.data.size>.5]:
    me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); bt=BVHTree.FromPolygons([w.co for w in me.vertices],[q.vertices[:] for q in me.polygons]); xs=[w.co.x for w in me.vertices]; x=min(xs)+.03
    while x<max(xs)-.02:
        h=bt.ray_cast(Vector((x,-.10,GZ+.6)),Vector((0,0,-1)))
        if h[0] and h[0].z>GZ+.04: caps.append((h[0]+Vector((0,RS.uniform(-.012,.012),.002+.006*RS.random())),RS.uniform(.026,.040),.62))
        x+=.022
def lump2(name,pts,m,res):
    me=bpy.data.metaballs.new(name); me.resolution=res; me.render_resolution=res; me.threshold=.35
    for p,q,fl in pts: e=me.elements.new(type='ELLIPSOID'); e.co=p; e.radius=q*1.9; e.size_x=1;e.size_y=1;e.size_z=fl
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); me.materials.append(m); return o
hang(lump2('capsnow',caps,SNOW,.009))
hang(lump2('footsnow',[(Vector((x,-.13+RS.uniform(-.03,.02),GZ+fh(x,-.13)+.004)),RS.uniform(.032,.06),.55) for x in [-.40+i*.05 for i in range(17)]],SNOW,.012))
# the game's own pines, tiny, behind the letters
Pn=[o for o in imp('pines_tripo.glb') if o.type=='MESH']; Kp={o.name:o for o in Pn}; [setattr(o,'hide_render',True) for o in Pn]; pn=[q for q in Kp if 'pine' in q and '7' not in q]
for i,(x,y,h,rz) in enumerate(((-.30,.20,.50,1.),(.02,.32,.60,2.2),(.31,.19,.44,4.),(-.47,.02,.24,3.),(.46,-.03,.21,5.))):
    o=Kp[pn[i%len(pn)]].copy(); o.hide_render=False; o.parent=None; sc.collection.objects.link(o); zs_=[(o.matrix_world@Vector(c)).z for c in o.bound_box]; s=h/max(.01,o.dimensions.z)
    o.matrix_world=Matrix.Translation((x,y,GZ+fh(x,y)-.02))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(s,4); hang(o)
# the light in its base: her tap wakes it
gl_=[L('POINT',(0,-.42,GZ-.10),1,(1,.60,.28),.06,name='g1'),L('POINT',(0,.36,GZ+.30),1,(1,.55,.24),.08,name='g2'),L('POINT',(0,-.10,GZ+.50),1,(1,.72,.45),.05,name='g3')]
for l in gl_: hang(l); l.visible_camera=False; l.visible_glossy=False; l.visible_transmission=False
def wake(t): return 0 if t<boop else (.7 if t<boop+.06 else .25 if t<boop+.13 else .45+.55*ez(t,boop+.13,1.1))
def glow(t):
    k=wake(t)*(1+.7*ez(t,boop2,.5)); gl_[0].data.energy=.04+1.05*k; gl_[1].data.energy=.04+2.6*k; gl_[2].data.energy=.02+1.0*k; ke.default_value=.01+.07*k; ge.default_value=.02+.34*ez(t,1.55,.6)
EXTRA.append(glow)
kp_=next(q for q in KCM.node_tree.nodes if q.type=='BSDF_PRINCIPLED'); kp_.inputs['Coat Weight'].default_value=.7; kp_.inputs['Coat Roughness'].default_value=.12
# snow: at rest, thrown up by the tap, then drifting down for the rest of the shot
FLK=mat('gflake',(.97,.98,1),.7,emit=.55,ecol=(1,.90,.78)); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=.0062); bq=bpy.context.object; bq.data.materials.append(FLK); bpy.ops.object.shade_smooth()
rf=random.Random(9); GF=[(math.sqrt(rf.random())*.98,rf.uniform(0,6.283),rf.random()**.75,rf.uniform(.06,.15),rf.uniform(0,6.3),rf.uniform(.6,1.3)) for _ in range(1000)]
gm=bpy.data.meshes.new('gf'); gm.from_pydata([(0,0,0)]*len(GF),[],[]); go=bpy.data.objects.new('gf',gm); sc.collection.objects.link(go); go.instance_type='VERTS'; bq.parent=go; hang(go)
def swirl(t):
    P_=[]; LS_=globals().get('LS')
    if LS_ is not None: t=122/30
    T=t-boop
    for n_,(r,a,h,vf,ph,om) in enumerate(GF):
        if n_>=650 and t<boop2: P_+=[0,0,GZ-.45]; continue      # the second tap finds more snow
        if T<=0: P_+=[0,0,GZ-.45]; continue
        up=1-math.exp(-T*5.5*om); an=a+om*5.2*(1-math.exp(-T/1.5))+.10*T; hh=-.27+up*h*.80-vf*max(0,T-.45)+.018*math.sin(T*1.7+ph); 
        T2=t-boop2
        if T2>0: an+=om*7.5*(1-math.exp(-T2/1.3)); hh=max(hh,-.27+(1-math.exp(-T2*4.5*om))*h*.86-vf*.5*max(0,T2-1.2)+.02*math.sin(T2*2.3+ph))
        if LS_ is not None: an+=.16*om*(math.sin(math.tau/3*LS_+ph)-math.sin(ph)); hh+=.035*(math.sin(math.tau/3*LS_+ph*2)-math.sin(ph*2))      # the waiting loop: the snow hangs and drifts
        hh=min(hh,.53); rm=math.sqrt(max(0,(R0-.03)**2-hh*hh)); x=r*rm*math.cos(an)+.012*math.sin(T*1.3+ph); y=r*rm*math.sin(an)
        k=math.hypot(x,y); 
        if k>rm: x*=rm/k; y*=rm/k
        if abs(x)<.43 and -.175<y<-.02 and hh<.28 and hh>-.27: y=-.18-.05*abs(math.sin(ph))      # around the letters, never through them
        if hh<fh(x,y): x=y=0; hh=-.45
        P_+=[x,y,GZ+hh]
    gm.vertices.foreach_set('co',P_); gm.update()
EXTRA.append(swirl)
def wob(t):
    a=0
    for s,k in((boop,1.45),):
        T=t-s
        if T>0: a+=k*math.radians(2.6)*math.exp(-T*4.2)*math.sin(T*17)
    globe.rotation_euler=(a*.35,-a,0); globe.location=(0,0,.66*abs(math.sin(a)))
EXTRA.append(wob)
# ===== Biscuit on two old books
FX=212; fw=Vector((math.cos(math.radians(FX)),math.sin(math.radians(FX)),0)); BH=.30
def book(x,y,z,w,d,h,rz,col,page=(.86,.76,.58)):
    e_=bpy.data.objects.new('book',None); sc.collection.objects.link(e_); C_=mat('cover',col,.55,bump=(60,.25,.004)); Pg=mat('pages',page,.9); n=Pg.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); c=n.nodes.new('ShaderNodeTexCoord'); w_=n.nodes.new('ShaderNodeTexWave'); w_.bands_direction='Z'; w_.inputs['Scale'].default_value=26; w_.inputs['Distortion'].default_value=1.5; b=n.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.5; b.inputs['Distance'].default_value=.004; n.links.new(c.outputs['Object'],w_.inputs[0]); n.links.new(w_.outputs[0],b.inputs['Height']); n.links.new(b.outputs[0],p.inputs['Normal'])
    for loc,size,m,bv in(((0,0,.011),(w,d,.022),C_,.008),((0,0,h-.011),(w,d,.022),C_,.008),((-.012,0,h/2),(w-.05,d-.05,h-.044),Pg,.006)): o=box(loc,size,m,bv); o.parent=e_
    bpy.ops.mesh.primitive_cylinder_add(radius=h/2,depth=w,location=(0,-d/2+.012,h/2),rotation=(0,math.radians(90),0),vertices=40); o=bpy.context.object; o.scale=(1,.36,1); o.data.materials.append(C_); q=o.modifiers.new('b','BEVEL'); q.width=.008; q.segments=3; bpy.ops.object.shade_smooth(); o.parent=e_
    for k in(-.36,-.30,.30,.36):
        bpy.ops.mesh.primitive_cylinder_add(radius=h/2+.003,depth=.013,location=(w*k,-d/2+.012,h/2),rotation=(0,math.radians(90),0),vertices=40); o=bpy.context.object; o.scale=(1,.36,1); o.data.materials.append(BR); bpy.ops.object.shade_smooth(); o.parent=e_
    e_.location=(x,y,z); e_.rotation_euler=(0,0,math.radians(rz)); return e_
cp=-fw*1.33
bx=cp+fw*.03
book(bx.x,bx.y,0,1.22,.98,.16,6,(.40,.23,.075)); book(bx.x+.01,bx.y+.01,.16,1.12,.90,.14,-5,(.045,.085,.155))
croot.scale=(CATS,)*3; croot.rotation_euler=(0,0,math.radians(FX)); croot.location=(cp.x,cp.y,BH-.002); EXTRA.append(cat_)
# ===== table, runner, room
TB=PL.copy(); TB.name='table'; p=next(q for q in TB.node_tree.nodes if q.type=='BSDF_PRINCIPLED'); p.inputs['Roughness'].default_value=.42; p.inputs['Coat Weight'].default_value=.45; p.inputs['Coat Roughness'].default_value=.22
for i in range(9):
    o=box((0,-2.4+i*.62,-.06),(9,.612,.12),TB,.016); o.data.transform(Matrix.Translation((i*3.7,0,0))); o.location.x-=i*3.7
RUN=knit('runner',(.80,.70,.53),26); RN=knit('runner2',(.50,.055,.035),26); NX,NY=150,90; v=[];f=[]; x0,x1,y0,y1=-1.75,2.45,-.98,1.0
def rh(x,y): return .030+.020*noise.noise(Vector((x*1.6,y*2.2,1)))+.050*max(0,noise.noise(Vector((x*.9+4,y*.7,7))))*min(1,max(0,abs(x)-.9)*2)
for j in range(NY+1):
    for i in range(NX+1): x=x0+(x1-x0)*i/NX; y=y0+(y1-y0)*j/NY; v.append((x+.02*noise.noise(Vector((y*2,x,3))),y+.03*noise.noise(Vector((x*1.3,y,9))),rh(x,y)*min(1,.35+min(i,NX-i,j,NY-j)*.25)))
f=[(j*(NX+1)+i,j*(NX+1)+i+1,(j+1)*(NX+1)+i+1,(j+1)*(NX+1)+i) for j in range(NY) for i in range(NX)]; o=mesh('runner',v,f,RUN); o.data.materials.append(RN); u=o.data.uv_layers.new(name='UVMap')
for q in o.data.polygons:
    q.material_index=1 if (q.index//NX) in(5,6,7,10,11,NY-6,NY-7,NY-8,NY-11,NY-12) else 0
    for l_,vi in zip(q.loop_indices,q.vertices): u.data[l_].uv=(v[vi][1],v[vi][0])
globe_z=.045
for o in(globe,): pass
_w=wob
def wob2(t): _w(t); globe.location.z+=globe_z
EXTRA[EXTRA.index(wob)]=wob2
# back wall: logs round a real window, with the woods outside it
WL=mat('wall',(.20,.095,.045),.8); n=WL.node_tree; p=next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED'); c=n.nodes.new('ShaderNodeTexCoord'); mp=n.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(5,5,.7); tx=n.nodes.new('ShaderNodeTexNoise'); tx.inputs['Scale'].default_value=2.6; tx.inputs['Detail'].default_value=6; tx.inputs['Distortion'].default_value=.8; cr=n.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position=.35; cr.color_ramp.elements[0].color=(.045,.019,.009,1); cr.color_ramp.elements[1].position=.68; cr.color_ramp.elements[1].color=(.135,.064,.029,1); b=n.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.6; b.inputs['Distance'].default_value=.02
for q,w_ in((c.outputs['Object'],mp.inputs[0]),(mp.outputs[0],tx.inputs['Vector']),(tx.outputs[0],cr.inputs[0]),(cr.outputs[0],p.inputs['Base Color']),(tx.outputs[0],b.inputs['Height']),(b.outputs[0],p.inputs['Normal'])): n.links.new(q,w_)
CK=mat('chink',(.17,.12,.08),.95); WX0,WX1=-2.12,-.38
def wlog(xa,xb,z):
    bpy.ops.mesh.primitive_cylinder_add(radius=.24,depth=xb-xa,location=((xa+xb)/2,4.12,z),rotation=(0,math.radians(90),0),vertices=48); o=bpy.context.object; o.data.materials.append(WL); bpy.ops.object.shade_smooth()
for i in range(10):
    z=-.5+i*.44
    for xa,xb in((-7,WX0),(WX1,7)) if .75<z<2.75 else ((-7,7),): wlog(xa,xb,z)
for xa,xb in((-7,WX0),(WX1,7)): box(((xa+xb)/2,4.18,1.6),(xb-xa,.16,5),CK,.01)
box((-1.25,4.18,.2),(1.8,.16,1.1),CK,.01); box((-1.25,4.18,3.4),(1.8,.16,1.2),CK,.01)
for a in((-1.25,3.86,2.72,2.05,.2,.16),(-1.25,3.80,.78,2.2,.34,.12),(-2.2,3.86,1.75,.16,.2,2.0),(-.30,3.86,1.75,.16,.2,2.0),(-1.25,3.98,1.75,.055,.07,1.9),(-1.25,3.98,1.75,1.8,.07,.055)): box(a[:3],a[3:],PL,.025)
sp_=[(Vector((-2.05+i*.1,3.90,.90+.05*RS.random())),RS.uniform(.07,.12),.7) for i in range(17)]
for cx in(-2.08,-1.21): sp_+=[(Vector((cx+.02+a*.055,3.98,1.80+.02*a*0+max(0,.10-.035*a))),.055,.8) for a in range(5)]
lump2('sill',sp_,SNOW,.03)
SKY=bpy.data.materials.new('sky'); SKY.use_nodes=True; n=SKY.node_tree; n.nodes.clear(); ou=n.nodes.new('ShaderNodeOutputMaterial'); em_=n.nodes.new('ShaderNodeEmission'); c=n.nodes.new('ShaderNodeTexCoord'); sx=n.nodes.new('ShaderNodeSeparateXYZ'); cr=n.nodes.new('ShaderNodeValToRGB'); n.links.new(c.outputs['Generated'],sx.inputs[0]); n.links.new(sx.outputs[2],cr.inputs[0]); n.links.new(cr.outputs[0],em_.inputs[0]); n.links.new(em_.outputs[0],ou.inputs[0]); em_.inputs[1].default_value=.9
E0_=cr.color_ramp.elements; E0_[0].position=.10; E0_[0].color=(.030,.075,.19,1); E0_[1].position=.80; E0_[1].color=(.005,.013,.055,1)
box((-3,17,5),(40,.05,14),SKY,.001)
MO=mat('moon',(1,1,1),1,emit=9,ecol=(1,.93,.78)); bpy.ops.mesh.primitive_uv_sphere_add(radius=.36,location=(-3.15,16,4.05),segments=40,ring_count=20); bpy.context.object.data.materials.append(MO); bpy.ops.object.shade_smooth()
v=[(-14+i*.7,4.6+j*.6,.28+.045*j*j*.35+.14*noise.noise(Vector((i*.35,j*.3,2)))) for j in range(20) for i in range(41)]; mesh('yard',v,[(j*41+i,j*41+i+1,(j+1)*41+i+1,(j+1)*41+i) for j in range(19) for i in range(40)],SNOW)
rt=random.Random(12)
for i,(x,y,h) in enumerate(((-3.5,7.2,2.9),(-1.1,8.2,2.5),(-.2,6.8,2.2),(-4.6,9.5,3.6),(-2.4,10.5,2.6),(.6,9.,3.3),(-3.2,12,3.),(-1.6,13,3.2),(-5.6,12,3.7),(.2,12.5,3.))):
    o=Kp[pn[i%len(pn)]].copy(); o.hide_render=False; o.parent=None; sc.collection.objects.link(o); s_=h/max(.01,o.dimensions.z); o.matrix_world=Matrix.Translation((x,y,.3+.016*(y-4.6)**2*.6))@Matrix.Rotation(rt.uniform(0,6),4,'Z')@Matrix.Scale(s_,4)
L('AREA',(-4.5,6.5,7),70,(.45,.64,1),2.5,(math.radians(14),math.radians(-18),0),'moonlight')
for z in(1.05,2.15): box((2.3,3.75,z),(3.0,.5,.07),PL,.015)
rb=random.Random(6); 
for z in(1.085,2.185):
    x=.95
    while x<3.6:
        w=rb.uniform(.08,.17); h=rb.uniform(.5,.78); col=rb.choice(((.26,.075,.045),(.07,.13,.17),(.42,.25,.08),(.08,.11,.20),(.50,.38,.23),(.20,.10,.06),(.13,.20,.23)))
        if rb.random()<.12: x+=.22; continue
        box((x+w/2,3.72,z+h/2),(w*.94,.34,h),mat('b',col,.62,bump=(30,.3,.006)),.014,(0,rb.uniform(-.03,.05),0)); [box((x+w/2,3.55,z+h*k_),(w*.95,.012,.012),BR,.002) for k_ in rb.choice(((.14,.18,.84),(.82,.88),(.12,.5,.88)))]; x+=w
BU=mat('bulb',(1,.6,.25),.3,emit=14,ecol=(1,.42,.10))
BLB=[]; n=BU.node_tree; oi_=n.nodes.new('ShaderNodeObjectInfo'); ml_=n.nodes.new('ShaderNodeMath'); ml_.operation='MULTIPLY'; ml_.inputs[1].default_value=14; n.links.new(oi_.outputs['Alpha'],ml_.inputs[0]); n.links.new(ml_.outputs[0],next(q for q in n.nodes if q.type=='BSDF_PRINCIPLED').inputs['Emission Strength'])
def bulbs(t):
    for o in BLB:
        a=boop+.22+.055*abs(o.location.x-.7)/.336; k=0 if t<a else (.8 if t<a+.05 else .35 if t<a+.10 else .55+.45*ez(t,a+.10,.35)); o.color=(1,1,1,.012+k*(1+.03*math.sin(t*5+o.location.x*9)))
EXTRA.append(bulbs)
for i in range(23):
    q=i/22; x=-3.4+7.4*q; z=1.93-.22*abs(math.sin(q*math.pi*3.)); bpy.ops.mesh.primitive_uv_sphere_add(radius=.042,location=(x,3.45,z),segments=14,ring_count=10); o=bpy.context.object; BLB.append(o); o.data.materials.append(BU); bpy.ops.object.shade_smooth()
cu=bpy.data.curves.new('wire','CURVE'); cu.dimensions='3D'; cu.bevel_depth=.011; s_=cu.splines.new('POLY'); s_.points.add(132)
for i in range(133): q=i/132; s_.points[i].co=(-3.4+7.4*q,3.45,1.98-.22*abs(math.sin(q*math.pi*3.)),1)
o=bpy.data.objects.new('wire',cu); sc.collection.objects.link(o); cu.materials.append(mat('wire',(.03,.02,.015),.8))
nf=mat('nf',(1,1,1),1,emit=1.6,ecol=(.7,.82,1)); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.016); nb=bpy.context.object; nb.data.materials.append(nf); NF=[(rf.uniform(-2.3,-.2),rf.uniform(0,1.85),rf.uniform(.18,.4),rf.uniform(0,6)) for _ in range(70)]; nm_=bpy.data.meshes.new('nf'); nm_.from_pydata([(0,0,0)]*70,[],[]); no=bpy.data.objects.new('nf',nm_); sc.collection.objects.link(no); no.instance_type='VERTS'; nb.parent=no
def nsnow(t): nm_.vertices.foreach_set('co',[c for x,z,s,a in NF for c in(x+.05*math.sin(t+a),4.5+a*.25,.72+(z-t*s)%2.1)]); nm_.update()
EXTRA.append(nsnow)
# firelight from the left, moon from the window, a soft lift on her face
fire=L('AREA',(-3.6,-1.9,1.5),165,(1,.55,.25),1.5,(math.radians(80),0,math.radians(-62)),'fire'); key=L('AREA',(1.9,-4.4,3.0),105,(1,.84,.70),2.4,(math.radians(52),0,math.radians(12)),'key'); rim=L('AREA',(-.9,3.3,2.7),95,(.46,.66,1),1.5,(math.radians(-58),0,math.radians(8)),'rim'); hair=L('AREA',(3.6,2.2,2.6),80,(1,.74,.48),1.2,(math.radians(-60),0,math.radians(-52)),'hair')
for l in(fire,key,rim,hair): l.visible_camera=False; l.visible_glossy=l is rim; l.visible_transmission=False
def fl2(t): return 1+.07*math.sin(t*7.3)+.05*math.sin(t*12.7+1)+.04*math.sin(t*21.1+2)
EXTRA.append(lambda t:setattr(fire.data,'energy',165*fl2(t)))
EXTRA.append(lambda t:(setattr(key.data,'energy',62+58*ez(t,boop,1.4)),setattr(hair.data,'energy',48+32*ez(t,boop+.2,1.4))))
# a plate with a biscuit, of course
CE=mat('plate',(.86,.80,.70),.3); DO=mat('dough',(.50,.25,.085),.9,.1,(30,1.,.02)); CHO=mat('choc',(.055,.02,.010),.4); px,py=1.28,-.60
o=lathe0(soft([(0,.02),(.20,.02),(.235,.028),(.315,.062),(.318,.072),(.30,.070),(.225,.040),(0,.036)],.01),CE); o.location=(px,py,.045)
def cookie(x,y,z,r,rx,ry,sd):
    rq=random.Random(sd); v=[];n=64
    pr=[(0,0),(.86,0),(.97,.05),(1,.12),(.95,.20),(.80,.25),(.5,.275),(.2,.285),(0,.285)]; pr=soft(pr,.05,3)
    for a,b in pr:
        for k in range(n): t=2*math.pi*k/n; q=1+.045*noise.noise(Vector((math.cos(t)*1.6+sd,math.sin(t)*1.6,0))); v.append((a*r*q*math.cos(t),a*r*q*math.sin(t),b*r+(.012*noise.noise(Vector((a*math.cos(t)*4,a*math.sin(t)*4,sd))) if b>.1 else 0)))
    o=mesh('cookie',v,[(i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k) for i in range(len(pr)-1) for k in range(n)],DO); o.location=(x,y,z); o.rotation_euler=(rx,ry,0)
    for k in range(9):
        a=k*2.4; q=.24*math.sqrt(k)*.98*r+.02; bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=.017,location=(q*math.cos(a),q*math.sin(a),.285*r-.004)); c=bpy.context.object; c.scale=(rq.uniform(.8,1.2),rq.uniform(.7,1.),.6); c.rotation_euler=(0,0,rq.uniform(0,3)); c.data.materials.append(CHO); bpy.ops.object.shade_smooth(); c.parent=o
cookie(px-.05,py+.02,.083,.165,0,0,1); cookie(px+.09,py-.03,.118,.155,math.radians(-9),math.radians(17),2)
MUG=(-1.0,.05,.05)
exec(open(HERE+'/h_props.py').read())