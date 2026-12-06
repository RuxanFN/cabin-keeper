"""
Furniture and trees for Cabin Keeper: armchair, rocking chair, Christmas tree, snowy pine.

  blender.exe -b --factory-startup --python build_furniture.py -- <out_dir> [--preview]

Writes furniture.glb with top-level nodes Item_armchair, Item_rocker, Item_xmastree, Item_pine, Item_snowman.
Chairs face -Y in Blender (the game's +Z) with their backs toward +Y. Fabric uses a material named "Fabric"
so the game can recolour each chair. Christmas lights use materials Bulb1..3, the star uses "Star".
Ornaments and lights are placed by ray casts so they sit on the branches instead of floating.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, 'build_models.py'), encoding='utf8').read().split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(here, 'build_models.py')}
exec(compile(src.replace("ARGS = sys.argv", "ARGS = []\n_ignored = sys.argv"), 'helpers', 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else here
PREVIEW = '--preview' in ARGS
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
M = {k: mat(k, c, r) for k, c, r in [
    ('Fabric', 0x8E3B35, .9), ('Cushion', 0xD9C3A0, .9), ('Wood', 0x6A4128, .7), ('WoodLight', 0x8A5A36, .7), ('Button', 0x3A2418, .6),
    ('Throw', 0xE2C28A, .95), ('ThrowStripe', 0xB9483B, .95),
    ('Pine', 0x2F5D3A, .95), ('PineDark', 0x234A2E, .95), ('Snow', 0xEEF2F8, .9), ('Trunk', 0x4A3222, .9), ('Pot', 0x9C3B2E, .6), ('PotRim', 0xE6D8BE, .6),
    ('Star', 0xFFD36B, .3), ('Bulb1', 0xFFE7A3, .3), ('Bulb2', 0xFFB86B, .3), ('Bulb3', 0xFFF3D1, .3), ('Garland', 0xD9B04A, .3),
    ('OrnRed', 0xC0392B, .3), ('OrnGold', 0xE2B13C, .25), ('OrnBlue', 0x4F7FB8, .3), ('OrnWhite', 0xF4E8D4, .3), ('OrnPink', 0xB4527A, .3),
    ('GiftRed', 0xB9483B, .7), ('GiftGreen', 0x6E8B5B, .7), ('GiftBlue', 0x557A8C, .7), ('GiftCream', 0xE2C28A, .7), ('Ribbon', 0xF4E8D4, .5), ('RibbonRed', 0xC0392B, .5)]}
roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def soft_box(name, size, loc, m, rot=(0, 0, 0), bevel=.04, segs=3):
    o = box(name, size, loc, m, rot=rot)
    mod = o.modifiers.new('bev', 'BEVEL'); mod.width = bevel; mod.segments = segs; mod.limit_method = 'NONE'
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); bpy.ops.object.shade_flat()
    return o
def rod(name, a, b, r, m, verts=8):
    a, b = Vector(a), Vector(b); d = b - a
    o = cone(name, r, r * .9, d.length, tuple((a + b) / 2), m, verts=verts)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return o
def star_cone(name, r, h, z, m, cx=0, n=9, droop=.08, inner=.74, twist=0.0):
    """A cone whose bottom edge zig-zags and droops like real branch tips."""
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    apex = bm.verts.new((cx, 0, z + h))
    mid = []; ring = []
    for i in range(2 * n):
        a = i / (2 * n) * 2 * math.pi + twist
        rr = r if i % 2 == 0 else r * inner
        ring.append(bm.verts.new((cx + math.cos(a) * rr, math.sin(a) * rr, z - (droop if i % 2 == 0 else 0))))
        mr = rr * .55
        mid.append(bm.verts.new((cx + math.cos(a) * mr, math.sin(a) * mr, z + h * .48 - (droop * .4 if i % 2 == 0 else 0))))
    k = 2 * n
    for i in range(k):
        j = (i + 1) % k
        bm.faces.new((apex, mid[i], mid[j]))
        bm.faces.new((mid[i], ring[i], ring[j], mid[j]))
    bm.faces.new(ring[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = False
    return o
def hit_any(objs, origin, direction):
    bpy.context.view_layer.update()
    best = None
    for ob in objs:
        inv = ob.matrix_world.inverted()
        o = inv @ Vector(origin); d = (inv.to_3x3() @ Vector(direction)).normalized()
        ok, loc, nrm, _ = ob.ray_cast(o, d)
        if ok:
            w = ob.matrix_world @ loc; n = (ob.matrix_world.to_3x3() @ nrm).normalized()
            dist = (w - Vector(origin)).length
            if best is None or dist < best[0]: best = (dist, w, n)
    return best

def tube(name, pts, r, m, seg=8):
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1)))
        a = a.normalized() if a.length > 1e-4 else t.orthogonal().normalized()
        b = t.cross(a)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = True
    return o
def smooth(o):
    for p in o.data.polygons: p.use_smooth = True
    return o
def aligned(o, normal):
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(normal).normalized()); return o

# helpers for the chairs: a turned leg profile, a box with a crowned (plump) top, a cloth strip laid along a path
LEG = [(0, .8), (.03, .95), (.08, 1.0), (.12, .82), (.16, 1.08), (.2, 1.08), (.24, .8), (.5, .9), (.66, .84), (.7, 1.1), (.74, 1.1), (.78, .84), (.94, .92), (1, .92)]
def leg(name, a, b, r, m, prof=LEG, seg=10): return turned(name, a, b, [(t, k * r) for t, k in prof], m, seg=seg)
# ---------------------------------------------------------------- armchair: a plump wingback by the fire
# Rolled arms with scrolled front panels and a row of brass nailheads, low wings either side of a tufted back, a crowned
# seat cushion with piping, a deep back cushion, short turned feet. Same footprint and seat height as before
# (cushion top ~.53): the game seats guests on it.
M['Nail'] = mat('Nail', 0xC9A04A, .3)
x = 0
ac = item('Item_armchair', x)
for sx in (-1, 1):
    for sy in (-1, 1): put(leg('ACFoot', (x + sx * .33, sy * .29, 0), (x + sx * .33, sy * .29, .1), .032, M['Wood'],
                               prof=[(0, .7), (.15, .75), (.3, 1.0), (.55, 1.05), (.8, .85), (1, 1.0)]), ac)
put(soft_box('ACBase', (.8, .74, .27), (x, 0, .235), M['Fabric'], bevel=.05), ac)
put(plump('ACCushion', (.56, .6, .13), (x, -.05, .435), M['Cushion'], crown=.028, bevel=.035), ac)
# piping round the cushion's top edge
put(tube('ACPipe', [(x - .28, -.355, .49), (x - .14, -.358, .493), (x, -.36, .494), (x + .14, -.358, .493), (x + .28, -.355, .49)], .009, M['Cushion'], seg=6), ac)
# the back: an upholstered frame leaning back, a rolled top, and a deep tufted cushion in front of it
put(soft_box('ACBack', (.78, .18, .66), (x, .29, .7), M['Fabric'], rot=(-.12, 0, 0), bevel=.07), ac)
put(rod('ACBackRoll', (x - .38, .33, 1.03), (x + .38, .33, 1.03), .085, M['Fabric'], verts=12), ac)
bk = plump('ACBackPillow', (.54, .4, .13), (x, .17, .73), M['Fabric'], crown=.03, bevel=.04, rot=(math.pi / 2 - .2, 0, 0)); put(bk, ac)
for (bxo, bz) in ((-.15, .83), (0, .83), (.15, .83), (-.075, .65), (.075, .65)):
    h_ = hit_any([bk], (x + bxo, -1, bz), (0, 1, 0))
    if h_: put(aligned(ico('ACButton', .016, tuple(h_[1] - h_[2] * .002), M['Button'], scale=(1, 1, .55), sub=1), h_[2]), ac)
# wings: shaped side panels that wrap forward from the back at head height
for sx in (-1, 1):
    put(soft_box('ACWing', (.12, .3, .46), (x + sx * .37, .17, .86), M['Fabric'], rot=(-.12, 0, sx * .2), bevel=.05), ac)
# rolled arms: a padded side, a roll along the top, a scrolled front panel trimmed with nailheads
for sx in (-1, 1):
    ax_ = x + sx * .36
    put(soft_box('ACArm', (.13, .7, .24), (ax_, 0, .47), M['Fabric'], bevel=.045), ac)
    put(rod('ACArmRoll', (ax_ + sx * .015, -.355, .61), (ax_ + sx * .015, .33, .61), .078, M['Fabric'], verts=14), ac)
    put(cone('ACScroll', .088, .088, .03, (ax_ + sx * .015, -.37, .6), M['Fabric'], verts=16, rot=(math.pi / 2, 0, 0)), ac)
    put(soft_box('ACArmFront', (.15, .03, .27), (ax_ + sx * .01, -.37, .43), M['Fabric'], bevel=.012), ac)
    for k in range(13):
        a_ = k / 12 * math.pi * 1.25 - math.pi * .12
        put(ico('ACNail', .0085, (ax_ + sx * .015 + math.cos(a_) * .075 * sx, -.389, .6 + math.sin(a_) * .075), M['Nail'], scale=(1, .5, 1), sub=1), ac)
    for k in range(4): put(ico('ACNail', .0085, (ax_ + sx * .015, -.389, .5 - k * .065), M['Nail'], scale=(1, .5, 1), sub=1), ac)
# a knitted throw folded over the left arm, hanging down the outside
TH_ = M['Throw']
vs, fs = [], []
for i, (px, py, pz) in enumerate([(x - .27, 0, .66), (x - .32, 0, .695), (x - .38, 0, .7), (x - .44, 0, .675), (x - .465, 0, .6), (x - .47, 0, .5), (x - .468, 0, .4), (x - .462, 0, .3)]):
    for j in range(7):
        yy = -.2 + j * .067; wob = .006 * math.sin(i * 1.7 + j * 2.1)
        vs.append((px - (wob if i > 3 else 0), py + yy, pz + (wob if i <= 3 else 0)))
for i in range(7):
    for j in range(6): fs.append((i * 7 + j, i * 7 + j + 1, (i + 1) * 7 + j + 1, (i + 1) * 7 + j))
me = bpy.data.meshes.new('ACThrow'); me.from_pydata(vs, [], fs); me.update()
th_ = bpy.data.objects.new('ACThrow', me); coll().objects.link(th_); th_.data.materials.append(TH_)
sol = th_.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .014; sol.offset = 1
select_only(th_); bpy.ops.object.modifier_apply(modifier=sol.name); bpy.ops.object.shade_smooth()
paint(th_, [(M['ThrowStripe'], lambda c, n: int((c.y + .2) / .045) % 3 == 0)])
put(th_, ac)
for k in range(8):   # a fringe at the hanging end
    fy = -.19 + k * .054
    put(tube('ACFringe', [(x - .465, fy, .3), (x - .466, fy + .004, .27), (x - .462, fy - .003, .245)], .004, TH_, seg=4), ac)

# ---------------------------------------------------------------- rocking chair by the fire
# Bowed runners that curl up at the front, turned legs, a saddle seat on rails, spindle back between turned posts with
# finials and a curved crest rail, arms that sweep out to a rounded paw over turned supports, a tie-on cushion
# ("Fabric": the game recolours it), and a knitted throw folded over the crest and hanging down the back.
x = 1.3
rk = item('Item_rocker', x)
R0 = 1.4
for s in (1, -1):
    pts = []
    for i in range(15):
        yy = -.5 + i * .075
        zz = R0 - math.sqrt(R0 * R0 - yy * yy) + .03
        pts.append((x + s * .28, yy, zz))
    pts.insert(0, (x + s * .28, -.585, .175)); pts.insert(1, (x + s * .28, -.545, .145))   # the bow runs on and lifts gently at the front
    rn = tube('Runner', pts, .024, M['Wood'], seg=8)
    for v in rn.data.vertices: v.co.x = x + s * .28 + (v.co.x - x - s * .28) * .7   # flatter than tall, like a sawn rocker
    put(rn, rk)
    for t in (-.22, .22):
        zr = R0 - math.sqrt(R0 * R0 - t * t) + .03
        put(leg('RLeg', (x + s * .27, t, zr), (x + s * .27, t, .43), .026, M['Wood']), rk)
    put(rod('RStretch', (x + s * .27, -.22, .2), (x + s * .27, .22, .2), .013, M['Wood'], verts=6), rk)
    # back posts: turned, leaning back, a finial on top
    put(leg('RPost', (x + s * .26, .22, .43), (x + s * .27, .36, 1.12), .03, M['Wood'],
            prof=[(0, .9), (.1, 1.0), (.14, .8), (.5, .85), (.8, .8), (.88, 1.0), (.92, .8), (1, .85)]), rk)
    put(ico('RFinial', .034, (x + s * .27, .365, 1.15), M['Wood'], scale=(1, 1, 1.25), sub=2), rk)
    # arm: a board sweeping out a little, a rounded paw at the front, on a turned support
    arm = soft_box('RArm', (.075, .52, .035), (x + s * .315, .0, .675), M['Wood'], bevel=.012)
    bend(arm, lambda c, s=s: Vector((c.x + s * .035 * max(0, -c.y) ** 2 * 6, c.y, c.z + .02 * math.cos(c.y * 4))))
    put(arm, rk)
    put(ico('RArmPaw', .045, (x + s * .335, -.26, .68), M['Wood'], scale=(1.0, 1.0, .5), sub=2), rk)
    put(leg('RArmPost', (x + s * .29, -.22, .43), (x + s * .325, -.23, .665), .02, M['Wood'],
            prof=[(0, 1), (.15, .8), (.45, 1.15), (.6, 1.15), (.85, .8), (1, .9)]), rk)
# the seat: a saddle board with a rounded front edge, on rails
seat = soft_box('RSeat', (.6, .52, .045), (x, 0, .44), M['Wood'], bevel=.016)
bend(seat, lambda c: Vector((c.x, c.y, c.z - .012 * max(0, 1 - (c.x / .3) ** 2) * max(0, 1 - (c.y / .26) ** 2) * (c.z > 0))))
put(seat, rk)
for yy in (-.22, .22): put(rod('RSeatRail', (x - .26, yy, .41), (x + .26, yy, .41), .016, M['Wood'], verts=6), rk)
put(plump('RCushion', (.5, .46, .06), (x, -.02, .49), M['Fabric'], crown=.02, bevel=.025), rk)
for s in (-1, 1):   # the cushion's ties, knotted round the back posts
    px_, py_ = x + s * .26, .225
    put(tube('RTie', [(px_ - s * .03, py_ - .01, .5), (px_ - s * .01, py_ + .012, .505), (px_ + s * .02, py_ + .008, .49), (px_ + s * .03, py_ - .02, .46), (px_ + s * .04, py_ - .03, .43)], .007, M['Fabric'], seg=5), rk)
# the crest rail: curved to the back, a little arched in the middle
crest = soft_box('RTopRail', (.6, .045, .1), (x, .37, 1.075), M['Wood'], rot=(-.15, 0, 0), bevel=.018)
bend(crest, lambda c: Vector((c.x, c.y + .12 * c.x ** 2, c.z + .03 * max(0, 1 - (c.x / .3) ** 2))))   # local coords: soft_box keeps its origin at loc
put(crest, rk)
mid = soft_box('RMidRail', (.56, .035, .045), (x, .272, .62), M['Wood'], rot=(-.15, 0, 0), bevel=.01)
bend(mid, lambda c: Vector((c.x, c.y + .12 * c.x ** 2, c.z))); put(mid, rk)
for i in range(7):   # spindles: from the seat to the crest, following its curve, turned with a bead
    sx_ = -.21 + i * .07
    yb = .25 + .12 * sx_ * sx_; yt = .355 + .12 * sx_ * sx_
    put(leg('RSpindle', (x + sx_, yb, .45), (x + sx_, yt, 1.03), .012, M['WoodLight'],
            prof=[(0, 1.0), (.2, .85), (.32, 1.25), (.36, .85), (.7, .95), (1, .9)], seg=6), rk)
# the knitted throw: folded over the crest and hanging down the back, stripes and a fringe
vs, fs = [], []
prof_ = [(.33, .985), (.345, 1.07), (.37, 1.15), (.4, 1.18), (.428, 1.14), (.43, 1.05), (.425, .95), (.42, .85), (.415, .75)]
for i, (py, pz) in enumerate(prof_):
    for j in range(9):
        xx = -.24 + j * .06; wob = .007 * math.sin(i * 1.9 + j * 1.3) * (i > 3)
        vs.append((x + xx, py + .12 * xx * xx + wob, pz))
for i in range(len(prof_) - 1):
    for j in range(8): fs.append((i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j))
me = bpy.data.meshes.new('Throw'); me.from_pydata(vs, [], fs); me.update()
tw = bpy.data.objects.new('Throw', me); coll().objects.link(tw); tw.data.materials.append(M['Throw'])
sol = tw.modifiers.new('sol', 'SOLIDIFY'); sol.thickness = .014; sol.offset = 0
select_only(tw); bpy.ops.object.modifier_apply(modifier=sol.name); bpy.ops.object.shade_smooth()
paint(tw, [(M['ThrowStripe'], lambda c, n: int((c.z - .6) / .05) % 3 == 0)])
put(tw, rk)
for j in range(10):
    fx = -.23 + j * .051; fy = .415 + .12 * fx * fx
    put(tube('ThrowFringe', [(x + fx, fy, .755), (x + fx + .003, fy + .004, .72), (x + fx - .002, fy + .002, .695)], .004, M['Throw'], seg=4), rk)

# ---------------------------------------------------------------- Christmas tree (fits the cabin corner)
for k, c, r in [('Wicker', 0xB4895A, .85), ('WickerD', 0x8E6A42, .85), ('Skirt', 0xB9483B, .95), ('SkirtCream', 0xF4E8D4, .95), ('Wire', 0x1E2A1E, .6),
                ('Thread', 0xE8D8B8, .8), ('Cranberry', 0xA8282E, .35), ('Popcorn', 0xF6EBD0, .9), ('OrnCap', 0xC9A04A, .3)]:
    M[k] = mat(k, c, r)
x = 2.8
xt = item('Item_xmastree', x)
# woven basket planter
put(smooth(cone('TreePot', .2, .24, .26, (x, 0, .13), M['WickerD'], verts=28)), xt)
for k in range(7):
    z = .025 + k * .036; rr = .2 + (.24 - .2) * (1 - z / .26) + .006
    put(smooth(torus('PotWeave%d' % k, rr, .011, (x, 0, z), M['Wicker' if k % 2 else 'WickerD'], seg=36, ring=6)), xt)
put(smooth(torus('PotRim', .205, .02, (x, 0, .262), M['Wicker'], seg=36, ring=8)), xt)
# knitted tree skirt with a scalloped, two-tone edge
vs, fs = [(x, 0, .004)], []
SEG = 72
for ring_i, (rr, zz) in enumerate([(.3, .008), (.5, .012), (.66, .01)]):
    for k in range(SEG):
        a = k / SEG * 2 * math.pi; w = 1 + (.06 * math.sin(a * 12) if ring_i == 2 else 0)
        vs.append((x + math.cos(a) * rr * w, math.sin(a) * rr * w, zz))
for k in range(SEG): fs.append((0, 1 + k, 1 + (k + 1) % SEG))
for ring_i in range(2):
    b0, b1 = 1 + ring_i * SEG, 1 + (ring_i + 1) * SEG
    for k in range(SEG): fs.append((b0 + k, b1 + k, b1 + (k + 1) % SEG, b0 + (k + 1) % SEG))
me = bpy.data.meshes.new('TreeSkirt'); me.from_pydata(vs, [], fs); me.update()
skirt = bpy.data.objects.new('TreeSkirt', me); coll().objects.link(skirt)
skirt.data.materials.append(M['Skirt']); skirt.data.materials.append(M['SkirtCream'])
for i, p in enumerate(skirt.data.polygons):
    p.use_smooth = True
    if i >= SEG * 2 or (i >= SEG and (i - SEG) // 6 % 2 == 0): p.material_index = 1
put(skirt, xt)
put(smooth(cone('TreeTrunk', .055, .045, .32, (x, 0, .42), M['Trunk'], verts=14)), xt)
# branches: eight drooping tiers over a darker inner fill
TIERS = [(.66, .52, .36), (.6, .48, .55), (.53, .45, .74), (.46, .42, .93), (.39, .4, 1.11), (.31, .37, 1.29), (.23, .34, 1.46), (.15, .34, 1.62)]
tiers = []
fill = cone('TreeFill', .44, .02, 1.3, (x, 0, .93), M['PineDark'], verts=16); put(fill, xt)
for i, (r, h, z) in enumerate(TIERS):
    n = 15 - i
    t = star_cone('TreeTier%d' % i, r, h, z, M['Pine'] if i % 2 == 0 else M['PineDark'], cx=x, n=n, droop=.09, inner=.6, twist=i * .37)
    tiers.append((t, r, z, n, i * .37)); put(t, xt)
tier_objs = [t[0] for t in tiers]
# star: a bevelled gold star on top
me = bpy.data.meshes.new('Star'); bm = bmesh.new()
pts = []
for i in range(10):
    a = i / 10 * 2 * math.pi + math.pi / 2; rr = .12 if i % 2 == 0 else .05
    pts.append((math.cos(a) * rr, math.sin(a) * rr))
front = [bm.verts.new((x + px, -.03, 2.1 + py)) for px, py in pts]
back = [bm.verts.new((x + px, .03, 2.1 + py)) for px, py in pts]
cf = bm.verts.new((x, -.055, 2.1)); cb = bm.verts.new((x, .055, 2.1))
for i in range(10):
    j = (i + 1) % 10
    bm.faces.new((cf, front[i], front[j])); bm.faces.new((cb, back[j], back[i])); bm.faces.new((front[i], back[i], back[j], front[j]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
star = bpy.data.objects.new('TreeStar', me); coll().objects.link(star); star.data.materials.append(M['Star'])
mod = star.modifiers.new('bev', 'BEVEL'); mod.width = .008; mod.segments = 2; select_only(star); bpy.ops.object.modifier_apply(modifier=mod.name)
put(star, xt)
put(rod('StarStem', (x, 0, 1.92), (x, 0, 2.02), .012, M['OrnCap'], verts=10), xt)

# string lights: a wire that follows the branches, with bulbs pointing out from it
bulbs = [M['Bulb1'], M['Bulb2'], M['Bulb3']]
wire, bi = [], 0
for i in range(150):
    t = i / 150; a = t * math.pi * 9 + .3; z = .4 + t * 1.42
    hit = hit_any(tier_objs, (x + math.cos(a) * 1.5, math.sin(a) * 1.5, z), (-math.cos(a), -math.sin(a), 0))
    if not hit: continue
    p = hit[1] + hit[2] * .006; wire.append(tuple(p))
    if i % 3 == 0:
        b = ico('Bulb%d' % bi, .016, (0, 0, 0), bulbs[bi % 3], scale=(1, 1, 1.55), sub=2); smooth(b)
        aligned(b, hit[2]); b.location = tuple(p + hit[2] * .016); put(b, xt)
        put(aligned(cone('BulbBase%d' % bi, .009, .009, .012, tuple(p + hit[2] * .004), M['Wire'], verts=8), hit[2]), xt)
        bi += 1
if len(wire) > 2: put(tube('LightWire', wire, .0035, M['Wire'], seg=5), xt)
# cranberry and popcorn garland on its own thread
gar = []
for i in range(120):
    t = i / 120; a = -t * math.pi * 6 + 1.2; z = .48 + t * 1.25 + .05 * math.sin(t * 40)
    hit = hit_any(tier_objs, (x + math.cos(a) * 1.5, math.sin(a) * 1.5, z), (-math.cos(a), -math.sin(a), 0))
    if not hit: continue
    p = hit[1] + hit[2] * .012; gar.append(tuple(p))
    put(smooth(ico('Bead%d' % i, .011 if i % 2 else .013, tuple(p), M['Cranberry'] if i % 3 else M['Popcorn'], sub=2)), xt)
if len(gar) > 2: put(tube('GarlandThread', gar, .002, M['Thread'], seg=4), xt)
# ornaments hang by a thread from real branch tips, come in many kinds, and never sink into the branches
for k, c, r in [('GlassRed', 0xC0242B, .12), ('GlassGold', 0xE2B13C, .14), ('GlassBlue', 0x3E6FB0, .12), ('GlassGreen', 0x3E8A5A, .12), ('GlassSilver', 0xD9DEE4, .1),
                ('GlassPink', 0xC45A8A, .12), ('CaneWhite', 0xF8F2EA, .4), ('CaneRed', 0xC8202A, .4), ('Ginger', 0xB07038, .8), ('Icing', 0xFFF8F0, .6), ('Cone', 0x7A5230, .85)]:
    M[k] = mat(k, c, r)
def lathe_obj(name, prof, mats, mat_of=lambda i: 0, seg=24, at=(0, 0, 0)):
    vs, fs, fm = [], [], []
    for (r, z) in prof:
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, at[2] + z))
    n = len(prof)
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k)); fm.append(mat_of(i))
    vs.append((at[0], at[1], at[2] + prof[0][1])); c0 = len(vs) - 1
    for k in range(seg): fs.append((c0, (k + 1) % seg, k)); fm.append(mat_of(0))
    vs.append((at[0], at[1], at[2] + prof[-1][1])); c1 = len(vs) - 1; base = (n - 1) * seg
    for k in range(seg): fs.append((c1, base + k, base + (k + 1) % seg)); fm.append(mat_of(n - 2))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in mats: o.data.materials.append(m)
    for i, p in enumerate(o.data.polygons): p.use_smooth = True; p.material_index = fm[i]
    return o
GLASS = ['GlassRed', 'GlassGold', 'GlassBlue', 'GlassGreen', 'GlassSilver', 'GlassPink']
# rough size of each kind below its hook: (radius, length)
SIZE = {'ball': (.04, .07), 'stripe': (.04, .07), 'drop': (.026, .1), 'finial': (.024, .125), 'bell': (.028, .055), 'cane': (.02, .095), 'heart': (.03, .06), 'cone': (.02, .06)}
def ornament(i, kind, top):
    tx, ty, tz = top; parts = []
    g1 = M[GLASS[i % 6]]
    if kind in ('ball', 'stripe'):
        r = .026 + (i % 3) * .006
        prof = [(max(math.sin(a) * r, .0005), -r - math.cos(a) * r) for a in [k / 14 * math.pi for k in range(15)]][::-1]
        parts.append(lathe_obj('Orn%d' % i, prof, [g1, M['GlassSilver'] if kind == 'stripe' else g1], mat_of=(lambda j: 1 if kind == 'stripe' and j in (5, 6, 8, 9) else 0), at=(tx, ty, tz - .006)))
    elif kind == 'drop':
        prof = [(.0005, -.095), (.006, -.08), (.014, -.062), (.022, -.04), (.024, -.025), (.019, -.012), (.009, -.004), (.0005, 0)]
        parts.append(lathe_obj('Orn%d' % i, prof[::-1], [g1], at=(tx, ty, tz - .006)))
    elif kind == 'finial':
        prof = [(.0005, -.12), (.004, -.1), (.006, -.085), (.016, -.07), (.022, -.055), (.016, -.04), (.009, -.03), (.014, -.02), (.009, -.008), (.0005, 0)]
        parts.append(lathe_obj('Orn%d' % i, prof[::-1], [g1, M['OrnGold']], mat_of=lambda j: 1 if j in (2, 6) else 0, at=(tx, ty, tz - .006)))
    elif kind == 'bell':
        prof = [(.0005, 0), (.008, -.004), (.011, -.012), (.013, -.022), (.018, -.032), (.026, -.04), (.027, -.043), (.0005, -.043)]
        parts.append(lathe_obj('Orn%d' % i, prof, [M['OrnGold']], at=(tx, ty, tz - .004)))
        parts.append(smooth(ico('OrnClap%d' % i, .006, (tx, ty, tz - .046), M['OrnGold'], sub=2)))
    elif kind == 'cane':
        hook = [(tx + .012 - math.cos(a) * .012, ty, tz - .012 + math.sin(a) * .012) for a in [k / 8 * math.pi for k in range(0, 9)]]
        stem = [(tx, ty, tz - .012 - k * .009) for k in range(1, 10)]
        o = tube('Orn%d' % i, hook[::-1] + stem, .0045, M['CaneWhite'], seg=10)
        o.data.materials.append(M['CaneRed'])
        for fi, p in enumerate(o.data.polygons): p.material_index = 1 if (fi // 10) % 2 == 0 else 0
        parts.append(o)
    elif kind == 'heart':
        me = bpy.data.meshes.new('Orn%d' % i); bm = bmesh.new(); outline = []
        hz_of = lambda a: 13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)
        for k in range(32):
            a = k / 32 * 2 * math.pi; outline.append((tx + 16 * math.sin(a) ** 3 * .0018, hz_of(a) * .0018))
        front = [bm.verts.new((px, ty - .005, tz - .03 + pz)) for px, pz in outline]; back = [bm.verts.new((px, ty + .005, tz - .03 + pz)) for px, pz in outline]
        bm.faces.new(front); bm.faces.new(back[::-1])
        for k in range(32):
            j = (k + 1) % 32; bm.faces.new((front[k], back[k], back[j], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new('Orn%d' % i, me); coll().objects.link(o); o.data.materials.append(M['Ginger'])
        mod = o.modifiers.new('bev', 'BEVEL'); mod.width = .003; mod.segments = 2; select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
        parts.append(o)
        icing = [(tx + 16 * math.sin(a) ** 3 * .0013, ty - .0062, tz - .03 + hz_of(a) * .0013) for a in [k / 40 * 2 * math.pi for k in range(41)]]
        parts.append(tube('OrnIcing%d' % i, icing, .0012, M['Icing'], seg=5))
    else:
        for k in range(7):
            z = tz - .008 - k * .007; r = .006 + .012 * math.sin((k + 1) / 8 * math.pi)
            parts.append(smooth(cone('OrnCone%d_%d' % (i, k), r, r * .45, .009, (tx, ty, z), M['Cone'], verts=12)))
    if kind != 'cane':
        parts.append(smooth(cone('OrnCap%d' % i, .006, .005, .008, (tx, ty, tz - .002), M['OrnCap'], verts=10)))
    return parts
def inside_tree(p):
    """True if point p is inside any branch tier or the fill cone (ray parity: an odd number of crossings)."""
    for ob in tier_objs + [fill]:
        inv = ob.matrix_world.inverted(); o = inv @ Vector(p); d = Vector((0.31, 0.17, 0.93)).normalized(); n = 0
        for _ in range(24):
            ok, loc, nrm, _i = ob.ray_cast(o, d)
            if not ok: break
            n += 1; o = loc + d * 1e-4
        if n % 2 == 1: return True
    return False
def clear_of_branches(top, kind):
    r, L = SIZE[kind]
    for k in range(6):
        z = top[2] - .005 - L * k / 5
        for a in range(8):
            ang = a / 8 * 2 * math.pi
            if inside_tree((top[0] + math.cos(ang) * r * .9, top[1] + math.sin(ang) * r * .9, z)): return False
        if inside_tree((top[0], top[1], z)): return False
    return True
bpy.context.view_layer.update()
KINDS = ['ball', 'stripe', 'drop', 'ball', 'finial', 'bell', 'cane', 'heart', 'ball', 'stripe', 'cone']
placed, tries = 0, 0
while placed < 46 and tries < 2000:
    tries += 1
    kind = KINDS[placed % len(KINDS)]; rk, L = SIZE[kind]
    a = random.random() * 2 * math.pi; z = .48 + random.random() * 1.28
    hit = hit_any(tier_objs, (x + math.cos(a) * 1.5, math.sin(a) * 1.5, z), (-math.cos(a), -math.sin(a), 0))
    if not hit: continue
    p, n = hit[1], hit[2]
    nh = Vector((n.x, n.y, 0)).normalized()
    top = p + nh * (rk + .01) + Vector((0, 0, L * .3))
    ok = True
    for k in range(6):
        zz = top.z - .004 - L * k / 5
        for s_ in range(8):
            ang = s_ / 8 * 2 * math.pi
            if inside_tree((top.x + math.cos(ang) * rk, top.y + math.sin(ang) * rk, zz)): ok = False; break
        if not ok: break
    if not ok: continue
    hook = top - nh * .02 + Vector((0, 0, .012))   # the thread runs back into the needles
    put(rod('OrnThread%d' % placed, tuple(hook), tuple(top), .0012, M['Thread'], verts=4), xt)
    for o in ornament(placed, kind, tuple(top)): put(o, xt)
    placed += 1
print('ORNAMENTS placed', placed, 'tries', tries)


# presents under the tree (game -x / -z = Blender -x / +y)
for i, (px, py, sx, sy, sz, gm, rm) in enumerate([(-.42, .28, .26, .22, .2, 'GiftRed', 'Ribbon'), (-.1, .5, .22, .22, .16, 'GiftGreen', 'RibbonRed'),
                                                  (-.55, -.12, .2, .24, .24, 'GiftBlue', 'Ribbon'), (.18, .44, .18, .18, .13, 'GiftCream', 'RibbonRed'),
                                                  (-.32, -.42, .16, .16, .12, 'GiftGreen', 'Ribbon'), (-.62, .5, .14, .14, .1, 'GiftCream', 'RibbonRed')]):
    g = soft_box('Gift%d' % i, (sx, sy, sz), (x + px, py, sz / 2 + .012), M[gm], rot=(0, 0, i * .5), bevel=.012, segs=3); smooth(g); put(g, xt)
    put(box('GiftRibA%d' % i, (sx + .006, .03, sz + .006), (x + px, py, sz / 2 + .012), M[rm], rot=(0, 0, i * .5)), xt)
    put(box('GiftRibB%d' % i, (.03, sy + .006, sz + .006), (x + px, py, sz / 2 + .012), M[rm], rot=(0, 0, i * .5)), xt)
    for s in (1, -1): put(smooth(torus('GiftBow%d%d' % (i, s), .028, .009, (x + px + s * .025, py, sz + .03), M[rm], rot=(math.pi / 2, 0, i * .5 + s * .5), seg=16, ring=6)), xt)

# ---------------------------------------------------------------- snowy pine (yard)
x = 4.6
pn = item('Item_pine', x)
put(cone('PineTrunk', .14, .1, 1.0, (x, 0, .5), M['Trunk'], verts=7), pn)
for i, (r, h, z) in enumerate([(1.35, 1.25, .75), (1.12, 1.1, 1.4), (.9, .98, 2.0), (.66, .86, 2.55), (.42, .76, 3.05)]):
    t = star_cone('PineTier%d' % i, r, h, z, M['Pine'] if i % 2 == 0 else M['PineDark'], cx=x, n=8, droop=.16, inner=.7, twist=i * .7)
    paint(t, [(M['Snow'], lambda c, n, z=z, h=h: n.z > .45 and (c.z > z + h * .55 or (random.random() < .35 and c.z > z + h * .15)))])
    put(t, pn)

# ---------------------------------------------------------------- snowman (yard): faces -Y (the game's +Z)
# Three hand-packed balls, a little lumpy and settled into each other, Coal eyes, smile and
# buttons sit on the surface (ray cast), a carrot nose that droops a touch, a knitted beanie with a turned-up cuff
# and a pompom, a striped scarf with a tail and fringe, and twig arms with little forks.
from mathutils import noise as _sn
for k, c, r in [('SnowShade', 0xDCE3EE, .95), ('Coal', 0x26221F, .6), ('Carrot', 0xE07B2C, .6), ('CarrotRing', 0xC9661F, .6),
                ('Twig', 0x5A3D28, .9), ('ScarfRed', 0xC0392B, .9), ('ScarfCream', 0xF1E3CF, .9), ('Knit', 0x3F6B55, .95), ('KnitCuff', 0x355C48, .95), ('Pom', 0xF4E8D4, .95)]:
    M[k] = mat(k, c, r)
def lumpy(name, r, loc, m, squash=1.0, amp=.045, freq=2.2, seed=0.0, sub=3):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object; o.name = name
    for v in o.data.vertices:
        d = v.co.normalized()
        n = _sn.noise(d * freq + Vector((seed, seed * 1.3, -seed))) * amp + _sn.noise(d * freq * 2.7 + Vector((seed, 3, 1))) * amp * .35
        v.co = d * r * (1 + n); v.co.z *= squash
    o.location = loc; o.data.materials.clear(); o.data.materials.append(m); smooth(o)
    return o
x = 6.6
sn = item('Item_snowman', x)
b1 = lumpy('SnowBall1', .43, (x, 0, .38), M['Snow'], squash=.9, amp=.05, seed=1.1); put(b1, sn)
b2 = lumpy('SnowBall2', .31, (x + .01, -.01, .9), M['Snow'], squash=.94, amp=.045, seed=2.3); put(b2, sn)
b3 = lumpy('SnowHead', .215, (x, -.015, 1.3), M['Snow'], squash=.97, amp=.035, seed=3.7); put(b3, sn)
# packed collars where the balls meet
put(lumpy('SnowCollar1', .3, (x, 0, .7), M['Snow'], squash=.25, amp=.06, seed=5.5, sub=2), sn)
put(lumpy('SnowCollar2', .2, (x, -.01, 1.14), M['Snow'], squash=.3, amp=.05, seed=6.1, sub=2), sn)
def on_surface(obj, frm, to):
    d = Vector(to) - Vector(frm); h = hit_any([obj], frm, d)
    if not h: raise RuntimeError('missed ' + obj.name)
    return h[1], h[2]
# coal eyes
for s_ in (-1, 1):
    p, nrm = on_surface(b3, (x + s_ * .075, -1, 1.355), (x + s_ * .075, 0, 1.355))
    put(aligned(ico('Eye%d' % (s_ + 1), .026, tuple(p + nrm * .006), M['Coal'], scale=(1, 1, .7), sub=1), nrm), sn)
# a coal smile: five pieces on an arc under the nose
for i in range(5):
    a = (i - 2) * .32; zz = 1.235 + (1 - math.cos(a)) * .09
    p, nrm = on_surface(b3, (x + math.sin(a) * .1, -1, zz), (x + math.sin(a) * .1, 0, zz))
    put(aligned(ico('Smile%d' % i, .0145 + (.003 if i == 2 else 0), tuple(p + nrm * .004), M['Coal'], scale=(1, 1, .7), sub=1), nrm), sn)
# coal buttons down the middle ball
for i, zz in enumerate((1.02, .9, .78)):
    p, nrm = on_surface(b2, (x + .01, -1, zz), (x + .01, 0, zz))
    put(aligned(ico('Button%d' % i, .026, tuple(p + nrm * .005), M['Coal'], scale=(1, 1, .6), sub=1), nrm), sn)
# the carrot: a lathe that tapers to a point with a couple of growth rings, drooping a touch at the tip
p_nose, n_nose = on_surface(b3, (x, -1, 1.31), (x, 0, 1.31))
prof = [(.033, 0), (.034, .02), (.03, .05), (.026, .08), (.02, .12), (.013, .16), (.006, .195), (.001, .215)]
nose = lathe_obj('Nose', prof, [M['Carrot'], M['CarrotRing']], mat_of=lambda i: 1 if i in (2, 4) else 0, seg=10)
ndir = Vector((0, -1, -.08)).normalized(); base = p_nose - ndir * .035
nose.rotation_mode = 'QUATERNION'; nose.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(ndir); nose.location = base
select_only(nose); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for v in nose.data.vertices:   # bend in world space: the tip sags downward
    t = max(0.0, (v.co - base).dot(ndir)) / .215; v.co.z -= t * t * .035
put(nose, sn)
# twig arms: a main stick with two little forks near the end
def twig(name, a, b, r):
    pts = [Vector(a).lerp(Vector(b), t) + Vector((0, 0, math.sin(t * 3.1) * .02)) for t in (0, .25, .5, .75, 1)]
    return tube(name, [tuple(q_) for q_ in pts], r, M['Twig'], seg=6)
for s_ in (-1, 1):
    root = Vector((x + s_ * .2, 0, .98)); tip = Vector((x + s_ * .74, .04, 1.2 + (.08 if s_ > 0 else -.02)))
    put(twig('Arm%d' % (s_ + 1), root, tip, .016), sn)
    for j, (t, ang, ln) in enumerate(((.72, .9, .16), (.86, -.7, .12))):
        st = root.lerp(tip, t); d = (tip - root).normalized()
        f = Vector((d.x * math.cos(ang) - d.z * math.sin(ang) * s_, d.y, d.x * math.sin(ang) * s_ + d.z * math.cos(ang))).normalized()
        put(twig('Fork%d%d' % (s_ + 1, j), st, st + f * ln, .009), sn)
# the beanie: a knitted dome with ribs, a turned-up cuff and a pompom
hat_prof = [(.2, 0), (.205, .03), (.2, .07), (.185, .11), (.155, .15), (.11, .18), (.05, .2), (.001, .205)]
hat = lathe_obj('Beanie', hat_prof, [M['Knit']], seg=30)
for v in hat.data.vertices:   # knitted ribs running up the dome
    a = math.atan2(v.co.y, v.co.x); rr = math.hypot(v.co.x, v.co.y)
    if rr > .01: k = 1 + .022 * math.cos(a * 15); v.co.x *= k; v.co.y *= k
hat.location = (x, -.015, 1.43); hat.rotation_euler = (.12, -.1, 0); put(hat, sn)
cuff = torus('BeanieCuff', .205, .036, (0, 0, 0), M['KnitCuff'], seg=30, ring=8); smooth(cuff)
cuff.location = (x, -.015, 1.445); cuff.scale = (1, 1, .9); cuff.rotation_euler = (.12, -.1, 0); put(cuff, sn)
bpy.context.view_layer.update()
top = hat.matrix_world @ Vector((0, 0, .205))
pom = lumpy('Pompom', .062, tuple(top + Vector((0, 0, .04))), M['Pom'], amp=.14, freq=4, seed=8.8, sub=2); put(pom, sn)
# the scarf: a knitted band wrapped round the neck in red and cream stripes, and a tail hanging down the front
# over the middle ball, with a fringe
band = [(.17, -.055), (.205, -.052), (.225, -.03), (.23, 0), (.226, .03), (.208, .05), (.17, .054)]
scf = lathe_obj('Scarf', band, [M['ScarfRed']], seg=36)
for v in scf.data.vertices:   # a lumpy, hand-knitted wrap
    a_ = math.atan2(v.co.y, v.co.x); k = 1 + .03 * math.sin(a_ * 3 + 1) + .015 * math.cos(a_ * 9); v.co.x *= k; v.co.y *= k; v.co.z += .012 * math.sin(a_ * 2)
bpy.context.view_layer.update()   # stripes by column, painted while it still sits at the origin, so they run straight
paint(scf, [(M['ScarfCream'], lambda c, n: int((math.atan2(c.y, c.x) + math.pi) / (2 * math.pi) * 36 + .5) % 4 == 0)])
scf.location = (x, -.012, 1.125); scf.rotation_euler = (-.08, .05, 0); put(scf, sn)
# the tail: a flat knitted strip that follows the curve of the middle ball
W, TH = .085, .02
path = []
for i in range(9):
    zz = 1.08 - i * .042; px = x + .11 + i * .004
    p, nrm = on_surface(b2, (px, -1, zz), (px, 0, zz)); path.append((p + nrm * (.012 + .004 * (i == 0)), nrm))
vs, fs, fm = [], [], []
for p, nrm in path:
    side = Vector((1, 0, 0))
    for o in (p - side * W / 2, p + side * W / 2, p + side * W / 2 + nrm * TH, p - side * W / 2 + nrm * TH): vs.append(tuple(o))
for i in range(len(path) - 1):
    for k in range(4):
        a0, a1 = i * 4 + k, i * 4 + (k + 1) % 4
        fs.append((a0, a1, a1 + 4, a0 + 4)); fm.append(1 if (i // 2) % 2 else 0)
fs.append((3, 2, 1, 0)); fm.append(0); e = (len(path) - 1) * 4; fs.append((e, e + 1, e + 2, e + 3)); fm.append(0)
me = bpy.data.meshes.new('ScarfTail'); me.from_pydata(vs, [], fs); me.update()
tl = bpy.data.objects.new('ScarfTail', me); coll().objects.link(tl); tl.data.materials.append(M['ScarfRed']); tl.data.materials.append(M['ScarfCream'])
for i_, pg in enumerate(tl.data.polygons): pg.material_index = fm[i_]; pg.use_smooth = True
put(tl, sn)
endp, endn = path[-1]
for k in range(6):
    f0 = endp + Vector((-W / 2 + .007 + k * (W - .014) / 5, 0, 0)) + endn * (TH / 2)
    put(tube('Fringe%d' % k, [tuple(f0), tuple(f0 + Vector(((k % 2 - .5) * .006, -.004, -.03))), tuple(f0 + Vector(((k % 3 - 1) * .006, -.002, -.058)))], .0042, M['ScarfRed'], seg=4), sn)
# little touches: red knitted mittens on the twig hands, rosy cheeks, a sprig of pine and berries tucked in the beanie
# cuff
for k, c, r in [('Blush', 0xE8A0A0, .9), ('SprigGreen', 0x2F5D3A, .9), ('Berry', 0xB3262E, .35)]: M[k] = mat(k, c, r)
for s_ in (-1, 1):
    root = Vector((x + s_ * .2, 0, .98)); tip = Vector((x + s_ * .74, .04, 1.2 + (.08 if s_ > 0 else -.02))); d = (tip - root).normalized()
    c0 = tip - d * .015
    palm = ico('Mitten', .05, tuple(c0 + d * .035), M['ScarfRed'], scale=(1.35, .75, 1.0), sub=2)
    palm.rotation_mode = 'QUATERNION'; palm.rotation_quaternion = Vector((1, 0, 0)).rotation_difference(d); smooth(palm); put(palm, sn)
    put(smooth(ico('MittenThumb', .022, tuple(c0 + d * .03 + Vector((0, -.035, .03))), M['ScarfRed'], scale=(1, 1, 1.4), sub=2)), sn)
    cuff_ = torus('MittenCuff', .034, .014, tuple(c0 - d * .012), M['ScarfCream'], seg=12, ring=6)
    cuff_.rotation_mode = 'QUATERNION'; cuff_.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d); smooth(cuff_); put(cuff_, sn)
for s_ in (-1, 1):
    p, nrm = on_surface(b3, (x + s_ * .125, -1, 1.285), (x + s_ * .125, 0, 1.285))
    put(aligned(ico('Cheek', .03, tuple(p + nrm * .002), M['Blush'], scale=(1.15, .85, .18), sub=2), nrm), sn)
h_ = hit_any([cuff], (x - .55, -.55, 1.47), (.55, .535, -.02))
if h_:
    sp, spn = h_[1], h_[2]
    for k, (dx, dz, ang) in enumerate(((-.0, .03, .6), (.025, .045, .1), (-.03, .01, 1.2))):
        nd = (Vector((math.cos(ang), 0, math.sin(ang))) * .9 + spn * .4).normalized()
        put(turned('Sprig', tuple(sp + Vector((dx, 0, dz * .3))), tuple(sp + Vector((dx, 0, dz * .3)) + nd * .09), [(0, .012), (.5, .016), (1, .002)], M['SprigGreen'], seg=5), sn)
    for k, off in enumerate(((.0, -.01, .0), (.018, -.008, .012), (-.012, -.012, .018))):
        put(smooth(ico('Berry', .013, tuple(sp + spn * .012 + Vector(off)), M['Berry'], sub=2)), sn)

# ---- a coat tree by the front window, for the guests' coats: a turned pole on three curved feet, a knob on top and
#      four iron hooks. Children "Hook0".."Hook3" mark where a coat hangs (origin of the coat = the hook point).
x = 6.2
ct = item('Item_coattree', x)
CT_W, CT_D, IRON = mat('CoatTreeWood', 0x8A5A36, .7), mat('CoatTreeDark', 0x5E3A22, .75), mat('CoatHookIron', 0x2E2A28, .45)
put(lathe_obj('CoatPole', [(.0, .06), (.03, .06), (.026, .12), (.022, .4), (.025, .42), (.02, .9), (.023, .92), (.019, 1.6), (.03, 1.66), (.034, 1.7), (.026, 1.74), (.0, 1.76)],
              [CT_W], at=(x, 0, 0), seg=14), ct)
put(ico('CoatKnob', .04, (x, 0, 1.78), CT_D, sub=2), ct)
for k in range(3):   # feet curving down to the floor
    a = k / 3 * 2 * math.pi + math.pi / 6
    pts = [(x + math.cos(a) * .02, math.sin(a) * .02, .14), (x + math.cos(a) * .14, math.sin(a) * .14, .1), (x + math.cos(a) * .24, math.sin(a) * .24, .03), (x + math.cos(a) * .27, math.sin(a) * .27, .015)]
    put(tube('CoatFoot%d' % k, pts, .018, CT_D, seg=8), ct)
    put(ico('CoatToe%d' % k, .02, (x + math.cos(a) * .27, math.sin(a) * .27, .016), CT_D, sub=1, scale=(1, 1, .6)), ct)
for k in range(4):   # hooks: out, then curling up, at the four sides of the pole
    a = k / 4 * 2 * math.pi + math.pi / 4; ca, sa = math.cos(a), math.sin(a)
    # long enough to reach into the hung coat's collar (the coat hangs .075 past Hook%d), the tip curling up behind it
    put(tube('CoatHookArm%d' % k, [(x + ca * .02, sa * .02, 1.6), (x + ca * .09, sa * .09, 1.58), (x + ca * .16, sa * .16, 1.575), (x + ca * .178, sa * .178, 1.6), (x + ca * .18, sa * .18, 1.64)], .007, IRON, seg=6), ct)
    put(ico('CoatHookTip%d' % k, .01, (x + ca * .18, sa * .18, 1.645), IRON, sub=1), ct)
    h = empty('Hook%d' % k, (x + ca * .1, sa * .1, 1.59)); h.rotation_euler = (0, 0, a - math.pi / 2); put(h, ct)

if PREVIEW:
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 1400; sc.render.resolution_y = 800
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam)
    cam.location = (2.6, -7.5, 2.6); cam.rotation_euler = (math.radians(78), 0, 0); cam.data.lens = 30
    sc.camera = cam
    sc.render.filepath = os.path.join(OUT, 'preview_furniture.png')
    bpy.ops.render.render(write_still=True)
    sc.render.resolution_x = 900; sc.render.resolution_y = 1100; cam.data.lens = 50
    cam.location = (2.8, -3.6, 1.3); d = Vector((2.8, 0, 1.05)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, 'preview_tree.png')
    bpy.ops.render.render(write_still=True)
    cam.location = (2.8, -1.3, 1.0); d = Vector((2.8, 0, .92)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, 'preview_tree_close.png')
    bpy.ops.render.render(write_still=True)
    for nm, loc in (('snowman', (6.6 + .9, -2.6, 1.3)), ('snowman_face', (6.6 + .25, -1.1, 1.38))):
        cam.location = loc; d = Vector((6.6, 0, .85 if nm == 'snowman' else 1.3)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(OUT, 'preview_' + nm + '.png')
        bpy.ops.render.render(write_still=True)

for r in roots: r.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for r in roots:
    r.select_set(True)
    for c in r.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'furniture.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print('FURNITURE_OK', len(roots))
