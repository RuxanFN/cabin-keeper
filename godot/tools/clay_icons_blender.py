"""The Blender half of bake_clay_icons.py: every icon is a small scene of the game's own clay models (and a few shapes made here, for what has no
model), seen from one place: the one the town food's pictures are taken from. blender -b --python this -- <out dir> [names]"""
import bpy, math, os, random, sys
from mathutils import Euler, Matrix, Vector
args = sys.argv[sys.argv.index('--') + 1:]; OUT, ONLY = args[0], args[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'
sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 416; sc.view_settings.view_transform = 'Standard'
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.clip_end = 1e4
LIB, SHOW, D = {}, [], math.radians

# the colours the game gives the models whose files have none
PAINT = {'DoorGreen': '#3F7A58', 'DoorGreen2': '#356A4B', 'TrimGreen': '#3F7A58', 'Beam': '#8A5A34', 'Iron': '#4A4A55', 'Brass': '#E0B04A', 'DoorGlass': '#FFD98A', 'Mortar': '#C9B8A4', 'Brick': '#B0583E', 'Brick2': '#94452F', 'Soot': '#2B1A18',
         'Wood': '#A8703F', 'WoodLight': '#C99158', 'WoodDark': '#7A4B2A', 'Plank': '#B98150', 'Plank2': '#A06C3E', 'Linen': '#F2E8D2', 'Pillow': '#FFF8EA', 'CarPaint': '#FFC02E', 'NpcTrim': '#33303A', 'NpcGlass': '#9FD0E8', 'NpcChrome': '#E3E8EE', 'TaxiLamp': '#FFF3C0',
         'StoveIron': '#4C4C5A', 'StoveIronHi': '#74748A', 'Canvas': '#E4D3AE'}
def lin(h): return [((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)] + [1]
MATS = {}
def mat(h):
    if h not in MATS: MATS[h] = bpy.data.materials.new('c' + h); MATS[h].diffuse_color = lin(h)
    return MATS[h]

def add(file, node, at=(0, 0, 0), rot=(0, 0, 0), k=1.0, tint=None, skip=(), thick=None):
    """A model out of the game's files: its foot's middle put at `at`, turned (degrees), `k` as large (or as tall, with a tuple). `tint`: {material: colour}."""
    if file not in LIB:
        was = set(bpy.data.objects); p = 'assets/models/' + file; p += '.glb' if os.path.exists(p + '.glb') else '.gltf'
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(p)); LIB[file] = [o for o in bpy.data.objects if o not in was]
        for o in LIB[file]: o.hide_render = True
        bpy.context.view_layer.update()
    root = next(o for o in LIB[file] if o.name.split('.0')[0] == node); base = root.matrix_world.translation.copy(); new = []
    for o in [root] + list(root.children_recursive):
        if o.type != 'MESH' or any(o.name.startswith(s) for s in skip): continue
        c = o.copy(); c.data = o.data.copy(); c.parent = None; c.modifiers.clear(); c.shape_key_clear(); c.data.transform(Matrix.Translation(-base) @ o.matrix_world); c.matrix_world = Matrix(); sc.collection.objects.link(c); new.append(c)
        for i, m in enumerate(c.data.materials):
            n = m.name.split('.0')[0] if m else ''; col = (tint or {}).get(n) or (tint or {}).get('*') or (PAINT.get(n) if m and not any(t.type == 'TEX_IMAGE' for t in (m.node_tree.nodes if m.node_tree else [])) else None) or (PAINT.get(n) if file in ('clay_cabin', 'clay_firebox', 'clay_beds', 'npc_taxi') else None)
            if col: c.data.materials[i] = mat(col)
    M = Matrix.Translation(at) @ Euler([D(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((k if isinstance(k, tuple) else (k, k, k)) + (1,))
    for c in new: c.data.transform(M); c.hide_render = False; SHOW.append(c)
    return new
def size(obs):
    p = [o.data.vertices[i].co for o in obs for i in {i for f in o.data.polygons for i in f.vertices}]; return Vector([min(q[i] for q in p) for i in range(3)]), Vector([max(q[i] for q in p) for i in range(3)])
def fit(file, node, big, at=(0, 0, 0), rot=(0, 0, 0), stretch=(1, 1, 1), **kw):
    """`add`, `big` along its longest side, standing with its foot's middle at `at`."""
    obs = add(file, node, rot=rot, k=tuple(float(s) for s in stretch), **kw); lo, hi = size(obs); k = big / max(hi - lo); c = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for o in obs: o.data.transform(Matrix.Translation(at) @ Matrix.Scale(k, 4) @ Matrix.Translation(-c))
    return obs
def _own(col, at, rot, smooth=True, dims=(1, 1, 1)):
    o = bpy.context.object; o.data.transform(Matrix.Translation(at) @ Euler([D(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal(tuple(dims) + (1,))); o.data.materials.append(mat(col)); SHOW.append(o)
    if smooth: o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons))
    return o
def box(col, at, dims, rot=(0, 0, 0), soft=.04):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.data.transform(Matrix.Diagonal(tuple(dims) + (1,)))
    b = o.modifiers.new('b', 'BEVEL'); b.width = soft; b.segments = 4; bpy.ops.object.modifier_apply(modifier='b'); return _own(col, at, rot)
def ball(col, at, r, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=1); return _own(col, at, rot, dims=r if isinstance(r, tuple) else (r, r, r))
def tube(col, at, r, h, rot=(0, 0, 0), top=None, soft=.02):
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=r, radius2=r if top is None else top, depth=h); o = bpy.context.object
    b = o.modifiers.new('b', 'BEVEL'); b.width = soft; b.segments = 3; b.limit_method = 'ANGLE'; bpy.ops.object.modifier_apply(modifier='b'); return _own(col, at, rot)
def ring(col, at, r, w, rot=(0, 0, 0)): bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=16, major_radius=r, minor_radius=w); return _own(col, at, rot)
def slab(col, pts, y0, y1, soft=.03, smooth=True):   # an outline in x and z, as thick as y0 to y1
    me = bpy.data.meshes.new('s'); n = len(pts); me.from_pydata([(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts], [], [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)])
    o = bpy.data.objects.new('s', me); sc.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
    if soft: b = o.modifiers.new('b', 'BEVEL'); b.width = soft; b.segments = 3; b.limit_method = 'ANGLE'; b.angle_limit = D(40); bpy.ops.object.modifier_apply(modifier='b')
    me = o.data; me.materials.append(mat(col)); SHOW.append(o)
    return o
def flame(at=(0, 0, 0), k=1.0):
    for col, r, y, z in (('#F2602A', 1, 0, 0), ('#FFA62E', .72, -.3, .02), ('#FFE784', .42, -.56, .04)):
        vs, fs = [], []; prof = [(0, 0), (.3, .03), (.46, .16), (.5, .32), (.42, .52), (.27, .74), (.13, .95), (0, 1.25)]; n = 32
        for a, b in prof:
            for i in range(n): t = i * math.tau / n; vs.append((a * math.cos(t) + .09 * math.sin(b * 5), a * .7 * math.sin(t), b))
        for j in range(len(prof) - 1): fs += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        me = bpy.data.meshes.new('f'); me.from_pydata(vs, [], fs); o = bpy.data.objects.new('f', me); sc.collection.objects.link(o)
        me.transform(Matrix.Translation(Vector(at) + Vector((0, y * k, z * k))) @ Matrix.Scale(r * k, 4)); me.materials.append(mat(col)); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); SHOW.append(o)

def bowl(dish):   # the game's one bowl, with the dish's own soup and bits in it (hands.gd fill_soup)
    add('clay_soup', 'Item_bowl', skip=('SoupTop', 'SoupBits')); add('soups', 'Soup_' + dish, at=(0, 0, .058))
def steel(): return {'*': '#C9D3DE'}

# name: (what to build, camera's roll in degrees, more of the height seen)
S = {}
def icon(name, roll=0, up=.85, vertex=False, side=-.35):
    def put(f): S[name] = (f, roll, up, vertex, side); return f
    return put
def one(name, file, node, rot=(0, 0, 0), roll=0, up=.85, vertex=False, side=-.35, **kw): S[name] = (lambda: fit(file, node, 1, rot=rot, **kw), roll, up, vertex, side)

# ---- carried
one('it_axe', 'clay_held', 'Item_axe', roll=-38, up=.35, stretch=(1.7, 2.2, 1))
one('it_pick', 'clay_ice', 'Item_icepick', roll=-38, up=.35, stretch=(1.35, 2.2, 1))
@icon('it_wrench', roll=-38, up=.12, side=-.1)
def _():   # an open spanner; the one on the engine is too short and thick to know at this size
    slab('#9FB0C2', [(-.075, .12), (-.075, .74), (-.25, .86), (-.25, 1.16), (-.1, 1.27), (-.1, .98), (.1, .98), (.1, 1.27), (.25, 1.16), (.25, .86), (.075, .74), (.075, .12)], -.07, .07, soft=.02)
    ring('#9FB0C2', (0, 0, 0), .13, .07, rot=(90, 0, 0))
one('it_shovel', 'clay_held', 'Item_shovel', roll=-38, up=.4, stretch=(1.9, 1.9, 1))
@icon('it_rod', up=.2, side=-.15)
def _():   # bent a little by what hangs on it: cork, brass reel, line and a red float
    pts = [(-.5 + .95 * t, .0 + 1.0 * t ** .8 * (1.25 - .25 * t)) for t in [i / 8 for i in range(9)]]
    for i, ((a, b), (c, d)) in enumerate(zip(pts, pts[1:])): tube('#D9A55C' if i % 2 else '#C48D46', ((a + c) / 2, 0, (b + d) / 2), .036 - i * .0022, math.hypot(c - a, d - b) * 1.12, rot=(0, math.degrees(math.atan2(c - a, d - b)), 0), soft=.004)
    tube('#8A5A34', (-.47, 0, .05), .058, .3, rot=(0, 35, 0)); tube('#E0B04A', (-.2, -.06, .2), .13, .1, rot=(90, 0, 0)); tube('#8E6420', (-.2, -.12, .2), .05, .05, rot=(90, 0, 0))
    tube('#F2F5F8', (.45, 0, .7), .024, .6); ball('#D8392F', (.45, 0, .38), (.105, .105, .12)); ball('#FFFFFF', (.45, 0, .315), (.1, .1, .09))
one('it_broom', 'clay_tools', 'Item_broom', roll=-38, up=.35, stretch=(1.9, 1.9, 1))
one('it_brush', 'keeper_car', 'SnowBrush', roll=40, stretch=(1, 1.9, 1.9))
one('it_lantern', 'clay_lanterns', 'Item_lantern', up=.5, tint={'LanternFlame': '#FFC23C', 'LanternGlass': '#FFE9A8'}, stretch=(1.35, 1.35, 1))
one('it_thermos', 'clay_tools', 'Item_thermos', up=.45, stretch=(1.45, 1.45, 1))
one('it_guitar', 'clay_guitar', 'Item_guitar', roll=-38, up=.3, stretch=(1.35, 1.3, 1))
one('it_log', 'clay_wood', 'Item_log', rot=(0, 0, 25), stretch=(1.15, 1.15, 1.15))
@icon('it_wood')
def _():   # three split pieces, one on two
    for at, r in (((0, -.16, 0), 64), ((0, .16, 0), 68), ((0, 0, .2), 60)): fit('clay_wood', 'Item_split', 1, at=at, rot=(90, 0, r), stretch=(1.5, 1.1, 1))
one('it_cup', 'clay_pantry', 'Item_mug')
one('it_blanket', 'clay_room', 'Item_quiltbundle', stretch=(1, 1, 1.5))
one('it_dough', 'clay_stove', 'Treat_cookieset')
one('it_cookies', 'cabin', 'Item_cookies')
@icon('it_veg')
def _():
    fit('items', 'Item_basket', 1, skip=('NoCloth',)); fit('clay_groceries', 'Grocery_carrots', .62, at=(-.12, .02, .36), rot=(0, -35, 30)); fit('clay_pantry', 'Ing_potato', .36, at=(.2, -.1, .38)); fit('clay_pantry', 'Ing_onion', .36, at=(.16, .16, .4))
one('it_crate', 'clay_cabinbits', 'Item_shipcrate')
def face(file, x, z, neck, eyes):   # the head alone, turned to you: what lies in front of `x` and over `z`, less what hangs under the chin
    add(file, 'Cat', skip=('MouthPocket', 'Teeth', 'Tongue', 'ShutSkin', 'Whiskers')); o = next(o for o in SHOW if o.name.startswith('CatTorso')); me = o.data
    import bmesh
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.delete(b, geom=[f for f in b.faces if (c := f.calc_center_median()).x < x or c.z < z + max(0, neck - c.x) * .5], context='FACES'); b.to_mesh(me); b.free()
    me.transform(Euler((0, 0, D(-90 - 14))).to_matrix().to_4x4()); lo, hi = size(SHOW); w, h = hi.x - lo.x, hi.z - lo.z
    for u, v in eyes:   # larger than life: 26 dots across would lose them
        ball('#1E1416', (lo.x + w * u, lo.y - .05, lo.z + h * v), (w * .068, .01, w * .085)); ball('#FFFFFF', (lo.x + w * u - w * .025, lo.y - .08, lo.z + h * v + w * .035), w * .03)
S['it_cat'] = (lambda: face('cat_tripo', .07, .325, .2, ((.235, .4), (.6, .4))), 0, .12, False, 0); S['it_kitten'] = (lambda: face('kitten_tripo', .0, .2, .14, ((.245, .41), (.57, .4))), 0, .12, False, 0)
@icon('it_vinyl', up=.35)
def _():
    fit('vinyl_shelf', 'Sleeve_02', 1)
    tube('#2A2830', (.5, .06, .5), .44, .03, rot=(90, 0, 0)); tube('#D8453A', (.5, .035, .5), .16, .03, rot=(90, 0, 0)); ring('#4A4854', (.5, .04, .5), .3, .012, rot=(90, 0, 0))
one('it_hand', 'clay_gifts', 'Gift_mitten', roll=-75, up=1.4)
one('it_basket', 'clay_groceries', 'Grocery_basket')
S['it_bowl'] = (lambda: add('clay_soup', 'Item_bowl', skip=('SoupTop', 'SoupBits', 'Spoon')), 0, .85, False, -.35)
for d in 'soup stew porridge chowder fishstew mushsoup carrotsoup onionsoup'.split(): S['it_' + d] = ((lambda d: lambda: bowl(d))(d), 0, .95, False, -.35)
for d in 'pancakes panfish cheesetoast sausage mallow bread pie'.split(): one('it_' + d, 'treats', 'Treat_' + d, vertex=True)
one('it_coffee', 'clay_coffee', 'Treat_coffee')

# ---- the checklist's
@icon('it_coin', up=.5)
def _():
    tube('#F5B93A', (0, 0, .5), .5, .14, rot=(90, 0, 0), soft=.03); ring('#FFDD78', (0, -.07, .5), .43, .05, rot=(90, 0, 0)); slab('#A8641E', [(-.19, .3), (.19, .3), (.19, .5), (.28, .5), (0, .74), (-.28, .5), (-.19, .5)], -.12, -.07, soft=.01); box('#FFDD78', (0, -.13, .38), (.1, .03, .17), soft=.004)
one('it_keys', 'clay_keys', 'Wake_keys', up=.2, stretch=(1.35, 1.2, 1))
one('it_book', 'tripo_items', 'Item_journal', up=1.0)
@icon('it_fish', roll=-22, up=.22, side=0)
def _():   # the golden trout side on, taller and larger in the tail than life, so it is a fish at a glance
    fit('clay_fish', 'Fish_golden', 1, stretch=(1, 1, 1.75)); lo, hi = size(SHOW); mid = (lo.z + hi.z) / 2
    for o in SHOW:
        for v in o.data.vertices:
            t = max(0, (lo.x + .3 - v.co.x) / .3); v.co.z = mid + (v.co.z - mid) * (1 + .9 * t)
    ball('#FFFFFF', (hi.x - .12, lo.y - .0, mid + .05), (.062, .03, .062)); ball('#1E1416', (hi.x - .108, lo.y - .03, mid + .05), (.038, .02, .042))
S['it_plant'] = ('up_plants',)
one('it_taxi', 'npc_taxi', 'Npc_taxi', rot=(0, 0, 215), up=.6, stretch=(1.1, .8, 1.25))
one('it_door', 'clay_cabin', 'Item_door', up=.35, stretch=(1.35, 1, 1))
one('it_potato', 'clay_pantry', 'Ing_potato'); one('it_carrot', 'clay_groceries', 'Grocery_carrots'); one('it_flour', 'clay_groceries', 'Grocery_flour', up=.5); one('it_oats', 'clay_groceries', 'Grocery_oats', up=.5)
def window(frost):
    fit('clay_cabin', 'Cabin_window_w100', 1, at=(0, 0, 0)); lo, hi = size(SHOW); w, h = hi.x - lo.x, hi.z - lo.z
    box('#3A5F8F' if not frost else '#CFE6F4', ((lo.x + hi.x) / 2, hi.y - .02, (lo.z + hi.z) / 2), (w * .8, .02, h * .8), soft=.004)
    if frost: ball('#3A5F8F', (-.02, hi.y - .035, (lo.z + hi.z) / 2 - .02), (.24, .012, .2))
    box('#FFFFFF', ((lo.x + hi.x) / 2, lo.y - .03, lo.z + .03), (w * 1.0, .12, .08), soft=.035)
S['it_window'] = (lambda: window(True), 0, .35, False, -.35); S['up_windows'] = (lambda: window(False), 0, .35, False, -.35)
@icon('it_flame', up=.3)
def _(): fit('clay_wood', 'Item_log', .95, at=(0, .05, 0), rot=(0, 0, 25)); fit('clay_wood', 'Item_log', .95, at=(0, -.12, .02), rot=(0, 0, -30)); flame((0, -.1, .2), .85)
@icon('it_moon', up=.25)
def _():
    pts = [(math.cos(a) * .5, math.sin(a) * .5) for a in [D(50) + D(260) * i / 40 for i in range(41)]]; x0, x1 = pts[0], pts[-1]
    c = (.24, 0); r = math.hypot(x0[0] - c[0], x0[1] - c[1]); a0, a1 = math.atan2(x1[1] - c[1], x1[0] - c[0]) % math.tau, math.atan2(x0[1] - c[1], x0[0] - c[0]) % math.tau
    inner = [(c[0] + r * math.cos(a0 + (a1 - a0) * i / 30), c[1] + r * math.sin(a0 + (a1 - a0) * i / 30)) for i in range(1, 30)]
    slab('#FFD460', pts + inner, -.12, .12, soft=.07); star = [(.28 + (.17 if i % 2 == 0 else .07) * math.sin(i * D(36)), .1 + (.17 if i % 2 == 0 else .07) * math.cos(i * D(36))) for i in range(10)]; slab('#FFF0A8', star, -.1, .06, soft=.02)
@icon('it_paw', up=.3)
def _():
    ball('#E8863A', (0, 0, .3), (.36, .16, .3)); ball('#F7A3B4', (0, -.12, .28), (.2, .08, .16))
    for x, z in ((-.38, .56), (-.15, .78), (.15, .78), (.38, .56)): ball('#E8863A', (x, 0, z), (.13, .12, .17)); ball('#F7A3B4', (x, -.09, z), (.07, .05, .09))
@icon('it_chat', up=.35)
def _():
    slab('#F6EFE0', [(-.28, .2), (-.34, -.05), (-.02, .2), (.42, .2), (.5, .28), (.5, .72), (.42, .8), (-.42, .8), (-.5, .72), (-.5, .28), (-.42, .2)], -.12, .12, soft=.05)
    for x in (-.24, 0, .24): ball('#5A3A2C', (x, -.12, .5), .075)
def tin(col, band, r=.36, h=.62): tube(col, (0, 0, h / 2), r, h); tube(band, (0, 0, h / 2), r + .012, h * .55); ring('#D5DBE2', (0, 0, h), r, .03)
@icon('it_paint')
def _():
    tin('#C3CBD6', '#F2E6CB'); tube('#3F86C4', (0, 0, .6), .33, .06); box('#3F86C4', (-.2, -.33, .46), (.1, .05, .34), soft=.024); box('#3F86C4', (-.04, -.37, .52), (.09, .05, .2), soft=.022); ring('#8C95A3', (0, 0, .62), .38, .018, rot=(68, 0, 0))
    tube('#B5743C', (.3, .0, .86), .045, .62, rot=(0, 38, 0)); tube('#D5DBE2', (.1, 0, .62), .07, .1, rot=(0, 38, 0))
S['up_decorate'] = S['it_paint']
@icon('it_pantry', up=.4)
def _():
    for z in (.02, .5, .98): box('#A8703F', (0, 0, z), (1.1, .34, .07), soft=.015)
    for x in (-.54, .54): box('#8A5A34', (x, 0, .5), (.07, .36, 1.04), soft=.015)
    box('#5B3822', (0, .17, .5), (1.05, .02, 1), soft=.004)
    for f, n, x, z, k in (('clay_pantry', 'Ing_honey', -.25, .54, .42), ('clay_pantry', 'Ing_cocoa', .24, .54, .42), ('clay_groceries', 'Grocery_oats', -.25, .06, .42), ('clay_pantry', 'Ing_milk', .24, .06, .42)): fit(f, n, k, at=(x, -.08, z), stretch=(1.1, 1, 1))
@icon('it_house', up=.5)
def _():
    for i in range(6): tube('#A06A3C' if i % 2 else '#B47B48', (0, -.4, .06 + i * .1), .055, 1.08, rot=(0, 90, 0)); tube('#8C5A32' if i % 2 else '#A06A3C', (-.5, 0, .06 + i * .1), .055, .9, rot=(90, 0, 0))
    box('#8C5A32', (0, 0, .32), (1, .76, .6), soft=.01); slab('#A06A3C', [(-.5, .6), (.5, .6), (0, 1.0)], -.4, .4, soft=0)
    for s in (-1, 1): box('#F4F8FC', (s * .31, -.02, .86), (.8, 1.06, .12), rot=(0, s * 39, 0), soft=.05)
    box('#7B5136', (.3, .15, 1.02), (.16, .16, .36), soft=.01); box('#F4F8FC', (.3, .15, 1.22), (.2, .2, .07), soft=.03)
    box('#3F7A58', (.16, -.46, .25), (.24, .05, .46), soft=.01); box('#FFD25E', (-.2, -.46, .34), (.26, .05, .24), soft=.01); box('#6B4427', (-.2, -.49, .34), (.03, .02, .24), soft=.004); box('#6B4427', (-.2, -.49, .34), (.26, .02, .03), soft=.004)
@icon('it_map', up=.5)
def _():   # folded in three, the way marked in red
    for i, (c, a) in enumerate((('#F6E8C4', 24), ('#DEC896', -24), ('#F6E8C4', 24))):
        x = (i - 1) * .36; n = len(SHOW); box(c, (0, 0, 0), (.4, .02, .84), soft=.006)
        for col, px, pz, w, h in ((('#7DB868', -.06, .24, .26, .3), ('#8A5A34', .02, -.22, .1, .07), ('#8A5A34', .14, -.1, .1, .07)), (('#62ACDC', .02, .08, .13, .84), ('#8A5A34', -.13, -.02, .1, .07)), (('#7DB868', .05, -.28, .28, .26), ('#8A5A34', -.1, .06, .1, .07)))[i]: box(col, (px, -.014, pz), (w, .01, h), soft=.003)
        if i == 2:
            for t in (45, -45): box('#D8392F', (.07, -.022, .2), (.07, .014, .28), rot=(0, t, 0), soft=.004)
        for o in SHOW[n:]: o.data.transform(Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(D(a), 4, 'Z'))

# ---- the shop's
S['up_axe'] = S['it_axe']; S['up_rod'] = S['it_rod']; S['up_crate'] = ('it_crate',)
def pack(col, dark, roll):
    box(col, (0, 0, .42), (.72, .42, .82), soft=.14); box(dark, (0, -.06, .68), (.76, .44, .34), soft=.12); box(col, (0, -.24, .26), (.46, .16, .32), soft=.06)
    for x in (-.2, .2): box('#E9D6AE', (x, -.27, .52), (.07, .05, .3), soft=.02); box('#F0C050', (x, -.3, .44), (.11, .04, .09), soft=.015)
    for s in (-1, 1): box(dark, (s * .4, -.02, .26), (.14, .3, .36), soft=.06)
    if roll: tube(roll, (0, 0, .96), .14, .86, rot=(0, 90, 0), soft=.04); [ring('#7A4B2A', (x, 0, .96), .145, .022, rot=(0, 90, 0)) for x in (-.24, .24)]
    else: ring(dark, (0, .02, .86), .11, .03, rot=(90, 0, 0))
S['up_backpack'] = (lambda: pack('#B5743C', '#8E5428', None), 0, .5, False, -.35); S['up_backpack2'] = (lambda: pack('#4F8A54', '#376A42', '#D8453A'), 0, .5, False, -.35)
@icon('up_bait')
def _():
    tin('#7FA86A', '#4F8A54', r=.42, h=.46); tube('#5A3A26', (0, 0, .44), .39, .06); slab('#F2E6CB', [(-.2, .24), (-.05, .32), (.08, .27), (.17, .33), (.17, .15), (.08, .21), (-.05, .16)], -.47, -.43, soft=.01)
    for x, y, z, r, a in ((-.12, 0, .5, .15, 20), (.14, -.08, .5, .13, -40), (.05, .14, .52, .14, 70)): ring('#F08C98', (x, y, z), r, .05, rot=(90, 0, a))
one('up_bench', 'cabin', 'Item_bench', rot=(0, 0, 20), tint={'Cushion': '#C8453C'}); one('up_cot', 'clay_beds', 'Item_cot', rot=(0, 0, 20), tint={'Cushion': '#C8453C', 'Paint': '#4F86B8', 'Linen': '#F2E8D2'}, stretch=(1, .8, 1.1))
@icon('up_loft', up=.4)
def _():   # a bed up on posts, and its ladder
    for x in (-.5, .5):
        for y in (-.22, .22): box('#9A6238', (x, y, .5), (.09, .09, 1.0), soft=.015)
    box('#B87A45', (0, 0, .56), (1.08, .52, .1), soft=.015); box('#F2E8D2', (0, 0, .66), (.98, .46, .12), soft=.04); box('#3F86C4', (.13, -.01, .71), (.72, .5, .12), soft=.04); box('#FFFFFF', (-.36, 0, .76), (.22, .36, .12), soft=.05); box('#B87A45', (0, -.24, .9), (1.0, .05, .07), soft=.012)
    for x in (.08, .34): box('#D9A566', (x, -.34, .3), (.055, .05, .66), rot=(-10, 0, 0), soft=.01)
    for z in (.12, .28, .44): box('#D9A566', (.21, -.36 + z * .1, z), (.26, .04, .05), soft=.01)
one('up_bigpot', 'extras', 'Item_slowpot', tint={}); one('up_pot2', 'clay_cabinbits', 'Item_cauldron', up=.5)
one('up_bread', 'treats', 'Treat_loaf', vertex=True); one('up_pie', 'treats', 'Treat_pie', vertex=True); one('up_skillet', 'treats', 'Treat_skillet', vertex=True); one('up_coffee', 'treats', 'Treat_mill', vertex=True)
@icon('up_candles', up=.5)
def _(): fit('decor', 'Decor_candleL', .95); fit('decor', 'Decor_candleM', .68, at=(-.42, -.14, 0)); fit('decor', 'Decor_candleS', .5, at=(.4, -.18, 0)); flame((0, 0, .9), .24); flame((-.42, -.14, .64), .22); flame((.4, -.18, .42), .2)
one('up_catbed', 'tripo_items', 'Decor_catbed'); one('up_plants', 'clay_room', 'Decor_plantTall', up=.5, stretch=(1.2, 1.2, 1)); one('up_paintings', 'clay_room', 'Prop_painting', up=.3, stretch=(1, 1, 1.15)); one('up_spices', 'clay_room', 'Decor_spices', up=.35)
S['up_cookies'] = S['it_cookies']
@icon('up_gingerbread', up=.3, side=-.2)
def _():
    c = '#B8682F'
    ball(c, (0, 0, .8), (.25, .09, .24)); ball(c, (0, 0, .42), (.25, .09, .3))
    for d in (-1, 1): L = [((d * .15, 0, .52), (d * .42, 0, .6)), ((d * .1, 0, .26), (d * .27, 0, .05))]; [ball(c, tuple(a + (b - a) * t for a, b in zip(p, q)), (.115, .085, .115)) for p, q in L for t in (0, .25, .5, .75, 1)]; box('#FFF8EC', (d * .41, -.085, .6), (.045, .03, .2), rot=(0, d * 10, 0), soft=.014); box('#FFF8EC', (d * .25, -.085, .1), (.2, .03, .045), rot=(0, d * 35, 0), soft=.014); ball('#FFF8EC', (d * .09, -.085, .86), .036)
    for x, z in ((-.1, .745), (-.05, .715), (0, .705), (.05, .715), (.1, .745)): ball('#FFF8EC', (x, -.085, z), .025)
    for z, q in ((.56, '#D8392F'), (.43, '#4FA04A'), (.3, '#D8392F')): ball(q, (0, -.09, z), .045)
one('up_snickerdoodle', 'items', 'Item_cookie_snick', up=1.2); one('up_sugarcookie', 'items', 'Item_cookie_sugar', up=1.2)
@icon('up_feeder', up=.3)
def _():
    fit('clay_yard', 'Prop_feeder', 2.6)
    for o in SHOW:   # its house alone, on a stub of its post
        b = o.data; z = max(v.co.z for v in b.vertices) - 1.15
        for v in b.vertices: v.co.z = max(v.co.z, z)
@icon('up_garland', up=.35)
def _():
    random.seed(5)
    for i in range(46):
        t = i / 45; x = -.5 + t; z = .34 - .34 * math.sin(t * math.pi); tube(random.choice(('#2F6B45', '#3F8552', '#275A3C')), (x, random.uniform(-.03, .03), z), .1, .2, rot=(random.uniform(0, 360), random.uniform(0, 360), 0), top=.01, soft=.004)
    for t in (.14, .3, .46, .62, .78, .9): ball('#D8392F', (-.5 + t, -.12, .33 - .34 * math.sin(t * math.pi)), .045)
    for x in (-.5, .5):
        for d in (-1, 1): ball('#D8392F', (x + d * .07, -.1, .4), (.09, .05, .06), rot=(0, d * -25, 0)); box('#B52A25', (x + d * .045, -.1, .26), (.06, .03, .2), rot=(0, d * -14, 0), soft=.012)
        ball('#F0C050', (x, -.15, .38), .04)
@icon('up_hearth', up=.35)
def _():
    box('#7A4B2A', (0, 0, .9), (1.16, .5, .12), soft=.025); box('#C9B8A4', (0, .04, .42), (1, .4, .86), soft=.01); box('#1E1214', (0, -.15, .34), (.56, .06, .56), soft=.02); box('#8C8790', (0, -.2, .03), (1.1, .5, .08), soft=.02)
    for j in range(7):
        for x in ((-.43, -.31) if j < 5 else (-.4, -.2, 0, .2, .4)) if j % 2 == 0 else ((-.37,) if j < 5 else (-.3, -.1, .1, .3)):
            for q in ((x, -x) if j < 5 else (x,)): box('#B9573C' if (j + int(x * 20)) % 3 else '#9C432F', (q, -.17, .12 + j * .115), (.11 if j < 5 and j % 2 == 0 else .18, .03, .095), soft=.008)
    fit('clay_wood', 'Item_log', .46, at=(0, -.26, .06), rot=(0, 0, 20)); flame((0, -.28, .1), .46)
@icon('up_innsign', up=.3)
def _():
    fit('clay_yard', 'Prop_innsign', 2.6)
    for o in SHOW:
        z = max(v.co.z for v in o.data.vertices) - 1.1
        for v in o.data.vertices: v.co.z = max(v.co.z, z)
@icon('up_insul')
def _():
    random.seed(7); fit('clay_wood', 'Item_log', 1.1, rot=(0, 0, 0), at=(0, .1, 0))
    for i in range(26): a = random.uniform(-.5, .5); ball(random.choice(('#5E9A4A', '#4A8240', '#79B45A', '#3C6E38')), (a, random.uniform(-.14, .18), random.uniform(.3, .44)), random.uniform(.08, .15))
one('up_kettle2', 'clay_furniture', 'Item_kettle', tint={'*': '#D07A42'})
one('up_lamps', 'clay_lamps', 'Lamp_cottage')
@icon('up_nookfire', up=.5)
def _(): fit('furniture', 'Item_armchair', .95, tint={'Fabric': '#C8453C', 'Button': '#8E2A28', 'Cushion': '#DB6A54', 'Piping': '#8E2A28'}); fit('decor', 'Decor_lamp', 1.3, at=(-.55, .2, 0), stretch=(1.5, 1.5, 1))
one('up_nookquiet', 'clay_bookcase', 'Cellar_case', up=.35, stretch=(1.35, 1, 1))
@icon('up_nookview', up=.45)
def _(): window(False); lo, hi = size(SHOW); box('#A8703F', (0, -.18, lo.z - .2), (1.1, .42, .3), soft=.02); box('#C8453C', (0, -.18, lo.z - .02), (1.08, .44, .12), soft=.05); box('#F2C14E', (-.34, -.16, lo.z + .14), (.26, .12, .24), rot=(-15, 0, 10), soft=.05)
@icon('up_path', up=.7)
def _():
    random.seed(2)
    for s in (-1, 1):
        for i in range(5): ball('#F4F8FC', (s * (.44 + random.uniform(0, .1)), -.4 + i * .2, .06), (.26, .2, .17))
    box('#A98F72', (0, 0, -.02), (.6, 1, .05), soft=.01); fit('clay_held', 'Item_shovel', 1.05, at=(.34, .12, .1), rot=(0, 14, 0), stretch=(1.4, 1.4, 1))
one('up_potty2', 'clay_potty', 'Prop_portapotty', up=.5); one('up_quilts', 'clay_room', 'Up_quiltstack'); one('up_sauna', 'clay_sauna', 'Prop_barrelsauna', up=.5); one('up_sled', 'clay_porch', 'Decor_woodsled')
@icon('up_hottub', up=.62, side=-.1)
def _():   # full, with steam in three curls over it
    add('clay_hottub', 'Prop_hottub', skip=('TubThings', 'TubStoveBody', 'TubFire', 'TubSteps')); tube('#6CC7D2', (0, 0, .86), .93, .06); ring('#BFF0F2', (0, 0, .89), .5, .05)
    for x, h in ((-.5, .55), (0, .8), (.5, .55)):
        for i in range(12): t = i / 11; ball('#F4F8FC', (x + .13 * math.sin(t * 6.3), 0, 1.25 + t * h), .10 - .03 * t)
@icon('up_stove', up=.45)
def _():
    fit('cabin', 'Item_stove', 2.6)
    for o in SHOW:   # most of its pipe cut short
        for v in o.data.vertices: v.co.z = min(v.co.z, 1.2)
    flame((0, -.34, .3), .16)
@icon('up_telescope', up=.35)
def _():
    tube('#D9A441', (0, 0, .9), .13, .7, rot=(0, 62, 0), top=.17, soft=.02); tube('#F4CF74', (.3, 0, 1.06), .185, .1, rot=(0, 62, 0)); tube('#8A5A34', (-.02, 0, .89), .15, .26, rot=(0, 62, 0)); tube('#B5832E', (-.36, 0, .71), .09, .16, rot=(0, 62, 0))
    for x, y in ((-.3, -.12), (.3, -.12), (.02, .3)): L = Vector((x, y, -.8)); q = L.to_track_quat('-Z', 'Y').to_euler(); tube('#8A5A34', Vector((0, 0, .8)) + L / 2, .035, L.length, rot=[math.degrees(a) for a in q])
    ball('#D9A441', (0, 0, .78), .07)
@icon('up_toastfork', roll=-40, up=.35)
def _():   # the long fork over the fire, a marshmallow on its tines
    tube('#8A5A34', (0, 0, .2), .05, .5); tube('#C9D3DE', (0, 0, .62), .024, .5); box('#C9D3DE', (0, 0, .86), (.22, .04, .04), soft=.012)
    for x in (-.095, .095): tube('#C9D3DE', (x, 0, .98), .02, .28)
    tube('#FFF6E6', (0, 0, 1.04), .15, .24, soft=.05); tube('#D9995A', (0, 0, 1.13), .148, .09, soft=.04)
for d in 'stew porridge chowder carrotsoup mushsoup onionsoup fishstew'.split(): S['up_' + d] = ('it_' + d,)
@icon('fd_ticket', up=.9)
def _():
    slab('#F0A040', [(-.5, 0), (.5, 0), (.5, .17), (.44, .25), (.5, .33), (.5, .5), (-.5, .5), (-.5, .33), (-.44, .25), (-.5, .17)], -.03, .03, soft=.012)
    for z, a, b in ((.38, -.36, .06), (.27, -.36, .0), (.16, -.36, -.08)): box('#8A2433', ((a + b) / 2, -.035, z), (b - a, .012, .055), soft=.004)
    box('#C8702E', (.2, -.035, .25), (.025, .012, .46), soft=.004); slab('#FFE08A', [(.33 + (.1 if i % 2 == 0 else .045) * math.sin(i * D(36)), .25 + (.1 if i % 2 == 0 else .045) * math.cos(i * D(36))) for i in range(10)], -.045, -.025, soft=0)
    for o in SHOW: o.data.transform(Euler((D(-35), D(-14), 0)).to_matrix().to_4x4())

for name, spec in S.items():
    if len(spec) == 1 or ONLY and name not in ONLY: continue
    f, roll, up, vertex, side = spec
    try: f()
    except Exception as e: print('BAD', name, type(e).__name__, e); SHOW.clear(); continue
    sh.color_type = 'VERTEX' if vertex else 'TEXTURE'
    e = Vector((side, -1, up)).normalized(); q = (-e).to_track_quat('-Z', 'Y') @ Euler((0, 0, D(roll))).to_quaternion(); cam.rotation_euler = q.to_euler(); qi = q.inverted()
    pts = [qi @ o.data.vertices[i].co for o in SHOW for i in {i for f in o.data.polygons for i in f.vertices}]; lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    cam.data.ortho_scale = max(hi.x - lo.x, hi.y - lo.y) * 1.01; cam.location = q @ Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z + 1))
    sc.render.filepath = os.path.join(OUT, name + '.png'); bpy.ops.render.render(write_still=True)
    for o in SHOW: bpy.data.objects.remove(o)
    SHOW.clear()
