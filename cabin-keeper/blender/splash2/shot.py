exec(open(HERE + '/snow.py').read()); exec(open(HERE + '/world.py').read())
# ------------------------------------------------------------ the globe rocks on its base after the tap
ax = Vector((-dirn.y, dirn.x, 0)); globe.rotation_mode = 'AXIS_ANGLE'
for f in range(1, CUT + 1):
    t = max(0, (f - 34) / 30); an = math.radians(2.5) * math.sin(2 * math.pi * 2.3 * t) * math.exp(-3.0 * t)
    globe.rotation_axis_angle = (an, *ax); globe.location.z = RUN + abs(math.sin(an)) * .284 * GS; globe.keyframe_insert('rotation_axis_angle', frame=f); globe.keyframe_insert('location', frame=f)
# ------------------------------------------------------------ camera: still, then through the glass, between the letters, to the menu
cd = bpy.data.cameras.new('Splash camera'); cam = bpy.data.objects.new('Splash camera', cd); C['09 Camera'].objects.link(cam); sc.camera = cam; cd.lens = 50; cd.clip_start = .002; cd.clip_end = 200
CAM0, AIM0 = Vector((-.03, -2.32, RUN + .50)), Vector((-.10, 0, RUN + .305)); GO = 87
GATE = Vector((0, KY * GS, RUN + GS * (KZ + 4.2 * CE))); END1 = Vector((0, (KY + .075) * GS, GATE.z - .004)); cam.rotation_mode = 'QUATERNION'
bpy.context.view_layer.update()
lastq = None
for f in range(1, END + 1):
    u = max(0, (f - GO) / (CUT - 1 - GO)); e = .12 * u ** 1.6 + .88 * u ** 2.6
    A = CAM0.lerp(GATE + Vector((0, -.16, .05)), min(1, e / .86)) if e < .86 else (GATE + Vector((0, -.16, .05))).lerp(END1, (e - .86) / .14)
    s_ = u * u * (3 - 2 * u); aim = AIM0.lerp(Vector((0, .115 * GS, RUN + GS * (mini.location.z + 2.6 * MS))), min(1, s_ * 1.4)); fov = 2 * math.atan(.2025 * (1 + 2.7 * e ** 5))
    loc = A
    q = (aim - loc).to_track_quat('-Z', 'Y')
    if lastq and lastq.dot(q) < 0: q.negate()
    lastq = q; cam.location, cam.rotation_quaternion = loc, q; cd.lens = 10.125 / math.tan(fov / 2)
    cam.keyframe_insert('location', frame=f); cam.keyframe_insert('rotation_quaternion', frame=f); cd.keyframe_insert('lens', frame=f)
# the snow that whites the picture out as we pass through: thick, soft, uneven, held just in front of the lens
VE = bpy.data.materials.new('Snow veil'); VE.use_nodes = True; n = VE.node_tree; n.nodes.clear(); nn, L_ = n.nodes.new, n.links.new
o_, mx, tr, em, co, mp, ns, rp, vv, mu = nn('ShaderNodeOutputMaterial'), nn('ShaderNodeMixShader'), nn('ShaderNodeBsdfTransparent'), nn('ShaderNodeEmission'), nn('ShaderNodeTexCoord'), nn('ShaderNodeMapping'), nn('ShaderNodeTexNoise'), nn('ShaderNodeMapRange'), nn('ShaderNodeValue'), nn('ShaderNodeMath')
em.inputs[0].default_value = (.36, .48, .78, 1); em.inputs[1].default_value = .36; ns.inputs['Scale'].default_value = 3.2; ns.inputs['Detail'].default_value = 5; vv.name = vv.label = 'Thickness'; mu.operation = 'ADD'; mu.use_clamp = True
L_(co.outputs['Object'], mp.inputs[0]); L_(mp.outputs[0], ns.inputs['Vector']); L_(ns.outputs[0], rp.inputs[0]); rp.inputs['From Min'].default_value = .3; rp.inputs['From Max'].default_value = .7; rp.inputs['To Min'].default_value = -.5; rp.inputs['To Max'].default_value = 0
L_(rp.outputs[0], mu.inputs[0]); tn = nn('ShaderNodeMixRGB'); tn.inputs[1].default_value = (.27, .38, .66, 1); tn.inputs[2].default_value = (.44, .56, .86, 1); L_(ns.outputs[0], tn.inputs[0]); L_(tn.outputs[0], em.inputs[0]); L_(vv.outputs[0], mu.inputs[1]); L_(mu.outputs[0], mx.inputs[0]); L_(tr.outputs[0], mx.inputs[1]); L_(em.outputs[0], mx.inputs[2]); L_(mx.outputs[0], o_.inputs[0])
ve = mesh('Snow veil', [(-.012, -.007, 0), (.012, -.007, 0), (.012, .007, 0), (-.012, .007, 0)], [(0, 1, 2, 3)], VE, '07 Snow'); ve.parent = cam; ve.location = (0, 0, -.0045); ve.visible_shadow = ve.visible_diffuse = ve.visible_glossy = False
for f, a in ((1, -.1), (114, 0), (117, .35), (119, .95), (120, 1.5), (121, 1.5)): vv.outputs[0].default_value = a; vv.outputs[0].keyframe_insert('default_value', frame=f)
for f, z in ((108, 1.), (END, .6)): mp.inputs['Scale'].default_value = (z * 160, z * 160, 1); mp.inputs['Scale'].keyframe_insert('default_value', frame=f)
show(ve, 108, 200)
# focus: on her and the letters; the room and the night go soft. It opens nothing up in the dive, when all of it is near
cd.dof.use_dof = True; cd.dof.aperture_blades = 0
for f in range(1, END + 1, 4):
    sc.frame_set(f); away = max(.12, ((Vector((0, -.12, RUN + .3)) - cam.location).length)); cd.dof.focus_distance = away; cd.dof.keyframe_insert('focus_distance', frame=f)
for f, n_ in ((1, 4.5), (GO, 4.5), (110, 8), (END, 16)): cd.dof.aperture_fstop = n_; cd.dof.keyframe_insert('aperture_fstop', frame=f)
# snow falling past the window
sf, sg2 = flakes('Night snow', [(R.uniform(-5, 5), 1.7 + 11 * R.random() ** 1.5, R.uniform(-.5, 7)) for _ in range(1500)], [R.uniform(.005, .011) for _ in range(1500)], '07 Snow', FLK); sf.modifiers.new('Flakes', 'NODES').node_group = sg2
for f in (1, CUT): sf.location = (.12 * f / 30, 0, -.55 * f / 30); sf.keyframe_insert('location', frame=f)
for fc in curves(sf): fc.extrapolation = 'LINEAR'; [setattr(q, 'interpolation', 'LINEAR') for q in fc.keyframe_points]
show(sf, 1, CUT)
# ------------------------------------------------------------ light: a warm room, a blue night
def light(n, kind, loc, e, hexcol, size, aim=None):
    d = bpy.data.lights.new(n, kind); d.energy = e; d.color = [(int(hexcol[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
    if kind == 'AREA': d.size = size
    elif kind == 'SUN': d.angle = size
    else: d.shadow_soft_size = size
    o = bpy.data.objects.new(n, d); C['08 Lights'].objects.link(o); o.location = loc
    if aim: o.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return o
inside = [light('Hearth (left of the camera)', 'AREA', (-1.9, -1.9, RUN + .85), 46, 'FFD3A6', .7, (-.2, 0, RUN + .28)), light('Lantern', 'POINT', (.535, .30, RUN + .17), 5, 'FFA648', .03),
    light('Window sky', 'AREA', (-.35, 1.10, RUN + .62), 24, '86A8F0', 1.0, (-.35, 0, RUN + .30)), light('Room fill', 'AREA', (1.6, -2.6, RUN + 1.2), 9, 'FFE3C8', 2.2, (0, 0, RUN + .2)), light('Logo key', 'AREA', (.45, -1.5, RUN + .95), 6, 'FFF2E2', .25, (0, KY, RUN + .32)),
    light('Rim', 'AREA', (-1.25, .85, RUN + .85), 14, 'A9C4FF', .35, (-.55, 0, RUN + .42)), light('Wall glow', 'AREA', (1.15, .55, RUN + 1.05), 5, 'FFB060', .5, (1.0, 1.2, RUN + .5))]
moon = light('Moonlight', 'SUN', (3, 60, 26), 3.2, 'A9C0F2', .02, (0, 0, 1))
mp_ = light('Mini porch light', 'POINT', (0, 0, 0), .06, 'FF9A4A', .006); mp_.parent = mini; mp_.location = (0, -4.3, 2.0)
gm_ = light('Moon in the globe', 'AREA', (.06, .10, RUN + GS * (GC + .21)), 1.1, 'B4CCFF', .10, (.02, .02, RUN + GS * (GC - .1))); inside.append(gm_)
for i, q in enumerate(WICKS): inside.append(light('Candle %d' % (i + 1), 'POINT', q, 1.1, 'FFA648', .012))
for i, o in enumerate(q for q in inside if q.data.type == 'POINT'):      # flames are never quite still
    e = o.data.energy
    for f in range(1, CUT + 1, 2): o.data.energy = e * (1 + .10 * noise.noise(Vector((f * .11, i * 7.3, 0))) + .05 * noise.noise(Vector((f * .37, i * 3.1, 5)))); o.data.keyframe_insert('energy', frame=f)
for o in inside:
    if o.data.type == 'AREA' and o.name != 'Window sky': o.visible_glossy = False      # no lamp shapes in the glass
    o.visible_camera = False
for o in inside + [moon]: show(o, 1, CUT)
w = bpy.data.worlds.get('Night') or bpy.data.worlds.new('Night'); sc.world = w; w.use_nodes = True; bg = next(q for q in w.node_tree.nodes if q.type == 'BACKGROUND'); bg.inputs[0].default_value = (.020, .036, .095, 1); bg.inputs[1].default_value = 1.; bg.inputs[1].keyframe_insert('default_value', frame=1)
wn_, wl = w.node_tree.nodes.new, w.node_tree.links.new
if not any(q.type == 'TEX_VORONOI' for q in w.node_tree.nodes):      # stars, as in the game's sky
    c_, vo, lt, rn, ad = wn_('ShaderNodeTexCoord'), wn_('ShaderNodeTexVoronoi'), wn_('ShaderNodeMapRange'), wn_('ShaderNodeSeparateColor'), wn_('ShaderNodeMixRGB'); vo.inputs['Scale'].default_value = 95
    m2 = wn_('ShaderNodeMath'); m2.operation = 'MULTIPLY'; pw = wn_('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = 5
    wl(c_.outputs['Generated'], vo.inputs['Vector']); wl(vo.outputs['Distance'], lt.inputs[0]); lt.inputs['From Min'].default_value = .02; lt.inputs['From Max'].default_value = .10; lt.inputs['To Min'].default_value = 1; lt.inputs['To Max'].default_value = 0; wl(vo.outputs['Color'], rn.inputs[0]); wl(rn.outputs[0], pw.inputs[0]); wl(lt.outputs[0], m2.inputs[0]); wl(pw.outputs[0], m2.inputs[1])
    wl(m2.outputs[0], ad.inputs[0]); ad.inputs[1].default_value = (.020, .036, .095, 1); ad.inputs[2].default_value = (3.2, 3.6, 4.6, 1); wl(ad.outputs[0], bg.inputs[0])
r = sc.render; r.resolution_x, r.resolution_y, r.resolution_percentage, r.fps = 2560, 1440, 100, 30; sc.frame_start, sc.frame_end = 1, END; r.use_motion_blur = True; r.motion_blur_shutter = .4
r.engine = 'CYCLES'; sc.cycles.samples = 128; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 6; sc.cycles.transparent_max_bounces = 16; sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False; sc.cycles.device = 'GPU'
pf = bpy.context.preferences.addons['cycles'].preferences; pf.compute_device_type = 'OPTIX'; pf.get_devices()
for d in pf.devices: d.use = d.type == 'OPTIX'
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = .35
for m_ in (31, 34, GO): sc.timeline_markers.new({31: 'reach', 34: 'tap', GO: 'dive'}[m_], frame=m_)
# a soft glow round the flames, the bulbs and the moon
ng = bpy.data.node_groups.new('Glow', 'CompositorNodeTree'); ng.interface.new_socket('Image', in_out='OUTPUT', socket_type='NodeSocketColor'); sc.compositing_node_group = ng
rl, gl_, go_ = ng.nodes.new('CompositorNodeRLayers'), ng.nodes.new('CompositorNodeGlare'), ng.nodes.new('NodeGroupOutput'); print('GLARE', [(q.name, q.type, getattr(q, 'default_value', None)) for q in gl_.inputs])
gl_.inputs['Type'].default_value = 'Bloom'; gl_.inputs['Quality'].default_value = 'High'; gl_.inputs['Threshold'].default_value = 1.2; gl_.inputs['Strength'].default_value = .35; gl_.inputs['Size'].default_value = .55
ng.links.new(rl.outputs[0], gl_.inputs[0]); ng.links.new(gl_.outputs[0], go_.inputs[0])
sc.frame_set(1)

sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = HERE + '/frames/f'
