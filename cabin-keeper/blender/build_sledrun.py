"""
The sled run by the mountain inn, for the Godot 2.0 game (godot/scripts/sled_run.gd), life size, in metres.

  blender.exe -b --factory-startup --python build_sledrun.py -- [<out_dir>] [--preview <preview_dir>]

Writes <out_dir>/sledrun.glb (default godot/assets/models). Origins on the ground; forward is Blender +Y (Godot -Z):
  Run_sled      an ash sled with steel-shod runners curling up in front, painted end slats and a rope back to the seat
  Run_gate      two peeled poles 5 m apart with a string of pennants between them
  Run_start, Run_finish   a plank with the word on it, hung under the middle of the gate
  Run_bell      a brass sleigh bell on a red bow, hung 1.7 m in (Blender -X) from the foot of a bent willow wand
  Run_sign      a post by the lane with an arrow plank: SLED RUN
"""
import bpy, math, os, random, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
OUT = ARGS[0] if ARGS and ARGS[0] != '--preview' else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(8); SC = bpy.context.scene; MATS = {}


def mat(name, rgb, rough=.8, metal=0):
    if name not in MATS:
        m = bpy.data.materials.new(name); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); lin = [c ** 2.2 for c in rgb]
        b.inputs['Base Color'].default_value = (*lin, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
        m.diffuse_color = (*lin, 1); MATS[name] = m
    return MATS[name]


ASH = [mat('RunAshA', (.80, .62, .40)), mat('RunAshB', (.72, .54, .33))]
PAINT, STEEL, ROPE = mat('RunPaint', (.70, .15, .12), .5), mat('RunSteel', (.55, .58, .62), .35, .9), mat('RunRope', (.84, .76, .58), .95)
POLE, PDARK, PLANK, LETTER = mat('RunPole', (.52, .37, .24), .9), mat('RunPoleEnd', (.74, .58, .38), .9), mat('RunPlank', (.47, .31, .20), .85), mat('RunLetter', (.98, .91, .76), .7)
SNOW = mat('OutSnow', (.93, .95, .99), .95)
FLAGS = [mat('RunFlagRed', (.74, .17, .14), .85), mat('RunFlagCream', (.95, .88, .72), .85), mat('RunFlagGreen', (.22, .40, .27), .85), mat('RunFlagGold', (.86, .62, .22), .85)]


def finish(o, m, bevel=0.0, smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
        o.modifiers.new('n', 'WEIGHTED_NORMAL')
    return o


def box(c, size, m, rot=(0, 0, 0), bevel=.006):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, m, bevel)


def tube(pts, r, m, flat=1.0, n=3, taper=None):   # a round bar along a smooth line; flat < 1 squashes it sideways
    c = bpy.data.curves.new('t', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = n; c.resolution_u = 6; c.use_fill_caps = True
    s = c.splines.new('NURBS' if len(pts) > 2 else 'POLY'); s.points.add(len(pts) - 1)
    for i, p in enumerate(pts): s.points[i].co = (*p, 1); s.points[i].radius = taper[i] if taper else 1
    if len(pts) > 2: s.use_endpoint_u = True; s.order_u = 3
    o = bpy.data.objects.new('t', c); SC.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.convert(target='MESH'); o = bpy.context.object
    return finish(o, m)


def blob(c, r, m, seed=0):   # a lump of snow, flat underneath
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=c); o = bpy.context.object
    for v in o.data.vertices:
        k = 1 + .10 * math.sin(v.co.x * 5 + seed) * math.cos(v.co.y * 4 + seed)
        v.co = Vector((v.co.x * r[0] * k, v.co.y * r[1] * k, max(v.co.z, -.25) * r[2] * k))
    return finish(o, m)


def text(word, at, size, m, rot):
    bpy.ops.object.text_add(location=at, rotation=rot); o = bpy.context.object; o.data.body = word; o.data.size = size; o.data.extrude = .006; o.data.bevel_depth = .002
    o.data.align_x = 'CENTER'; o.data.align_y = 'CENTER'; o.data.space_character = 1.08; o.data.offset = .006
    bpy.ops.object.convert(target='MESH'); return finish(bpy.context.object, m, smooth=False)


def join(name, parts):
    for o in parts:
        bpy.context.view_layer.objects.active = o
        for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = o.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); SC.cursor.location = (0, 0, 0); bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    return o


# ---- the sled: seat .30 up, 1.15 m long
P = []
for s in (1, -1):
    x = s * .20
    line = [(x, -.56, .045), (x, -.30, .032), (x, .10, .030), (x, .42, .040), (x, .62, .090), (x, .74, .200), (x, .73, .320), (x, .62, .385), (x, .52, .360)]
    P.append(tube(line, .021, ASH[0])); P.append(tube([(p[0], p[1] + .004 * i, p[2] - .017 + .001 * i) for i, p in enumerate(line[:5])], .0095, STEEL))
    for y in (-.38, .02, .36): P.append(tube([(x * 1.04, y, .040), (x * .92, y, .160), (x * .88, y, .270)], .017, ASH[1]))
    P.append(tube([(x * .90, -.54, .268), (x * .90, 0, .270), (x * .90, .44, .272), (x * .96, .58, .330)], .016, ASH[1]))
for y in (-.38, .02, .36): P.append(tube([(-.185, y, .262), (.185, y, .262)], .017, ASH[1]))
for i in range(6): P.append(box((-.185 + i * .074, -.06, .296 + .004 * math.sin(i * 2)), (.060, 1.02 - (.05 if i in (0, 5) else 0), .018), PAINT if i in (0, 5) else ASH[i % 2], bevel=.006))
P.append(tube([(-.20, .66, .37), (0, .70, .375), (.20, .66, .37)], .015, ASH[1]))
P.append(tube([(-.20, .645, .385), (-.23, .50, .43), (-.24, .28, .475), (-.19, .10, .50), (0, .03, .505), (.19, .10, .50), (.24, .28, .475), (.23, .50, .43), (.20, .645, .385)], .0085, ROPE))
for s in (1, -1): P.append(tube([(s * .20, .665, .355), (s * .215, .645, .385), (s * .20, .63, .40), (s * .188, .655, .375)], .011, ROPE))
join('Run_sled', P)

# ---- the gate
P = []; W, H = 2.75, 2.75
for s in (1, -1):
    P.append(tube([(s * W, 0, -.5), (s * W, .01, .8), (s * (W - .02), -.01, 1.9), (s * (W - .01), 0, H)], .062, POLE, taper=[1.1, 1.05, .95, .88])); P.append(blob((s * (W - .01), 0, H), (.085, .085, .075), SNOW, s))
    for z in (H - .16, H - .13): P.append(tube([(s * W + .062 * math.cos(a), .062 * math.sin(a), z) for a in [k * math.pi / 4 for k in range(9)]], .010, ROPE))
sag = lambda x: H - .15 - .34 * (1 - (x / W) ** 2)
P.append(tube([(-W + .05 + i * (2 * W - .1) / 14, 0, sag(-W + .05 + i * (2 * W - .1) / 14)) for i in range(15)], .009, ROPE))
for i in (0, 1, 2, 3, 4, 8, 9, 10, 11, 12):   # none behind the plank
    x = -2.4 + i * .4; z = sag(x); lean = .10 * math.sin(i * 1.9); me = bpy.data.meshes.new('f'); w, h, q = .13, .30, .05 * math.sin(i * 2.7)
    vs = [(x - w, 0, z), (x + w, 0, z + (sag(x + w) - sag(x - w)) * .5), (x + w * .45 + lean, q, z - h * .55), (x - w * .45 + lean, q, z - h * .55), (x + lean * 1.4, q * 1.8, z - h)]
    vs += [(a, b + .008, c) for a, b, c in vs]
    me.from_pydata(vs, [], [(0, 3, 2, 1), (3, 4, 2), (5, 6, 7, 8), (8, 7, 9), (0, 1, 6, 5), (1, 2, 7, 6), (2, 4, 9, 7), (4, 3, 8, 9), (3, 0, 5, 8)]); o = bpy.data.objects.new('f', me); SC.collection.objects.link(o); P.append(finish(o, FLAGS[i % 4], smooth=False))
join('Run_gate', P)
for nm, word in (('Run_start', 'START'), ('Run_finish', 'FINISH')):
    z = 1.98; P = [box((0, 0, z), (1.30, .045, .32), PLANK, bevel=.014)]
    for s in (1, -1): P.append(tube([(s * .52, 0, z + .14), (s * .53, 0, sag(.52) + .01)], .008, ROPE)); P.append(box((s * .58, 0, z), (.030, .056, .33), PDARK, bevel=.006))
    P.append(text(word, (0, -.024, z - .005), .23, LETTER, (math.pi / 2, 0, 0))); P.append(text(word, (0, .024, z - .005), .23, LETTER, (math.pi / 2, 0, math.pi)))
    P += [blob((x, 0, z + .16), (.20, .045, .050 + .012 * math.sin(x * 9)), SNOW, x * 7) for x in (-.45, -.16, .15, .46)]
    join(nm, P)

# ---- a bell on a bent wand
BRASS, SLOT, WAND = mat('RunBrass', (.93, .68, .26), .28, .85), mat('RunBellSlot', (.16, .10, .06), .9), mat('RunWand', (.45, .30, .20), .85)
hx, hz = -1.70, 1.28
P = [tube([(.12, 0, -.7), (.10, 0, .3), (.02, 0, 1.2), (-.35, 0, 1.92), (-1.05, 0, 2.02), (hx + .02, 0, 1.70)], .026, WAND, taper=[1.25, 1.2, 1.05, .8, .6, .4])]
P.append(tube([(hx + .02, 0, 1.71), (hx, 0, hz + .15)], .007, ROPE))
bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=.115, location=(hx, 0, hz)); P.append(finish(bpy.context.object, BRASS))
bpy.ops.mesh.primitive_torus_add(major_radius=.116, minor_radius=.010, major_segments=24, minor_segments=6, location=(hx, 0, hz + .012)); P.append(finish(bpy.context.object, BRASS))
P += [box((hx, 0, hz - .092), (.10, .018, .05), SLOT, bevel=.004), box((hx, 0, hz - .092), (.018, .10, .05), SLOT, bevel=.004)]   # the cross cut in its foot
P += [tube([(hx, 0, hz + .15), (hx + s * .10, 0, hz + .22), (hx + s * .15, 0, hz + .15), (hx + s * .08, 0, hz + .12), (hx, 0, hz + .15)], .017, PAINT) for s in (1, -1)]
P += [tube([(hx, 0, hz + .15), (hx + s * .06, -.02, hz + .06), (hx + s * .10, -.11, hz - .02)], .013, PAINT) for s in (1, -1)]
P.append(blob((-.62, 0, 2.03), (.20, .035, .030), SNOW, 3))
join('Run_bell', P)

# ---- the sign: the arrow points to its own right (Blender -X seen from -Y is left)
P = [tube([(0, 0, -.45), (.005, .005, .6), (-.004, 0, 1.62)], .055, POLE), blob((-.004, 0, 1.62), (.085, .085, .07), SNOW, 2)]
me = bpy.data.meshes.new('a'); y0, y1 = -.085, -.045; prof = [(.52, .15), (-.50, .15), (-.74, 0), (-.50, -.15), (.52, -.15)]; n = len(prof)
me.from_pydata([(x, y0, 1.28 + z) for x, z in prof] + [(x, y1, 1.28 + z) for x, z in prof], [], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)])
o = bpy.data.objects.new('a', me); SC.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
P.append(finish(o, PLANK, .010)); P.append(text('SLED RUN', (-.05, -.086, 1.275), .185, LETTER, (math.pi / 2, 0, 0))); P.append(text('SLED RUN', (-.05, -.044, 1.275), .185, LETTER, (math.pi / 2, 0, math.pi)))   # both sides
P += [blob((x, -.062, 1.43), (.16, .040, .042), SNOW, x * 5) for x in (-.36, -.08, .18, .40)]
join('Run_sign', P)

out = os.path.join(OUT, 'sledrun.glb')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, use_selection=True)
print('SLEDRUN_OK', [(o.name, len(o.data.polygons), tuple(round(v, 2) for v in o.dimensions)) for o in SC.objects if o.type == 'MESH'])
if PREVIEW:
    sh = SC.display.shading; SC.render.engine = 'BLENDER_WORKBENCH'; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_cavity = True
    SC.render.resolution_x, SC.render.resolution_y = 800, 560; cam = bpy.data.objects.new('C', bpy.data.cameras.new('C')); SC.collection.objects.link(cam); SC.camera = cam
    for nm, at, look, show in (('sled', (1.1, 1.7, .95), (0, .05, .2), ['Run_sled']), ('sled_side', (2.0, 0, .5), (0, .05, .2), ['Run_sled']), ('gate', (1.5, -6.6, 1.5), (0, 0, 1.5), ['Run_gate', 'Run_start']), ('bell', (-1.0, -2.6, 1.5), (-1.0, 0, 1.1), ['Run_bell']), ('sign', (.4, -2.8, 1.4), (-.05, 0, 1.0), ['Run_sign'])):
        for o in SC.objects:
            if o.type == 'MESH': o.hide_render = o.name not in show
        cam.location = at; cam.rotation_euler = (Vector(look) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
        SC.render.filepath = os.path.join(PREVIEW, nm + '.png'); bpy.ops.render.render(write_still=True)
