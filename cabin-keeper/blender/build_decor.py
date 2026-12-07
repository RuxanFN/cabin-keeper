"""
Cabin decorations for Cabin Keeper: the pieces that used to be stacked boxes and cones in the game code.

  blender.exe -b --factory-startup --python build_decor.py -- <out_dir> [--preview <preview_dir>]

Writes decor.glb (then run glb_to_json.js). Every piece is a top-level node built around its own origin, in game axes
through A(gx, gy, gz) (x right, y up, z toward the viewer / into the room); glTF export turns Blender's Z up and -Y into
the game's y and +z.

  Decor_plantTall   a rubber plant in a terracotta pot, origin at the bottom of the pot (about 1 m tall).
  Decor_plantSmall  a trailing pothos in a glazed pot on a saucer, origin at the bottom (about .3 m tall).
  Decor_books       the quiet corner's wall shelf: a board on two carved brackets with a row of books, a leaning one, a
                    little stack and a bookend. Origin at the middle of the back edge, under the board; front toward +z.
  Decor_frame       a moulded picture frame with a gilt inner lip, on a cord from a nail. "DecorCanvas" (faces +z, UV v
                    runs down) is where the game paints its picture. Origin at the middle of the frame's back.
  Decor_spices      a spice rack for the wall: arched back, two tiers with rails, ten jars. Origin at the middle of the
                    back, at the bottom; front toward +z.
  Decor_gramophone  a horn gramophone on a little turned-leg table. "Record" (the disc) spins about its own y.
                    Origin on the floor under the table's middle; the horn faces +z.
  Decor_clock       a round wall clock with a short pendulum case. "ClockHour" and "ClockMin" (pointing up, +y) turn about
                    their own z; "ClockPendulum" swings about its z. Origin at the face's centre, at the wall.
  Decor_catbed      a round, plump cat bed with a cushion and a folded blanket. Origin at the bottom centre.
  Decor_curtains    curtains for a 1.3 m window: a rod with finials and rings, a pleated valance, and two panels "CurtL"
                    and "CurtR" whose origins sit at the rod's outer ends, so scaling them in x opens and closes them.
                    Origin at the middle of the rod. Materials "Curtain", "CurtainD" and "Valance" (the decorating screen).
  Decor_lamp        the fireside nook's reading lamp: turned base and pole, brass collars, pleated drum shade with trim.
                    Origin on the floor under the pole; "LampShade" and "LampBulb" are lit by the game.
  Decor_candleS/M/L  church candles on brass saucers ("Wick" at the wick tip); Decor_flame the flame for any wick.
  Decor_garland     the mantel's pine garland with bows, berries and pinecones, origin at the middle bow.
  Decor_woodsled    the wood sled for the yard: curled runners, slatted deck, bunks with stakes and a pull rope. Logs are
                    the game's own Item_log, laid on top. Origin on the ground under the middle.
"""
import bpy, math, os, sys
from mathutils import Vector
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

def mat2(name, hexcol, rough=.85, metal=0.0, alpha=1.0):
    m = mat(name, hexcol, rough)
    b = m.node_tree.nodes.get('Principled BSDF')
    if b:
        b.inputs['Metallic'].default_value = metal
        if alpha < 1:
            b.inputs['Alpha'].default_value = alpha
            try: m.blend_method = 'BLEND'
            except Exception: pass
    return m

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def GA(x0): return lambda gx, gy, gz: (x0 + gx, -gz, gy)
def GS(sx, sy, sz): return (sx, sz, sy)          # a game-sized box (x, y up, z depth) -> Blender size

def obj_from(name, verts, faces, mats, face_mat=None, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in mats: o.data.materials.append(m)
    if face_mat:
        for i, p in enumerate(o.data.polygons): p.material_index = face_mat(i)
    for p in o.data.polygons: p.use_smooth = smooth
    return o

def lathe(name, prof, m, seg=16, at=(0, 0, 0), top=None, bottom=None, smooth=False, wobble=None):
    """Revolve an (r, h) profile about the game's y axis, centred at `at` (Blender coords). wobble(a, i) scales r."""
    ax, ay, az = at; vs, fs = [], []; n = len(prof)
    for i, (r, z) in enumerate(prof):
        for k in range(seg):
            a = k / seg * 2 * math.pi; rr = r * (wobble(a, i) if wobble else 1)
            vs.append((ax + math.cos(a) * rr, ay + math.sin(a) * rr, az + z))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    if bottom is not None:
        vs.append((ax, ay, az + bottom)); c = len(vs) - 1
        for k in range(seg): fs.append((c, (k + 1) % seg, k))
    if top is not None:
        vs.append((ax, ay, az + top)); c = len(vs) - 1; b = (n - 1) * seg
        for k in range(seg): fs.append((c, b + k, b + (k + 1) % seg))
    return obj_from(name, vs, fs, [m], smooth=smooth)

def tube(name, pts, r, m, seg=8, r_of=None):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        rr = r * r_of(i / (n - 1)) if r_of else r
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    vs.append(tuple(pts[0])); c0 = len(vs) - 1; fs += [(c0, (k + 1) % seg, k) for k in range(seg)]
    vs.append(tuple(pts[-1])); c1 = len(vs) - 1; b = (n - 1) * seg; fs += [(c1, b + k, b + (k + 1) % seg) for k in range(seg)]
    return obj_from(name, vs, fs, [m], smooth=True)

def leaf(name, base, d, side, length, width, m, fold=.25, curl=.0, n=6):
    """A leaf from `base` along unit vector `d`, flat across `side`, with a midrib crease (fold) and a tip that curls
    down (curl). All Blender coords. Two rows of verts either side of the rib."""
    base, d, side = Vector(base), Vector(d).normalized(), Vector(side).normalized()
    up = d.cross(side).normalized()
    vs, fs = [], []
    for i in range(n + 1):
        t = i / n; w = width * math.sin(math.pi * min(1, t * 1.08)) ** .7
        p = base + d * length * t - up * curl * length * t * t
        vs += [tuple(p - side * w + up * fold * w), tuple(p), tuple(p + side * w + up * fold * w)]
    for i in range(n):
        a = i * 3; b = a + 3
        fs += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
    return obj_from(name, vs, fs, [m])

def extrude_poly(name, pts2, depth, m, plane_y=0.0):
    """A flat polygon in Blender's XZ plane (pts2 = [(x, z)]), extruded `depth` along +Y from plane_y (toward the wall)."""
    n = len(pts2); vs = [(x, plane_y, z) for x, z in pts2] + [(x, plane_y + depth, z) for x, z in pts2]
    fs = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return obj_from(name, vs, fs, [m])

def place(o, rot, loc):   # turn a freshly built piece (built about the world origin) and move it into place, before parenting
    o.rotation_euler = rot; select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False); o.location = loc; return o

WOOD, WOODD, WOODL = mat('DecWood', 0x6E4428, .75), mat('DecWoodDark', 0x4A2E1B, .8), mat('DecWoodLight', 0x9A6A40, .7)
IRON, BRASS = mat2('DecIron', 0x2A2725, .5, .5), mat2('DecBrass', 0xC9A04F, .35, .7)

# ======================================================================================================== plants
TERRA, TERRAD, SOIL = mat('PotTerracotta', 0xB5643C, .9), mat('PotTerracottaDark', 0x8E4A2A, .9), mat('PotSoil', 0x3A2618, 1.0)
LEAF1, LEAF2, LEAF3, STEM = mat('LeafDeep', 0x2F5E34, .7), mat('LeafMid', 0x3F7A3E, .7), mat('LeafLight', 0x6E9A4A, .7), mat('LeafStem', 0x4E6A30, .8)
x0 = 0.0; A = GA(x0); pl = item('Decor_plantTall', x0)
put(lathe('PotBody', [(.105, 0), (.118, .01), (.14, .2), (.14, .205)], TERRA, seg=14, at=A(0, 0, 0), bottom=0), pl)
put(lathe('PotRim', [(.136, .2), (.158, .2), (.162, .215), (.162, .255), (.15, .262), (.138, .255)], TERRAD, seg=14, at=A(0, 0, 0)), pl)
put(lathe('PotSoil', [(.138, .24), (.0, .245)], SOIL, seg=14, at=A(0, 0, 0)), pl)
for k in range(3):   # a few pebbles of bark mulch
    put(ico('PotMulch', .018, A(math.cos(k * 2.3) * .07, .248, math.sin(k * 2.3) * .07), WOODD, scale=(1.3, .6, 1), sub=1), pl)
# three woody stems climbing out of the pot, broad glossy leaves along each in a loose spiral, the newest rolled at the tip
stems = [((0, .24, 0), (.02, .55, .03), (.0, .95, .0)), ((.03, .24, .02), (.12, .5, .06), (.2, .78, .1)), ((-.03, .24, -.01), (-.12, .45, -.04), (-.19, .68, -.07)),
         ((.01, .24, -.03), (.04, .45, -.13), (.06, .72, -.2)), ((-.02, .24, .03), (-.06, .42, .12), (-.1, .6, .2))]
for si, (p0, p1, p2) in enumerate(stems):
    pts = []
    for i in range(9):
        t = i / 8; pts.append(tuple(Vector(A(*p0)) * (1 - t) ** 2 + Vector(A(*p1)) * 2 * t * (1 - t) + Vector(A(*p2)) * t * t))
    put(tube('PlantStem', pts, .011, STEM, seg=6, r_of=lambda t: 1 - .5 * t), pl)
    for j in range(2, 9):
        p = Vector(pts[j]); a = si * 2.1 + j * 2.4 + (.6 if j % 2 else 0); out = Vector((math.cos(a), math.sin(a), .35 + j * .03)).normalized()
        side = Vector((-math.sin(a), math.cos(a), 0))
        L = .2 + .05 * math.sin(j * 1.7 + si) - (.06 if j == 8 else 0)
        put(leaf('PlantLeaf', p, out, side, L, L * .4, (LEAF1, LEAF2, LEAF3)[(j + si) % 3] if j < 8 else LEAF3, fold=.3, curl=.35), pl)
    put(cone('PlantBud', .012, .002, .07, Vector(pts[-1]) + Vector((0, 0, .03)), LEAF3, verts=5), pl)

GLAZE, GLAZED, POTHOS, POTHOSY = mat('PotGlaze', 0x5F7F8E, .35), mat('PotGlazeDark', 0x3E5A68, .4), mat('PothosLeaf', 0x3F7A3E, .6), mat('PothosLeafGold', 0x9CB24E, .6)
x0 = 2.0; A = GA(x0); ps = item('Decor_plantSmall', x0)
put(lathe('SaucerBody', [(.0, 0), (.11, 0), (.12, .02), (.112, .022), (.0, .012)], TERRAD, seg=14, at=A(0, 0, 0)), ps)
put(lathe('PotBody', [(.07, .01), (.085, .02), (.095, .13), (.1, .135), (.1, .15), (.09, .152)], GLAZE, seg=14, at=A(0, 0, 0), bottom=.01), ps)
put(lathe('PotBand', [(.097, .07), (.099, .075), (.099, .085), (.097, .09)], GLAZED, seg=14, at=A(0, 0, 0)), ps)
put(lathe('PotSoil', [(.09, .14), (.0, .145)], SOIL, seg=14, at=A(0, 0, 0)), ps)
# heart-shaped leaves: a crown of upright ones and four vines spilling over the rim and down the side
for k in range(15):
    a = k * 2.4; r = .02 + (k % 3) * .02
    b = Vector(A(math.cos(a) * r, .145, math.sin(a) * r)); d = Vector((math.cos(a) * .6, math.sin(a) * .6, 1))
    put(leaf('PothosLeaf', b, d, Vector((-math.sin(a), math.cos(a), 0)), .085 + (k % 3) * .015, .042, POTHOS if k % 4 else POTHOSY, fold=.2, curl=.4, n=5), ps)
for v in range(4):
    a = v * 1.57 + .4; pts = []
    for i in range(10):
        t = i / 9; rr = .06 + .08 * min(1, t * 1.6) + .06 * max(0, t - .6); y = max(.012, .15 + .02 * math.sin(t * 3) - max(0, t - .3) * .4)   # over the rim and down onto the sill, never through it
        pts.append(A(math.cos(a + t * .5) * rr, y, math.sin(a + t * .5) * rr))
    put(tube('PothosVine', pts, .0035, STEM, seg=5), ps)
    for i in range(2, 10, 2):
        p = Vector(pts[i]); aa = a + i * .05
        put(leaf('PothosLeaf', p, Vector((math.cos(aa), math.sin(aa), .15 if p.z < .05 else -.35)), Vector((-math.sin(aa), math.cos(aa), 0)), .06, .03, POTHOS if (i + v) % 3 else POTHOSY, fold=.2, curl=.25, n=5), ps)

# ======================================================================================================== bookshelf
x0 = 4.0; A = GA(x0); bk = item('Decor_books', x0)
SH, SHD = mat('BookShelfWood', 0x7A4A2B, .75), mat('BookShelfWoodDark', 0x55331F, .8)
PAGES, GILT = mat('BookPages', 0xEEE2C6, .9), mat2('BookGilt', 0xD9B055, .35, .6)
COVERS = [mat('BookRed', 0x8E3B35, .7), mat('BookGreen', 0x3F5E4A, .7), mat('BookBlue', 0x2F4A6B, .7), mat('BookOchre', 0xC9963E, .7), mat('BookPlum', 0x6D4C7D, .7), mat('BookRust', 0xA45A32, .7), mat('BookNavy', 0x22304A, .7), mat('BookTan', 0xB49A72, .75)]
BL, BD = .66, .2   # board length (x) and depth (z, out from the wall)
put(box('ShelfBoard', GS(BL, .028, BD), A(0, .014, BD / 2), SH, bevel=.006), bk)
put(box('ShelfLip', GS(BL, .012, .012), A(0, .034, BD - .006), SHD, bevel=.003), bk)
for sx in (-1, 1):   # carved brackets: an S-curve under the board, screwed to the wall
    bx = sx * (BL / 2 - .08)
    side = [(.0, 0), (.0, -.16), (.03, -.16), (.04, -.12), (.08, -.075), (.13, -.045), (.178, -.03), (.18, 0)]
    vs = list(side)
    # the bracket is a profile in the (z out, y) plane, extruded 24 mm in x
    n = len(vs); verts = [(bx - .012, -d_, h) for d_, h in vs] + [(bx + .012, -d_, h) for d_, h in vs]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    put(obj_from('ShelfBracket', [(x0 + v[0], v[1], v[2]) for v in verts], faces, [SHD]), bk)
    for yy in (-.04, -.12): put(cone('BracketScrew', .006, .006, .006, A(bx, yy, .003), IRON, verts=6, rot=(math.pi / 2, 0, 0)), bk)
# the books: spines out, a gold band near the top and bottom of most, pages showing a little at the top edge
x = -BL / 2 + .04
rows = [(.034, .2, 0), (.03, .17, 1), (.04, .215, 2), (.026, .155, 3), (.036, .19, 4), (.03, .18, 5), (.045, .205, 6), (.028, .16, 7), (.033, .175, 1), (.038, .2, 0)]
for i, (th, h, c) in enumerate(rows):
    if x + th > BL / 2 - .14: break
    dpt = .15 - (i % 3) * .012; cx = x + th / 2; zc = .02 + dpt / 2
    put(box('BookCover', GS(th, h, dpt), A(cx, .028 + h / 2, zc), COVERS[c], bevel=.003), bk)
    put(box('BookPages', GS(th - .008, h - .01, dpt - .006), A(cx, .028 + h / 2 + .002, zc - .004), PAGES), bk)
    if i % 3 != 2:
        for yy in (h * .82, h * .16): put(box('BookBand', GS(th + .002, .007, .004), A(cx, .028 + yy, zc + dpt / 2 + .001), GILT), bk)
    else:
        put(box('BookLabel', GS(th * .7, .03, .003), A(cx, .028 + h * .7, zc + dpt / 2 + .001), PAGES), bk)
    x += th + .002
# one leaning on the last, then a wooden bookend, then two lying flat with a little brass bell on top
lean = math.radians(18); th, h = .03, .185
put(box('BookCover', GS(th, h, .14), (x0 + x + .01 + math.sin(lean) * h / 2, -(.02 + .07), .028 + math.cos(lean) * h / 2), COVERS[3], rot=(0, lean, 0), bevel=.003), bk)
x += .075
put(box('Bookend', GS(.02, .14, .12), A(x + .02, .028 + .07, .09), SHD, bevel=.005), bk)
put(box('BookendFoot', GS(.07, .01, .12), A(x + .005, .033, .09), SHD, bevel=.002), bk)
x += .07
for k, (h, c) in enumerate(((.032, 5), (.026, 2))):
    yb = .028 + (.032 if k else 0)
    put(box('BookCover', GS(.15, h, .11), A(x + .055, yb + h / 2, .1), COVERS[c], rot=(0, 0, k * .12), bevel=.003), bk)
    put(box('BookPages', GS(.14, h - .008, .104), A(x + .057, yb + h / 2, .1 - .004), PAGES, rot=(0, 0, k * .12)), bk)
put(lathe('ShelfCandle', [(.018, 0), (.018, .06)], mat('CandleWax', 0xF3E6C8, .6), seg=10, at=A(x + .06, .028 + .058, .1), top=.06), bk)
put(lathe('ShelfCandleDish', [(.0, 0), (.03, 0), (.032, .008), (.028, .009), (.0, .004)], BRASS, seg=12, at=A(x + .06, .028 + .058, .1)), bk)

# ======================================================================================================== picture frame
x0 = 6.0; A = GA(x0); fr = item('Decor_frame', x0)
FRM, FRMD = mat('FrameWalnut', 0x4A2E1E, .55), mat('FrameWalnutDark', 0x2E1C12, .6)
FW, FH = .62, .46
for (w, h, dx, dy) in ((FW, .07, 0, FH / 2 - .035), (FW, .07, 0, -FH / 2 + .035), (.07, FH, FW / 2 - .035, 0), (.07, FH, -FW / 2 + .035, 0)):
    put(box('FrameBar', GS(w, h, .035), A(dx, dy, .0175), FRM, bevel=.012), fr)
for (w, h, dx, dy) in ((FW - .02, .02, 0, FH / 2 - .01), (FW - .02, .02, 0, -FH / 2 + .01), (.02, FH - .02, FW / 2 - .01, 0), (.02, FH - .02, -FW / 2 + .01, 0)):
    put(box('FrameBead', GS(w, h, .012), A(dx, dy, .038), FRMD, bevel=.004), fr)   # a raised bead round the outside
IW, IH = FW - .14, FH - .14
for (w, h, dx, dy) in ((IW + .02, .012, 0, IH / 2 + .002), (IW + .02, .012, 0, -IH / 2 - .002), (.012, IH + .02, IW / 2 + .002, 0), (.012, IH + .02, -IW / 2 - .002, 0)):
    put(box('FrameGilt', GS(w, h, .012), A(dx, dy, .028), GILT, bevel=.003), fr)   # the gilt slip round the picture
for sx in (-1, 1):
    for sy in (-1, 1): put(ico('FrameRosette', .014, A(sx * (FW / 2 - .035), sy * (FH / 2 - .035), .037), GILT, scale=(1, 1, .45), sub=1), fr)
bpy.ops.mesh.primitive_plane_add(size=1, location=A(0, 0, .024), rotation=(math.pi / 2, 0, 0)); cnv = bpy.context.active_object
cnv.scale = (IW, IH, 1); finish(cnv, 'DecorCanvas', mat('DecorCanvasMat', 0xF2EAD8, .9)); put(cnv, fr)
TW = mat('FrameCord', 0xB49A72, .9)
put(tube('FrameCord', [A(-FW / 2 + .1, FH / 2 - .05, .004), A(0, FH / 2 + .1, .004), A(FW / 2 - .1, FH / 2 - .05, .004)], .0025, TW, seg=4), fr)
put(cone('FrameNail', .006, .006, .03, A(0, FH / 2 + .1, .01), BRASS, verts=6, rot=(math.pi / 2, 0, 0)), fr)

# ======================================================================================================== spice rack
x0 = 8.0; A = GA(x0); sp = item('Decor_spices', x0)
RW, RH, RD = .56, .44, .1
# the back: a board with an arched crest, cut as a flat profile and given a little depth (toward the wall is +Y)
prof = [(-RW / 2, 0), (RW / 2, 0), (RW / 2, RH - .08), (RW * .32, RH - .06)] + [(math.cos(a) * RW * .3, RH - .02 + math.sin(a) * .06) for a in [i / 10 * math.pi for i in range(11)]] + [(-RW * .32, RH - .06), (-RW / 2, RH - .08)]
put(extrude_poly('RackBack', [(x0 + px, pz) for px, pz in prof], .014, WOODL, plane_y=-.014), sp)
put(cone('RackPeg', .012, .012, .02, A(0, RH - .01, .01), WOODD, verts=8, rot=(math.pi / 2, 0, 0)), sp)
for sx in (-1, 1):   # side boards with a curved front edge
    side = [(0, 0), (RD, 0), (RD, .04), (RD * .55, .1), (RD * .5, .2), (RD, .24), (RD, .27), (RD * .5, .34), (0, .36)]
    n = len(side); bx = sx * (RW / 2 - .008)
    verts = [(x0 + bx - .008, -d, h) for d, h in side] + [(x0 + bx + .008, -d, h) for d, h in side]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    put(obj_from('RackSide', verts, faces, [WOOD]), sp)
for yy in (.0, .24):   # two tiers, each with a dowel rail across the front
    put(box('RackTier', GS(RW - .03, .016, RD), A(0, yy + .008, RD / 2), WOOD, bevel=.003), sp)
    put(cone('RackRail', .006, .006, RW - .03, A(0, yy + .06, RD - .01), WOODD, verts=8, rot=(0, math.pi / 2, 0)), sp)
GLASS = mat2('SpiceGlass', 0xCFE3E8, .08, 0, .35)
CORK, LID, LABEL = mat('SpiceCork', 0xB9946A, .9), mat2('SpiceLid', 0xB8B2A6, .4, .6), mat('SpiceLabel', 0xF2E6CC, .9)
FILL = [mat('SpicePaprika', 0xB9402E, .9), mat('SpiceTurmeric', 0xD9A42E, .9), mat('SpiceHerb', 0x6E8B4A, .9), mat('SpiceCinnamon', 0x8A4E2A, .9), mat('SpicePepper', 0x2E2622, .9),
        mat('SpiceSalt', 0xEDEAE2, .9), mat('SpiceClove', 0x5A3424, .9), mat('SpiceSage', 0x8E9E78, .9), mat('SpiceMustard', 0xC9A44A, .9), mat('SpiceNutmeg', 0xA0703E, .9)]
for tier, yy in enumerate((.016, .256)):
    for k in range(5):
        jx = -RW / 2 + .07 + k * (RW - .14) / 4; i = tier * 5 + k; h = .085 + (i % 3) * .012; r = .027
        at = A(jx, yy, RD / 2 + .005)
        put(lathe('SpiceFill', [(r - .003, .004), (r - .003, h * (.55 + (i % 4) * .1))], FILL[i], seg=10, at=at, top=h * (.55 + (i % 4) * .1), bottom=.004), sp)
        put(lathe('SpiceJar', [(r - .004, 0), (r, .006), (r, h - .012), (r - .006, h - .004), (r - .007, h)], GLASS, seg=12, at=at, bottom=0), sp)
        put(lathe('SpiceLabel', [(r + .0008, h * .3), (r + .0008, h * .55)], LABEL, seg=12, at=at), sp)
        if i % 2: put(lathe('SpiceCork', [(r - .007, h - .006), (r - .005, h + .016), (.0, h + .018)], CORK, seg=10, at=at), sp)
        else: put(lathe('SpiceLid', [(r - .005, h - .004), (r + .002, h - .002), (r + .002, h + .012), (.0, h + .013)], LID, seg=12, at=at), sp)

# ======================================================================================================== gramophone
x0 = 10.0; A = GA(x0); gr = item('Decor_gramophone', x0)
CASE, CASED, FELT, VINYL, RLABEL = mat('GramCase', 0x6A3A22, .5), mat('GramCaseDark', 0x3E2214, .55), mat('GramFelt', 0x2E5A3C, 1.0), mat2('GramVinyl', 0x141414, .25), mat('GramLabel', 0xB8322A, .7)
HORN, HORNIN = mat2('GramHorn', 0xC9A04F, .3, .75), mat('GramHornInside', 0x5A2A1A, .6)
TT = .6   # table height
put(box('GramTableTop', GS(.52, .04, .44), A(0, TT - .02, 0), WOOD, bevel=.01), gr)
put(box('GramTableApron', GS(.46, .07, .38), A(0, TT - .075, 0), WOODD, bevel=.006), gr)
for sx in (-1, 1):
    for sz in (-1, 1):
        put(lathe('GramTableLeg', [(.022, 0), (.018, .05), (.024, .12), (.016, .3), (.022, .42), (.026, .5), (.026, .53)], WOOD, seg=8, at=A(sx * .2, 0, sz * .16)), gr)
put(box('GramShelf', GS(.44, .02, .34), A(0, .14, 0), WOODD, bevel=.004), gr)
for k, c in enumerate((0, 2, 5)):   # records in their sleeves on the shelf below
    put(box('GramSleeve', GS(.3, .3, .008), A(-.03 + k * .012, .15 + .15, -.06 + k * .02), COVERS[c], rot=(math.radians(-8), 0, 0)), gr)
put(box('GramBox', GS(.34, .14, .3), A(0, TT + .07, .0), CASE, bevel=.012), gr)
put(box('GramBoxBase', GS(.37, .025, .33), A(0, TT + .0125, .0), CASED, bevel=.006), gr)
put(box('GramBoxLid', GS(.35, .015, .31), A(0, TT + .147, .0), CASED, bevel=.005), gr)
for sx in (-1, 1):
    for sz in (-1, 1): put(box('GramCorner', GS(.02, .14, .02), A(sx * .17, TT + .07, sz * .15), BRASS, bevel=.004), gr)
put(box('GramPlate', GS(.09, .03, .004), A(0, TT + .08, .152), BRASS, bevel=.002), gr)
put(lathe('GramPlatter', [(.0, 0), (.125, 0), (.13, .006), (.0, .008)], FELT, seg=24, at=A(-.02, TT + .155, .02)), gr)
rec = empty('Record', A(-.02, TT + .163, .02)); put(rec, gr)
put(lathe('GramDisc', [(.006, 0), (.12, 0), (.12, .003), (.006, .003)], VINYL, seg=24, at=A(-.02, TT + .163, .02)), rec)
put(lathe('GramDiscLabel', [(.006, .0032), (.04, .0032)], RLABEL, seg=16, at=A(-.02, TT + .163, .02)), rec)
put(box('GramDiscMark', GS(.02, .001, .006), A(-.02 + .03, TT + .1665, .02), mat('GramLabelInk', 0xF2E6CC, .7)), rec)   # so the spin shows
put(lathe('GramSpindle', [(.004, 0), (.004, .02), (.0, .022)], BRASS, seg=6, at=A(-.02, TT + .163, .02)), gr)
# the horn: a brass neck rising from the back right, bending forward, and a flaring bell of eight petals facing the room
neck = [A(.11, TT + .15, -.1), A(.12, TT + .26, -.11), A(.1, TT + .36, -.08), A(.05, TT + .42, -.02), A(.0, TT + .44, .04)]
put(tube('GramNeck', neck, .016, HORN, seg=10, r_of=lambda t: 1 + t * .5), gr)
put(lathe('GramArmBase', [(.022, 0), (.02, .02), (.012, .03)], HORN, seg=10, at=A(.11, TT + .15, -.1)), gr)
put(tube('GramTonearm', [A(.11, TT + .17, -.1), A(.06, TT + .175, -.02), A(.02, TT + .172, .06)], .006, HORN, seg=6), gr)
put(box('GramSoundbox', GS(.04, .02, .04), A(.02, TT + .17, .07), HORN, bevel=.006), gr)
# bell: a lathe along its own axis, then aimed forward and a touch up
L, NB = .3, 24
bell_prof = [(.024 + .16 * (t ** 2.2), t * L) for t in [i / 10 for i in range(11)]]
bell = lathe('GramBell', bell_prof, HORN, seg=NB, at=(0, 0, 0), wobble=lambda a, i: 1 + .09 * (i / 10) ** 2 * abs(math.cos(a * 4)), smooth=True)
inner = lathe('GramBellIn', [(r * .96, z + .004) for r, z in bell_prof[2:]], HORNIN, seg=NB, at=(0, 0, 0), wobble=lambda a, i: 1 + .09 * ((i + 2) / 10) ** 2 * abs(math.cos(a * 4)), smooth=True)
rim = lathe('GramBellRim', [(.184, L - .002), (.192, L + .004), (.184, L + .008)], HORN, seg=NB, at=(0, 0, 0), wobble=lambda a, i: 1 + .09 * abs(math.cos(a * 4)))
for o in (bell, inner, rim): put(place(o, (math.radians(62), 0, 0), A(.0, TT + .43, .05)), gr)
put(place(lathe('GramCrankHub', [(.018, 0), (.018, .01)], BRASS, seg=8), (0, math.pi / 2, 0), A(.17, TT + .08, .02)), gr)
put(tube('GramCrank', [A(.18, TT + .08, .02), A(.21, TT + .08, .02), A(.21, TT + .03, .03)], .005, IRON, seg=6), gr)
put(lathe('GramCrankKnob', [(.008, 0), (.01, .01), (.008, .03), (.0, .032)], WOODD, seg=8, at=A(.21, TT + .03, .03)), gr)

# ======================================================================================================== wall clock
x0 = 12.0; A = GA(x0); ck = item('Decor_clock', x0)
FACE, INK = mat('ClockFace', 0xF4E8D4, .8), mat('ClockInk', 0x2B1D14, .5)
CR = .2
# round case: a turned wooden ring with a bevelled front, a brass bezel round the glass line
put(place(lathe('ClockCase', [(.0, 0), (CR + .04, 0), (CR + .045, .02), (CR + .04, .05), (CR + .02, .065), (CR + .005, .06), (CR, .055)], WOOD, seg=28), (math.pi / 2, 0, 0), A(0, 0, 0)), ck)
put(place(lathe('ClockBezel', [(CR - .002, .056), (CR + .01, .058), (CR + .01, .064), (CR - .002, .066)], BRASS, seg=28), (math.pi / 2, 0, 0), A(0, 0, 0)), ck)
put(place(lathe('ClockFace', [(CR, .056), (.0, .056)], FACE, seg=28), (math.pi / 2, 0, 0), A(0, 0, 0)), ck)
FZ = .057   # the face's front, in game z
for k in range(60):   # minute dots, longer hour bars, heavier at 12 / 3 / 6 / 9
    a = k / 60 * 2 * math.pi; s, c = math.sin(a), math.cos(a)
    if k % 5:
        put(box('ClockTick', GS(.004, .01, .002), A(s * (CR - .018), c * (CR - .018), FZ + .001), INK, rot=(0, -a, 0)), ck)
    else:
        L_ = .03 if k % 15 == 0 else .02
        put(box('ClockHourMark', GS(.012 if k % 15 == 0 else .008, L_, .002), A(s * (CR - .02 - L_ / 2), c * (CR - .02 - L_ / 2), FZ + .001), INK, rot=(0, -a, 0)), ck)
for k, word in ((0, 'XII'), (3, 'III'), (6, 'VI'), (9, 'IX')):
    a = k / 12 * 2 * math.pi
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    t.data.body = word; t.data.size = .045; t.data.extrude = .0008; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'; t.data.resolution_u = 2
    bpy.ops.object.convert(target='MESH'); t.name = 'ClockNumeral'
    t.rotation_euler = (math.pi / 2, 0, 0); t.location = A(math.sin(a) * (CR - .085), math.cos(a) * (CR - .085), FZ + .001)
    t.data.materials.clear(); t.data.materials.append(INK); select_only(t); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True); put(t, ck)
def hand(name, L, w, tail, z):
    h = empty(name, A(0, 0, z)); put(h, ck)
    pts = [(0, -tail), (w, 0), (w * .6, L * .7), (w * 1.4, L * .74), (0, L), (-w * 1.4, L * .74), (-w * .6, L * .7), (-w, 0)]
    put(obj_from(name + 'Blade', [A(px, py, z) for px, py in pts] + [A(px, py, z + .003) for px, py in pts],
                 [tuple(range(8))[::-1], tuple(range(8, 16))] + [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)], [INK]), h)
hand('ClockHour', .1, .007, .02, FZ + .004)
hand('ClockMin', .155, .005, .025, FZ + .009)
put(place(lathe('ClockPin', [(.01, 0), (.01, .006), (.0, .008)], BRASS, seg=8), (math.pi / 2, 0, 0), A(0, 0, FZ + .012)), ck)
# a little pendulum case hung under it: a box with a glass front and a brass bob behind
put(box('ClockDrop', GS(.16, .26, .05), A(0, -CR - .13, .025), WOOD, bevel=.008), ck)
put(box('ClockDropWindow', GS(.1, .17, .004), A(0, -CR - .14, .052), mat('ClockDropBack', 0x2A1A12, .8)), ck)
put(box('ClockDropFinial', GS(.05, .03, .04), A(0, -CR - .275, .025), WOODD, bevel=.008), ck)
pd = empty('ClockPendulum', A(0, -CR - .05, .058)); put(pd, ck)
put(box('ClockRod', GS(.006, .14, .003), A(0, -CR - .12, .058), BRASS), pd)
put(place(lathe('ClockBob', [(.0, 0), (.028, 0), (.03, .004), (.0, .006)], BRASS, seg=14), (math.pi / 2, 0, 0), A(0, -CR - .19, .06)), pd)

# ======================================================================================================== cat bed
x0 = 14.0; A = GA(x0); cb = item('Decor_catbed', x0)
PLUSH, PLUSHD, CUSH, BLANK, BLANKS = mat('CatBedPlush', 0xB4527A, .95), mat('CatBedBase', 0x7E3A58, .95), mat('CatBedCushion', 0xF1E8D8, .95), mat('CatBedBlanket', 0x557A8C, .95), mat('CatBedBlanketStripe', 0xE8DCC7, .95)
put(lathe('CatBedBase', [(.0, 0), (.4, 0), (.44, .02), (.45, .05), (.0, .05)], PLUSHD, seg=24, at=A(0, 0, 0)), cb)
# the bolster: a plump rolled rim, puffed into soft segments like a stitched pillow, lower at the front for a doorway
seg = 32; ring_r, tube_r = .36, .1; vs, fs = [], []
for i in range(seg):
    a = i / seg * 2 * math.pi; puff = 1 + .08 * math.cos(a * 8) ** 2; front = 1 - .38 * max(0, math.cos(a + math.pi / 2)) ** 3
    for j in range(10):
        b = j / 10 * 2 * math.pi; r = tube_r * puff
        rr = ring_r + math.cos(b) * r; zz = .05 + (r + math.sin(b) * r) * front
        vs.append((x0 + math.cos(a) * rr, math.sin(a) * rr, zz))
for i in range(seg):
    for j in range(10): fs.append((i * 10 + j, ((i + 1) % seg) * 10 + j, ((i + 1) % seg) * 10 + (j + 1) % 10, i * 10 + (j + 1) % 10))
put(obj_from('CatBedRim', vs, fs, [PLUSH], smooth=True), cb)
put(blob('CatBedCushion', [{'co': A(0, .09, 0), 'r': .2, 'size': (1.45, 1.45, .32)}], CUSH, res=.02, ratio=.6), cb)
for k in range(8):   # tufting buttons in a ring on the cushion
    a = k / 8 * 2 * math.pi; put(ico('CatBedTuft', .008, A(math.cos(a) * .14, .118, math.sin(a) * .14), PLUSHD, scale=(1, .5, 1), sub=1), cb)
for k in range(3):   # a little folded blanket draped over the back of the rim
    put(box('CatBedBlanket', GS(.36, .02, .2), A(.02 + k * .005, .19 + k * .018, -.3 + k * .008), BLANK, rot=(math.radians(-14), 0, 0), bevel=.008), cb)
    put(box('CatBedBlanketStripe', GS(.362, .006, .022), A(.02 + k * .005, .2 + k * .018, -.23 + k * .008), BLANKS, rot=(math.radians(-14), 0, 0)), cb)
put(ico('CatToyMouse', .03, A(.24, .07, .32), mat('CatToyGrey', 0x9A928A, .95), scale=(1.5, 1, .9), sub=1), cb)
put(tube('CatToyTail', [A(.2, .06, .33), A(.15, .055, .36), A(.12, .055, .34)], .003, mat('CatToyPink', 0xD88A8A, .8), seg=4), cb)

# ======================================================================================================== curtains
x0 = 16.0; A = GA(x0); ct = item('Decor_curtains', x0)
CUR, CURD, VAL = mat('Curtain', 0xA8432F, .95), mat('CurtainD', 0x7E2E22, .95), mat('Valance', 0xA8432F, .95)
W = 1.3; HALF = W / 2 + .2; DROP = 1.22
put(cone('CurtainRod', .012, .012, W + .5, A(0, 0, 0), IRON, verts=8, rot=(0, math.pi / 2, 0)), ct)
for sx in (-1, 1):
    put(ico('CurtainFinial', .025, A(sx * (W / 2 + .26), 0, 0), IRON, scale=(1.2, 1, 1), sub=1), ct)
    put(box('CurtainBracket', GS(.02, .02, .22), A(sx * (W / 2 + .18), .0, -.11), IRON, bevel=.004), ct)   # reaches back past the deep sill to the logs
# the panels: pleated cloth hung from rings, flaring a touch toward the hem, origin at the rod's outer end
def panel(name, sx):
    pv = empty(name, A(sx * (W / 2 + .22), 0, 0)); put(pv, ct)
    nx, ny = 28, 10; vs, fs, fm = [], [], []
    for j in range(ny + 1):
        v = j / ny; y = -.03 - v * DROP
        for i in range(nx + 1):
            u = i / nx; xx = sx * (W / 2 + .22) - sx * u * HALF
            z = .035 * math.sin(u * math.pi * 12) * (1 + .35 * v) + .01 * math.sin(v * 5 + u * 3)
            vs.append(A(xx, y, z))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i; fs.append((a, a + 1, a + nx + 2, a + nx + 1) if sx < 0 else (a + 1, a, a + nx + 1, a + nx + 2)); fm.append(1 if j == ny - 1 else 0)
    put(obj_from(name + 'Cloth', vs, fs, [CUR, CURD], face_mat=lambda f: fm[f], smooth=True), pv)
    for k in range(8):   # rings on the rod
        put(torus('CurtainRing', .02, .004, A(sx * (W / 2 + .22) - sx * (k + .5) / 8 * HALF, 0, 0), IRON, rot=(0, math.pi / 2, 0), seg=10, ring=4), pv)
panel('CurtL', -1); panel('CurtR', 1)
# a box-pleated valance in front of the rod
nx = 40; vs, fs = [], []
for j in range(3):
    y = .07 - j * .1
    for i in range(nx + 1):
        u = i / nx; xx = -W / 2 - .3 + u * (W + .6); scal = .01 * math.sin(u * math.pi * 10) ** 2 + (j == 2) * .025 * abs(math.sin(u * math.pi * 5))
        vs.append(A(xx, y + (j == 2) * .025 * math.cos(u * math.pi * 10), .05 + scal))
for j in range(2):
    for i in range(nx):
        a = j * (nx + 1) + i; fs.append((a, a + 1, a + nx + 2, a + nx + 1))
put(obj_from('ValanceCloth', vs, fs, [VAL], smooth=True), ct)
put(box('ValanceBoard', GS(W + .62, .02, .07), A(0, .075, .015), WOODD, bevel=.004), ct)

# ======================================================================================================== wood sled
x0 = 19.0; A = GA(x0); ws = item('Decor_woodsled', x0)
RUN, DECK, DECKL, ROPE = mat('SledRunnerIron', 0x34302C, .45), mat('SledDeck', 0x8A5A36, .8), mat('SledDeckLight', 0xA8794A, .8), mat('SledRope', 0xC8B27E, .95)
SR = .24   # half the runner spacing
for sx in (-1, 1):
    pts = [A(sx * SR, .03, -.5 + i * .095) for i in range(10)] + [A(sx * SR, .15 - math.cos(a) * .12, .36 + math.sin(a) * .12) for a in [k / 7 * math.radians(200) for k in range(1, 8)]]   # a smooth curl up and back over the front
    put(tube('SledRunner', pts, .02, RUN, seg=6), ws)
    put(tube('SledRunnerWood', [A(sx * SR, .07, -.5), A(sx * SR, .07, .36), A(sx * SR, .1, .44)], .025, DECK, seg=6), ws)
    for z in (-.38, -.05, .28):   # knees from runner to deck
        put(box('SledKnee', GS(.04, .09, .04), A(sx * SR, .12, z), DECK, bevel=.006), ws)
for k in range(9):
    put(box('SledSlat', GS(.56, .022, .085), A(0, .175, -.42 + k * .1), DECKL if k % 2 else DECK, bevel=.005), ws)
for z in (-.32, .3):   # bunks across the deck with stakes, so a load of logs can't roll off
    put(box('SledBunk', GS(.6, .05, .06), A(0, .21, z), DECK, bevel=.008), ws)
    for sx in (-1, 1):
        put(box('SledStake', GS(.04, .3, .04), A(sx * .28, .33, z), DECK, bevel=.006), ws)
        put(box('SledStakeBand', GS(.046, .025, .046), A(sx * .28, .25, z), IRON, bevel=.003), ws)
        put(cone('SledStakeCap', .028, .018, .02, A(sx * .28, .49, z), DECKL, verts=6), ws)
for sx in (-1, 1): put(torus('SledEye', .02, .005, A(sx * .2, .19, .45), IRON, rot=(math.pi / 2, 0, 0), seg=10, ring=4), ws)
put(tube('SledRope', [A(-.2, .19, .45), A(-.14, .1, .6), A(-.02, .025, .74), A(.14, .02, .8), A(.26, .02, .72), A(.24, .08, .58), A(.2, .19, .45)], .009, ROPE, seg=5), ws)

# ======================================================================================================== reading lamp
# The fireside nook's floor lamp at the armchair's elbow (1.0 built it from three cylinders): a weighted, turned walnut
# base with a brass ring, a turned pole with brass collars, a brass fitter and bulb, a pleated cream drum shade with
# red trim, a pull chain with a bead, and an acorn finial. "LampShade" and "LampBulb" glow in the game.
x0 = 21.0; A = GA(x0); lp = item('Decor_lamp', x0)
SHADE, TRIM, BULB = mat('LampShade', 0xF2D49A, .9), mat('LampTrim', 0x8E2A26, .8), mat('LampBulb', 0xFFE2A8, .3)
put(lathe('LampBase', [(.0, 0), (.15, 0), (.152, .012), (.145, .026), (.12, .04), (.08, .052), (.05, .07), (.04, .085), (.0, .09)], WOODD, seg=24, at=A(0, 0, 0), smooth=True), lp)
put(lathe('LampBaseRing', [(.151, .013), (.155, .018), (.151, .023)], BRASS, seg=24, at=A(0, 0, 0)), lp)
pole = [(.026, .085), (.03, .1), (.02, .13), (.018, .3), (.022, .5), (.017, .7), (.016, .95), (.02, 1.08), (.016, 1.15)]
put(lathe('LampPole', pole, WOOD, seg=12, at=A(0, 0, 0), smooth=True), lp)
for y in (.115, .52, 1.085):   # brass collars along the pole
    put(lathe('LampCollar', [(.021, y - .008), (.027, y), (.021, y + .008)], BRASS, seg=12, at=A(0, 0, 0)), lp)
put(lathe('LampFitter', [(.016, 1.15), (.02, 1.16), (.02, 1.2), (.014, 1.215)], BRASS, seg=12, at=A(0, 0, 0)), lp)
put(lathe('LampBulb', [(.0, 1.212), (.018, 1.22), (.03, 1.245), (.028, 1.27), (.016, 1.29), (.0, 1.296)], BULB, seg=12, at=A(0, 0, 0), smooth=True), lp)
for k in range(3):   # the harp's spider arms holding the shade
    a = k / 3 * 2 * math.pi
    put(tube('LampSpider', [A(math.cos(a) * .012, 1.37, math.sin(a) * .012), A(math.cos(a) * .1, 1.385, math.sin(a) * .1)], .003, BRASS, seg=5), lp)
ST, SB_, SH_ = 1.395, 1.2, .195   # shade top, bottom and height
pleat = lambda a, i: 1 + .03 * abs(math.cos(a * 12))   # 24 soft pleats
shade = [(.17 - .06 * t, SB_ + SH_ * t) for t in (0, .25, .5, .75, 1)]
put(lathe('LampShadeOut', shade, SHADE, seg=48, at=A(0, 0, 0), wobble=pleat), lp)
put(lathe('LampShadeIn', [(r - .004, z) for r, z in shade][::-1], SHADE, seg=48, at=A(0, 0, 0), wobble=pleat), lp)
for r, z in ((.172, SB_), (.112, ST)):   # trim bands at both rims
    put(lathe('LampTrimBand', [(r * 1.03, z - .006), (r * 1.05, z), (r * 1.03, z + .006)], TRIM, seg=48, at=A(0, 0, 0), wobble=pleat), lp)
put(lathe('LampFinial', [(.0, 1.385), (.01, 1.39), (.016, 1.41), (.012, 1.43), (.004, 1.445), (.0, 1.45)], BRASS, seg=10, at=A(0, 0, 0), smooth=True), lp)
put(tube('LampChain', [A(.02, 1.21, 0), A(.024, 1.15, .004), A(.026, 1.09, .004)], .0016, BRASS, seg=4), lp)
put(lathe('LampChainBead', [(.0, -.012), (.007, -.006), (.007, .0), (.0, .006)], BRASS, seg=8, at=A(.026, 1.085, .004)), lp)

def melt_collar(name, R, top, drips, m, place):
    """Melted wax round a candle's rim: a thin shell hugging the side from the lip down, deeper where it runs, so each
    drip is a flat tongue of wax flowing out of the rim with a rounded end, thickest just above its tip. drips:
    [(angle, length, half-width in radians)]. place(angle, r, z) -> a vertex position."""
    NA, NV = 96, 14
    def depth(a):
        d = .005
        for (a0, L, w) in drips:
            u = math.atan2(math.sin(a - a0), math.cos(a - a0)) / w
            if abs(u) < 1: d += L * (1 - u * u) ** .6
        return d
    vs, fs = [], []
    for i in range(NA):
        a = i / NA * 2 * math.pi; D = depth(a)
        vs.append(place(a, R * .86, top + .0015))                      # over the lip, toward the pool
        for j in range(NV + 1):
            v = j / NV; th = .0028 * (.55 + .7 * v ** 2) * math.sqrt(max(0, 1 - v ** 10))
            vs.append(place(a, R + th, top + .001 - v * D))
    C = NV + 2
    for i in range(NA):
        for j in range(C - 1):
            a0, a1 = i * C + j, ((i + 1) % NA) * C + j
            fs.append((a0, a0 + 1, a1 + 1, a1))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p_ in o.data.polygons: p_.use_smooth = True
    return o

# ---- mantel and windowsill candles: chubby church candles in three heights on little brass saucers, each with a melted
#      lip, a pool, a few wax runs and a curled wick (Decor_candleS/M/L, .12/.15/.18 m of wax). Decor_flame is the flame
#      the game sets on any wick: a teardrop "Flame" round a brighter "FlameCore", origin at the wick tip.
import random as _crnd
WAXC, WAXD, WICK = mat('CandleWax', 0xF4E6C6, .6), mat('CandleDrip', 0xF8EDD6, .55), mat('CandleWick', 0x1F1A18, .8)
def join_as(objs, name):
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name; return j
for k_, (nm, H) in enumerate((('Decor_candleS', .12), ('Decor_candleM', .15), ('Decor_candleL', .18))):
    x0 = 24.0 + k_ * .4; A = GA(x0); cn = item(nm, x0); parts = []
    parts.append(lathe('CandleSaucer', [(.0, 0), (.042, 0), (.05, .004), (.052, .01), (.047, .012), (.04, .007), (.0, .007)], BRASS, seg=28, at=A(0, 0, 0)))
    R = .03 + H * .04
    prof = [(.0, .007), (R, .007), (R * 1.02, .02), (R * 1.02, H - .012), (R * .98, H - .004), (R * .88, H + .002), (R * .74, H - .001), (R * .45, H - .006), (.0, H - .007)]
    parts.append(lathe('CandleBody', prof, WAXC, seg=30, at=A(0, 0, 0), smooth=True))
    rs = _crnd.Random(7 + k_)
    drips = [(rs.uniform(0, 2 * math.pi), rs.uniform(.015, .03 + H * .25), rs.uniform(.2, .32)) for d in range(4 + k_)]
    parts.append(melt_collar('CandleMelt', R * 1.02, H - .004, drips, WAXD, lambda a, r, z: A(math.cos(a) * r, z, math.sin(a) * r)))
    parts.append(tube('CandleWick', [A(0, H - .007, 0), A(.001, H + .004, 0), A(.004, H + .011, 0)], .0013, WICK, seg=5))
    for o in parts: select_only(o); bpy.ops.object.shade_smooth()
    put(join_as(parts, nm + '_mesh'), cn)
    put(empty('Wick', A(.004, H + .011, 0)), cn)
x0 = 25.6; A = GA(x0); fl = item('Decor_flame', x0)
FLAME, FCORE = mat('Flame', 0xFFB84A, .3), mat('FlameCore', 0xFFF2C8, .3)
put(lathe('Flame', [(.0, -.002), (.007, .002), (.011, .01), (.01, .02), (.006, .03), (.002, .038), (.0, .042)], FLAME, seg=12, at=A(0, 0, 0), smooth=True), fl)
put(lathe('FlameCore', [(.0, .0), (.004, .004), (.005, .01), (.003, .017), (.0, .021)], FCORE, seg=10, at=A(0, 0, 0), smooth=True), fl)

# ---- the mantel garland: a full pine rope swagged in four drapes between five red velvet bows, thick with needle sprigs
#      in three greens, cranberry clusters, little pinecones at the low points and a few gold beads. Origin at the middle
#      bow's knot; it spans x -1.35..1.35 and hangs toward -y, lying against the mantel front (+z out).
x0 = 27.0; A = GA(x0); ga = item('Decor_garland', x0)
GN = [mat('GarlandNeedle%d' % i, c, .9) for i, c in enumerate((0x2F5D3A, 0x3B6E47, 0x24492E))]
BOWR, BOWD, BERRYR, CONE, GOLD = mat('GarlandBow', 0xB0262A, .55), mat('GarlandBowDark', 0x861C20, .6), mat('GarlandBerry', 0xC8312B, .35), mat('GarlandCone', 0x6B4528, .85), mat('GarlandGold', 0xD9B04A, .3)
ANCH = [-1.35, -.675, 0.0, .675, 1.35]; SAG = .11
def rope(t):   # t 0..1 across the mantel -> a point on the swag
    xx = -1.35 + t * 2.7; seg_ = min(3, int(t * 4)); f = t * 4 - seg_
    return Vector((xx, -SAG * math.sin(math.pi * f), 0))
gr = random.Random(11) if 'random' in globals() else __import__('random').Random(11)
vs, fs, fm = [], [], []
N = 260
for i in range(N + 1):
    c = rope(i / N)
    for j in range(7):   # needle sprigs: thin four-sided spikes bristling round the rope, more of them toward the front
        a = gr.uniform(-math.pi * .9, math.pi * .9); u = Vector((0, math.cos(a), math.sin(a)))
        d = (u + Vector((gr.uniform(-.6, .6), gr.uniform(-.2, .2), 0))).normalized()
        L = gr.uniform(.045, .075); w = .006
        base = c + u * .012; tip = base + d * L
        side = d.cross(Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))).normalized(); up_ = d.cross(side).normalized()
        b0 = len(vs)
        for (s1, s2) in ((1, 0), (0, 1), (-1, 0), (0, -1)): vs.append(tuple(base + side * w * s1 + up_ * w * s2))
        vs.append(tuple(tip))
        for q in range(4): fs.append((b0 + q, b0 + (q + 1) % 4, b0 + 4)); fm.append(gr.randrange(3))
me = bpy.data.meshes.new('GarlandNeedles'); me.from_pydata([A(*v) for v in vs], [], fs); me.update()
needles = bpy.data.objects.new('GarlandNeedles', me); coll().objects.link(needles)
for m_ in GN: needles.data.materials.append(m_)
for pi_, p_ in enumerate(needles.data.polygons): p_.material_index = fm[pi_]
parts = [needles, tube('GarlandRope', [A(*rope(i / 80)) for i in range(81)], .022, GN[2], seg=8)]
for i in range(28):   # cranberry clusters, three berries each
    c = rope(gr.uniform(.02, .98)); a = gr.uniform(-1.2, 1.2)
    for b in range(3):
        o = Vector((gr.uniform(-.015, .015), math.cos(a) * .04 + gr.uniform(-.01, .01), math.sin(a) * .03 + .035))
        parts.append(ico('GarlandBerry', .011, A(*(c + o)), BERRYR, sub=1))
for i in range(14):   # gold beads
    c = rope(gr.uniform(.03, .97)); parts.append(ico('GarlandBead', .008, A(c.x, c.y + .02, .045), GOLD, sub=1))
for f in (.125, .375, .625, .875):   # a pinecone pair at each low point
    c = rope(f)
    for sd in (-1, 1):
        cp = c + Vector((sd * .03, -.045, .03))
        for r_ in range(5):   # stacked scale rings, widest a third of the way down
            rr = .018 * math.sin(math.pi * (r_ + .6) / 5.6) + .004
            parts.append(lathe('GarlandCone', [(.0, -.006), (rr, -.002), (rr * .7, .006), (.0, .008)], CONE, seg=7, at=A(cp.x, cp.y - r_ * .011, cp.z)))
for xx in ANCH:   # velvet bows: two loops, two forked tails and a knot
    c = Vector((xx, .01, .03))
    for sd in (-1, 1):
        lp = torus('GarlandBowLoop', .03, .011, A(c.x + sd * .034, c.y + .004, c.z), BOWR, rot=(math.pi / 2, sd * .45, 0), seg=12, ring=6)
        lp.scale = (1.0, 1.0, .65); parts.append(lp)
        parts.append(box('GarlandBowTail', (.022, .006, .085), A(c.x + sd * .022, c.y - .055, c.z - .004), BOWD, rot=(math.radians(-8), 0, sd * .3), bevel=.002))
    parts.append(ico('GarlandBowKnot', .016, A(c.x, c.y, c.z + .006), BOWR, scale=(1.1, 1.0, .9), sub=2))
put(join_as(parts, 'GarlandAll'), ga)

# ======================================================================================================== export
VIEW = {'Decor_gramophone': (1.0, -.55, .25)}
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 520; sc.render.resolution_y = 520
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 50
    bpy.context.view_layer.update()
    for rt in roots:
        objs = [o for o in rt.children_recursive if o.type == 'MESH']
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; size = max((hi - lo).length, .05)
        cam.location = c + Vector(VIEW.get(rt.name, (.5, -1.0, .45))).normalized() * size * 1.9
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects: o.hide_render = False

for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'decor.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('DECOR_OK', len(roots))
