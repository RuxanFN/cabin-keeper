# ------------------------------------------------------------ the globe: a slice of log, a signboard nailed on, a glass ball
GR, BH = .27, .15; globe = empty('Globe (rocks)', '03 Globe', (0, 0, RUN)); GS = 1.14; globe.scale = (GS,) * 3; GC = BH + .205      # ball radius, base height, the ball's middle above the table
def lathe(n, pr, m, k, seg=64, smooth=True, wob=0):
    v = []
    for r, z in pr:
        for i in range(seg):
            a = 2 * math.pi * i / seg; q = r * (1 + wob * (noise.noise(Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, z * 5))) + .35 * noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, z * 3)))))
            v.append((q * math.cos(a), q * math.sin(a), z))
    f = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(len(pr) - 1) for j in range(seg)]
    return mesh(n, v, f, m, k, smooth)
GM = {m.name.split('.')[0]: m for m in bpy.data.materials}
BARK, END, RING, IRON = GM['LogB'], GM['LogEnd'], GM['LogRing'], GM.get('Iron') or mat('Iron', '2b2a2e', .5)
par(lathe('Base log', [(.0, 0), (.272, 0), (.283, .010), (.286, .05), (.284, .10), (.280, .134), (.270, .144)], BARK, '03 Globe', wob=.022), globe)
par(lathe('Base cut face', [(.272, .1435), (.262, .150), (.0, .150)], END, '03 Globe', wob=.022), globe)
for r in (.205, .232, .252): par(lathe('Base ring', [(r - .0025, .1503), (r, .1512), (r + .0025, .1503)], RING, '03 Globe', wob=.03), globe)
par(lathe('Collar', [(.150, .146), (.196, .146), (.201, .152), (.199, .166), (.190, .171), (.150, .171)], IRON, '03 Globe'), globe)
GLASS = bpy.data.materials.new('Globe glass'); GLASS.use_nodes = True; n = GLASS.node_tree; n.nodes.clear(); nn = n.nodes.new; L_ = n.links.new
out, mx, tr, gl, fr, geo = nn('ShaderNodeOutputMaterial'), nn('ShaderNodeMixShader'), nn('ShaderNodeBsdfTransparent'), nn('ShaderNodeBsdfGlossy'), nn('ShaderNodeFresnel'), nn('ShaderNodeNewGeometry')
fr.inputs['IOR'].default_value = 1.28; gl.inputs['Roughness'].default_value = .10; tr.inputs['Color'].default_value = (.965, .98, 1, 1)
soft = nn('ShaderNodeMath'); soft.operation = 'MULTIPLY'; soft.inputs[1].default_value = .5; L_(fr.outputs[0], soft.inputs[0]); L_(soft.outputs[0], mx.inputs[0]); L_(tr.outputs[0], mx.inputs[1]); L_(gl.outputs[0], mx.inputs[2]); L_(mx.outputs[0], out.inputs['Surface'])
LANG.material = GLASS
bpy.ops.mesh.primitive_uv_sphere_add(radius=GR, segments=128, ring_count=64); ball = bpy.context.object; ball.name = 'Glass ball'; into(ball, '03 Globe'); ball.data.materials.append(GLASS); ball.data.polygons.foreach_set('use_smooth', [True] * len(ball.data.polygons)); ball.location = (0, 0, GC); ball.visible_shadow = False; par(ball, globe)

# the snow inside: a low bank in front for the letters, a hill behind for the cabin
def ground(x, y):
    t = min(1, max(0, (y + .02) / .11)); t = t * t * (3 - 2 * t); q = min(1, max(0, (abs(x) - .10) / .12)); t *= 1 - .75 * q * q * (3 - 2 * q)
    return -.158 + .118 * t + .006 * noise.noise(Vector((x * 14, y * 14, 1))) + .010 * noise.noise(Vector((x * 5, y * 5, 6)))
NR, NA = 40, 120; v = []
for j in range(NR + 1):
    for i in range(NA):
        a = 2 * math.pi * i / NA; r = .23
        for _ in range(5): r = math.sqrt((GR - .002) ** 2 - ground(r * math.cos(a), r * math.sin(a)) ** 2)
        x, y = r * j / NR * math.cos(a), r * j / NR * math.sin(a); v.append((x, y, GC + ground(x, y)))
par(mesh('Snow bank', v, [(j * NA + i, (j + 1) * NA + i, (j + 1) * NA + (i + 1) % NA, j * NA + (i + 1) % NA) for j in range(NR) for i in range(NA)], SNOW, '03 Globe', True), globe)
prs = [(math.sqrt(max(0, (GR - .002) ** 2 - z * z)), GC + z) for z in [-.21 + .01 * i for i in range(7)]]; par(lathe('Snow against the glass', prs, SNOW, '03 Globe', 120), globe)

# ------------------------------------------------------------ KC, drawn on the logo's own pixel grid and cut from wood
RED = mat('KC red paint', 'A81A1C', .6)
_n = RED.node_tree; _t, _m, _w, _b = (_n.nodes.new(k) for k in ('ShaderNodeTexCoord', 'ShaderNodeMapping', 'ShaderNodeTexNoise', 'ShaderNodeBump')); _m.inputs['Scale'].default_value = (90, 40, 9); _w.inputs['Detail'].default_value = 3; _b.inputs['Strength'].default_value = .35; _b.inputs['Distance'].default_value = .0012      # brushed paint over upright grain
for _p, _q in ((_t.outputs['Object'], _m.inputs[0]), (_m.outputs[0], _w.inputs['Vector']), (_w.outputs[0], _b.inputs['Height']), (_b.outputs[0], pbsdf(RED).inputs['Normal'])): _n.links.new(_p, _q)
LET = {'K': ['11..11', '11.11.', '1111..', '111...', '1111..', '11.11.', '11..11'], 'C': ['.1111.', '11..11', '11....', '11....', '11....', '11..11', '.1111.']}
CE, DP = .0262, .050; KY = -.085; KZ = GC + ground(0, KY) - .004
kc = par(empty('KC (logo)', '04 Logo', (0, KY, KZ)), globe)
def pixels(n, rows, cell, depth, m, k):
    on = {(x, len(rows) - 1 - y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == '1'}; vi, v, f = {}, [], []
    def P(x, y, z):
        if (x, y, z) not in vi: vi[(x, y, z)] = len(v); v.append((x * cell, (z - .5) * depth, y * cell))
        return vi[(x, y, z)]
    for x, y in sorted(on):
        f.append((P(x, y, 0), P(x + 1, y, 0), P(x + 1, y + 1, 0), P(x, y + 1, 0))); f.append((P(x, y, 1), P(x, y + 1, 1), P(x + 1, y + 1, 1), P(x + 1, y, 1)))
        for dx, dy, a, b_ in ((-1, 0, (0, 1), (0, 0)), (1, 0, (1, 0), (1, 1)), (0, -1, (0, 0), (1, 0)), (0, 1, (1, 1), (0, 1))):
            if (x + dx, y + dy) not in on: p, q = (x + a[0], y + a[1]), (x + b_[0], y + b_[1]); f.append((P(*p, 0), P(*p, 1), P(*q, 1), P(*q, 0)))
    o = mesh(n, v, f, m, k); return bevel(o, cell * .11, 3), on
CAPS = []
for ch, x0 in (('K', -.019 - 6 * CE), ('C', .019)):
    o, on = pixels('Letter ' + ch, LET[ch], CE, DP, RED, '04 Logo'); o.location.x = x0; par(o, kc)
    y0 = {}
    for x, y in sorted(on):
        if (x, y + 1) not in on: y0.setdefault(y, []).append(x)
    for y, xs in y0.items():
        run = [xs[0]]
        for x in xs[1:] + [99]:
            if x == run[-1] + 1: run.append(x)
            else: CAPS.append((x0 + run[0] * CE, x0 + (run[-1] + 1) * CE, (y + 1) * CE)); run = [x]
# snow along every ledge: soft heaps, a little uneven, thin where the ledge is short
def heap(n, bits, m, k, vox=.0032):
    v, f = [], []
    for a, b_, z, d, h in bits:
        nx = max(6, int((b_ - a) / .004)); ny = 10; s0 = len(v)
        for i in range(nx + 1):
            for j in range(ny + 1):
                u, w = i / nx * 2 - 1, j / ny * 2 - 1; e = max(0, 1 - abs(u) ** 5) ** .5 * max(0, 1 - abs(w) ** 4) ** .5; x = (a + b_) / 2 + u * ((b_ - a) / 2 + .0022); y = w * (d / 2 + .0022)
                v.append((x, y, z + h * e * (1 + .45 * noise.noise(Vector((x * 45, y * 45, z * 40)))) - .0012))
        f += [(s0 + i * (ny + 1) + j, s0 + (i + 1) * (ny + 1) + j, s0 + (i + 1) * (ny + 1) + j + 1, s0 + i * (ny + 1) + j + 1) for i in range(nx) for j in range(ny)]
    return mesh(n, v, f, m, k, True)
par(heap('Snow on the letters', [(a, b_, z, DP, .0125 if z > 6.5 * CE else .008) for a, b_, z in CAPS if b_ - a > .02], SNOW, '04 Logo'), kc)
par(heap('Snow at their feet', [(-.172, -.010, .004, DP + .030, .010), (.010, .172, .004, DP + .030, .010)], SNOW, '04 Logo'), kc)

# ------------------------------------------------------------ INTERACTIVE: the game's own title letters on a signboard
PLK, NAIL = GM['Plank2'], IRON; CREAM = mat('Sign letters', 'FBEFD2', .7)
sign = par(empty('Signboard', '04 Logo', (0, -.290, .072)), globe)
bpy.ops.mesh.primitive_cube_add(size=1); bd = bpy.context.object; bd.name = 'Board'; into(bd, '04 Logo'); bd.data.transform(Matrix.Diagonal((.515, .024, .094, 1))); bd.data.materials.append(mat('Board wood', '4A2A18', .8)); bevel(bd, .004); par(bd, sign)
for z in (-.052, .052):
    bpy.ops.mesh.primitive_cube_add(size=1); q = bpy.context.object; q.name = 'Board edge'; into(q, '04 Logo'); q.data.transform(Matrix.Diagonal((.535, .032, .015, 1))); q.data.materials.append(mat('Board edge wood', '6E4427', .8)); q.location = (0, 0, z); bevel(q, .003); par(q, sign)
cu_ = bpy.data.curves.new('INTERACTIVE', 'FONT'); cu_.body = 'INTERACTIVE'; cu_.font = bpy.data.fonts.load(ROOT + '/godot/assets/fonts/silkscreen-latin-400-normal.woff2'); cu_.size = .1; cu_.align_x = 'CENTER'; cu_.extrude = .02; tx = bpy.data.objects.new('INTERACTIVE', cu_); C['04 Logo'].objects.link(tx); cu_.materials.append(CREAM)
bpy.context.view_layer.update(); k_ = .455 / tx.dimensions.x; tx.scale = (k_, k_, k_ * .5); bpy.context.view_layer.update(); print('WORD', [round(q, 4) for q in tx.dimensions])
bb = [Vector(c) for c in tx.bound_box]; my = (min(c.y for c in bb) + max(c.y for c in bb)) / 2 * k_; tx.rotation_euler = (math.pi / 2, 0, 0); tx.location = (0, -.0115, -my); par(tx, sign)

# ------------------------------------------------------------ the mini world: the real cabin and the wood round it
MS = .0215; mini = par(empty('Mini world', '05 Mini world', (.0, .115, GC + ground(0, .115) - .001)), globe); mini.scale = (MS,) * 3
cab = par(empty('Mini cabin', '05 Mini world'), mini); dress(cab, '05 Mini world', False)
for a in ((-1.7, 1.0, 3.1, 0), (-4.1, 1.0, .3, -math.pi / 2), (4.1, 1.0, -1.9, math.pi / 2)): put('Cabin_window_w130', '05 Mini world', game(*a), cab)
WIN = mat('Lit window', 'FFB55A', .5); pbsdf(WIN).inputs['Emission Color'].default_value = (1, .42, .10, 1); pbsdf(WIN).inputs['Emission Strength'].default_value = 5
par(mesh('Lit panes', [(-2.35, -3.05, 1), (-1.05, -3.05, 1), (-1.05, -3.05, 2.05), (-2.35, -3.05, 2.05)], [(0, 1, 2, 3)], WIN, '05 Mini world'), cab)
bulbs = mat('Porch bulbs', 'FFD9A0', .5); pbsdf(bulbs).inputs['Emission Color'].default_value = (1, .55, .2, 1); pbsdf(bulbs).inputs['Emission Strength'].default_value = 14; bv, bf = [], []
for i in range(25):
    t = i / 24; x, z = -4.4 + t * 8.8, 2.36 - math.sin((t * 12 % 1) * math.pi) * .13; s0 = len(bv); bv += [(x + a * .06, -5.34 + b_ * .06, z - .06 + c * .07) for a, b_, c in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]; bf += [tuple(s0 + q for q in t_) for t_ in ((0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5))]
par(mesh('Porch lights', bv, bf, bulbs, '05 Mini world'), cab)
put('Item_snowman', '05 Mini world', game(3.85, 0, 7.5, -2.75), mini)
PINES = [(-6.3, 1.2, .95), (-7.6, -2.6, 1.1), (8.0, 1.6, 1.0), (6.6, 5.4, 1.1), (-4.0, 4.8, 1.1), (.2, 5.4, 1.25), (4.2, 5.0, 1.1)]
for i, (x, y, s) in enumerate(PINES):
    w = mini.matrix_basis @ Vector((x, y, 0)); put('Tree_pine%d' % (1 + i % 5), '05 Mini world', T((x, y, (GC + ground(w.x, w.y) - mini.location.z) / MS - .15)) @ RZ(i * 2.1) @ S(s), mini)
