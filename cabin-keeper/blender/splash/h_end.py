for o in [q for q in bpy.data.objects if q.type=='MESH' and any(m and m.name in('mug','cocoa','marsh') for m in q.data.materials)]:
    o.matrix_world=Matrix.Translation(MUG)@Matrix.Rotation(math.radians(196),4,'Z')@Matrix.Scale(1.9,4)@Matrix.Translation(-Vector(MUG))@(Matrix.LocRotScale(o.location,o.rotation_euler,o.scale))
_st=steam_
def st2(t):
    _st(t+53)
    for o in stm: o.location=Vector(MUG)+(o.location-Vector(MUG))*1.9; o.scale=Vector((o.scale.x*3.1,o.scale.y*3.1,o.scale.z*2.9))
EXTRA[EXTRA.index(steam_)]=st2
n=ST.node_tree; mu_=next(q for q in n.nodes if q.type=='MATH'); vol=next(q for q in n.nodes if q.type in('PRINCIPLED_VOLUME','VOLUME_PRINCIPLED')); tc_=n.nodes.new('ShaderNodeTexCoord'); le=n.nodes.new('ShaderNodeVectorMath'); le.operation='LENGTH'; mr=n.nodes.new('ShaderNodeMapRange'); mr.interpolation_type='SMOOTHSTEP'; mr.inputs['From Min'].default_value=0; mr.inputs['From Max'].default_value=.8; mr.inputs['To Min'].default_value=1; mr.inputs['To Max'].default_value=0; ml=n.nodes.new('ShaderNodeMath'); ml.operation='MULTIPLY'; n.links.new(tc_.outputs['Object'],le.inputs[0]); n.links.new(le.outputs['Value'],mr.inputs[0]); n.links.new(mr.outputs[0],ml.inputs[0]); n.links.new(mu_.outputs[0],ml.inputs[1]); n.links.new(ml.outputs[0],vol.inputs['Density']); mu_.inputs[1].default_value=4.6
wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; next(q for q in wd.node_tree.nodes if q.type=='BACKGROUND').inputs[0].default_value=(.016,.010,.010,1)
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; cam.lens=60; cam.clip_start=.004
def aim(p,t): co.location=p; co.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler()
cam.dof.use_dof=True; cam.dof.aperture_fstop=.85
sc.render.engine='CYCLES'; sc.cycles.samples=SPP; sc.cycles.use_denoising=True; sc.cycles.transparent_max_bounces=24; sc.cycles.max_bounces=16; sc.cycles.transmission_bounces=14; sc.cycles.glossy_bounces=6; sc.cycles.sample_clamp_indirect=4; sc.cycles.caustics_reflective=False; sc.cycles.caustics_refractive=False; sc.render.resolution_x=W; sc.render.resolution_y=H; sc.render.resolution_percentage=100
pf=bpy.context.preferences.addons['cycles'].preferences
for t in('OPTIX','CUDA'):
    try: pf.compute_device_type=t; pf.get_devices(); [setattr(d,'use',d.type==t) for d in pf.devices]; sc.cycles.device='GPU'; sc.cycles.denoiser='OPTIX' if t=='OPTIX' else sc.cycles.denoiser; print('GPU',t); break
    except Exception as e: print(e)
sc.view_settings.view_transform='AgX'
try: sc.view_settings.look='AgX - Medium High Contrast'
except Exception as e: print(e)
sc.view_settings.exposure=.2
# the cool light behind her glared in her far eye: it skips her skin and eyes, not her coat of fur or the globe
nr=bpy.data.collections.new('norim')
for o_ in [q for q in bpy.data.objects if q.type=='MESH' and q in [c_ if not isinstance(c_,(tuple,list)) else c_[0] for c_ in cats]]: nr.objects.link(o_)
for q in nr.collection_objects: q.light_linking.link_state='EXCLUDE'
rim.light_linking.receiver_collection=nr; print('norim',len(nr.objects))
CLIP=os.environ.get('CLIP','')
def at(t):
    ct=t
    if CLIP=='l1': ct=(NS+int(round(t*30))%90)/30; t=t-3
    if CLIP=='l2': ct=(NS+90+int(round(t*30))%90)/30; globals()['LS']=t; t=t+122/30
    for g in EXTRA: g(ct if g in(cat_,fur_,neck_) else t)
    if CLIP=='l2': t=122/30
    q=ez(t,0,4.6); d=min(1,max(0,(t-DIVE)/2.0)); d=d*d*(1.9-.9*d); k=min(1,d*1.6); k=k*k*(3-2*k)
    p0,g0=Vector((.05+.14*q,-6.35+.45*q,1.62-.06*q)),Vector((.36,0,.76)); p1,g1=Vector((.0,-.10,GZ+.365)),Vector((.02,.9,GZ+.32)); p=p0.lerp(p1,d); g=g0.lerp(g1,k)
    aim(p,g); cam.lens=60-26*k; fd=6.0-.45*q; cam.dof.focus_distance=max(.22,fd*(1-d)); cam.dof.aperture_fstop=.85+5*d**6
if FR!='still':
    a,b=map(int,FR.rsplit('-',1)); sc.render.image_settings.file_format='PNG'; sc.render.use_persistent_data=True
    for f in range(a,b,int(A[5]) if len(A)>5 else 1): at(f/30); sc.render.filepath=OUT+('_lead/f%04d.png'%(f+100) if f<0 else '/f%04d.png'%f); bpy.ops.render.render(write_still=True)
else:
    at(float(A[5]) if len(A)>5 else 4.4)
    if len(A)>6: v_=[float(q) for q in A[6].split(',')]; aim(v_[:3],v_[3:6]); cam.lens=v_[6]; cam.dof.focus_distance=(Vector(v_[:3])-Vector(v_[3:6])).length
    sc.render.filepath=OUT; bpy.ops.render.render(write_still=True)