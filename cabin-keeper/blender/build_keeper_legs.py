"""
The keeper's own jeans and work boots for Godot 2.0 (keeper_body.gd). Only the keeper wears them: guests keep the
people.gltf legs, recoloured per character.

  blender.exe -b --factory-startup --python build_keeper_legs.py -- <out_dir> [--preview <png>]

<out_dir> is normally godot/assets/models; writes keeper_legs.glb. Every mesh is in people.gltf's Person frame (Blender
Z up, the person faces -Y, hips at z .64, knees at .34, left at +X), grouped under empties Leg_L/R (thighs) and
Knee_L/R (shins, boots). keeper_body.gd hangs each group's meshes on the Person's joint of that name without moving them.

  Jeans  mid-wash indigo denim: a 3/1 twill texture with slub, worn lighter down the front of the thighs and at the
         knees, whiskers at the hips and honeycombs behind the knees (all in the texture, mapped round the leg). Shaped
         thigh and shin with soft folds (knee creases, stacking above the hem), a raised outseam and a flat-felled inseam
         stitched in gold thread. A relaxed straight leg whose stitched hem breaks over the boot, down to the toe cap at
         the front and nearly to the sole at the heel.
  Boots  six-inch wheat nubuck work boots: a honey midsole over a notched gum outsole with toe spring, a long, low rounded toe
         box, a waist that curves in under the arch, a round heel, side and heel-counter seams in double rows, a padded dark leather collar, a tongue,
         brass eyelets and speed hooks, and criss-cross laces that follow the boot (the bow is under the jeans).
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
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
import bmesh

# ---------------------------------------------------------------- textures
def image(name, rgb, data=False):
    nv, n = rgb.shape[:2]
    im = bpy.data.images.new(name, n, nv, alpha=False, is_data=data)
    px = np.ones((nv, n, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
def blur1(a, k, axis):
    w = np.ones(k) / k; return np.apply_along_axis(lambda r: np.convolve(np.concatenate([r[-k:], r, r[:k]]), w, 'same')[k:-k], axis, a)
def denim_tex(nu=512, nv=1024):
    """u runs round the leg (0 and 1 the inseam, .25 the front, .5 the outseam, .75 the back), v up it (0 the hem at
    z .12, 1 the hip at z .72). sRGB."""
    rg = np.random.default_rng(4)
    U, V = np.meshgrid(np.arange(nu), np.arange(nv))
    u, v = U / nu, V / nv
    twill = ((U + V) % 6 < 4).astype(float)                    # 3/1 twill: diagonal ribs, up to the left
    slub = blur1(rg.normal(0, 1, (1, nu)).repeat(nv, 0), 3, 1) * .045 + blur1(rg.normal(0, 1, (nv, 1)).repeat(nu, 1), 5, 0) * .03
    fine = rg.normal(0, .035, (nv, nu))
    du_f = np.minimum(abs(u - .25), 1 - abs(u - .25))              # distance round from the front line
    du_b = np.minimum(abs(u - .75), 1 - abs(u - .75))
    front, back = np.exp(-(du_f / .11) ** 2), np.exp(-(du_b / .09) ** 2)
    fade = .6 * front * np.exp(-((v - .7) / .13) ** 2) + .5 * front * np.exp(-((v - .37) / .05) ** 2)
    whisk = np.zeros_like(u)   # hip whiskers: short pale strokes fanning from the crotch side of the front
    for k in range(5):
        c = .86 + k * .026 + (u - .25) * .35
        whisk += np.exp(-((v - c) / .0045) ** 2) * np.exp(-(du_f / (.06 + .01 * k)) ** 2) * (1 - k * .12)
    honey = np.zeros_like(u)   # honeycombs behind the knee
    for k in range(4):
        c = .33 + k * .025
        honey += np.exp(-((v - c) / .004) ** 2) * np.exp(-(du_b / .05) ** 2) * (.8 + .2 * np.sin(k * 2.1))
    F = np.clip(fade + .55 * whisk + .45 * honey, 0, 1)[..., None]
    base, worn = np.array([.17, .25, .42]), np.array([.46, .57, .72])
    col = base * (1 - F) + worn * F
    shade = (1 + (twill - .75) * .16 + slub + fine)[..., None]
    col = col * shade + np.array([.03, .03, .03]) * twill[..., None] * F   # the white weft shows through where it is worn
    seam_dark = 1 - .12 * (np.exp(-(np.minimum(u, 1 - u) / .012) ** 2) + np.exp(-((u - .5) / .012) ** 2))   # seams wear darker in their fold
    return col * seam_dark[..., None]
def nubuck_tex(nu=256, nv=256):
    rg = np.random.default_rng(9)
    n = blur1(blur1(rg.normal(0, 1, (nv, nu)), 7, 0), 7, 1) * .9 + rg.normal(0, .25, (nv, nu)) * .25
    base = np.array([.74, .53, .25])
    return base * (1 + n[..., None] * .08)
def tex_mat(name, im, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = im
    nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough
    return m

DENIM = tex_mat('Jeans', image('JeansDenim', denim_tex()), .92)
SEAMD = mat('JeansSeam', 0x2C3A5A, .9)
THREAD = mat('JeansThread', 0xD9A24A, .7)
NUBUCK = tex_mat('BootNubuck', image('BootNubuckTex', nubuck_tex()), .95)
TONGUE = mat('BootTongue', 0xA9773A, .95)
COLLAR = mat('BootCollar', 0x3A2418, .6)
SOLE = mat('BootSole', 0xC8924A, .6)
GUM = mat('BootGum', 0x9A5A3A, .7)
LUG = mat('BootLug', 0x5E3322, .85)
BTHREAD = mat('BootThread', 0xE3C27A, .7)
LACE = mat('BootLace', 0x8A5A2E, .8)
BRASS = mat('BootEyelet', 0xC9A15A, .35)

root = empty('KeeperLegs', (0, 0, 0))
GROUP = {}
for side, s in (('L', 1), ('R', -1)):
    GROUP['Leg_' + side] = empty('Leg_' + side, (s * .1, 0, .64), root)
    GROUP['Knee_' + side] = empty('Knee_' + side, (s * .1, 0, .34), root)

# ---------------------------------------------------------------- mesh helpers
def mesh_obj(name, vs, fs, mats, uvs=None, fmat=None, smooth=True, group=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); me.update()
    for m in mats: me.materials.append(m)
    if fmat is not None:
        for p, k in zip(me.polygons, fmat): p.material_index = k
    if uvs is not None:
        uvl = me.uv_layers.new(name='UVMap')
        for lp in me.loops: uvl.data[lp.index].uv = uvs[lp.vertex_index]
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    if group: parent_keep(o, group)
    return o
def frame_rot(t, nrm):
    """Euler for a box whose x runs along t and z along nrm."""
    x = Vector(t).normalized(); z = Vector(nrm); z = (z - x * z.dot(x)).normalized(); y = z.cross(x)
    return Matrix((x, y, z)).transposed().to_euler()
class Bits:
    """Many small oriented boxes as one mesh (stitches, lugs)."""
    def __init__(self): self.v, self.f = [], []
    def box(self, c, size, t, nrm):
        R = frame_rot(t, nrm).to_matrix(); n = len(self.v)
        for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
            self.v.append(Vector(c) + R @ Vector((a * size[0] / 2, b * size[1] / 2, cc * size[2] / 2)))
        self.f += [(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)]
    def out(self, name, m, group):
        if self.v: mesh_obj(name, self.v, self.f, [m], smooth=False, group=group)
def stitches(B, pts, nrms, dash=.0065, gap=.0045, w=.0022):
    """Running stitches along a polyline lying on a surface (nrms: the surface normal at each point)."""
    P = [Vector(p) for p in pts]; seg = [(P[i + 1] - P[i]).length for i in range(len(P) - 1)]
    s, i, acc, on = 0.0, 0, 0.0, True
    total = sum(seg)
    while s < total - dash:
        while i < len(seg) - 1 and acc + seg[i] < s: acc += seg[i]; i += 1
        t = (s - acc) / max(seg[i], 1e-6); p = P[i].lerp(P[i + 1], min(1, t + dash / 2 / max(seg[i], 1e-6)))
        nrm = Vector(nrms[i]).lerp(Vector(nrms[i + 1]), min(1, t)).normalized()
        B.box(p + nrm * .0008, (dash, w, w * .7), P[i + 1] - P[i], nrm)
        s += dash + gap
def strip_tube(name, pts, r, m, group, seg=6, closed=False):
    """A round cord through pts (laces, seam ridges, the collar roll)."""
    P = [Vector(p) for p in pts]; n = len(P); vs, fs = [], []
    for i in range(n):
        a_, b_ = P[(i - 1) % n if closed else max(0, i - 1)], P[(i + 1) % n if closed else min(n - 1, i + 1)]
        t = (b_ - a_).normalized(); a = t.cross(Vector((0, 0, 1)))
        a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        for k in range(seg):
            g = k / seg * math.tau; vs.append(P[i] + (a * math.cos(g) + b * math.sin(g)) * r)
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, j * seg + (k + 1) % seg, j * seg + k))
    return mesh_obj(name, vs, fs, [m], group=group)

# ---------------------------------------------------------------- the boot's shape (the jeans keep clear of it)
# The upper is a surface of rings: at height z the outline is a superellipse between the toe (y_front) and the heel
# (y_back), wider toward the ball of the foot low down. th 0 points at the toe (-Y), th pi/2 to the outside.
BZ = [.03, .045, .06, .075, .09, .105, .12, .14, .16, .18, .2, .22, .24, .262]
YF = [-.234, -.233, -.226, -.205, -.183, -.158, -.132, -.1, -.076, -.063, -.058, -.057, -.056, -.056]   # a long, low toe box, then a straight vamp
YB = [.058, .061, .063, .064, .064, .063, .062, .06, .058, .056, .057, .059, .061, .063]   # a round heel
HW = [.053, .055, .055, .054, .052, .05, .048, .047, .046, .046, .047, .048, .05, .051]
NB = 36
def heel_lift(y):   # the heel block: the boot stands higher at the back, its outsole thicker there
    return .014 * min(1.0, max(0.0, (y + .075) / .06))
def sgnp(c, p): return math.copysign(abs(c) ** p, c)
def bpt(s, th, z, out=0.0):
    yf, yb, hw = (float(np.interp(z, BZ, a)) for a in (YF, YB, HW))
    cy, a = (yf + yb) / 2, (yb - yf) / 2
    p = float(np.interp(z, [.03, .12, .17], [.86, .92, 1.0]))
    ball = float(np.interp(z, [.03, .1, .15], [.08, .05, 0.0]))
    c, sn = math.cos(th), math.sin(th)
    y = cy - (a + out) * sgnp(c, p)
    # the waist: the outline curves in under the arch, more on the inner side, so the ball and the heel stand out
    waist = math.exp(-((c + .1) / .32) ** 2) * float(np.interp(z, [.03, .12, .16], [1, .5, 0])) * (.2 if sn < 0 else .07)
    x = (hw + out) * sgnp(sn, p) * (1 + ball * c) * (1 - waist)
    zz = z + .014 * max(0.0, (-y - .155) / .077) ** 2 * float(np.interp(z, [.03, .09], [1, 0]))   # toe spring
    zz += heel_lift(y) * float(np.interp(z, [.03, .22], [1, 0]))
    return Vector((s * (.1 + x), y, zz))
def bnrm(s, th, z):
    e = .003; a = bpt(s, th + e, z) - bpt(s, th - e, z); b = bpt(s, th, min(.262, z + e)) - bpt(s, th, max(.03, z - e))
    n = a.cross(b).normalized(); c = Vector((s * .1, -.03, z))
    return n if n.dot(bpt(s, th, z) - c) > 0 else -n
def tongue_face(th, z): return z > .083 and (abs(math.atan2(math.sin(th), math.cos(th))) < .36)

# ---------------------------------------------------------------- jeans
NJ = 28
def leg_shape(z):
    """(half width x, half depth y, centre y) of the jean leg at height z, before folds."""
    Z = [.07, .11, .15, .2, .25, .3, .34, .4, .5, .6, .7, .74]   # a relaxed straight leg, wide enough at the hem to fall over the boot
    rx = np.interp(z, Z, [.085, .084, .081, .078, .076, .074, .073, .076, .082, .088, .093, .094])
    ry = np.interp(z, Z, [.1, .097, .09, .086, .083, .08, .078, .08, .084, .089, .092, .093])
    cy = np.interp(z, Z, [-.022, -.02, -.014, -.008, -.004, -.002, -.002, 0, 0, .002, .004, .004])
    return rx, ry, cy
def hem_z(ph):
    """The hem breaks over the boot: over the top of the laces at the front, a little lower at the heel."""
    return .1 + .025 * math.sin(ph)
def jfold(ph, z):
    """Soft folds as a radius change: stacking above the hem, creases at the back and front of the knee, hip whiskers."""
    fr = math.exp(-(min(abs(ph - math.pi / 2), math.tau - abs(ph - math.pi / 2)) / .5) ** 2)   # front (u .25)
    bk = math.exp(-(min(abs(ph - 3 * math.pi / 2), math.tau - abs(ph - 3 * math.pi / 2)) / .55) ** 2)   # back (u .75)
    d = .006 * math.sin(z * 120 + 1.4 * math.sin(ph * 2 + z * 30)) * math.exp(-((z - .17) / .065) ** 2) * (1 - .5 * bk)
    d += .0028 * math.sin(z * 260) * math.exp(-((z - .345) / .03) ** 2) * (bk + .4 * fr)
    d -= .002 * (.5 + .5 * math.sin(z * 380 + ph * 3)) * math.exp(-((z - .67) / .03) ** 2) * fr
    return d
_rings = {}
def boot_clear(s, q, margin=.016):
    """Pushes a jeans point out of the boot (and its laces and eyelets, `margin` proud of it) along the line from the
    boot's middle, so the hem hangs over the boot instead of through it."""
    zk = round(min(max(q.z, .03), .262) / .002) * .002
    if zk not in _rings:
        yf, yb = float(np.interp(zk, BZ, YF)), float(np.interp(zk, BZ, YB)); cy = (yf + yb) / 2
        pts = [bpt(1, math.tau * i / 72, zk) for i in range(72)]
        ang = [math.atan2(p.y - cy, p.x - .1) for p in pts]; rad = [math.hypot(p.y - cy, p.x - .1) for p in pts]
        o = np.argsort(ang); _rings[zk] = (cy, np.array(ang)[o], np.array(rad)[o])
    cy, ang, rad = _rings[zk]
    if q.z > .275: return q
    dx, dy = s * (q.x - s * .1), q.y - cy; a = math.atan2(dy, dx)
    r = float(np.interp(a, ang, rad, period=math.tau)) + margin; d = math.hypot(dx, dy)
    if d >= r: return q
    k = r / max(d, 1e-6); return Vector((s * .1 + s * dx * k, cy + dy * k, q.z))
def jpt(s, ph, z, out=0.0, fold=True):
    """A point on the left (s 1) or right (s -1) jean leg: ph 0 at the inseam, pi/2 the front, pi the outseam."""
    rx, ry, cy = leg_shape(z); d = (jfold(ph, z) if fold else 0)
    q = boot_clear(s, Vector((s * (.1 - (rx + d) * math.cos(ph)), cy - (ry + d) * math.sin(ph), z)))
    if out:
        r = Vector((q.x - s * .1, q.y - cy, 0)).normalized(); q = q + r * out
    return q
def jnrm(s, ph, z):
    e = .002; a = jpt(s, ph + e, z) - jpt(s, ph - e, z); b = jpt(s, ph, z + e) - jpt(s, ph, z - e)
    n = a.cross(b).normalized(); c = Vector((s * .1, leg_shape(z)[2], z))
    return n if n.dot(jpt(s, ph, z) - c) > 0 else -n
def jtube(name, s, z0, z1, group, step=.01, hem=False):
    """A length of jean leg from z0 down to z1, or (hem) down to the hem, which dips lower at the heel."""
    n = max(3, int(round(abs(z1 - z0) / step)) + 1)
    vs, uvs, fs = [], [], []
    for j in range(n):
        t = j / (n - 1)
        for i in range(NJ + 1):
            ph = math.tau * i / NJ; z = z0 + ((hem_z(ph) if hem else z1) - z0) * t
            vs.append(jpt(s, ph, z)); uvs.append((i / NJ if s > 0 else 1 - i / NJ, (z - .12) / .6))
    if hem:   # the turned-under hem: the edge folds back up inside, so the cloth has a thickness
        for k, (dz, o) in enumerate(((-.0015, -.0012), (.004, -.0042), (.014, -.0045))):
            for i in range(NJ + 1):
                ph = math.tau * i / NJ; z = hem_z(ph) + dz
                vs.append(jpt(s, ph, z, out=o)); uvs.append((i / NJ if s > 0 else 1 - i / NJ, (z - .12) / .6))
        n += 3
    for j in range(n - 1):
        for i in range(NJ):
            a = j * (NJ + 1) + i; b = a + NJ + 1; fs.append((a, a + 1, b + 1, b))
    return mesh_obj(name, vs, fs, [DENIM], uvs=uvs, group=group)
for side, s in (('L', 1), ('R', -1)):
    LG, KN = GROUP['Leg_' + side], GROUP['Knee_' + side]
    jtube('JeansThigh' + side, s, .745, .325, LG)
    jtube('JeansShin' + side, s, .375, 0, KN, hem=True)
    # seams: a raised ridge with one row of stitches on the outseam, two rows (flat-felled) on the inseam
    for grp, z0, z1 in ((LG, .735, .33), (KN, .37, hem_z(0) + .006)):
        zz = np.linspace(z0, z1, 40)
        strip_tube('JeansOutseam' + side + ('T' if grp is LG else 'S'), [jpt(s, math.pi, z, out=.0006) for z in zz], .0026, SEAMD, grp, seg=5)
        Bg = Bits()
        stitches(Bg, [jpt(s, math.pi - .05, z, out=.0012) for z in zz], [jnrm(s, math.pi - .05, z) for z in zz])
        for off in (-.07, .07):
            stitches(Bg, [jpt(s, off, z, out=.001) for z in zz], [jnrm(s, off, z) for z in zz])
        Bg.out('JeansStitch' + side + ('T' if grp is LG else 'S'), THREAD, grp)
    Bc = Bits()   # the hem stitch, a finger's width above the edge
    ph_ = np.linspace(0, math.tau, 61)
    stitches(Bc, [jpt(s, p, hem_z(p) + .011, out=.0012) for p in ph_], [jnrm(s, p, hem_z(p) + .011) for p in ph_])
    Bc.out('JeansHemStitch' + side, THREAD, KN)

# ---------------------------------------------------------------- boots
for side, s in (('L', 1), ('R', -1)):
    KN = GROUP['Knee_' + side]
    zs = list(np.linspace(.03, .225, 22))
    vs, uvs, fs, fm = [], [], [], []
    for z in zs:
        for i in range(NB + 1):
            th = math.tau * i / NB; vs.append(bpt(s, th, z)); uvs.append((i / NB * 3, z * 6))
    for j in range(len(zs) - 1):
        for i in range(NB):
            a = j * (NB + 1) + i; b = a + NB + 1; fs.append((a, a + 1, b + 1, b))
            fm.append(1 if tongue_face(math.tau * (i + .5) / NB, (zs[j] + zs[j + 1]) / 2) else 0)
    mesh_obj('BootUpper' + side, vs, fs, [NUBUCK, TONGUE], uvs=uvs, fmat=fm, group=KN)
    # the padded collar: a puffed band of dark leather above the nubuck and a rolled top edge
    vs, fs = [], []
    for k, (z, o) in enumerate(((.222, .0), (.228, .005), (.245, .0065), (.258, .004))):
        for i in range(NB):
            vs.append(bpt(s, math.tau * i / NB, z, out=o))
    for j in range(3):
        for i in range(NB):
            a = j * NB + i; b = a + NB; fs.append((a, (a + 1) - (NB if i == NB - 1 else 0), (b + 1) - (NB if i == NB - 1 else 0), b))
    mesh_obj('BootCollar' + side, vs, fs, [COLLAR], group=KN)
    strip_tube('BootCollarRoll' + side, [bpt(s, math.tau * i / NB, .262, out=.0005) for i in range(NB)], .0065, COLLAR, KN, seg=6, closed=True)
    # the sole, as on a classic wheat work boot: a honey midsole band with a groove round it, over a reddish gum outsole
    # with square notches cut along its edge. It follows the toe spring, so the toe lifts off the ground.
    def sole_band(name, z_top, z_bot, out, m):
        top = [bpt(s, math.tau * i / NB, .03, out=out) for i in range(NB)]
        vs = [Vector((p.x, p.y, p.z - (.03 - z_top))) for p in top] + [Vector((p.x, p.y, max(0.0, p.z - (.03 - z_bot) - (heel_lift(p.y) if z_bot == 0 else 0)))) for p in top]
        fs = [tuple(range(NB))[::-1], tuple(range(NB, 2 * NB))] + [(i, (i + 1) % NB, NB + (i + 1) % NB, NB + i) for i in range(NB)]
        mesh_obj(name + side, vs, fs, [m], smooth=False, group=KN)
        return top
    sole_band('BootMidsole', .031, .017, .0072, SOLE)
    ring = sole_band('BootOutsole', .017, 0.0, .0082, GUM)
    strip_tube('BootSoleGroove' + side, [Vector((p.x, p.y, p.z - .007)) for p in [bpt(s, math.tau * i / NB, .03, out=.0074) for i in range(NB)]], .0011, LUG, KN, seg=4, closed=True)
    L = Bits()   # the notches: dark square cuts along the outsole's lower edge, one per stretch
    for i in range(NB):
        p = ring[i]; q = ring[(i + 1) % NB]; t = q - p; nrm = Vector((t.y, -t.x, 0)).normalized()
        if nrm.dot(Vector((p.x - s * .1, p.y + .07, 0))) < 0: nrm = -nrm
        c = (p + q) / 2; c.z = max(0.0, c.z - .03 - heel_lift(c.y)) + .0055
        L.box(c + nrm * .0004, (t.length * .45, .0016, .012), t, Vector((0, 0, 1)))
    L.out('BootLugs' + side, LUG, KN)
    # stitching: the heel counter and the side seams in double rows, and round under the collar (the front stays plain)
    B = Bits()
    for dz in (0.0, .007):
        th_ = np.linspace(2.25, math.tau - 2.25, 40)   # heel counter: rises to the back of the heel
        pts = [(t, .04 + .08 * (1 - ((t - math.pi) / (math.pi - 2.25)) ** 2) + dz) for t in th_]
        stitches(B, [bpt(s, t, z, out=.0009) for t, z in pts], [bnrm(s, t, z) for t, z in pts])
        for sg in (-1, 1):   # the vamp seams: from the sole up each side to the lacing
            pts = [(sg * (1.75 - 1.33 * u), .04 + .072 * u + dz * .7) for u in np.linspace(0, 1, 24)]
            stitches(B, [bpt(s, t, z, out=.0009) for t, z in pts], [bnrm(s, t, z) for t, z in pts])
    th_ = np.linspace(.42, math.tau - .42, 70)
    stitches(B, [bpt(s, t, .219, out=.0009) for t in th_], [bnrm(s, t, .219) for t in th_])
    B.out('BootStitch' + side, BTHREAD, KN)
    # brass eyelets low down, speed hooks higher, and laces criss-crossing between them to a bow
    E = Bits(); holes = []
    hz_ = (.094, .118, .143, .168, .193, .214, .236)
    for k, z in enumerate(hz_):
        row = []
        for sg in (-1, 1):
            th = sg * .4; p = bpt(s, th, z, out=.001); n = bnrm(s, th, z); row.append((p, n))
            t = bpt(s, th + .1, z) - bpt(s, th - .1, z)
            if k < 4:
                for g in range(6):   # an eyelet ring as six little blocks
                    a = g / 6 * math.tau; up = n.cross(t).normalized(); tt = t.normalized()
                    E.box(p + (tt * math.cos(a) + up * math.sin(a)) * .0045, (.003, .0022, .0018), tt * -math.sin(a) + up * math.cos(a), n)
            else:   # a speed hook: a post and a hooked lip
                E.box(p + n * .002, (.004, .004, .004), t, n); E.box(p + n * .0045 + Vector((0, 0, .002)), (.006, .003, .002), t, n)
        holes.append(row)
    E.out('BootEyelets' + side, BRASS, KN)
    def lace(name, A, B):   # from eyelet A to eyelet B over the boot's surface, never through it
        (ta, za), (tb, zb) = A, B
        pts = [bpt(s, ta + (tb - ta) * t, za + (zb - za) * t, out=.0042) for t in np.linspace(0, 1, 9)]
        strip_tube(name, pts, .0021, LACE, KN, seg=5)
    for k in range(len(hz_) - 1):
        for sa in (-1, 1):
            lace('BootLace%s%d%d' % (side, k, sa > 0), (sa * .4, hz_[k]), (-sa * .4, hz_[k + 1]))
    lace('BootLaceTop' + side, (-.4, hz_[-1]), (.4, hz_[-1]))
    # a pull loop at the back of the collar
    strip_tube('BootPull' + side, [bpt(s, math.pi - .12, .248, out=.004), bpt(s, math.pi, .275, out=.006), bpt(s, math.pi + .12, .248, out=.004)], .003, COLLAR, KN, seg=5)

# join each group's small bits per material so the game gets a handful of meshes, not dozens
for gname, g in GROUP.items():
    by = {}
    for o in list(g.children):
        if o.type == 'MESH': by.setdefault(o.data.materials[0].name if len(o.data.materials) == 1 else o.name, []).append(o)
    for k, objs in by.items():
        if len(objs) < 2: continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
        bpy.context.active_object.name = gname.replace('_', '') + k

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE'
    sc.render.resolution_x, sc.render.resolution_y = 900, 1100
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs['Color'].default_value = (.5, .5, .55, 1)
    for ang, en in ((( .9, 0, .6), 3.0), ((1.2, 0, -2.4), 1.2)):
        l = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); l.data.energy = en; l.rotation_euler = ang; coll().objects.link(l)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for nm, loc, at in (('front', (.55, -1.05, .55), (0, -.04, .36)), ('boots', (.35, -.55, .28), (0, -.06, .12)), ('top', (0, -.08, .95), (0, -.081, .0)), ('side', (.75, -.08, .12), (0, -.08, .12))):
        cam.location = loc; cam.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = PREVIEW.replace('.png', '_' + nm + '.png'); bpy.ops.render.render(write_still=True)

bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for c in root.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'keeper_legs.glb'), export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
print('KEEPER_LEGS_OK', sum(1 for c in root.children_recursive if c.type == 'MESH'), 'meshes')
