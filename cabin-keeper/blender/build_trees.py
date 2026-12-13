"""
The forest's pines for Cabin Keeper: plump storybook spruces in stacked, scalloped skirts with pillowy snow.

  blender.exe -b --factory-startup --python build_trees.py -- <out_dir> [--preview <preview_dir>]

Writes trees.glb (then run glb_to_json.js). Every tree is one top-level node holding ONE mesh, with its origin at the foot
of the trunk, Blender Z up. The game instances these (one MultiMesh per tree kind and material), so keep each tree a single
object. Three materials only (Needles, TreeSnow, Bark: 1.0's glow table, Godot's Pines.dress and the chopping code look
them up by name); the tones live in a vertex colour ("Color", linear, a multiplier of the material's colour, never above 1).

  Tree_pine1  a full, classic spruce (about 3.9 m)
  Tree_pine2  tall and slender (about 5.2 m)
  Tree_pine3  short, wide and heavy with snow (about 3.4 m)
  Tree_pine4  an old tree: bare lower trunk with dead stubs, a gap-toothed side, a crooked top (about 4.6 m)
  Tree_pine5  a round, plump fir with many small scallops and light snow (about 4.2 m)
  Tree_pine6  a twin-topped spruce: the leader forked years ago (about 4.4 m)
  Tree_pine7  wind-swept: its tiers reach out downwind, the snow drifted on the windward side (about 4.0 m)
  Tree_pine8  a squat snow gumdrop, nearly buried (about 3.0 m)
  Tree_yard1/2  yard pines with their lower boughs trimmed to sawn stubs (the ones you fell): the trunk shows to about 1.2 m
  Tree_young  a young pine for the forest edge (about 1.6 m)
  Tree_far    a cheap silhouette for the far ring (a few hundred triangles)

The look: each tier is a solid skirt, domed on top, its edge cut into rounded lobes that hang a little lower at their
crests, with a rounded rim and a dark underside. Every tier's rim hangs down into the snow of the tier below, so you
never see through the crown. Snow lies on each tier as a thick pillow that stops short in the notches (green shows) and
on some crests spills over the rim in a rounded tongue. A fat puff of snow sits on top, the leader poking through it.
Tones: deep blue-green inside and underneath, lighter and a touch warmer at the lobe tips, cool blue snow shadows,
warm red-brown bark. The script checks every tree for gaps between tiers and for snow poking through the tier above.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', 'assets')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
# --smooth (2.0, Christian 2026-12-13: less blocky): finer rings and scallops, smooth shading with sharp rims, one tone per
# ring; writes pines_smooth.glb for Godot's Pines.look. Without it the 1.0 trees.glb is unchanged.
SMOOTH = '--smooth' in ARGS
bpy.ops.wm.read_factory_settings(use_empty=True)
TAU = 2 * math.pi

# the material colours are the lightest tone of each; the vertex colour darkens and tints from there
BASE = {'Needles': 0x3C6A47, 'TreeSnow': 0xF3F6FA, 'Bark': 0x74503A, 'BirchBark': 0xF0ECE2}
MATS = [mat(k, c, r) for k, c, r in [('Needles', BASE['Needles'], .95), ('TreeSnow', BASE['TreeSnow'], .9), ('Bark', BASE['Bark'], .95), ('BirchBark', BASE['BirchBark'], .9)]]
NEEDLES, SNOW, BARK, BIRCH = range(4)
TONES = {   # target colours (sRGB), per material
    NEEDLES: {'under': 0x0D1E15, 'inner': 0x15301F, 'body': 0x21452F, 'bodyB': 0x1D4136, 'bodyC': 0x274A2C, 'tip': 0x2E593A,
              'rim': 0x3C6A47, 'lip': 0x183826, 'leader': 0x2B5538},
    SNOW: {'snow': 0xF3F6FA, 'snow2': 0xE9EFF7, 'side': 0xD8E1EF, 'rim': 0xC6D2E6},
    BIRCH: {'white': 0xF0ECE2, 'cream': 0xE4DDCC, 'grey': 0xC8C2B6, 'dash': 0x2F2A26, 'base': 0x5E5750, 'twig': 0x5A3A2C, 'twigL': 0x7A5A48},
    BARK: {'bark': 0x5C3C2A, 'barkD': 0x41291C, 'barkL': 0x74503A, 'barkR': 0x66402D, 'wood': 0xB08A5E, 'woodD': 0x8C6A45},
}
# 'wood' (a sawn stub's face) is lighter than the bark: the bark material's base must be the lightest bark tone, so the
# stub faces are capped at 1.0 and come out as barkL; good enough for a 6 cm disc, and keeps one bark material.
def _mul(m, name):
    b, t = lin(BASE[MATS[m].name]), lin(TONES[m][name])
    return tuple(min(1.0, t[i] / max(b[i], 1e-5)) for i in range(3))
MUL = {m: {k: _mul(m, k) for k in TONES[m]} for m in TONES}


class Builder:
    """Collects faces with a material and a flat per-face colour, then makes one flat-shaded object."""
    def __init__(self, seed):
        self.bm = bmesh.new(); self.col = self.bm.loops.layers.float_color.new('Color'); self.rnd = random.Random(seed * 7 + 1)
        self.snow_faces, self.tiers = [], []
    def v(self, p): return self.bm.verts.new(tuple(p))
    def f(self, vs, m, tone, jit=.05):
        if SMOOTH: jit = 0.0   # flat per-face jitter shows as blotches once shading is smooth
        if len({id(x) for x in vs}) < 3: return None
        try: face = self.bm.faces.new(vs)
        except ValueError: return None
        face.material_index = m
        c = MUL[m][tone]; k = 1 + (self.rnd.random() - .5) * 2 * jit
        rgb = tuple(min(1.0, max(0.0, c[i] * k * (1 + (self.rnd.random() - .5) * jit * .5))) for i in range(3))
        for lp in face.loops: lp[self.col] = (*rgb, 1.0)
        return face
    def strip(self, a, b, m, tone_of, closed=True):
        """Faces between two rings (lists of verts, or a single vert for a pole), ring a -> ring b, so that walking
        a, b outward/downward keeps every face's front on the outside of the sheet."""
        n = len(a) if isinstance(a, list) else len(b)
        for j in range(n if closed else n - 1):
            k = (j + 1) % n
            a0, a1 = (a[j], a[k]) if isinstance(a, list) else (a, a)
            b0, b1 = (b[j], b[k]) if isinstance(b, list) else (b, b)
            if a0 is a1: self.f((a0, b0, b1), m, tone_of(j))
            elif b0 is b1: self.f((a0, b0, a1), m, tone_of(j))
            else: self.f((a0, b0, b1, a1), m, tone_of(j))
    def finish(self, name):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        self.bm.verts.index_update()
        if SMOOTH:   # blend each vertex's tone over the faces of its material round it: soft bands, not tiles
            acc = {}
            for fc in self.bm.faces:
                for lp in fc.loops:
                    a = acc.setdefault((lp.vert.index, fc.material_index), [0, 0, 0, 0]); c = lp[self.col]
                    a[0] += c[0]; a[1] += c[1]; a[2] += c[2]; a[3] += 1
            for fc in self.bm.faces:
                for lp in fc.loops:
                    a = acc[(lp.vert.index, fc.material_index)]; lp[self.col] = (a[0] / a[3], a[1] / a[3], a[2] / a[3], 1.0)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-6, edges=self.bm.edges)
        self.bm.to_mesh(me); self.bm.free()
        o = bpy.data.objects.new(name, me); coll().objects.link(o)
        for m in MATS: o.data.materials.append(m)
        for p in o.data.polygons: p.use_smooth = SMOOTH
        if SMOOTH: me.set_sharp_from_angle(angle=math.radians(52))   # round domes, crisp rims and snow edges
        ca = me.color_attributes.get('Color'); me.color_attributes.active_color = ca
        me.color_attributes.render_color_index = me.color_attributes.find('Color')
        o['tiers'] = len(self.tiers)
        return o


# ------------------------------------------------------------------------------------------------- the trunk

def trunk(B, rnd, h, r0, r1, lean=(0, 0), sides=12 if SMOOTH else 7, rings=5, roots=4):
    """A fluted, slightly wandering trunk in warm red-brown bark streaks, roots flaring into the snow."""
    ring = []
    for i in range(rings + 1):
        t = i / rings; z = t * h
        rr = (r0 + (r1 - r0) * t) * (1 + .35 * max(0, .18 - t) / .18)          # the flare at the foot
        cx = lean[0] * t * t * h + noise.noise(Vector((t * 3, 1.7, 0))) * .03
        cy = lean[1] * t * t * h + noise.noise(Vector((2.3, t * 3, 0))) * .03
        row = []
        for k in range(sides):
            a = k / sides * TAU + i * .21
            f = 1 + (.12 if k % 2 else -.05) + (rnd.random() - .5) * .06   # flutes
            row.append(B.v((cx + math.cos(a) * rr * f, cy + math.sin(a) * rr * f, z - (.03 if i == 0 else 0))))
        ring.append(row)
    for i in range(rings):
        B.strip(ring[i], ring[i + 1], BARK, lambda k, i=i: 'barkD' if (k * 3 + i) % 5 == 0 else 'barkL' if (k + i * 2) % 7 == 0 else 'barkR' if (k + i) % 3 == 0 else 'bark')
    B.strip(ring[-1], B.v((lean[0] * h, lean[1] * h, h + .05)), BARK, lambda k: 'barkD')
    for q in range(roots):   # low wedges running out from the flutes and diving into the snow
        a = q / roots * TAU + rnd.random() * .8; L = r0 * (2.1 + rnd.random() * 1.2); w = r0 * .38
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        top = B.v(d * r0 * .6 + Vector((0, 0, r0 * 1.3))); l0 = B.v(d * r0 * .7 + s * w + Vector((0, 0, -.02)))
        r_0 = B.v(d * r0 * .7 - s * w + Vector((0, 0, -.02))); mid = B.v(d * (r0 + L) * .5 + Vector((0, 0, r0 * .35))); end = B.v(d * L + Vector((0, 0, -.04)))
        B.f((top, l0, mid), BARK, 'bark'); B.f((top, mid, r_0), BARK, 'barkD'); B.f((l0, end, mid), BARK, 'barkD'); B.f((mid, end, r_0), BARK, 'bark')

def trunk_at(h, lean, z):
    t = min(1, max(0, z / h))
    return Vector((lean[0] * t * t * h + noise.noise(Vector((t * 3, 1.7, 0))) * .03, lean[1] * t * t * h + noise.noise(Vector((2.3, t * 3, 0))) * .03, z))

def stub(B, rnd, base, a, r, L, up=.25, sawn=False, snow=True):
    """A short branch stub off the trunk: dead and twiggy on the old tree, cleanly sawn on the yard pines (pale end)."""
    d = Vector((math.cos(a), math.sin(a), up)).normalized()
    s = Vector((-math.sin(a), math.cos(a), 0)); u = d.cross(s).normalized()
    sides = 5
    r0 = [B.v(base + (s * math.cos(k / sides * TAU) + u * math.sin(k / sides * TAU)) * r) for k in range(sides)]
    end = base + d * L
    r1 = [B.v(end + (s * math.cos(k / sides * TAU) + u * math.sin(k / sides * TAU)) * r * (.8 if sawn else .45)) for k in range(sides)]
    B.strip(r0, r1, BARK, lambda k: 'barkD' if k % 2 else 'bark')
    if sawn: B.strip(r1, B.v(end + d * .004), BARK, lambda k: 'wood')
    else: B.strip(r1, B.v(end + d * r * 1.6), BARK, lambda k: 'barkD')
    if snow:   # a little dab of snow along the top of the stub
        top = [B.v(base + d * L * t + u * r * (1.05 if t < .9 else .6) + s * r * x * (.7 if t < .9 else .4)) for t in (.15, .55, .9) for x in (-1, 0, 1)]
        lift = [B.v(p.co + u * r * (.9 if i % 3 == 1 else .35)) for i, p in enumerate(top)]
        for t in range(2):
            for x in range(2):
                i0 = t * 3 + x
                B.f((lift[i0], lift[i0 + 1], lift[i0 + 4], lift[i0 + 3]), SNOW, 'snow2')
        for t in range(2):   # sides down into the bark
            B.f((top[t * 3], lift[t * 3], lift[t * 3 + 3], top[t * 3 + 3]), SNOW, 'side')
            B.f((lift[t * 3 + 2], top[t * 3 + 2], top[t * 3 + 5], lift[t * 3 + 5]), SNOW, 'side')


# ------------------------------------------------------------------------------------------------- one tier

LOBE = {6: [0, .5, .87, 1, .87, .5], 4: [0, .72, 1, .72], 2: [0, 1], 8: [math.sin(math.pi * q / 8) ** .55 for q in range(8)]}   # a scallop: a sharp notch, a round crest

class Tier:
    """One skirt of the crown. Its top is a dome (ze + H at the trunk, ze at the rim), its rim cut into lobes that reach
    farther and hang lower at their crests. surf(u, j): the top surface at radial fraction u along column j."""
    def __init__(s, rnd, c, ze, H, R, lobes, sub=8 if SMOOTH else 6, amp=.14, dip=.12, lip=.1, p=1.8, tilt=(0, 0), reach=lambda a: 1.0, jag=.16):
        s.c, s.ze, s.H, s.R, s.p, s.tilt, s.lip = Vector(c), ze, H, R, p, tilt, lip
        s.sub = sub; s.A = lobes * sub; ph = rnd.random() * TAU
        lr = [1 + (rnd.random() - .5) * jag for _ in range(lobes)]
        s.ang, s.lob, s.reach, s.dip = [], [], [], []
        for j in range(s.A):
            L, q = divmod(j, sub); lob = LOBE[sub][q]
            a = ph + (j + (rnd.random() - .5) * .25 * (q != 0)) / s.A * TAU
            l = lr[L] if q else (lr[L] + lr[L - 1]) * .5
            s.ang.append(a); s.lob.append(lob)
            s.reach.append(R * l * reach(a) * (1 + amp * (lob - .45)))
            s.dip.append(dip * H * lob * l)
    def xy(s, r, j):
        return Vector((s.c.x + math.cos(s.ang[j]) * r, s.c.y + math.sin(s.ang[j]) * r, 0))
    def rad(s, u, j): return s.R * u + (s.reach[j] - s.R) * u ** 3
    def zt(s, x, y): return s.tilt[0] * (x - s.c.x) + s.tilt[1] * (y - s.c.y)
    def surf(s, u, j):
        p = s.xy(s.rad(u, j), j)
        p.z = s.ze + s.H * (1 - u ** s.p) - s.dip[j] * u ** 4 + s.zt(p.x, p.y)
        return p
    def edge(s, j, r_k, dz):   # a point round the rim: r_k times the lobe's reach, dz below the rim's top
        p = s.xy(s.reach[j] * r_k, j); p.z = s.ze - s.dip[j] - dz + s.zt(p.x, p.y)
        return p
    def top_z(s, x, y):
        """The skirt's top surface over (x, y), or None outside it (the smooth surface: the mesh sits a few mm under it)."""
        d = Vector((x - s.c.x, y - s.c.y)); r = d.length
        a = math.atan2(d.y, d.x)
        f = ((a - s.ang[0]) % TAU) / TAU * s.A; j0 = int(f) % s.A; j1 = (j0 + 1) % s.A; w = f - int(f)
        reach = s.reach[j0] * (1 - w) + s.reach[j1] * w
        if r >= reach: return None
        lo, hi = 0.0, 1.0
        for _ in range(30):
            m = (lo + hi) * .5
            if s.R * m + (reach - s.R) * m ** 3 < r: lo = m
            else: hi = m
        dip = s.dip[j0] * (1 - w) + s.dip[j1] * w
        return s.ze + s.H * (1 - lo ** s.p) - dip * lo ** 4 + s.zt(x, y)

def skirt(B, T, U=None, under=True, tones=None):
    """The needles of tier T: domed top in rings U, a rounded rim, a dark underside back to the trunk."""
    U = U or ((.12, .32, .52, .7, .86, 1.0) if SMOOTH else (.18, .5, .8, 1.0))
    rnd = B.rnd
    body = [rnd.choice(tones or ('body', 'body', 'bodyB', 'bodyC')) for _ in range(T.A // T.sub)]
    apex = B.v(T.surf(0, 0) + Vector((0, 0, .01)))
    rings = [[B.v(T.surf(u, j)) for j in range(T.A)] for u in U]
    bulge = [B.v(T.edge(j, 1.018, T.lip * .45)) for j in range(T.A)]
    lipr = [B.v(T.edge(j, .95, T.lip * (1 + .3 * T.lob[j]))) for j in range(T.A)]
    def tone_ring(k):
        def f(j):
            if k == 0: return 'inner'
            if k == len(U) - 1: return 'rim' if T.lob[j] > .9 else 'tip'
            if k == len(U) - 2 and T.lob[j] > .5: return 'tip'
            return body[j // T.sub]
        return f
    B.strip(apex, rings[0], NEEDLES, tone_ring(0))
    for k in range(len(U) - 1): B.strip(rings[k], rings[k + 1], NEEDLES, tone_ring(k + 1))
    B.strip(rings[-1], bulge, NEEDLES, lambda j: 'tip' if T.lob[j] > .5 else body[j // T.sub])
    B.strip(bulge, lipr, NEEDLES, lambda j: 'lip')
    if under:
        inner = [B.v(T.xy(T.R * .2, j) + Vector((0, 0, T.ze + T.H * .42 + T.zt(*T.xy(T.R * .2, j).xy)))) for j in range(T.A)]
        B.strip(lipr, inner, NEEDLES, lambda j: 'under')
        B.strip(inner, B.v(T.c + Vector((0, 0, T.ze + T.H * .5))), NEEDLES, lambda j: 'under')
    else:
        B.strip(lipr, B.v(T.c + Vector((0, 0, T.ze + T.H * .1))), NEEDLES, lambda j: 'under')

def snowcap(B, T, amount, th, wrap=.5, V=None, full=False, simple=False, hid=.0):
    """A pillow of snow on tier T: thick in the middle, rounded at its edge, stopping short in the lobes' notches and on
    some crests spilling over the rim in a tongue. Columns that do not spill end tucked down inside the needles."""
    V = V or ((.2, .42, .64, .84, 1.0) if SMOOTH else (.3, .66, 1.0))
    rnd = B.rnd; nl = T.A // T.sub
    spill = [amount > .55 and rnd.random() < wrap for _ in range(nl)]
    cov, wr = [], []
    lj = [(rnd.random() - .5) * .08 for _ in range(nl)]
    for j in range(T.A):
        L, q = divmod(j, T.sub); lob = T.lob[j]
        w = full or (spill[L] and (lob > .95 or (lob > .8 and rnd.random() < .5)))
        f = (.3 + .32 * lob ** 1.5 + lj[L]) * (.55 + .45 * min(1.2, amount))   # a frosting band below the tier above: down the crests, back up in the notches
        c = 1.0 if w else min(.97, hid + (1 - hid) * f)
        cov.append(c); wr.append(w and not simple)
    prof = [1, .98, .86, .55][-len(V):] if len(V) <= 4 else [1] * (len(V) - 3) + [.98, .86, .55]
    apex = B.v(T.surf(0, 0) + Vector((0, 0, th)))
    rings = []
    for k, v in enumerate(V):
        row = []
        for j in range(T.A):
            u = v * cov[j]; p = T.surf(u, j); p.z += th * prof[k] * (.85 + .3 * noise.noise(Vector((p.x * 3, p.y * 3, k))) * .5 + .15)
            row.append(B.v(p))
        rings.append(row)
    over = [B.v(T.edge(j, 1.03, T.lip * .22) if wr[j] else T.surf(cov[j] * 1.0, j) - Vector((0, 0, .025))) for j in range(T.A)]
    B.strip(apex, rings[0], SNOW, lambda j: 'snow')
    for k in range(len(V) - 1):
        B.strip(rings[k], rings[k + 1], SNOW, lambda j, k=k: 'snow' if k < len(V) - 2 else ('snow2' if rnd.random() < .6 else 'snow'))
    B.strip(rings[-1], over, SNOW, lambda j: 'side' if wr[j] else 'rim')
    if not simple:
        tuck = [B.v(T.edge(j, .99, T.lip * .5) if wr[j] else T.surf(max(0, cov[j] - .03), j) - Vector((0, 0, .06))) for j in range(T.A)]
        B.strip(over, tuck, SNOW, lambda j: 'rim')
    B.tiers.append((T, rings, cov))

def puff(B, c, rx, rz, segs=9, rings=3, sink=.35, tone='snow'):
    """A round dollop of snow, its lower part sunk into whatever it sits on."""
    rnd = B.rnd; rows = []
    for i in range(1, rings + 1):
        t = i / rings * (math.pi / 2 + sink)
        el = math.pi / 2 - t
        rows.append([B.v(c + Vector((math.cos(k / segs * TAU) * rx * math.cos(el) * (1 + (rnd.random() - .5) * .12),
                                       math.sin(k / segs * TAU) * rx * math.cos(el) * (1 + (rnd.random() - .5) * .12), rz * math.sin(el)))) for k in range(segs)])
    top = B.v(c + Vector((0, 0, rz)))
    B.strip(top, rows[0], SNOW, lambda j: tone)
    for i in range(rings - 1): B.strip(rows[i], rows[i + 1], SNOW, lambda j, i=i: tone if i == 0 else 'snow2' if i < rings - 2 else 'side')

def leader(B, base, h, r, tilt=(0, 0)):
    """The very top: a narrow spire of needles with a little cap of snow."""
    sides = 5
    ring = [B.v(base + Vector((math.cos(k / sides * TAU) * r, math.sin(k / sides * TAU) * r, 0))) for k in range(sides)]
    mid = [B.v(base + Vector((tilt[0] * .45 + math.cos(k / sides * TAU + .6) * r * .5, tilt[1] * .45 + math.sin(k / sides * TAU + .6) * r * .5, h * .55))) for k in range(sides)]
    tip = B.v(base + Vector((tilt[0], tilt[1], h)))
    B.strip(ring, mid, NEEDLES, lambda k: 'leader' if k % 2 else 'tip')
    B.strip(mid, tip, NEEDLES, lambda k: 'tip')


# ------------------------------------------------------------------------------------------------- a whole pine

def pine(name, seed, height, width, n, lobes=(9, 5), shape=1.0, slope=1.05, p=1.8, amp=.14, dip=.12, jag=.16,
         snow=1.0, wrap=0, lean=(0, 0), bare=0.0, gap=None, twin=False, wind=None, trunk_r=.15, top_tilt=(0, 0),
         stubs=0, sawn=0, young=False, tones=None, puff_k=1.0, roots=4):
    rnd = random.Random(seed); B = Builder(seed)
    crown0 = height * (.15 + bare)
    lead_h = height * (.07 if not young else .1)
    jr = [(rnd.random() - .5) * .08 for _ in range(24)]; jh = [(rnd.random() - .5) * .1 for _ in range(24)]
    def layout(slope):   # radii, heights, rims and snow of n tiers stacked so each rim hangs into the snow below
        R = [width * (.2 + .8 * (1 - i / (n - 1)) ** shape) * (1 + jr[i]) for i in range(n)]
        H = [r * slope * (1 + jh[i]) + .06 for i, r in enumerate(R)]
        lip = [.2 * h + .04 for h in H]
        th = [(.065 + .06 * snow) * (r / 1.4) ** .45 for r in R]
        ze = [crown0]
        for i in range(n - 1): ze.append(ze[i] + H[i] * (1 - (R[i + 1] / R[i]) ** p) + .5 * th[i] + .4 * lip[i + 1])
        return R, H, lip, th, ze, (height - lead_h * .6 - crown0) / (ze[-1] + H[-1] - crown0)
    for _ in range(8):   # find the skirts' steepness that fills the height with n tiers
        R, H, lip, th, ze, k = layout(slope); slope *= k ** .9
    R, H, lip, th, ze, k = layout(slope); B.slope = slope
    ze = [crown0 + (z - crown0) * k for z in ze]; H = [h * k for h in H]; lip = [l * k for l in lip]; th = [t * k for t in th]
    B.k = k
    def lean_at(z): return Vector((lean[0] * (z / height) ** 2 * height, lean[1] * (z / height) ** 2 * height, 0))
    trunk(B, rnd, height * .8, trunk_r, trunk_r * .28, lean=lean, roots=0 if young else roots)
    def reach_fn(i):
        def f(a):
            m = 1.0
            if wind: m *= 1 + wind[1] * math.cos(a - wind[0])
            if gap and i < n * .6:
                da = abs((a - gap[0] + math.pi) % TAU - math.pi)
                if da < gap[1]: m *= gap[2] + (1 - gap[2]) * (da / gap[1]) ** 2
            return m
        return f
    twin_from = n - 2 if twin else n
    if twin: B.solid_to = ze[twin_from] / height
    for i in range(n):
        t = i / (n - 1)
        L = max(lobes[1], round(lobes[0] + (lobes[1] - lobes[0]) * t))
        c = lean_at(ze[i]) + Vector(((rnd.random() - .5) * .05 * R[i], (rnd.random() - .5) * .05 * R[i], 0))
        if wind: c += Vector((math.cos(wind[0]), math.sin(wind[0]), 0)) * wind[1] * .35 * R[i] * t
        tilt = ((rnd.random() - .5) * .07, (rnd.random() - .5) * .07)
        snow_i = snow * (.8 + rnd.random() * .35) * (1 - .15 * t)
        hid = R[i + 1] / R[i] * .92 if i < n - 1 else 0
        def tier(c, R_, H_, ze_, lip_, th_, full=False):
            T = Tier(rnd, c, ze_, H_, R_, L, amp=amp, dip=dip, lip=lip_, p=p, tilt=tilt, reach=reach_fn(i), jag=jag)
            skirt(B, T, tones=tones)
            snowcap(B, T, snow_i, th_, wrap=wrap, full=full, hid=hid)
            return T
        if i < twin_from:
            tier(c, R[i], H[i], ze[i], lip[i], th[i], full=(i == n - 1))
        else:   # the forked top: two smaller stacks side by side, the second a little lower
            a = seed * 1.3
            off = Vector((math.cos(a), math.sin(a), 0)) * R[twin_from - 1] * .36
            for side, drop, sc in ((1, 0, .82), (-1, .14, .74)):
                tier(c + off * side, R[i] * sc, H[i] * sc, ze[i] - drop * H[i], lip[i] * sc, th[i], full=(i == n - 1))
    # the top: a fat puff of snow with the leader poking through it, or two on a forked tree
    tops = []
    if twin:
        a = seed * 1.3; off = Vector((math.cos(a), math.sin(a), 0)) * R[twin_from - 1] * .36
        cn = lean_at(ze[-1])
        tops = [(cn + off, ze[-1] + H[-1] * .82, R[-1] * .82, 1.0), (cn - off, ze[-1] - .14 * H[-1] + H[-1] * .74, R[-1] * .74, .7)]
    else:
        tops = [(lean_at(ze[-1]), ze[-1] + H[-1], R[-1], 1.0)]
    for cc, z, r, hk in tops:
        base = Vector((cc.x, cc.y, z))
        leader(B, base - Vector((0, 0, .05)), lead_h * hk, .055 + r * .12, tilt=top_tilt)
        puff(B, base + Vector((0, 0, th[-1] * .3)), r * .36 * puff_k + .05, (r * .3 + .05) * puff_k, segs=20 if SMOOTH else 10, rings=7 if SMOOTH else 4, sink=.5)
    # branch stubs on the bare trunk: dead twigs on the old tree, sawn stubs on the trimmed yard pines
    for q in range(stubs + sawn):
        clear = ze[0] - dip * H[0] - lip[0] * 1.35 - .08   # the bare trunk you can see under the lowest rim
        z = .3 + (clear - .3) * (q + .3 + .4 * rnd.random()) / (stubs + sawn) if clear > .45 else .35
        a = rnd.random() * TAU
        r_here = trunk_r * (1 - .72 * z / (height * .8)) * 1.02
        base = trunk_at(height * .8, lean, z) + Vector((math.cos(a), math.sin(a), 0)) * r_here * .7
        if q < stubs: stub(B, rnd, base, a, .022 + .012 * rnd.random(), .18 + .2 * rnd.random(), up=.1 + .3 * rnd.random())
        else: stub(B, rnd, base, a, .03 + .01 * rnd.random(), .06 + .03 * rnd.random(), up=.05, sawn=True)
    o = B.finish(name)
    o['crown0'] = crown0; o['tier_k'] = k
    return o, B


def far_pine(name, seed, height=4.2, width=1.5, tiers=4):
    """The far ring: three or four scalloped tiers with snow, a few hundred triangles."""
    rnd = random.Random(seed); B = Builder(seed)
    trunk(B, rnd, height * .3, .13, .1, sides=5, rings=1, roots=0)
    n = tiers; crown0 = height * .1
    R = [width * (.25 + .75 * (1 - i / (n - 1))) for i in range(n)]
    H = [r * .95 for r in R]; lip = [.12 * h for h in H]
    ze = [crown0]
    for i in range(n - 1): ze.append(ze[i] + H[i] * (1 - (R[i + 1] / R[i]) ** 1.8) + .3 * lip[i + 1] + .04)
    k = (height * .97 - crown0) / (ze[-1] + H[-1] - crown0)
    ze = [crown0 + (z - crown0) * k for z in ze]; H = [h * k for h in H]
    for i in range(n):
        T = Tier(rnd, (0, 0, 0), ze[i], H[i], R[i], 6 if i < n - 1 else 5, sub=2, amp=.2, dip=.12, lip=lip[i] * k, p=1.8)
        skirt(B, T, U=(.5, 1.0), under=False, tones=('body', 'bodyB'))
        snowcap(B, T, 1.15, .08, wrap=0, V=(.6, 1.0), full=(i == n - 1), simple=True, hid=R[i + 1] / R[i] * .9 if i < n - 1 else 0)
    return B.finish(name), B


# ------------------------------------------------------------------------------------------------- birches

def tube(B, pts, radii, sides, tone, m=None):
    """A tapering tube along pts (rings turned by parallel transport, so it never twists), capped at the far end.
    tone(i, k): the tone of the face between ring i and i+1 at side k. Returns the rings' frames for snow."""
    m = BIRCH if m is None else m
    tans = [(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(len(pts))]
    ref = Vector((0, 0, 1)) if abs(tans[0].z) < .9 else Vector((1, 0, 0))
    n = (ref - tans[0] * ref.dot(tans[0])).normalized()
    rings, frames = [], []
    for i, (p, t) in enumerate(zip(pts, tans)):
        n = (n - t * n.dot(t)).normalized(); b = t.cross(n)
        rings.append([B.v(p + (n * math.cos(k / sides * TAU) + b * math.sin(k / sides * TAU)) * radii[i]) for k in range(sides)])
        frames.append((p, t))
    for i in range(len(pts) - 1): B.strip(rings[i], rings[i + 1], m, lambda k, i=i: tone(i, k))
    B.strip(rings[-1], B.v(pts[-1] + tans[-1] * radii[-1] * 1.5), m, lambda k: tone(len(pts) - 2, k))
    return frames

def limb_snow(B, frames, radii, th):
    """Snow settled along the top of a limb: a ridge as thick as the limb is level, thinning to nothing at both ends."""
    rows = []
    for i, ((p, t), r) in enumerate(zip(frames, radii)):
        lev = max(0.0, 1 - abs(t.z) * 1.35)                          # steep limbs hold none
        u = Vector((0, 0, 1)) - t * t.z
        if u.length < 1e-4: u = Vector((1, 0, 0))
        u.normalize(); s = t.cross(u)
        k = math.sin(math.pi * min(1, (i + .5) / (len(frames) - .5)))   # thin at both ends
        h = th * lev * k + r * .05
        w = r * (.78 + .25 * lev * k)
        rows.append((B.v(p + u * r * .55 + s * w), B.v(p + u * (r * .92 + h * .75) + s * w * .5), B.v(p + u * (r * .95 + h)),
                     B.v(p + u * (r * .92 + h * .75) - s * w * .5), B.v(p + u * r * .55 - s * w), lev * k))
    for i in range(len(rows) - 1):
        if rows[i][5] < .08 and rows[i + 1][5] < .08: continue
        for q in range(4): B.f((rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]), SNOW, 'snow' if q in (1, 2) else 'side')

def birch(name, seed, height, lean=(.03, .02), limbs=3, fork=None, snow=1.0):
    """A snowy birch: a chunky white trunk with dark lenticel dashes and a rough dark foot, limbs reaching up and out,
    each forking into branches and red-brown twigs; snow along every level limb and a little puff in the main forks."""
    rnd = random.Random(seed); B = Builder(seed)
    def curve(p0, d, L, up, wob, n):
        pts, p = [p0], p0.copy()
        for i in range(n):
            d = (d + Vector((0, 0, up)) + Vector(((rnd.random() - .5) * wob, (rnd.random() - .5) * wob, 0))).normalized()
            p = p + d * L / n; pts.append(p)
        return pts
    def bark(z0):
        dash = {}
        def tone(i, k):
            if (i, k) not in dash:
                dash[(i, k)] = 'dash' if rnd.random() < .09 else 'grey' if rnd.random() < .14 else 'cream' if rnd.random() < .3 else 'white'
                if dash[(i, k)] == 'dash' and rnd.random() < .7: dash[(i, (k + 1) % 8)] = 'dash'   # dashes run across the trunk, never up it
            return dash[(i, k)]
        return tone
    # the trunk: a gentle S, its foot rough and dark, then white with dashes
    n = 26; r0 = .12 * height / 4.2
    pts = [Vector((lean[0] * height * (i / n) ** 2 + .04 * math.sin(i * .32 + seed), lean[1] * height * (i / n) ** 2 + .03 * math.cos(i * .28 + seed), height * .86 * i / n)) for i in range(n + 1)]
    rad = [r0 * (1 - .82 * (i / n)) * (1.18 if i == 0 else 1) for i in range(n + 1)]
    trunk_tone = bark(0)
    tube(B, pts, rad, 8, lambda i, k: ('base' if rnd.random() < .55 else 'grey') if i < 2 else ('grey' if rnd.random() < .5 else 'dash') if i < 3 else trunk_tone(i, k))
    def grow(p, d, L, r, depth):
        pts = curve(p, d, L, .1 if depth < 3 else .3, .45, 6 if depth < 2 else 3)
        rr = [r * (1 - .65 * i / (len(pts) - 1)) for i in range(len(pts))]
        tn = bark(0)
        fr = tube(B, pts, rr, 7 if depth < 2 else 5, (lambda i, k: {'white': 'cream'}.get(tn(i, k), tn(i, k))) if depth < 2 else (lambda i, k: 'twig' if depth == 3 else 'grey' if k % 3 else 'twigL'))
        if depth < 3: limb_snow(B, fr, rr, (.085 if depth == 1 else .055) * snow)
        if depth >= 3: return
        kids = (3, 3, 2)[depth - 1] + (rnd.random() < .5)
        for c in range(kids):
            t = .4 + .5 * (c + rnd.random() * .6) / kids
            i = min(len(pts) - 2, int(t * (len(pts) - 1)))
            dd = (pts[i + 1] - pts[i]).normalized()
            az = rnd.random() * TAU; side = Vector((math.cos(az), math.sin(az), 0)); side -= dd * side.dot(dd)
            nd = (dd + side.normalized() * (.7 + .4 * rnd.random())).normalized()
            grow(pts[i], nd, L * (.5 + .15 * rnd.random()), rr[i] * .62, depth + 1)
    # the limbs: from the upper trunk, spiralling round it, reaching up and out
    for q in range(limbs):
        t = .42 + .4 * q / max(1, limbs - 1) + (rnd.random() - .5) * .06
        i = int(t * n); a = q * 2.4 + seed + (rnd.random() - .5) * .5
        d = Vector((math.cos(a), math.sin(a), .45 + .3 * rnd.random())).normalized()   # out more than up, so snow lies on them
        grow(pts[i], d, height * (.42 - .18 * t) * (.85 + .3 * rnd.random()), rad[i] * .62, 1)
    if fork:   # a second stem from low down (clumps of birches often fork near the ground)
        d = Vector((math.cos(fork), math.sin(fork), 3.2)).normalized()
        p0 = pts[1]; L2 = height * .62
        sp = curve(p0, d, L2, .12, .15, 8); sr = [r0 * .62 * (1 - .8 * i / 8) for i in range(9)]
        ft = bark(0); fr = tube(B, sp, sr, 7, lambda i, k: ft(i, k))
        limb_snow(B, fr, sr, .04 * snow)
        for q in range(2):
            i = 4 + q * 2; a = fork + (q - .5) * 1.8
            grow(sp[i], Vector((math.cos(a), math.sin(a), .9)).normalized(), L2 * .4, sr[i] * .7, 1)
    return B.finish(name), B


# ------------------------------------------------------------------------------------------------- checks

def check(o, B, crown0, top):
    """Gaps: rays aimed through the crown from outside, at a chord off the axis, must all hit needles or snow.
    Snow through the tier above: every snow vertex standing inside the footprint of the tier above must lie under its top."""
    me = o.data
    bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    bad = 0; tested = 0
    for zi in range(14):
        z = crown0 + .15 + (top * getattr(B, 'solid_to', .86) - crown0 - .15) * zi / 13   # a forked top has sky between its two tops
        sl = [v.co for v in me.vertices if abs(v.co.z - z) < .08]
        cen = sum(sl, Vector()) / len(sl) if sl else Vector(); cen.z = z   # the crown's middle at this height (a leaning or wind-swept crown is off the axis)
        rl = max([math.hypot(q.x - cen.x, q.y - cen.y) for q in sl] or [0])
        for ai in range(36):
            a = ai / 36 * TAU; d = Vector((-math.cos(a), -math.sin(a), 0)); side = Vector((-d.y, d.x, 0))
            for off in (.0, rl * .35):
                orig = cen - d * 8 + side * off
                hit = bvh.ray_cast(orig, d, 8.0)
                tested += 1
                if hit[0] is None: bad += 1; B.miss = getattr(B, 'miss', []) + [round(z / top, 2)]
    poke = 0
    for i in range(len(B.tiers) - 1):
        T0, rings, cov = B.tiers[i]
        for T1, _, _ in B.tiers[i + 1:]:
            for row in rings:
                for v in row:
                    if not v.is_valid: continue
                    zt = T1.top_z(v.co.x, v.co.y)
                    if zt is not None and v.co.z > zt - .012 and v.co.z < T1.ze + T1.H + .5: poke += 1
    return bad, tested, poke


roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def place(o, x, name):
    r = item(name, x); o.location.x = x; parent_keep(o, r); return o

TREES = [
    ('Tree_pine1', lambda n: pine(n, 11, 3.9, 1.45, 6, lobes=(7, 4))),
    ('Tree_pine2', lambda n: pine(n, 23, 5.2, 1.12, 10, lobes=(6, 4), shape=1.1, slope=1.25, lean=(.012, -.01), amp=.12)),
    ('Tree_pine3', lambda n: pine(n, 37, 3.4, 1.7, 5, lobes=(8, 5), slope=.95, snow=1.35, wrap=.25, trunk_r=.17, dip=.16)),
    ('Tree_pine4', lambda n: pine(n, 41, 4.6, 1.38, 6, lobes=(6, 4), bare=.2, gap=(1.2, .9, .62), lean=(.03, .015), snow=.8,
                                  top_tilt=(.12, -.05), jag=.3, amp=.18, stubs=5, tones=('body', 'bodyC', 'bodyC', 'bodyB'))),
    ('Tree_pine5', lambda n: pine(n, 59, 4.2, 1.5, 7, lobes=(9, 5), shape=.75, slope=1.0, amp=.1, dip=.08, snow=.7,
                                  p=1.6, tones=('bodyB', 'bodyB', 'body'))),
    ('Tree_pine6', lambda n: pine(n, 67, 4.4, 1.4, 7, lobes=(7, 4), twin=True, snow=1.0, tones=('body', 'bodyC'))),
    ('Tree_pine7', lambda n: pine(n, 79, 4.0, 1.3, 6, lobes=(6, 4), wind=(.6, .32), lean=(.035, .022), snow=1.1, wrap=.15, jag=.24,
                                  top_tilt=(.1, .07))),
    ('Tree_pine8', lambda n: pine(n, 97, 3.0, 1.45, 4, lobes=(8, 5), shape=.85, slope=1.05, snow=1.6, wrap=.45, dip=.15,
                                  trunk_r=.16, puff_k=1.3)),
    # the yard pines you fell for firewood: the keeper has trimmed their lower boughs, so the trunk shows where the axe bites
    ('Tree_yard1', lambda n: pine(n, 71, 4.0, 1.4, 5, lobes=(7, 4), bare=.2, sawn=5)),
    ('Tree_yard2', lambda n: pine(n, 83, 3.6, 1.55, 5, lobes=(7, 5), bare=.22, snow=1.15, lean=(-.015, .01), sawn=4, slope=.95)),
    ('Tree_young', lambda n: pine(n, 53, 1.6, .72, 3, lobes=(5, 4), trunk_r=.06, young=True, snow=.85, slope=1.1, puff_k=1.2)),
    ('Tree_far',   lambda n: far_pine(n, 61)),
    # snowy birches for the wood's edge and the creek banks (they replace build_road_props.py's thin ones on the drive)
    ('Tree_snowbirch1', lambda n: birch(n, 5, 4.4, lean=(.03, .02), limbs=5)),
    ('Tree_snowbirch2', lambda n: birch(n, 13, 3.7, lean=(-.05, .03), limbs=4, fork=2.2, snow=1.2)),
]
problems = 0
for i, (name, make) in enumerate(TREES):
    o, B = make(name + 'Mesh')
    top = max(v.co.z for v in o.data.vertices)
    bad, tested, poke = check(o, B, o.get('crown0', .5), top) if 'birch' not in name else (0, 0, 0)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print('%-11s %2d tiers slope %.2f %5d faces %5d tris  h %.2f  k %.2f  gaps %d/%d  snow-through %d' % (name, o.get('tiers', 0), getattr(B, 'slope', 0), len(o.data.polygons), tris, top, getattr(B, 'k', 1), bad, tested, poke))
    if bad: print('   misses at height fractions', sorted(set(B.miss)))
    if name != 'Tree_far' and (bad or poke): problems += 1
    place(o, i * 4.2, name)

for rt in roots: rt.location = (0, 0, 0)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'pines_smooth.glb' if SMOOTH else 'trees.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_cameras=False, export_lights=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('trees: %d  problems: %d' % (len(roots), problems))

if PREVIEW:
    # the vertex colour times the material's colour, as the game draws it, lit by a low winter sun and a cold sky
    for m in MATS:
        nt = m.node_tree; bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
        ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Color'
        mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1
        mix.inputs[6].default_value = bsdf.inputs['Base Color'].default_value[:]
        nt.links.new(ca.outputs['Color'], mix.inputs[7]); nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
    for i, rt in enumerate(roots): rt.location = (i % 6 * 4.2, (i // 6) * 6.0, 0)
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = eng; break
        except TypeError: pass
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.use_nodes = True
    bg = next(nd for nd in sc.world.node_tree.nodes if nd.type == 'BACKGROUND'); bg.inputs[0].default_value = (.32, .4, .55, 1); bg.inputs[1].default_value = .9
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); coll().objects.link(sun)
    sun.data.energy = 3.2; sun.data.color = (1, .9, .78); sun.rotation_euler = (math.radians(58), 0, math.radians(-35)); sun.data.angle = .05
    bpy.ops.mesh.primitive_plane_add(size=80, location=(10, 3, 0)); gnd = bpy.context.active_object
    gm = mat('PreviewSnow', 0xE8EEF6, .9); gnd.data.materials.append(gm)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    def shot(fn, loc, look, lens, rx, ry):
        sc.render.resolution_x, sc.render.resolution_y = rx, ry; cam.data.lens = lens; cam.location = loc
        cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, fn); bpy.ops.render.render(write_still=True)
    for i, rt in enumerate(roots): rt.location = (i * 3.6, 0, 0)
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = len(roots) * 3.6
    sc.render.resolution_x, sc.render.resolution_y = 250 * len(roots), 560; cam.location = ((len(roots) - 1) / 2 * 3.6, -30, 2.7); cam.rotation_euler = (math.radians(90), 0, 0)
    sc.render.filepath = os.path.join(PREVIEW, 'sheet.png'); bpy.ops.render.render(write_still=True)
    cam.data.type = 'PERSP'
    for i, rt in enumerate(roots): rt.location = (i % 6 * 4.2, (i // 6) * 6.0, 0)
    shot('row1.png', (10.5, -16, 2.6), (10.5, 0, 2.2), 38, 1600, 640)
    shot('row2.png', (10.5, -10, 2.6), (10.5, 6, 2.0), 38, 1600, 640)
    shot('close.png', (2.2, -3.0, 1.7), (0, 0, 2.2), 30, 800, 900)
    for i, rt in enumerate(roots): rt.location = (i * 6.0, 40, 0)   # one at a time, close up: stubs, sawn stubs, the forked top, a crown's top
    for fn, i, loc, look in (('d_stubs.png', 3, (1.6, -2.2, 1.0), (0, 0, .7)), ('d_sawn.png', 8, (1.3, -1.8, .9), (0, 0, .6)),
                             ('d_twin.png', 5, (1.4, -2.6, 4.6), (0, 0, 3.7)), ('d_top.png', 0, (1.0, -1.8, 4.2), (0, 0, 3.4)),
                             ('d_birch.png', 12, (2.2, -3.2, 2.6), (0, 0, 2.4)), ('d_birch2.png', 13, (-1.6, -2.6, 1.2), (0, 0, 2.0))):
        shot(fn, Vector(loc) + Vector((i * 6.0, 40, 0)), Vector(look) + Vector((i * 6.0, 40, 0)), 35, 700, 700)
    shot('above.png', (3, -6, 6.5), (2.1, 0, 2.2), 40, 1200, 800)
