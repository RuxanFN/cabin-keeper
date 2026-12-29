"""
The ski hill's painted trail map, step 1 of 2: plates for paint_skimap.py, rendered from the game's own hill, pines and buildings.
    blender -b --factory-startup --python build_skimap.py -- <out dir>
Writes hill.png, hill.json (the run, the lift and the places on it in picture pixels) and garage.png, mine.png, bait.png.
Game x, y, z is Blender x, -z, y.
"""
import bpy, json, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from bpy_extras.object_utils import world_to_camera_view
HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
FOOT, TOP, LOT = (-118.0, 162.0), (-203.0, 291.0), (-110.0, 150.0)   # game x, z: the lift's two ends, the lot's middle
W, H = 3072, 1904   # the board's own shape, 1.84 by 1.14 m
EYE, LOOK, LENS = (6, -18, 92), (-160, -226, 10), 26
TALLER = 1.35   # the hill's height drawn up, as on every resort's map
UP = math.degrees(math.atan2(-(TOP[1] - FOOT[1]), TOP[0] - FOOT[0])) - 90   # turns a model's +Y up the lift
HAZE = (.50, .64, .82)
def glb(name, keep=None):   # import one, keep the nodes `keep` says
    was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name)); new = [o for o in bpy.data.objects if o not in was]
    out = []
    for o in new:
        if keep and not keep(o.name): continue
        out.append(o)
    return new, out
def run_path(n=160):   # the run: wide bends from the saddle to the lodge
    a, b = Vector(TOP), Vector(FOOT); d = (b - a).normalized(); s = Vector((-d.y, d.x)); L = (b - a).length; P = []
    for i in range(n + 1): t = i / n; P.append(a + d * L * t + s * (24 * math.sin(t * math.pi * 3.0) * min(1, 4 * t, 4 * (1 - t)) + 9))
    return P
def lift_path(n=60): return [Vector(TOP).lerp(Vector(FOOT), i / n) for i in range(n + 1)]
def near(P, x, z): return min(math.hypot(x - p[0], z - p[1]) for p in P)
def light(sun=3.2, sky=(.42, .58, .80), ang=(math.radians(58), 0, math.radians(-52))):
    w = bpy.data.worlds.new('Sky'); bpy.context.scene.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (*sky, 1); bg.inputs[1].default_value = .85
    o = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); o.data.energy = sun; o.data.color = (1, .86, .68); o.data.angle = .03; o.rotation_euler = ang; bpy.context.collection.objects.link(o)
def snowmat():
    m = bpy.data.materials.new('PlateSnow'); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.86, .90, .96, 1); b.inputs['Roughness'].default_value = .9; return m
def shoot(path, eye, look, lens, w=W, h=H, samples=96, clear=False):
    sc = bpy.context.scene; cam = sc.camera or bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    if cam.name not in bpy.context.collection.objects: bpy.context.collection.objects.link(cam)
    sc.camera = cam; cam.location = eye; cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens; cam.data.clip_end = 5000; cam.data.clip_start = .1
    sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.film_transparent = clear; sc.view_settings.view_transform = 'Standard'; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA' if clear else 'RGB'; sc.render.filepath = path
    bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True); return cam
def hill():
    """The hill as a painter would set it out: the slope full height, pines either side of the run. Returns the ground's height function."""
    new, _ = glb('mountain_road.glb'); snow = snowmat(); ground = []; trees = []
    for o in new:
        if o.type == 'MESH' and o.name.startswith('Road_terrain'): o.data.materials.clear(); o.data.materials.append(snow); ground.append(o)
        elif o.name.startswith('TreeAt_'): trees.append(tuple(o.matrix_world.translation))
    for o in new:
        if o not in ground: bpy.data.objects.remove(o)
    for o in ground: o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.data.transform(Matrix.Translation((0, 0, 15)) @ Matrix.Diagonal((1, 1, TALLER, 1)) @ Matrix.Translation((0, 0, -15)))
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); B = [BVHTree.FromObject(o, dg) for o in ground]
    def h(x, y):
        z = [r[0].z for r in (b.ray_cast(Vector((x, y, 400)), Vector((0, 0, -1))) for b in B) if r[0]]; return max(z) if z else None
    kinds, _ = glb('pines_tripo.glb'); P = [o for o in kinds if o.type == 'MESH' and 'far' not in o.name.lower() and o.name.startswith('Tree_pine')]
    for o in kinds: o.hide_render = True
    for m in {q for o in P for q in o.data.materials}: greener(m)
    run, lift = run_path(), lift_path(); rng = np.random.default_rng(7); at = [(x, y) for x, y, z in trees if math.hypot(x + 160, -y - 225) < 190]
    for _ in range(2600):   # the map's hill is thicker with trees than the ground: a painter's licence
        t = rng.uniform(-.15, 1.15); s = rng.normal(0, 62); d = (Vector(FOOT) - Vector(TOP)).normalized(); q = Vector(TOP) + d * 154 * t + Vector((-d.y, d.x)) * s; at.append((q.x, -q.y))
    put = []
    for x, y in at:
        z = -y
        if near(run, x, z) < 13 or near(lift, x, z) < 7 or math.hypot(x - LOT[0], z - LOT[1]) < 34 or any(math.hypot(x - a, y - b) < 3.6 for a, b in put[-400:]): continue
        g = h(x, y)
        if g is None: continue
        put.append((x, y)); src = P[int(rng.integers(len(P)))]; o = bpy.data.objects.new('t', src.data); k = rng.uniform(.75, 1.25)
        o.matrix_world = Matrix.Translation((x, y, g - .15)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(k, 4) @ Matrix.Diagonal((*src.matrix_world.to_scale(), 1)) @ src.matrix_world.to_quaternion().to_matrix().to_4x4(); bpy.context.collection.objects.link(o)
    print('pines', len(put), 'kinds', [o.name for o in P], flush=True); return h
def out_of(m): return next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
def greener(m):   # the game's shader lays these pines' snow and greens on; here from how light their picture is
    nt = m.node_tree; b = out_of(m); src = b.inputs['Base Color'].links[0].from_socket if b.inputs['Base Color'].links else None
    if not src or nt.nodes.get('Greener'): return
    r = nt.nodes.new('ShaderNodeValToRGB'); r.name = 'Greener'; e = r.color_ramp.elements; e[0].position, e[0].color = .0, (.012, .040, .030, 1); e[1].position, e[1].color = .55, (.80, .87, .95, 1); q = e.new(.16); q.color = (.045, .125, .070, 1); q = e.new(.32); q.color = (.16, .28, .20, 1)
    nt.links.new(src, r.inputs[0]); nt.links.new(r.outputs[0], b.inputs['Base Color'])
def far(m, near, reach, most):   # goes to haze with distance
    nt = m.node_tree; o = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); s_ = o.inputs['Surface'].links[0].from_socket; c = nt.nodes.new('ShaderNodeCameraData'); r = nt.nodes.new('ShaderNodeMapRange'); r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[4].default_value = near, near + reach, most
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*HAZE, 1); x = nt.nodes.new('ShaderNodeMixShader'); nt.links.new(c.outputs['View Distance'], r.inputs[0]); nt.links.new(r.outputs[0], x.inputs[0]); nt.links.new(s_, x.inputs[1]); nt.links.new(e.outputs[0], x.inputs[2]); nt.links.new(x.outputs[0], o.inputs['Surface'])
def coded(k):   # a peak's picture holds codes, not colours (vista.gdshader): R snow, G open sky, B the rock's tone
    m = bpy.data.materials.new('Plate_' + k); m.use_nodes = True; nt = m.node_tree; N = nt.nodes.new; L = nt.links.new; b = out_of(m); b.inputs['Roughness'].default_value = .9
    t = N('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(MODELS, 'peaks', k + '.png')); t.image.colorspace_settings.name = 'Non-Color'; c = N('ShaderNodeSeparateColor'); L(t.outputs[0], c.inputs[0])
    def ramp(src, *stops):
        r = N('ShaderNodeValToRGB'); e = r.color_ramp.elements; e[0].position, e[0].color = stops[0][0], (*stops[0][1], 1); e[1].position, e[1].color = stops[1][0], (*stops[1][1], 1); L(src, r.inputs[0]); return r.outputs[0]
    def mix_(kind, f, a, d):
        x = N('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = kind; s_ = [q for q in x.inputs if q.enabled]
        if isinstance(f, float): s_[0].default_value = f
        else: L(f, s_[0])
        L(a, s_[1]); L(d, s_[2]); return next(q for q in x.outputs if q.enabled)
    rock = ramp(c.outputs[2], (0, (.065, .072, .098)), (1, (.31, .34, .45))); snow = ramp(c.outputs[1], (0, (.50, .60, .76)), (1, (.86, .90, .96))); lies = ramp(c.outputs[0], (.46, (0, 0, 0)), (.54, (1, 1, 1)))
    L(mix_('MIX', lies, rock, snow), b.inputs['Base Color']); return m
def peaks():   # the game's own ranges, their painted faces on
    new, _ = glb('ranges.glb'); snow = snowmat(); far(snow, 250, 1500, .62)
    for o in new:
        if o.type != 'MESH' or 'pine' in o.name: o.hide_render = True; continue
        if o.name in ('Vista_peakQ_twin_1', 'Vista_peakQ_steps_1', 'Vista_ridgeQ'): o.hide_render = True; continue   # between the painter and the hill
        if '_peak' in o.name: o.scale.z *= .55   # leaves room for sky
        o.data.materials.clear()
        if '_peak' not in o.name: o.data.materials.append(snow); continue
        k = o.name.split('_')[2]; m = bpy.data.materials.get('Plate_' + k)
        if not m:
             m = coded(k); far(m, 250, 1500, .62)
        o.data.materials.append(m)
def dress(h):   # the lodge, the station, the lift: a little larger than life, so they can be found on the map
    kit = {}
    for f in ('clay_ski.glb', 'clay_ski_lodge.glb', 'clay_ski_yard.glb', 'way_yard.glb', 'village_fire.glb'):
        kit.update({o.name: o for o in glb(f)[0]})
    for o in kit.values(): o.hide_render = True
    def put(n, x, z, up, turn_, k):
        o = kit[n].copy(); o.hide_render = False; o.matrix_world = Matrix.Translation((x, -z, h(x, -z) + up)) @ Matrix.Rotation(math.radians(turn_), 4, 'Z') @ Matrix.Scale(k, 4); bpy.context.collection.objects.link(o); return o
    [put(n, -126, 138, 0, 101, 1.9) for n in ('Lodge',)]; put('Station', *FOOT, .3, UP, 1.5); put('TopFrame', *TOP, .3, UP, 1.6); put('BullTop', *TOP, .3 + 4.8, UP, 1.6)
    for n, x, z, t, k in (('Booth', -106, 152, 118, 1.8), ('BoothHatch', -106, 152, 118, 1.8), ('SkiRack', -114, 149, 112, 1.8), ('Groomer', -100, 170, 70, 1.7), ('Signpost', -100, 143, 125, 2.0), ('Sign', -90, 158, 135, 1.6), ('NoColVFire', -108, 137, 0, 1.8),
            ('NoColYard_table', -113, 128, 20, 1.7), ('NoColYard_table', -103, 131, 75, 1.7), ('NoColYard_snowman', -109, 161, 125, 1.7), ('NoColYard_sleds', -119, 151, 110, 1.7), ('NoColYard_woodpile', -121, 124, 100, 1.7), ('Lookout', -190, 300, 140, 1.7), ('StartGate', -196, 284, 150, 1.8)):
        o = put(n, x, z, .1, t, k)
        if n == 'BoothHatch': o.matrix_world = o.matrix_world @ Matrix.Translation((0, -.96, 1.78))
    a, b = Vector(FOOT), Vector(TOP); d = (b - a).normalized(); L = (b - a).length; K = 1.5; line = []
    for i in range(1, 7): q = a + d * L * i / 7; put('Tower', q.x, q.y, 0, UP, K); line.append((L * i / 7, h(q.x, -q.y) + 7 * K))
    line = [(0, h(a.x, -a.y) + 4.8)] + line + [(L, h(b.x, -b.y) + 5.1)]; side = Vector((-d.y, d.x)); ht = lambda s_: float(np.interp(s_, *zip(*line)))
    cable = bpy.data.materials.new('Cable'); cable.use_nodes = True; out_of(cable).inputs['Base Color'].default_value = (.02, .025, .03, 1)
    for g in (-1, 1):
        cu = bpy.data.curves.new('cable', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = .10; sp = cu.splines.new('POLY'); sp.points.add(len(line) - 1)
        for p, (s_, z) in zip(sp.points, line): q = a + d * s_ + side * g * 2.2 * K; p.co = (q.x, -q.y, z, 1)
        cu.materials.append(cable); bpy.context.collection.objects.link(bpy.data.objects.new('cable', cu))
        for i, s_ in enumerate(np.arange(9 + 5 * (g > 0), L - 6, 11.5)):
            q = a + d * s_ + side * g * 2.2 * K; o = kit[('ChairRed', 'ChairTeal', 'ChairGold')[i % 3]].copy(); o.hide_render = False; o.matrix_world = Matrix.Translation((q.x, -q.y, ht(s_))) @ Matrix.Rotation(math.radians(UP + (180 if g > 0 else 0)), 4, 'Z') @ Matrix.Scale(2.0, 4); bpy.context.collection.objects.link(o)
def pixels(cam, pts):
    out = []
    for p in pts: q = world_to_camera_view(bpy.context.scene, cam, Vector(p)); out.append((q.x * W, (1 - q.y) * H))
    return out
def wipe():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
CARDS = {'garage': (('town_gas.glb', 'clay_gas.glb'), 3.0, 40), 'mine': (('mine_tower.glb',), 4.4, 40), 'bait': (('village_bait.glb',), 2.6, 40)}
def card(name, out):   # one of the valley's buildings by itself, from its front corner, on clear film
    wipe(); light(3.4, ang=(math.radians(52), 0, math.radians(38))); obs = []
    for f in CARDS[name][0]:
        for o in glb(f)[0]:
            if o.type != 'MESH' or 'colonly' in o.name or 'Ceiling' in o.name or 'Sidewalk' in o.name or 'Curb' in o.name or 'Skirt' in o.name: o.hide_render = True
            else: obs.append(o)
    bpy.context.view_layer.update(); P = [o.matrix_world @ Vector(q) for o in obs for q in o.bound_box]; lo = Vector([min(p[i] for p in P) for i in range(3)]); hi = Vector([max(p[i] for p in P) for i in range(3)]); lo.z = max(lo.z, 0); c = (lo + hi) / 2
    r = max((hi - lo).x, (hi - lo).z * 1.35); d = Vector((.62, -1, .34)).normalized(); shoot(os.path.join(out, name + '.png'), c + d * r * 2.1, c, 60, 1500, 1000, 96, True)
if __name__ == '__main__' and '--' in sys.argv:
    out = os.path.abspath(sys.argv[sys.argv.index('--') + 1]); what = sys.argv[sys.argv.index('--') + 2:] or ['hill', *CARDS]; os.makedirs(out, exist_ok=True); dev = bpy.context.preferences.addons['cycles'].preferences
    for t in ('OPTIX', 'CUDA', 'HIP', 'ONEAPI'):
        try: dev.compute_device_type = t; dev.get_devices(); [setattr(q, 'use', q.type == t) for q in dev.devices]; bpy.context.scene.cycles.device = 'GPU'; print('GPU', t); break
        except TypeError: pass
    for n in CARDS:
        if n in what: card(n, out)
    if 'hill' in what:
        wipe(); light(); h = hill(); peaks(); dress(h); cam = shoot(os.path.join(out, 'hill.png'), EYE, LOOK, LENS, samples=64); g = lambda P, up: pixels(cam, [(p[0], -p[1], h(p[0], -p[1]) + up) for p in P])
        json.dump({'size': [W, H], 'run': g(run_path(), .3), 'lift': g(lift_path(), 11), 'lodge': g([(-126, 138)], 14)[0], 'lookout': g([(-190, 300)], 4)[0], 'start': g([(-196, 284)], 6)[0]}, open(os.path.join(out, 'hill.json'), 'w'))
    print('PLATES OK')
