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
# outside: snow on the ground, the wood, the night
SNOW = mat('SnowGame', 'E4EDF8', .75)
def yard_h(x, y): return .22 + .35 * noise.noise(Vector((x * .25, y * .25, 3)))
N = 60; v = [(-22 + 44 * i / N, 1.6 + 30 * j / N, 0) for j in range(N + 1) for i in range(N + 1)]
v = [(x, y, yard_h(x, y) + max(0, y - 14) * .10) for x, y, _ in v]; f = [(j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i) for j in range(N) for i in range(N)]
mesh('Outside snow', v, f, SNOW, '01 Room', True)
for i, (x, y, s) in enumerate(((-2.6, 10, 1.0), (-5.2, 12, 1.15), (-.4, 13.5, 1.2), (1.6, 11, 1.), (-3.9, 16, 1.3), (3.8, 14, 1.2), (-7.6, 14, 1.2), (.6, 18, 1.3), (-1.5, 12.2, 1.05))):
    put('Tree_pine%d' % (1 + i % 5), '01 Room', T((x, y, yard_h(x, y) - .1)) @ RZ(i * 1.7) @ S(s))
# ------------------------------------------------------------ the dining table, and the few things on it
tb = put('Item_table', '02 Table and props', T((0, .12, 0)), skip=('Candle', 'Flame', 'Holder', 'Mug', 'MugHandle'))
bpy.context.view_layer.update()
TT = max((o.matrix_world @ Vector(c)).z for o in tb.children if o.name.startswith('TopBoard') for c in o.bound_box)
b = [(o.matrix_world @ Vector(c)) for o in tb.children for c in o.bound_box]; print('TABLE top', round(TT, 3), 'x', round(min(p.x for p in b), 2), round(max(p.x for p in b), 2), 'y', round(min(p.y for p in b), 2), round(max(p.y for p in b), 2))
RUN = max([(o.matrix_world @ Vector(c)).z for o in tb.children if o.name.startswith('Runner') and 'Tassel' not in o.name for c in o.bound_box] + [TT])
mug = put('Item_mug', '02 Table and props', T((.50, -.12, RUN)) @ RZ(-.7) @ S(1.25))
lan = put('Item_lantern', '02 Table and props', T((.60, .30, RUN)) @ RZ(.5) @ S(1.5))

for o in lan.children:
    for sl in o.material_slots:
        if sl.material.name.startswith('LanternFlame'):
            sl.material = sl.material.copy(); q = pbsdf(sl.material); q.inputs['Emission Color'].default_value = (1, .50, .14, 1); q.inputs['Emission Strength'].default_value = 9
        elif sl.material.name.startswith('LanternGlass'): sl.link = 'OBJECT'; sl.material = None; LANG = sl
