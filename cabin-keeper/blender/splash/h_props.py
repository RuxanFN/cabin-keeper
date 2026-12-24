# the game's own lantern, lit, behind her
it=imp('tripo_items.glb'); [setattr(o,'hide_render',True) for o in it]; q_=[o for o in it if 'antern' in o.name and o.type=='MESH']
bb=[o.matrix_world@Vector(c) for o in q_ for c in o.bound_box]; lo=min(b.z for b in bb); hi=max(b.z for b in bb); cx=(min(b.x for b in bb)+max(b.x for b in bb))/2; cy=(min(b.y for b in bb)+max(b.y for b in bb))/2; lx,ly=2.38,1.15; T_=Matrix.Translation((lx,ly,0))@Matrix.Rotation(.5,4,'Z')@Matrix.Scale(1.0/(hi-lo),4)@Matrix.Translation((-cx,-cy,-lo))
for o in q_:
    for sl in o.material_slots:
        print('LANT',o.name,sl.material.name)
for o in q_:
    mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=T_@mw; o.hide_render=False
    if 'Flame' in o.name or 'Globe' in o.name: o.data.materials.clear(); o.data.materials.append(mat('lampglow',(1,.6,.2),.5,emit=3.6 if 'Globe' in o.name else 16,ecol=(1,.42,.09)))
bpy.ops.mesh.primitive_uv_sphere_add(radius=.05,location=(lx,ly,.43)); o=bpy.context.object; o.scale=(.75,.75,1.7); o.data.materials.append(mat('lflame',(1,.6,.2),.5,emit=60,ecol=(1,.50,.14))); bpy.ops.object.shade_smooth()
ll=L('POINT',(lx,ly-.02,.46),22,(1,.52,.20),.07,name='lantern'); EXTRA.append(lambda t:setattr(ll.data,'energy',22*(1+.06*math.sin(t*8.1+2)+.04*math.sin(t*17))))
# a ball of wool from the scarf, with its loose end across the runner
YR=mat('yarn',(.55,.055,.035),.9,bump=(90,.8,.006)); yr=random.Random(4); yb=Vector((-.98,-.88,.235)); R_=.185
def wind(pts,r,m):
    cu=bpy.data.curves.new('yarn','CURVE'); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=3; s_=cu.splines.new('POLY'); s_.points.add(len(pts)-1)
    for i,p in enumerate(pts): s_.points[i].co=(*p,1)
    cu.materials.append(m); o=bpy.data.objects.new('yarn',cu); sc.collection.objects.link(o)
for k in range(9):
    ax=Vector((yr.gauss(0,1),yr.gauss(0,1),yr.gauss(0,1))).normalized(); u=ax.orthogonal().normalized(); w=ax.cross(u); P=[]
    for i in range(12*48):
        a=i/48*math.tau; off=(i/(12*48)-.5)*1.15; r=R_+.004*k; P.append(yb+ax*(r*math.sin(off))+(u*math.cos(a)+w*math.sin(a))*(r*math.cos(off)))
    wind(P,.0095,YR)
wind([Vector((-.92+.62*q+.05*math.sin(q*11),-1.02+.10*math.sin(q*7.5)*(1-.3*q),.054+.003*math.sin(q*20))) for q in [i/70 for i in range(71)]],.0095,YR)
# warm dust in the firelight
DU=mat('dust',(1,.8,.5),1,emit=1.0,ecol=(1,.62,.28)); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=.0030); db=bpy.context.object; db.data.materials.append(DU); D_=[(yr.uniform(-2.6,2.6),yr.uniform(-1.6,2.6),yr.uniform(.2,2.),yr.uniform(0,6),yr.uniform(.4,1)) for _ in range(26)]; dm=bpy.data.meshes.new('dust'); dm.from_pydata([(0,0,0)]*26,[],[]); do_=bpy.data.objects.new('dust',dm); sc.collection.objects.link(do_); do_.instance_type='VERTS'; db.parent=do_
def dust_(t): dm.vertices.foreach_set('co',[c for x,y,z,a,s in D_ for c in(x+.09*math.sin(t*.5*s+a),y,z+.05*math.sin(t*.7*s+a*2)+.03*t*s)]); dm.update()
EXTRA.append(dust_)
