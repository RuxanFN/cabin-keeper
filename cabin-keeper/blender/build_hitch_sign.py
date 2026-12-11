"""
The hitchhiker's sign for the Godot 2.0 drive (godot/scripts/road_lift.gd): a flap torn off a cardboard crate, "TO TOWN"
hand-lettered on it in black marker with an arrow under it, taped to a wooden lath the resident holds up at the verge.

  blender.exe -b --factory-startup --python build_hitch_sign.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/hitch_sign.glb with one empty, Road_hitchsign, at the grip (where the mitten closes round the lath), the
writing facing -Y (Godot +Z) and the board above the hand. The letters are single brush strokes, each a little crooked and
off the line, so they read as written by hand rather than typed.
Reuses the helpers in build_models.py (above the Biscuit marker).
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(7)

CARD = mat('Cardboard', 0xC49A62, .95)
CARD_EDGE = mat('CardboardEdge', 0xA27A48, .95)
INK = mat('Marker', 0x26211E, .6)
LATH = mat('Lath', 0x9C7A52, .85)
TAPE = mat('MaskingTape', 0xE3D6AE, .8)
T = .007                                   # cardboard thickness


def slab(name, outline, y0, y1, face, edge):
    """A flat piece from an outline in the XZ plane, y0 (front) to y1 (back): front and back in `face`, the cut edge in `edge`."""
    bm = bmesh.new()
    fr = [bm.verts.new((x, y0, z)) for x, z in outline]
    bk = [bm.verts.new((x, y1, z)) for x, z in outline]
    bm.faces.new(fr).material_index = 0
    bm.faces.new(bk[::-1]).material_index = 0
    n = len(outline)
    for i in range(n):
        bm.faces.new((fr[i], fr[(i + 1) % n], bk[(i + 1) % n], bk[i])).material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    o.data.materials.append(face); o.data.materials.append(edge)
    return o


def stroke(name, pts, r=.0072):
    """One marker stroke on the front of the board: a tube pressed flat against it."""
    pts = [Vector((x, -.0028, z)) for x, z in pts]
    vs, fs, n, seg = [], [], len(pts), 6
    for i, p in enumerate(pts):
        t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        a = Vector((0, 1, 0)); b = t.cross(a).normalized()
        rr = r * (.75 if i in (0, n - 1) else 1.0)   # the pen lifts at the ends
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + a * math.cos(ang) * rr * .3 + b * math.sin(ang) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(INK)
    return o


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name
    for p in j.data.polygons: p.use_smooth = False
    return j


root = empty('Road_hitchsign', (0, 0, 0))
parts = []

# the flap: a crate side torn off along the top right, its bottom edge the crate's folded crease
outline = [(-.24, .06), (.24, .06), (.24, .322), (.228, .334), (.236, .347), (.217, .356), (.224, .37), (.2, .376),
           (.187, .384), (-.236, .384), (-.24, .38)]
parts.append(slab('Flap', outline, 0, T, CARD, CARD_EDGE))

# the lath behind it, taped on twice, and the grip at the origin
parts.append(box('Lath', (.026, .012, .44), (0, T + .006, .09), LATH, bevel=.002))
for z in (.12, .3):
    parts.append(box('Tape', (.07, .002, .03), (0, T + .0125, z), TAPE, rot=(0, rng.uniform(-.12, .12), 0)))

# "TO TOWN" in single strokes on a unit cell (0..1 wide, 0..1 tall), then an arrow under it
O = [(.5 + .52 * math.sin(a / 14 * 2 * math.pi + .3), .5 + .52 * math.cos(a / 14 * 2 * math.pi + .3)) for a in range(16)]
GLYPH = {
    'T': [[(-.04, 1.0), (1.02, 1.03)], [(.5, 1.02), (.47, 0)]],
    'O': [O],
    'W': [[(0, 1), (.2, 0), (.5, .78), (.8, 0), (1.02, 1.02)]],
    'N': [[(0, 0), (.01, 1.02), (.98, 0), (1.0, 1.04)]],
}
W, H, GAP, SPACE = .048, .092, .014, .036
text = 'TO TOWN'
width = sum(SPACE if c == ' ' else W for c in text) + GAP * (len(text) - 1)
x, base = -width / 2, .22
for i, c in enumerate(text):
    if c == ' ':
        x += SPACE + GAP
        continue
    s = rng.uniform(.93, 1.07); tilt = rng.uniform(-.09, .09); dz = rng.uniform(-.007, .007)
    cx, cz = x + W / 2, base + dz + H / 2
    for k, line in enumerate(GLYPH[c]):
        pts = []
        for u, v in line:
            px, pz = (u - .5) * W * s, (v - .5) * H * s
            pts.append((cx + px * math.cos(tilt) - pz * math.sin(tilt), cz + px * math.sin(tilt) + pz * math.cos(tilt)))
        parts.append(stroke('Letter%d_%d' % (i, k), pts))
    x += W + GAP
# the arrow, drawn in one go, a little uphill
parts.append(stroke('ArrowShaft', [(-.15, .14), (-.05, .145), (.05, .147), (.15, .152)]))
parts.append(stroke('ArrowHead', [(.115, .18), (.158, .152), (.118, .122)]))
# the underline under TOWN, quick and wavy
parts.append(stroke('Underline', [(-.035, .2), (.03, .197), (.1, .201), (.17, .196)], r=.0045))

flap = join(parts, 'Road_hitchsign_mesh')
parent_keep(flap, root)

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = "MATERIAL"; shd.show_shadows = False   # thin card: stencil shadows leak the lath through it
    sc.render.resolution_x = sc.render.resolution_y = 640
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for tag, off in (('', Vector((.25, -.9, .35))), ('_back', Vector((-.4, .8, .4)))):
        cam.location = off; cam.rotation_euler = (Vector((0, 0, .2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, 'Road_hitchsign' + tag + '.png'); bpy.ops.render.render(write_still=True)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True); flap.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'hitch_sign.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('HITCH_SIGN_OK')
