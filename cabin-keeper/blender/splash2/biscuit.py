# ------------------------------------------------------------ Biscuit: the game's model, on the game's rig, with her poses from biscuit_pose.gd
a_ = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M + 'cat_tripo.glb'); new = [o for o in bpy.data.objects if o not in a_]
arm = next(o for o in new if o.type == 'ARMATURE'); coat = next(o for o in new if o.name.startswith('CatTorso')); whisk = next(o for o in new if o.name.startswith('Whiskers'))
cat = empty('Biscuit', '06 Biscuit'); AX = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))      # the game's axes to Blender's
bpy.context.view_layer.update(); wm = whisk.data.copy()
for o in new:
    if o not in (arm, coat, whisk): bpy.data.objects.remove(o)
for o in (arm, coat, whisk): into(o, '06 Biscuit')
arm.name = 'Biscuit rig'; arm.parent = cat; arm.matrix_parent_inverse = Matrix(); arm.matrix_basis = Matrix()
coat.name = 'Biscuit body'; coat.parent = arm; coat.matrix_parent_inverse = Matrix(); coat.matrix_basis = Matrix()
for k in coat.data.shape_keys.key_blocks[1:]: k.value = 0      # 'Level' is her lip with the mouth open; it comes in switched on
P = json.load(open(HERE + '/biscuit_pose.json'))
def m34(a): return AX @ Matrix((a[0:4], a[4:8], a[8:12], (0, 0, 0, 1))) @ AX.inverted()
rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}; NF = len(P['bones'])
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
arm.animation_data_clear(); act = bpy.data.actions.new('Biscuit taps the globe'); arm.animation_data_create().action = act
last = {}
for fr in range(NF):
    for pb in arm.pose.bones:
        d = m34(P['bones'][fr][pb.name]); l, q, s = (rest[pb.name].inverted() @ d @ rest[pb.name]).decompose()
        if pb.name in last and last[pb.name].dot(q) < 0: q.negate()
        last[pb.name] = q; pb.location, pb.rotation_quaternion, pb.scale = l, q, s
        for ch in ('location', 'rotation_quaternion', 'scale'): pb.keyframe_insert(ch, frame=fr + 1)
def keyed(o, name, xyz, val):
    """A shape key on `o` that holds the points `xyz`, worth val[i] at frame i + 1."""
    if not o.data.shape_keys: o.shape_key_add(name='Basis')
    k = o.shape_key_add(name=name, from_mix=False); k.data.foreach_set('co', xyz.astype('f4').ravel()); k.slider_min, k.slider_max = -10, 10
    for i, q in enumerate(val): k.value = q; k.keyframe_insert('value', frame=i + 1)
def points(o): a = np.zeros(len(o.data.vertices) * 3, 'f4'); o.data.vertices.foreach_get('co', a); return a.reshape(-1, 3)
# whiskers ride the head, and each bends by its own spring (P['whisk']: six bends a frame, as biscuit_whiskers.gdshader takes them)
hd = P['bones'][0]['head']; whisk.name = 'Biscuit whiskers'; whisk.parent = arm; whisk.parent_type = 'OBJECT'
whisk.matrix_parent_inverse = Matrix(); whisk.matrix_basis = Matrix(); wt = m34(hd).inverted() @ m34(P['m_Whiskers'][0]); whisk.data.transform(wt)
uv = np.zeros((len(whisk.data.vertices), 2))
for l in whisk.data.loops: uv[l.vertex_index] = whisk.data.uv_layers[0].data[l.index].uv
which, far = np.clip((uv[:, 0] * 6).astype(int), 0, 5), (1 - uv[:, 1]) ** 2; w0 = points(whisk)
for i in range(6):
    for j, way in enumerate(((1, 0, 0), (0, 0, 1), (0, -1, 0))):      # the game's x, y, z in Blender
        keyed(whisk, 'Whisker %d %s' % (i, 'xyz'[j]), w0 + np.outer(far * (which == i), np.array(wt.to_3x3() @ Vector(way))), [q[i * 3 + j] for q in P['whisk']])
g_ = whisk.vertex_groups.new(name='head'); g_.add(range(len(whisk.data.vertices)), 1, 'REPLACE'); md = whisk.modifiers.new('Rig', 'ARMATURE'); md.object = arm
# her blink: the game's own painted lids
bm = coat.data.materials[0]; n = bm.node_tree; nn, L_ = n.nodes.new, n.links.new; p = pbsdf(bm); src = next(q for q in n.nodes if q.type == 'TEX_IMAGE' and any(l.to_node.type == 'MIX' for l in q.outputs[0].links)).outputs[0]      # her colour alone: the vertex colours are the game's fur directions
li = nn('ShaderNodeTexImage'); li.image = bpy.data.images.load(M + 'cat_tripo_cute_orange_tabby_cat_3d_model_basecolor.jpg_lids.png'); li.image.alpha_mode = 'CHANNEL_PACKED'
def math_(op, a, b=None):
    q = nn('ShaderNodeMath'); q.operation = op
    for i, v in enumerate((a, b)):
        if v is None: continue
        if isinstance(v, (int, float)): q.inputs[i].default_value = v
        else: L_(v, q.inputs[i])
    return q.outputs[0]
lv = nn('ShaderNodeValue'); lv.label = lv.name = 'Eyelids (0 open, 1 shut)'; at = nn('ShaderNodeMapRange'); at.inputs['From Min'].default_value = .2; L_(li.outputs[1], at.inputs[0])
on = math_('MULTIPLY', math_('MULTIPLY', math_('GREATER_THAN', li.outputs[1], .02), math_('LESS_THAN', at.outputs[0], lv.outputs[0])), math_('GREATER_THAN', lv.outputs[0], .001))
mx = nn('ShaderNodeMix'); mx.data_type = 'RGBA'; cs = [q for q in mx.inputs if q.type == 'RGBA']; L_(on, mx.inputs[0]); L_(src, cs[0]); L_(li.outputs[0], cs[1]); L_(next(q for q in mx.outputs if q.type == 'RGBA'), p.inputs['Base Color'])
p.inputs['Sheen Weight'].default_value = .25; p.inputs['Sheen Roughness'].default_value = .5; p.inputs['Sheen Tint'].default_value = (1, .72, .45, 1)      # light caught in the ends of her fur
for fr in range(NF): lv.outputs[0].default_value = P['lid'][fr]; lv.outputs[0].keyframe_insert('default_value', frame=fr + 1)
# a shut lid fills the hollow her eye lies in, as biscuit_fur.gdshader does: the vertex colours hold which way and how deep
co = np.zeros((len(coat.data.vertices), 4)); ca = coat.data.color_attributes[0]
for i, d in enumerate(ca.data): co[coat.data.loops[i].vertex_index if ca.domain == 'CORNER' else i] = d.color
nrm = co[:, :3] * 2 - 1; keyed(coat, 'Lids fill', points(coat) + np.stack([nrm[:, 0], -nrm[:, 2], nrm[:, 1]], 1) * ((1 - co[:, 3]) * .03)[:, None], [(lambda q: q * q * (3 - 2 * q))(min(1, max(0, (k - .5) / .5))) for k in P['lid']])
# ------------------------------------------------------------ the books she sits on: two off the inn's own shelf, at an atlas's size
bk = LIB['Decor_books']; parts = [o for o in bk.children if o.type == 'MESH']; covers = sorted((o for o in parts if o.name.startswith('BookCover')), key=lambda o: o.matrix_world.translation.x)
def bbx(o): b = [o.matrix_world @ Vector(c) for c in o.bound_box]; return Vector((min(q.x for q in b), min(q.y for q in b), min(q.z for q in b))), Vector((max(q.x for q in b), max(q.y for q in b), max(q.z for q in b)))
bpy.context.view_layer.update()
def book(cname, at_, yaw, scale):
    c = next(o for o in covers if any(s.name.startswith(cname) for s in o.material_slots)); lo, hi = bbx(c); mid = (lo + hi) / 2; top = empty('Book ' + cname, '06 Biscuit', size=.05)
    for o in parts:
        a, b_ = bbx(o); m_ = (a + b_) / 2
        if (o.name.startswith('Book') and not o.name.startswith('Bookend')) and lo.x - .004 < m_.x < hi.x + .004 and a.z > lo.z - .01 and m_.z < hi.z + .01:
            q = o.copy(); C['06 Biscuit'].objects.link(q); q.parent = top; q.matrix_parent_inverse = Matrix(); q.matrix_basis = T(-mid) @ o.matrix_world
    sz = hi - lo; top.matrix_world = T(at_ + Vector((0, 0, sz.x / 2 * scale))) @ RZ(yaw) @ Matrix.Rotation(math.pi / 2, 4, 'Y') @ S(scale); print('BOOK', cname, [round(q * scale, 3) for q in sz]); return sz.x * scale
YAW = -.42; dirn = Vector((math.cos(YAW), math.sin(YAW), 0)); side = Vector((-math.sin(YAW), math.cos(YAW), 0)); HB = 0
TAPR = GR * .955                                  # where on the ball her paw lands
CAT = Vector((0, 0, RUN)) - dirn * (.29 + GR * GS) - side * .035; bc = CAT + dirn * .085
for cn, yw, s_ in (('BookBlue', YAW + math.pi / 2 + .05, 1.75), ('BookRed', YAW + math.pi / 2 - .07, 1.7)): HB += book(cn, Vector((bc.x, bc.y, RUN + HB)), yw, s_)
cat.location = CAT + Vector((0, 0, HB)); cat.rotation_euler = (0, 0, YAW)

# stand her so her paw just meets the glass at the tap, and say how near everything else comes
def near(o, fr, ctr, rad):
    sc.frame_set(fr); d = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = d.to_mesh(); w_ = d.matrix_world; r_ = min(((w_ @ v.co) - ctr).length for v in me.vertices) - rad; d.to_mesh_clear(); return r_
BALL = Vector((0, 0, RUN + GC * GS))
for _ in range(6): cat.location -= dirn * (.0008 - near(coat, 34, BALL, GR * GS)); bpy.context.view_layer.update()
for o in C['06 Biscuit'].objects:      # the books go with her
    if o.name.startswith('Book ') and o.type == 'EMPTY': o.location += cat.location - CAT - Vector((0, 0, HB))
print('GAP mm', {f: (round(near(coat, f, BALL, GR * GS) * 1000, 1), round(near(whisk, f, BALL, GR * GS) * 1000, 1)) for f in (1, 20, 28, 32, 34, 36, 40, 50, 62, 80)})
