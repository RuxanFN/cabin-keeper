"""
The title screen's Continue sign for Godot 2.0 (godot/ui/sign_btn.gd): two pine planks on back battens, hung from two iron
chains under the CABIN KEEPER logo, a cap of snow along the top. No icicles (Kevin, 2026-12-12).

  blender.exe -b --factory-startup --python build_title_sign.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/title_sign.glb with one empty, Title_sign, at the middle of the chains' top ends: the pivot it swings
about. The board's front faces -Y (Godot +Z), its words are added in Godot (Label3D), so the face is left bare between the
nails. Wood and iron are textured from po_textures.py (albedo, roughness, normal), box-mapped in metres.
Reuses the helpers in build_models.py (above the Biscuit marker).
"""
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})
sys.path.insert(0, HERE); import po_textures as pt
pt.N = 1024   # twice the town's texture size: the sign is seen up close
pt.Noise.__init__.__defaults__ = (1024,)

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(11)

# recipes: pine weathered toward the logo's brown, a little grey (it hangs under the porch roof), darker battens, black iron
pt.SPECS['SignPine'] = (pt.wood, dict(seed=201, col=0x6E4A30, grey=.22), .55, 1.8)   # the logo's muted brown, not orange
pt.SPECS['SignBatten'] = (pt.wood, dict(seed=202, col=0x4A3020, grey=.2), .5, 1.6)
pt.SPECS['SignIron'] = (pt.metal, dict(col=0x2B2826, seed=203, rust=.16), .25, 1.0)
PINE = mat('SignPine', 0x6E4A30, .8)
BATTEN = mat('SignBatten', 0x5E3A24, .85)
IRON = mat('SignIron', 0x2B2826, .55)
bsdf = IRON.node_tree.nodes.get('Principled BSDF')
if bsdf: bsdf.inputs['Metallic'].default_value = .6
SNOW = mat('SignSnow', 0xF2F5FA, .9)

W, T = 1.24, .05                 # board width, plank thickness
TOP, GAP, PH = -.37, .007, .19   # top of the board (the chains' top ends are z 0), gap between planks, plank height


def slab(name, outline, y0, y1, m, bevel=.008):
    """A plank from an outline in the XZ plane, front y0 to back y1, its edges eased."""
    bm = bmesh.new()
    fr = [bm.verts.new((x, y0, z)) for x, z in outline]
    bk = [bm.verts.new((x, y1, z)) for x, z in outline]
    bm.faces.new(fr); bm.faces.new(bk[::-1])
    n = len(outline)
    for i in range(n):
        bm.faces.new((fr[i], fr[(i + 1) % n], bk[(i + 1) % n], bk[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    if bevel:
        mod = o.modifiers.new('bevel', 'BEVEL'); mod.width = bevel; mod.segments = 4; mod.limit_method = 'ANGLE'; mod.harden_normals = True
        select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    return o


def plank(name, z0, z1, seed):
    """A sawn plank, its ends cut a touch off square and one corner knocked off."""
    r = random.Random(seed)
    x0, x1 = -W / 2 + r.uniform(-.008, .008), W / 2 + r.uniform(-.008, .008)
    k = r.uniform(.008, .016)
    pts = [(x0 + r.uniform(0, .006), z0), (x1 - k, z0), (x1, z0 + k), (x1 + r.uniform(-.006, 0), z1), (x0, z1)]
    return slab(name, pts, -T / 2, T / 2, PINE)


root = empty('Title_sign', (0, 0, 0))
parts = []
parts.append(plank('PlankTop', TOP - PH, TOP, 1))
parts.append(plank('PlankLow', TOP - 2 * PH - GAP, TOP - PH - GAP, 2))
low = TOP - 2 * PH - GAP
for x in (-.38, .38):   # the battens behind, holding both planks
    parts.append(box('Batten', (.075, .026, 2 * PH + GAP + .02), (x, T / 2 + .013, (TOP + low) / 2), BATTEN, bevel=.004))
for x in (-.38, .38):   # nail heads where the battens are, two per plank
    for zc in (TOP - PH / 2, low + PH / 2):
        for dz in (-.045, .045):
            nail = ico('Nail', .0085, (x + rng.uniform(-.004, .004), -T / 2 + .001, zc + dz), IRON, scale=(1, .45, 1), sub=3)   # a domed head
            parts.append(nail)

for x in (-W / 2 + .045, W / 2 - .045):   # iron straps over each end of the boards, two rivets per plank
    parts.append(box('Strap', (.03, .004, 2 * PH + GAP - .01), (x, -T / 2 - .002, (TOP + low) / 2), IRON, bevel=.0015))
    for zc in (TOP - PH / 2, low + PH / 2):
        for dz in (-.05, .05):
            parts.append(ico('Rivet', .0055, (x, -T / 2 - .004, zc + dz), IRON, scale=(1, .5, 1), sub=2))

EYE_X = .44
for x in (-EYE_X, EYE_X):   # eye bolts screwed into the top edge, rings facing the camera
    parts.append(cone('EyeShank', .006, .006, .03, (x, 0, TOP - .01), IRON, verts=8))
    parts.append(torus('Eye', .022, .006, (x, 0, TOP + .024), IRON, rot=(math.pi / 2, 0, 0), seg=28, ring=12))
# the chains: oval links, every other one turned edge-on, each hooking through the last
PITCH = .043
for side, x in enumerate((-EYE_X, EYE_X)):
    z, k = TOP + .046, 0
    while z < .0:
        bpy.ops.mesh.primitive_torus_add(major_radius=.017, minor_radius=.0042, major_segments=24, minor_segments=10,
                                         location=(x, 0, z + PITCH * .5), rotation=(math.pi / 2, 0, (math.pi / 2 if k % 2 else 0) + rng.uniform(-.08, .08)))
        o = bpy.context.active_object; o.scale = (1, 1.55, 1)
        parts.append(finish(o, 'Link', IRON))
        z += PITCH; k += 1

# snow along the top edge, heaped between the eyes and thinning out over the ends, a little over the front
el = []
for i in range(26):
    x = -W / 2 + .03 + i * (W - .06) / 25
    if abs(abs(x) - EYE_X) < .03:
        continue
    h = .022 * (1 - (abs(x) / (W / 2)) ** 4) + rng.uniform(.004, .012)
    el.append(dict(co=(x, rng.uniform(-.008, .004), TOP + h * .3), r=h + .012, type='ELLIPSOID', size=(1.6, .9, .55)))
snow = blob('Snow', el, SNOW, res=.004, ratio=.85)
bm = bmesh.new(); bm.from_mesh(snow.data)   # nothing below the board's top: it sits on the plank, not through it
for v in bm.verts:
    v.co.z = max(v.co.z, TOP - .004)
    v.co.y = max(min(v.co.y, T / 2 + .006), -T / 2 - .012)
bm.to_mesh(snow.data); bm.free()
parts.append(snow)


# textures: box-mapped UVs in metres over the recipe's tile, faces along y take (x, z), along x (y, z), up/down (x, y)
def pbr(name):
    a, r, nrm, tile = pt.make(name); n = a.shape[0]
    def img(nm, rgb, data):
        im = bpy.data.images.new(nm, n, n, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'
        px = np.ones((n, n, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    m = bpy.data.materials[name]; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = img(name + 'Albedo', a, False)
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = img(name + 'Rough', r[..., None].repeat(3, -1), True)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img(name + 'Normal', nrm, True)
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nmap = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], b.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], b.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nmap.inputs['Color']); nt.links.new(nmap.outputs['Normal'], b.inputs['Normal'])
    return tile


def box_uv(o, tile, seed):
    me = o.data; r3 = o.matrix_world.to_3x3(); mw = o.matrix_world
    off = random.Random(seed).uniform(0, 1)   # each plank starts at its own place in the grain
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for p in me.polygons:
        n = r3 @ p.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            w = mw @ me.vertices[me.loops[li].vertex_index].co
            u, v = (w.x, w.z) if ax == 1 else (w.y, w.z) if ax == 0 else (w.x, w.y)
            if o.name.startswith('Batten') and ax != 2:
                u, v = v, u   # the battens' grain runs up them
            uv.data[li].uv = (u / tile + off, v / tile + off * .37)


tiles = {nm: pbr(nm) for nm in ('SignPine', 'SignBatten', 'SignIron')}
for i, o in enumerate(parts):
    m = o.data.materials[0].name if o.data.materials else ''
    if m in tiles:
        box_uv(o, tiles[m], i)
for o in parts:
    if o.name.startswith(('Snow', 'Link', 'Eye', 'Nail', 'Rivet')):   # round things shade round
        for p in o.data.polygons: p.use_smooth = True
    parent_keep(o, root)

if PREVIEW:
    sc = bpy.context.scene
    try: sc.render.engine = 'BLENDER_EEVEE_NEXT'
    except TypeError: sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x, sc.render.resolution_y = 1280, 900
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.use_nodes = True
    sc.world.node_tree.nodes['Background'].inputs['Color'].default_value = (.02, .025, .05, 1)
    for nm, loc, e, col in (('Key', (1.2, -2.0, 1.0), 220, (1, .78, .55)), ('Rim', (-1.5, 1.2, .8), 120, (.55, .65, 1))):
        L = bpy.data.objects.new(nm, bpy.data.lights.new(nm, 'POINT')); L.data.energy = e; L.data.color = col
        L.location = loc; coll().objects.link(L)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for tag, loc, tgt in (('', (0, -2.2, -.35), (0, 0, -.4)), ('_close', (.45, -.75, -.2), (.42, 0, -.32)), ('_side', (1.6, -1.2, -.2), (0, 0, -.42))):
        cam.location = loc; cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, 'title_sign' + tag + '.png'); bpy.ops.render.render(write_still=True)

export(root, os.path.join(OUT, 'title_sign.glb'))
print('TITLE_SIGN_OK')
