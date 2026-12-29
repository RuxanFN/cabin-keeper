"""
The record shelf by the inn's gramophone and its 21 records (godot/scripts/vinyl.gd).

    blender.exe -b --factory-startup --python build_vinyl_shelf.py -- <out_dir>

Writes <out_dir>/vinyl_shelf.glb. Top-level nodes:
  VinylShelf          the wall shelf; its origin is on the wall, at the middle of the board the records stand on
  ArmRest             the stand the gramophone's tonearm lies on, in the gramophone's own space (vinyl_deck.gd PIVOT, PARKED, RESTING)
  FingerLift          the curled brass tab on the side of the tonearm's head, by which it is held; same space, the arm in the model's pose
  Sleeve_00..20      a record in its sleeve, in vinyl order (Sfx.RECORDS); origin at the middle of its foot, the cover facing +Z and the
                      spine on -X, the disc's edge showing in the open side
The covers and spines are record_covers.png (record_covers.py). Same sizes as the gramophone's disc (upgrades.py: 24 cm across).
Run in an open Blender (exec with HERE set and OUT = None) it only builds, into the scene that is open.
"""
import bpy, os, sys
HERE = globals().get('HERE') or os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import upgrades
from upgrades import *

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = globals().get('OUT', ARGS[0] if ARGS else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models'))
SIZE, THICK, PITCH, COUNT = .262, .0174, .0204, 21   # 3 mm between sleeves (vinyl.gd _home keeps neighbours' leans close)
HALF = COUNT * PITCH / 2 + .012   # the shelf's inside, from its middle
ATLAS_W, ATLAS_H, SPINE = 2048, 3072, 34   # record_covers.py: 4 x 6 cells of 512 px, covers 0..20, the spines 15 to a cell from cell 21
DEEP, TOP = .306, .300            # how far the boards reach out, and the top board's upper face


def grain():
    """Planed pine, near white: long wavering lines along u, a knot or two. One tile is 40 cm."""
    n = 512; y, x = np.mgrid[0:n, 0:n] / n; rnd = np.random.default_rng(11); v = np.full((n, n), .95); T = 2 * pi
    warp = .012 * np.sin(T * (x + .2)) + .006 * np.sin(T * (2 * x + .6))
    for kx, ky in ((.3, .27), (.78, .7)): warp += .05 * np.exp(-(((x - kx) / .09) ** 2 + ((y - ky) / .05) ** 2)) * np.sign(y - ky) * np.exp(-np.abs(y - ky) / .06)
    for f, a in ((9, .05), (23, .045), (57, .03)): v += a * np.sin(T * f * (y + warp) + rnd.uniform(0, T) + .8 * np.sin(T * (x + y)))
    for kx, ky, r in ((.3, .27, .012), (.78, .7, .009)): v -= .3 * np.exp(-(((x - kx) / r / 1.7) ** 2 + ((y - ky) / r) ** 2))
    return upgrades._image('VinylShelfGrain', upgrades._rgba(np.clip(v, .5, 1)))


def top(name):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); return e


def shelf():
    R = top('VinylShelf')
    W, D, BR = mat('ShelfPine', 0x8A5632, .62, tex=grain), mat('ShelfPineDark', 0x5E3820, .68, tex=grain), mat('ShelfBrass', 0xC9A04F, .32, .6)
    # the two sides, (out from the wall, up): a bracket below, a swept front, a rounded ear above the top board
    prof = [(0, -.135), (.022, -.142), (.05, -.128), (.075, -.098), (.12, -.066), (.18, -.052), (.235, -.050), (.272, -.040), (.288, -.018), (.290, .006), (.282, .035), (.262, .075), (.246, .125), (.243, .175), (.252, .225),
            (.270, .262), (.279, .292), (.272, .322), (.250, .338), (.222, .338), (.196, .345), (.170, .362), (.140, .378), (.105, .384), (.060, .386), (0, .386)]
    prof = [(u * 1.075, v) for u, v in prof]; line = [Vector(prof[0])] + [Vector((p[0], p[1])) for p in spline([(u, v, 0) for u, v in prof[1:-1]], 3)] + [Vector(prof[-1])]
    for s in (-1, 1):
        x = s * (HALF + .011); add('ShelfSide', *slab(line, .022, lambda u, v, w: G(x + w, v, u), .005, 3), D, R, shade=40, uv=.4)
        for y in (-.011, TOP - .009):   # the boards are pegged through the sides
            for z in (.06, .20): lathe('ShelfPeg', [(.0085, 0), (.0085, .002), (.006, .0042), (0, .0046)], W, R, aim(G(x + s * .0108, y, z), d=G(s, 0, 0)), 10, 40)
    gbox('ShelfBoard', -HALF - .001, HALF + .001, -.022, 0, .004, DEEP - .02, W, R, .003, uv=.4); gbox('ShelfTop', -HALF - .001, HALF + .001, TOP - .018, TOP, .004, DEEP - .02, W, R, .003, uv=.4)
    # a low turned lip keeps the records in; on top a rail and a stop hold the sleeve of the record that is on
    lip = [(0, .0085), (.06, .0085), (.08, .011), (.1, .0085), (.46, .0085), (.48, .0105), (.5, .0125), (.52, .0105), (.54, .0085), (.9, .0085), (.92, .011), (.94, .0085), (1, .0085)]
    turned('ShelfLip', G(-HALF - .001, .005, DEEP - .018), G(HALF + .001, .005, DEEP - .018), lip, D, R, 12, 40)
    turned('ShelfRail', G(-HALF - .001, TOP + .062, .128), G(HALF + .001, TOP + .062, .128), [(t, r * .72) for t, r in lip], W, R, 12, 40)
    gbox('ShelfStop', -.15, .15, TOP - .001, TOP + .010, .222, .233, D, R, .003, uv=.4)
    # planks against the logs, and four screws
    for y0, y1 in ((.012, .098), (.106, .192), (.200, .277)): gbox('ShelfBack', -HALF - .001, HALF + .001, y0, y1, .002, .012, D, R, .002, uv=.4)
    for sx in (-1, 1):
        for y in (.055, .238): lathe('ShelfScrew', [(.006, 0), (.0056, .0016), (.003, .0028), (0, .003)], BR, R, aim(G(sx * (HALF - .03), y, .012), d=G(0, 0, 1)), 10, 40)
    # a brass button with a note cut in it, on the front of the top board
    y, z = TOP - .009, DEEP - .0205; lathe('ShelfNote', [(.0135, 0), (.0135, .0022), (.012, .0034), (0, .0034)], BR, R, aim(G(0, y, z), d=G(0, 0, 1)), 20)
    parts = [cube((.0014, .001, .0105), G(.0032, y + .0012, z + .0036)), cube((.0014, .001, .0105), G(-.0030, y + .0002, z + .0036)), cube((.0076, .001, .0024), G(.0001, y + .0060, z + .0036), rot=Matrix.Rotation(-.16, 3, 'Y'))]
    for nx, ny in ((.0016, -.0042), (-.0046, -.0052)): parts.append(revolve([(.0024, 0), (0, .0006)], aim(G(nx, y + ny, z + .0033), d=G(0, 0, 1)), 10))
    add('ShelfNoteInk', *merge(parts), D, R, shade=0)


def cover_mat():
    m = bpy.data.materials.get('RecordCover')
    if m: return m
    m = bpy.data.materials.new('RecordCover'); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .72
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(HERE, 'record_covers.png')); t.image.pack(); nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    return m


def sleeve(i):
    R = top('Sleeve_%02d' % i)
    px = lambda x0, y0, x1, y1: ((x0 + .7) / ATLAS_W, 1 - (y1 - .7) / ATLAS_H, (x1 - .7) / ATLAS_W, 1 - (y0 + .7) / ATLAS_H)   # pixels of the atlas -> u0, v0, u1, v1
    cx, cy, sc = i % 4 * 512, i // 4 * 512, COUNT + i // 15
    sx, sy = sc % 4 * 512, sc // 4 * 512 + i % 15 * SPINE
    front, spine, plain = px(cx, cy, cx + 512, cy + 512), px(sx, sy, sx + 512, sy + SPINE), px(sx + 4, sy + 6, sx + 14, sy + 28)
    h, t, s, e = SIZE / 2, THICK / 2, SIZE, .0012   # e: the card's rolled edges
    vs, fs, uv = [], [], []
    def quad(ps, r=plain, turn=0):
        n = len(vs); vs.extend(G(*p) for p in ps); fs.append((n, n + 1, n + 2, n + 3)); q = [(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]; uv.extend(q[turn:] + q[:turn])
    a = -h + e
    quad([(a, e, t), (h, e, t), (h, s - e, t), (a, s - e, t)], front)
    quad([(h, e, -t), (a, e, -t), (a, s - e, -t), (h, s - e, -t)])
    quad([(-h, e, -t + e), (-h, e, t - e), (-h, s - e, t - e), (-h, s - e, -t + e)], spine, 1)
    quad([(-h, e, t - e), (a, e, t), (a, s - e, t), (-h, s - e, t - e)]); quad([(a, e, -t), (-h, e, -t + e), (-h, s - e, -t + e), (a, s - e, -t)])
    quad([(a, s - e, t), (h, s - e, t), (h, s, t - e), (a, s, t - e)]); quad([(h, s - e, -t), (a, s - e, -t), (a, s, -t + e), (h, s, -t + e)])
    quad([(a, 0, t - e), (h, 0, t - e), (h, e, t), (a, e, t)]); quad([(h, 0, -t + e), (a, 0, -t + e), (a, e, -t), (h, e, -t)])
    quad([(a, s, t - e), (h, s, t - e), (h, s, -t + e), (a, s, -t + e)]); quad([(a, 0, -t + e), (h, 0, -t + e), (h, 0, t - e), (a, 0, t - e)])
    quad([(-h, s - e, -t + e), (-h, s - e, t - e), (a, s, t - e), (a, s, -t + e)]); quad([(-h, e, t - e), (-h, e, -t + e), (a, 0, -t + e), (a, 0, t - e)])
    for y0, y1, z0, z1 in ((s - e, s, t, t - e), (s - e, s, -t, -t + e), (e, 0, t, t - e), (e, 0, -t, -t + e)):   # the four small corners at the spine
        n = len(vs); vs.extend(G(*p) for p in ((-h, y0, z1), (a, y0, z0), (a, y1, z1))); fs.append((n, n + 1, n + 2)); uv.extend([(plain[0], plain[1])] * 3)
    add('SleeveCover', vs, fs, cover_mat(), R, shade=0, uv=uv, recalc=False)
    # the open side: the card's edge, the inside, and the disc's edge standing out a little
    c = .0022; ringp = lambda x, q: [G(x, q, -t + q), G(x, s - q, -t + q), G(x, s - q, t - q), G(x, q, t - q)]
    vs = ringp(h, 0) + ringp(h, c) + ringp(h - .04, c); fs = [(k + o + 4, (k + 1) % 4 + o + 4, (k + 1) % 4 + o, k + o) for o in (0, 4) for k in range(4)] + [(11, 10, 9, 8)]
    o = add('SleeveInside', vs, fs, mat('SleeveCard', 0xCDB48A, .95), R, shade=0, recalc=False)
    if o.data.polygons[0].normal.x < 0: o.data.flip_normals()
    lathe('SleeveDisc', [(.100, -.0015), (.1195, -.0015), (.12, 0), (.1195, .0015), (.100, .0015)], mat('SleeveVinyl', 0x17151A, .25), R, Matrix.Translation(G(.0145, s / 2, 0)) @ Matrix.Rotation(pi / 2, 4, 'X'), 48, 40, cap=False)


def arm_rest():
    """A turned brass post on the lid with a felt-lined fork, square under the parked arm."""
    R = top('ArmRest'); BR, F = mat('ShelfBrass', 0xC9A04F, .32, .6), mat('RestFelt', 0x2E5A3C, 1)
    deck, pv, a, r = .755, (.098, .786, -.052), 1.15, .125
    dx, dz = -.579 * cos(a) + .815 * sin(a), .579 * sin(a) + .815 * cos(a)   # the way the parked arm points
    x, z = pv[0] + dx * r, pv[2] + dz * r; y = pv[1] - .0055 - .0034 + sin(.055) * r   # the arm's underside there
    lathe('RestPost', [(.0105, 0), (.0105, .002), (.0075, .0042), (.0042, .007), (.0036, .012), (.0052, .0145), (.0036, .017), (.0036, y - .004 - deck), (0, y - .004 - deck)], BR, R, Matrix.Translation(G(x, deck, z)), 16, 40)
    def fork(w, lo, hi, d):   # a U seen along the arm, `lo` its floor, `hi` its horns
        return [(-w, hi), (-w - d, hi), (-w - d, lo - d * .6), (-w * .5, lo - d), (w * .5, lo - d), (w + d, lo - d * .6), (w + d, hi), (w, hi), (w, lo + .001), (w - .001, lo), (-w + .001, lo), (-w, lo + .001)]
    sx, sz = dz, -dx   # across the arm
    put_ = lambda u, v, w: G(x + sx * u + dx * w, y + v, z + sz * u + dz * w)
    add('RestFork', *slab(fork(.0092, -.0012, .0085, .0030), .0075, put_, .0007, 2), BR, R, shade=40)
    add('RestFelt', *slab([(-.0088, -.0014), (.0088, -.0014), (.0088, 0), (-.0088, 0)], .0083, put_, .0003, 1), F, R, shade=0)


def finger_lift():
    """A thin brass strip out of the front right of the sound box, 60 degrees off the arm so the hand comes from the right, curling up into a tab for a finger and thumb."""
    R = top('FingerLift'); BR = mat('ShelfBrass', 0xC9A04F, .32, .6)
    c, (dx, dz) = (.0054, .7825, .0784), (.417, .909)   # the middle of the head, the way the tab points from it
    put_ = lambda u, v, w: G(c[0] + dx * u + dz * w, c[1] + v, c[2] + dz * u - dx * w)
    mid = [Vector((u, v, 0)) for u, v in ((.006, .002), (.018, .0018), (.027, .0022), (.0335, .0050), (.0370, .0105), (.0382, .0165), (.0390, .0225), (.0412, .0265))]
    mid = spline(mid, 4); one, two = [], []
    for i, p in enumerate(mid):   # the strip seen from the side: thick at the head, thin at the tab
        t = (mid[min(i + 1, len(mid) - 1)] - mid[max(i - 1, 0)]).normalized(); h = .0014 - .0005 * i / (len(mid) - 1)
        one.append((p.x - t.y * h, p.y + t.x * h)); two.append((p.x + t.y * h, p.y - t.x * h))
    add('LiftTab', *slab(one + two[::-1], .0062, put_, .0005, 2), BR, R, shade=40)
    for w in (-.0035, .0035):   # the two screws that hold it to the head
        lathe('LiftScrew', [(.0019, 0), (.0019, .0008), (.0013, .0014), (0, .0014)], BR, R, Matrix.Translation(put_(.0245, .0030, w)), 10, 40)


def everything():
    shelf(); arm_rest(); finger_lift()
    for i in range(COUNT): sleeve(i)


def joined(root):
    """One mesh per material: the shelf is some thirty parts, and each would be a draw of its own."""
    for m in {o.data.materials[0] for o in root.children}:
        parts = [o for o in root.children if o.data.materials[0] == m]
        with bpy.context.temp_override(active_object=parts[0], object=parts[0], selected_objects=parts, selected_editable_objects=parts): bpy.ops.object.join()


if OUT is None: everything()
else:
    bpy.ops.wm.read_factory_settings(use_empty=True); everything(); joined(bpy.data.objects['VinylShelf'])
    path = os.path.join(OUT, 'vinyl_shelf.glb'); bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_apply=True, export_animations=False)
    print('wrote', path, sum(len(m.polygons) for m in bpy.data.meshes), 'faces')
