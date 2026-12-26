# ------------------------------------------------------------ the inn's own room, turned so its front window is behind the table
room = empty('Room', '01 Room'); room.matrix_world = T((-2.05, -1.85, 0)) @ RZ(math.pi)
dress(room, '01 Room', True)
wn = put('Cabin_window_w130', '01 Room', game(-1.7, 1.0, 3.1), room)
cu = put('Decor_curtains', '01 Room', game(-1.7, 2.15, 2.74, math.pi) @ Matrix.Diagonal((1, 1, 1.21 / 1.22, 1)), room)
put('Item_chair', '01 Room', game(.1, 0, 1.9, 2.2), room)
for o in cu.children:      # drawn open, so the night shows
    side_ = -1 if o.name.startswith('CurtL') else 1
    if o.name.startswith(('CurtL', 'CurtR')): o.matrix_basis = T((side_ * .87, 0, 0)) @ Matrix.Diagonal((.44, 1, 1, 1)) @ T((-side_ * .87, 0, 0)) @ o.matrix_basis
bpy.context.view_layer.update()
# outside: a snowy clearing, the wood round it in the mist, and a low moon, right over the little cabin in the globe
SNOW = mat('SnowGame', 'E4EDF8', .75)
def yard_h(x, y): return .10 + .35 * noise.noise(Vector((x * .25, y * .25, 3))) + max(0, abs(x - y * .05) - 4) * .05
N = 90; v = [(-34 + 68 * i / N, 1.6 + 90 * (j / N) ** 1.6, 0) for j in range(N + 1) for i in range(N + 1)]
v = [(x, y, yard_h(x, y)) for x, y, _ in v]; f = [(j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i) for j in range(N) for i in range(N)]
mesh('Outside snow', v, f, SNOW, '01 Room', True)
k_ = 0
for y, step, xs in ((20, 3.0, (-9, 9)), (27, 3.0, (-13, 11)), (34, 3.0, (-18, 18)), (50, 3.4, (-26, 28))):
    x = xs[0]
    while x < xs[1]:
        q = x + R.uniform(-.8, .8); w_ = y + R.uniform(-2, 2); k_ += 1
        if abs(q / (w_ + 2.25) - .052) > (.10 if y < 30 else .06 if y < 45 else .0): put('Tree_pine%d' % (1 + k_ % 5), '01 Room', T((q, w_, yard_h(q, w_) - .1)) @ RZ(k_ * 1.7) @ S(R.uniform(.75, 1.15) * (.62 if y > 45 else 1)))
        x += step
def sheet(n, y, z0, z1, a, col):
    """Mist: a sheet of pale air across the wood, thick at the ground."""
    m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); nn, L_ = t.nodes.new, t.links.new
    o_, mx, tr, em, ge, sx, mr = (nn('ShaderNode' + q) for q in ('OutputMaterial', 'MixShader', 'BsdfTransparent', 'Emission', 'NewGeometry', 'SeparateXYZ', 'MapRange'))
    mr.interpolation_type = 'SMOOTHSTEP'; mr.inputs['From Min'].default_value, mr.inputs['From Max'].default_value, mr.inputs['To Min'].default_value, mr.inputs['To Max'].default_value = z0, z1, a, 0; em.inputs[0].default_value = (*col, 1)
    L_(ge.outputs['Position'], sx.inputs[0]); L_(sx.outputs[2], mr.inputs[0]); L_(mr.outputs[0], mx.inputs[0]); L_(tr.outputs[0], mx.inputs[1]); L_(em.outputs[0], mx.inputs[2]); L_(mx.outputs[0], o_.inputs[0])
    o = mesh(n, [(-60, y, -1), (60, y, -1), (60, y, z1), (-60, y, z1)], [(0, 1, 2, 3)], m, '01 Room'); o.visible_shadow = o.visible_diffuse = False
for i, (y, z1, a) in enumerate(((23, 4, .35), (31, 6, .5), (42, 8, .6), (58, 10, .7))): sheet('Mist %d' % (i + 1), y, .3, z1, a, (.055, .105, .26))
MOON = bpy.data.materials.new('Moon'); MOON.use_nodes = True; q = pbsdf(MOON); q.inputs['Base Color'].default_value = (0, 0, 0, 1); q.inputs['Emission Color'].default_value = (.86, .92, 1, 1); q.inputs['Emission Strength'].default_value = 5
bpy.ops.mesh.primitive_uv_sphere_add(radius=1.25, segments=64, ring_count=32, location=(2.8, 75, 4.0)); q = bpy.context.object; q.name = 'Moon'; into(q, '01 Room'); q.data.materials.append(MOON); q.visible_shadow = False
# ------------------------------------------------------------ the dining table, and the few things on it
tb = put('Item_table', '02 Table and props', T((-.05, .12, 0)) @ Matrix.Diagonal((1.17, 1, 1, 1)), skip=('Candle', 'Flame', 'Holder', 'Mug', 'MugHandle'))
bpy.context.view_layer.update()
TT = max((o.matrix_world @ Vector(c)).z for o in tb.children if o.name.startswith('TopBoard') for c in o.bound_box)
b = [(o.matrix_world @ Vector(c)) for o in tb.children for c in o.bound_box]; print('TABLE top', round(TT, 3), 'x', round(min(p.x for p in b), 2), round(max(p.x for p in b), 2), 'y', round(min(p.y for p in b), 2), round(max(p.y for p in b), 2))
RUN = max([(o.matrix_world @ Vector(c)).z for o in tb.children if o.name.startswith('Runner') and 'Tassel' not in o.name for c in o.bound_box] + [TT])
mug = put('Item_mug', '02 Table and props', T((.585, -.10, RUN)) @ RZ(-.7) @ S(1.25))
lan = put('Item_lantern', '02 Table and props', T((.535, .30, RUN)) @ RZ(.5) @ S(1.5))

for o in lan.children:
    for sl in o.material_slots:
        if sl.material.name.startswith('LanternFlame'):
            sl.material = sl.material.copy(); q = pbsdf(sl.material); q.inputs['Emission Color'].default_value = (1, .50, .14, 1); q.inputs['Emission Strength'].default_value = 9
        elif sl.material.name.startswith('LanternGlass'): sl.link = 'OBJECT'; sl.material = None; LANG = sl
