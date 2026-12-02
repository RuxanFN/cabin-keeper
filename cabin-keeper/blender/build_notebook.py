"""
The keeper's notebook: a small, well-used hardback journal the player pulls out with J to read tonight's jobs.

  blender.exe -b --factory-startup --python build_notebook.py -- <out_dir> [--preview <preview_dir>]

Writes notebook.glb (then run glb_to_json.js). Blender Z up; glTF turns +Z into the game's up and -Y into the game's
+Z (toward the viewer). The open spread faces -Y, the gutter on the Z axis, the covers behind (+Y).

  Item_notebook     root, origin at the gutter in the middle of the spread
    NbLeft          the left half (cover, page block, corner caps, the outside of the front cover with its stitching
                    and label). Its origin is the hinge, so turning it about Z by pi closes the book over the right half.
      NbPageL       the left page's top sheet. UVs run 0..1 across the visible page (u left to right, v bottom to top)
                    so the game can draw onto it with a canvas.
      NbLabel       the paper label on the front cover, UVs 0..1, also drawn by the game.
    NbRight         the right half (cover, page block, spine, ribbon bookmark)
      NbPageR       the right page's top sheet, UVs as NbPageL.
"""
import bpy, math, os, sys
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', 'assets')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

COVER = mat('NbCover', 0x6A4630, .82)          # oiled brown leather
WORN = mat('NbCoverWorn', 0x93704E, .9)        # rubbed pale on the edges and corners
CORNER = mat('NbCorner', 0x3C291D, .7)         # darker leather corner caps
STITCH = mat('NbStitch', 0xE3CFA6, .9)         # waxed linen thread
PAGE = mat('NbPage', 0xF4E8D0, .95)            # the top sheets (the game swaps in a drawn canvas)
EDGE = mat('NbPageEdge', 0xE6D6B6, .95)        # the page block's edges
EDGED = mat('NbPageEdgeD', 0xD2BF9A, .95)      # the odd darker sheet showing in the edge
RIBBON = mat('NbRibbon', 0x9E2F2A, .6)
LABEL = mat('NbLabel', 0xEFE2C4, .95)
TAPE = mat('NbBand', 0x2E2622, .7)             # the elastic band

PW, PH = .150, .210          # one page
G0 = .003                    # gap from the gutter line to where a page starts
CT = .0030                   # cover board thickness
T = .0075                    # page block thickness at the fore-edge
OV, OVZ = .005, .006         # the cover's overhang past the pages (outer edge, top and bottom)
VANG = math.radians(5)       # each half lifts a little toward you, the way an open book lies in the hands

def mesh_obj(name, vs, fs, m, uvs=None, mats=None):
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for mm in ([m] + (mats or [])): o.data.materials.append(mm)
    if uvs is not None:
        uvl = me.uv_layers.new(name='UVMap')
        for poly in me.polygons:
            for li in poly.loop_indices: uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    return o

def rise(u):
    """How high the page block stands above its cover at u (0 at the gutter, 1 at the fore-edge): the sheets dip into
    the gutter, swell up over the first few centimetres and settle a touch toward the edge."""
    a = min(1.0, u / .2)
    return T * (1 - (1 - a) ** 3) * (1 + .12 * math.sin(math.pi * u)) * (1 - .05 * u)

def page_block(side, name):
    """A page block on one side: a curved top sheet (its own object, UV-mapped) plus the stack under it."""
    s = 1 if side == 'R' else -1
    NU = 28
    us = [i / NU for i in range(NU + 1)]
    xs = [s * (G0 + u * PW) for u in us]
    z0, z1 = -PH / 2, PH / 2
    # the top sheet
    vs, uvs = [], []
    for i, u in enumerate(us):
        for z in (z0, z1):
            vs.append((xs[i], -rise(u) - .0002, z))
            tu = u if s > 0 else 1 - u
            uvs.append((tu, (z - z0) / PH))
    fs = []
    for i in range(NU):
        a, b, c, d = i * 2, i * 2 + 1, (i + 1) * 2 + 1, (i + 1) * 2
        fs.append((a, d, c, b) if s > 0 else (a, b, c, d))
    top = mesh_obj('NbPage' + side, vs, fs, PAGE, uvs)
    # the stack: top and bottom edges (with a darker sheet or two showing), and the fore-edge
    bvs, bfs, bmi = [], [], []
    def quad(p, mi):
        n = len(bvs); bvs.extend(p); bfs.append((n, n + 1, n + 2, n + 3)); bmi.append(mi)
    for z, flip in ((z1, False), (z0, True)):
        for i in range(NU):
            ya, yb = -rise(us[i]), -rise(us[i + 1])
            q = [(xs[i], 0, z), (xs[i + 1], 0, z), (xs[i + 1], yb, z), (xs[i], ya, z)]
            if (s > 0) == flip: q.reverse()
            quad(q, 0)
    # fore-edge in thin layers, so it reads as a stack of sheets
    layers = [0, .22, .27, .55, .6, .84, .88, 1.0]
    ye = -rise(1.0)
    for k in range(len(layers) - 1):
        ya, yb = ye * layers[k], ye * layers[k + 1]
        q = [(xs[-1], ya, z0), (xs[-1], ya, z1), (xs[-1], yb, z1), (xs[-1], yb, z0)]
        if s < 0: q.reverse()
        quad(q, 1 if k % 2 else 0)
    blk = mesh_obj('NbBlock' + side, bvs, bfs, EDGE, mats=[EDGED])
    for p, mi in zip(blk.data.polygons, bmi): p.material_index = mi
    # the fore-edge layers alternate
    for k, p in enumerate(blk.data.polygons[len(bfs) - (len(layers) - 1):]): p.material_index = 1 if k % 2 else 0
    return top, blk

def cover_board(side):
    s = 1 if side == 'R' else -1
    x0, x1 = s * .0045, s * (G0 + PW + OV)
    cx, w = (x0 + x1) / 2, abs(x1 - x0)
    b = box('NbBoard' + side, (w, CT, PH + 2 * OVZ), (cx, CT / 2, 0), COVER, bevel=.0009)
    # rubbed edges: the narrow faces and the bevels go pale
    paint(b, [(WORN, lambda c, n: abs(n.y) < .75)])
    return b

def corner_caps(side, parent):
    """Little leather caps folded over the two outer corners of a board (front and back), with a stitched hem."""
    s = 1 if side == 'R' else -1
    xo = s * (G0 + PW + OV)
    L = .022
    for zs in (1, -1):
        zo = zs * (PH / 2 + OVZ)
        for yf, nm in ((-.0004, 'In'), (CT + .0004, 'Out')):
            p0 = (xo + s * .0006, yf, zo + zs * .0006); p1 = (xo - s * L, yf, zo + zs * .0006); p2 = (xo + s * .0006, yf, zo - zs * L)
            t = .0005 if nm == 'Out' else -.0005
            q = [p0, p1, p2, (p0[0], p0[1] + t, p0[2]), (p1[0], p1[1] + t, p1[2]), (p2[0], p2[1] + t, p2[2])]
            o = mesh_obj('NbCorner' + side + nm + ('T' if zs > 0 else 'B'), q, [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], CORNER)
            for f in o.data.polygons: f.use_smooth = False
            put(o, parent)

def put(o, parent): parent_keep(o, parent); return o

def stitches(parent, side, y, inset, spacing=.0062, length=.0036):
    """A running stitch round the outside of a cover, just inside its edge."""
    s = 1 if side == 'R' else -1
    xa, xb = s * (.0045 + inset + .004), s * (G0 + PW + OV - inset)
    za, zb = -(PH / 2 + OVZ - inset), PH / 2 + OVZ - inset
    lo, hi = min(xa, xb), max(xa, xb)
    path = [(lo, za), (hi, za), (hi, zb), (lo, zb), (lo, za)]
    k = 0
    for (ax, az), (bx, bz) in zip(path, path[1:]):
        seg = math.hypot(bx - ax, bz - az); n = int(seg / spacing)
        for i in range(n):
            t = (i + .5) / n; cx, cz = ax + (bx - ax) * t, az + (bz - az) * t
            horiz = abs(bz - az) < 1e-6
            st = box('NbStitch%d' % k, (length if horiz else .0009, .0006, .0009 if horiz else length), (cx, y, cz), STITCH)
            put(st, parent); k += 1

root = empty('Item_notebook', (0, 0, 0))
HINGE = Vector((0, -T, 0))      # where the front half turns to close: halfway through the shut book
left = empty('NbLeft', tuple(HINGE)); parent_keep(left, root)
right = empty('NbRight', (0, 0, 0)); parent_keep(right, root)

parts = {'L': [], 'R': []}
for side in ('L', 'R'):
    top, blk = page_block(side, 'NbPage' + side)
    board = cover_board(side)
    parts[side] += [top, blk, board]

# the spine: a rounded leather back joining the boards behind the gutter
NS = 10
r = .0062
vs, fs = [], []
for i in range(NS + 1):
    a = math.pi * i / NS
    for z in (-(PH / 2 + OVZ), PH / 2 + OVZ):
        vs.append((-math.cos(a) * (r - .0002), CT * .5 + math.sin(a) * r * .85, z))
for i in range(NS):
    a, b, c, d = i * 2, i * 2 + 1, (i + 1) * 2 + 1, (i + 1) * 2
    fs.append((a, b, c, d))
spine = mesh_obj('NbSpine', vs, fs, COVER)
sol = spine.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .0018
select_only(spine); bpy.ops.object.modifier_apply(modifier=sol.name)
for f in spine.data.polygons: f.use_smooth = True
# head and tail bands peeking out at the top and bottom of the spine
for zs in (1, -1):
    hb = cone('NbHeadband' + ('T' if zs > 0 else 'B'), .0028, .0028, .002, (0, -.0004, zs * (PH / 2 + .0008)), RIBBON, verts=10)
    parts['R'].append(hb)
parts['R'].append(spine)

# the ribbon bookmark: slips out between the pages at the foot of the gutter and hangs down, with a notched tail
rp = [(0.0012, -.0016, -PH / 2 + .02), (0.0016, -.0019, -PH / 2 - .002), (.0024, -.006, -PH / 2 - .02), (.0035, -.012, -PH / 2 - .045), (.006, -.016, -PH / 2 - .07)]
W = .0034
vs = []
for i, p in enumerate(rp):
    tw = (i / (len(rp) - 1)) * .5
    dx, dy = W * math.cos(tw), W * math.sin(tw) * .4
    vs += [(p[0] - dx, p[1] - dy, p[2]), (p[0] + dx, p[1] + dy, p[2])]
n = len(rp)
end = rp[-1]
vs.append((end[0], end[1], end[2] + .006))         # the notch
fs = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(n - 1)]
fs.append(((n - 1) * 2, (n - 1) * 2 + 1, len(vs) - 1))
rib = mesh_obj('NbRibbon', vs, fs, RIBBON)
sol = rib.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .0005
select_only(rib); bpy.ops.object.modifier_apply(modifier=sol.name)
parts['R'].append(rib)

# index tabs: six stiff paper tabs glued between the sheets of the right-hand block, poking up past its top edge,
# each a different faded colour (Jobs, Recipes, Notes, Logbook, Quests, Fish). Their fronts are UV-mapped 0..1 so the
# game writes the section names on them.
TABS = [('NbTab0', .016, 0xD9B66A), ('NbTab1', .0405, 0xA9BC93), ('NbTab2', .065, 0xD08B6C), ('NbTab3', .0895, 0x9DB0C8),
        ('NbTab4', .114, 0xC9A0B8), ('NbTab5', .1385, 0x8FC0BC)]
TW, TH, TT, TR = .0232, .021, .0009, .0045
for name, cx, col in TABS:
    m = mat(name, col, .9)
    z0, z1 = PH / 2 - .006, PH / 2 + TH
    # outline in (x, z), counter-clockwise: bottom edge, up the right side, round both top corners, down the left
    prof = [(cx - TW / 2, z0), (cx + TW / 2, z0)]
    for k in range(5):
        a = math.pi / 2 * k / 4
        prof.append((cx + TW / 2 - TR + TR * math.cos(a), z1 - TR + TR * math.sin(a)))
    for k in range(5):
        a = math.pi / 2 + math.pi / 2 * k / 4
        prof.append((cx - TW / 2 + TR + TR * math.cos(a), z1 - TR + TR * math.sin(a)))
    n = len(prof); yf = -T * .55
    vs = [(x, yf, z) for x, z in prof] + [(x, yf + TT, z) for x, z in prof]
    uvs = [((x - (cx - TW / 2)) / TW, (z - z0) / (z1 - z0)) for x, z in prof] * 2
    fs = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    o = mesh_obj(name, vs, fs, m, uvs)
    parts['R'].append(o)

# the elastic band: it runs down the outside of the back cover and, open, hangs in a loose loop off its edge
xe = G0 + PW + OV - .016
band = box('NbBand', (.0045, .0009, PH + 2 * OVZ + .002), (xe, CT + .00055, 0), TAPE, bevel=.0002)
parts['R'].append(band)
for zs in (1, -1):   # where it wraps round the board at top and bottom
    parts['R'].append(box('NbBandWrap' + ('T' if zs > 0 else 'B'), (.0045, CT + .0022, .0009), (xe, CT / 2, zs * (PH / 2 + OVZ + .00045)), TAPE))

for side in ('L', 'R'):
    host = left if side == 'L' else right
    for o in parts[side]: put(o, host)
    corner_caps(side, host)

# the outside of the front cover (the left board's back, facing you when the book is shut): a stitched border and a
# paper label with the keeper's writing on it
stitches(left, 'L', CT + .00025, .0055)
lx = -(G0 + PW / 2 + .004)
lab = mesh_obj('NbLabel', [(lx + .036, CT + .0004, .028), (lx - .036, CT + .0004, .028), (lx - .036, CT + .0004, -.008), (lx + .036, CT + .0004, -.008)],
               [(0, 3, 2, 1)], LABEL, uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
put(lab, left)
# a little embossed pine below the label (three stacked tiers and a trunk), raised a hair off the leather
for k, (w, h, z) in enumerate(((.016, .012, -.03), (.012, .01, -.022), (.008, .008, -.015))):
    tri = mesh_obj('NbPine%d' % k, [(lx - w / 2, CT + .0003, z - h / 2), (lx + w / 2, CT + .0003, z - h / 2), (lx, CT + .0003, z + h / 2),
                                    (lx - w / 2, CT + .0011, z - h / 2), (lx + w / 2, CT + .0011, z - h / 2), (lx, CT + .0011, z + h / 2)],
                   [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], WORN)
    put(tri, left)
put(box('NbPineTrunk', (.003, .0008, .004), (lx, CT + .0007, -.0385), WORN), left)

# lie open in a shallow V: each half tips its outer edge a little toward you about the gutter
for host, sg in ((left, 1), (right, -1)):
    for o in host.children:
        o.matrix_world = Matrix.Rotation(sg * VANG, 4, 'Z') @ o.matrix_world
bpy.context.view_layer.update()

def preview(root, path, cam_loc, target, size=640):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = size; sc.render.resolution_y = size
    sc.render.image_settings.file_format = 'PNG'
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.get('PreviewCam')
    if not cam:
        cam = bpy.data.objects.new('PreviewCam', bpy.data.cameras.new('PreviewCam')); coll().objects.link(cam)
    cam.location = cam_loc
    cam.rotation_euler = (Vector(target) - Vector(cam_loc)).to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = 50; cam.data.clip_start = .005
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    preview(root, os.path.join(PREVIEW, 'preview_notebook_open.png'), (.12, -.42, .18), (0, 0, 0), size=800)
    preview(root, os.path.join(PREVIEW, 'preview_notebook_edge.png'), (.3, -.16, -.12), (.12, 0, -.06), size=800)
    preview(root, os.path.join(PREVIEW, 'preview_notebook_back.png'), (-.1, .45, .12), (0, 0, 0), size=800)

bpy.ops.object.select_all(action='DESELECT')
for o in [root] + list(root.children_recursive): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'notebook.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_cameras=False, export_lights=False)
print('NOTEBOOK_OK')
