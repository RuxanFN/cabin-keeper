"""
The keeper's pickup is old and drives salted roads (Kevin, 2027-01-02: "it's too clean"): road film, mud thrown up by the wheels, rust on the arches and
sills, stone chips, scratches, a faded hood, a scraped bed. One see-through sheet lies over its paint (CarShine.age), so the garage's colours stay as picked.

  python car_wear.py [<folder>]     writes godot/assets/car/car_wear.png (colour, alpha: how much of it) and car_wear_rough.png. Under a minute.

build_car.py calls lay(): it gives every face of the materials in WORN its place on that sheet, from where it sits in the truck.
The sheet is SIZE metres square, seen from outside (x left to right, y up): side (both sides share it), top, then front, rear and bay in a row.
"""
import numpy as np
SIZE = 5.8
WORN = ('CarPaintBlue', 'CarBandCream', 'CarSatin', 'CarChrome', 'CarWheelCream')
SIDE, TOP, FRONT, REAR, BAY = (0., 0.), (0., 1.9), (0., 3.9), (2.05, 3.9), (4.1, 3.9)   # the lower left corner of each, metres
CLEAN = (5.5, .5)                                                                       # nothing is painted here: indoors
AXLES = (1.20, -1.70); HUB = .35

def place(co, n, inside):
    """Where on the sheet (metres) a point of a face lies. co: in the truck, n: the face's normal, inside: the bay's own walls and floor."""
    x, y, z = co
    if inside: return BAY[0] + .05 + ((y if abs(n[0]) > abs(n[1]) else x) + 2.5) % 1.5, BAY[1] + .05 + min(max(z - .35, 0.), 1.75)
    k = max(range(3), key=lambda i: abs(n[i]) * (1, 1, .9)[i])
    if k == 0: return SIDE[0] + y + 2.52, SIDE[1] + min(max(z + .03, 0.), 1.89)
    if k == 2: return TOP[0] + y + 2.52, TOP[1] + min(max(x + 1., 0.), 1.99)
    b = FRONT if n[1] > 0 else REAR; return b[0] + min(max(x + 1.02, 0.), 2.04), b[1] + min(max(z + .03, 0.), 1.89)

def lay(o, clean):
    """UVs for o's worn faces. clean: an inside panel, which keeps none of it."""
    me = o.data; names = [(m.name.split('.')[0] if m else '') for m in me.materials]
    if not any(n in WORN for n in names): return
    uvl = me.uv_layers.get('UVMap') or me.uv_layers.new(name='UVMap'); mw = o.matrix_world; r3 = mw.to_3x3()
    for p in me.polygons:
        if names[p.material_index] not in WORN: continue
        n = (r3 @ p.normal).normalized(); c = mw @ p.center
        bay = abs(c.x) < .63 and .69 < c.y < 1.67 and .4 < c.z < 1.085 or o.name == 'HoodPanel' and n.z < -.3
        for li in p.loop_indices:
            u, v = CLEAN if clean else place(mw @ me.vertices[me.loops[li].vertex_index].co, n, bay); uvl.data[li].uv = (u / SIZE, v / SIZE)

def sheet(N=4096):
    from scipy.ndimage import gaussian_filter, zoom
    R = np.random.default_rng(1981); S = N / SIZE
    def ss(v, lo, hi): t = np.clip((v - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
    def noise(h, w, m, n=None):   # soft lumps m metres across (n: up and down), spread 1
        n = n or m
        if m <= .06: a = gaussian_filter(R.standard_normal((int(h * S), int(w * S))).astype(np.float32), (n * S * .42, m * S * .42), mode='wrap'); return a / a.std()   # drawn out of a grid, fine lumps looked woven
        a = R.standard_normal((int(h / n) + 4, int(w / m) + 4)); b = zoom(a, ((int(h * S) + 2) / a.shape[0], (int(w * S) + 2) / a.shape[1]), order=3)[:int(h * S), :int(w * S)]; return b / b.std()
    rgb = np.zeros((N, N, 3), np.float32); A = np.zeros((N, N), np.float32)
    hexa = lambda h: np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], np.float32) / 255
    MUD, SALT, RUST, DEEP, PRIMER, GREASE, DUST, FADE = (hexa(h) for h in (0x67553F, 0xB4AD9F, 0x84471F, 0x3E2413, 0xA39C8E, 0x231B14, 0x94836A, 0xD9D6CC))
    class View:
        def __init__(s, at, w, h):
            s.x0, s.y0 = int(at[0] * S), int(at[1] * S); s.h, s.w = h, w; s.H, s.W = int(h * S), int(w * S); s.c = np.zeros((s.H, s.W, 3), np.float32); s.a = np.zeros((s.H, s.W), np.float32)
            s.v, s.u = np.meshgrid((np.arange(s.H) + .5) / S, (np.arange(s.W) + .5) / S, indexing='ij')
        def n(s, m, k=None): return noise(s.h, s.w, m, k)
        def over(s, col, a):   # laid over what is there
            a = np.clip(a, 0, 1).astype(np.float32); out = a + s.a * (1 - a); s.c = np.where(out[..., None] > 1e-5, (col * a[..., None] + s.c * (s.a * (1 - a))[..., None]) / np.maximum(out, 1e-5)[..., None], col); s.a = out
        def rust(s, where, k=1.):   # blistered: a dark heart, a bright rim, a stain round it
            f = .55 * s.n(.055) + .45 * s.n(.016) + .22 * s.n(.005) + where; s.over(RUST, .42 * k * ss(f, 1.25, 2.1)); s.over(RUST, .92 * k * ss(f, 1.95, 2.10)); s.over(DEEP, .80 * k * ss(f, 2.25, 2.5) * (.7 + .3 * ss(s.n(.006), -1, 1)))
        def chips(s, pts, lo=.0016, hi=.0048):
            for x, y in pts:
                r = R.uniform(lo, hi) * R.choice((.45, .55, .7, 1.1)); m = int(r * 2.4 * S) + 2; i, j = int(y * S), int(x * S); b = (slice(max(i - m, 0), i + m), slice(max(j - m, 0), j + m))
                if s.a[b].size == 0: continue
                dx, dy = s.u[b] - x, s.v[b] - y; t = np.arctan2(dy, dx); ph = R.uniform(0, 6.3, 3); d = np.hypot(dx, dy) / r * (1 + .16 * np.sin(2 * t + ph[2]) + .10 * np.sin(3 * t + ph[0]) + .09 * np.sin(5 * t + ph[1]))
                for col, a in ((PRIMER, .9 * ss(1.15 - d, 0, .25)), (RUST if R.random() < .3 else DEEP, .9 * ss(.72 - d, 0, .25))):
                    a0 = s.a[b]; o = a + a0 * (1 - a); s.c[b] = (col * a[..., None] + s.c[b] * (a0 * (1 - a))[..., None]) / np.maximum(o, 1e-5)[..., None]; s.a[b] = o
        def scratch(s, x, y, dx, dy, w=.0012, col=PRIMER, k=.75):
            x1, y1 = x + dx, y + dy; p = .01; b = (slice(max(int((min(y, y1) - p) * S), 0), max(int((max(y, y1) + p) * S), 1)), slice(max(int((min(x, x1) - p) * S), 0), max(int((max(x, x1) + p) * S), 1)))
            if s.a[b].size == 0: return
            L = dx * dx + dy * dy; t = np.clip(((s.u[b] - x) * dx + (s.v[b] - y) * dy) / L, 0, 1); d = np.hypot(s.u[b] - x - dx * t, s.v[b] - y - dy * t - .003 * np.sin(t * 7))
            a = k * ss(w * np.sin(np.pi * np.clip(t, .02, .98)) ** .5 - d, -.0008, .0008); a0 = s.a[b]; o = a + a0 * (1 - a); s.c[b] = (col * a[..., None] + s.c[b] * (a0 * (1 - a))[..., None]) / np.maximum(o, 1e-5)[..., None]; s.a[b] = o
        def film(s, top, k):   # salt and road dirt, thicker to the ground, washed into runs
            t = ss(top - s.v + .05 * s.n(.35) + .03 * s.n(.022, .30), 0, top * .8); g = .75 + .18 * s.n(.09) + .10 * s.n(.012); s.over(SALT, k * .62 * t * g); s.over(MUD, k * .80 * t ** 2 * g)
        def done(s): rgb[s.y0:s.y0 + s.H, s.x0:s.x0 + s.W] = s.c; A[s.y0:s.y0 + s.H, s.x0:s.x0 + s.W] = s.a
    # the sides: u is y + 2.52 (rear to front), v is height
    s = View(SIDE, 5.05, 1.9); s.over(FADE, .07 + .05 * s.n(.5)); s.film(.80, .85)
    s.over(MUD, .26 * ss(s.n(.014, .30) * .7 + .7 * s.n(.20, .5), .6, 2.4) * ss(s.v, .35, .6) * ss(1.22 - s.v, 0, .25))                  # runs down from the glass, the handles and the trim
    near = np.full(s.a.shape, 9., np.float32)
    for y in AXLES:
        du, dv = s.u - (y + 2.52), s.v - HUB - .03; r = np.hypot(du, dv); near = np.minimum(near, np.abs(r - .455))
        fan = ss(-du, .25, .45) * ss(1.25 + du, 0, .55) * ss(.62 + .25 * du - dv, 0, .40)                                          # what the tyre throws back along the truck
        s.over(MUD, .80 * fan * ss(s.n(.045) * .6 + s.n(.012) * .5 + 1.3 * fan, .55, 1.5)); s.over(MUD, .55 * ss(.56 - r, 0, .09) * (.8 + .2 * s.n(.03)))
        q = [(y + 2.52 - .40 - R.exponential(.30), HUB + R.normal(.0, .20)) for _ in range(420)]; s.chips([(a, b) for a, b in q if 0 < a < 5 and .15 < b < 1.], .0015, .0055)
    s.rust(1.55 * ss(.055 - near, 0, .05) + 1.25 * ss(.47 - s.v, 0, .09) - .75)                                                   # the arches' lips and the sills
    s.chips([(R.uniform(3.9, 4.75), R.triangular(.35, .5, 1.1)) for _ in range(150)]); s.chips([(R.uniform(.1, 4.9), R.triangular(.3, .45, 1.1)) for _ in range(120)])
    for _ in range(26): a = R.uniform(.2, 4.4); s.scratch(a, R.uniform(.55, 1.12), R.uniform(.08, .42), R.normal(0, .02), R.uniform(.0006, .0013), PRIMER, R.uniform(.35, .7))
    for _ in range(16): s.scratch(2.27 + R.normal(0, .07), .98 + R.normal(0, .03), R.uniform(-.06, .06), R.uniform(-.03, .03), .0007, PRIMER, .5)   # keys round the door's lock
    s.done()
    # the top: v is x + 1. Hood, roof, and the bed's floor
    s = View(TOP, 5.05, 2.); edge = np.abs(s.v - 1.); hood = ss(s.u, 3.05, 3.15); bed = ss(1.86 - s.u, 0, .05) * ss(.78 - edge, 0, .03)
    s.over(FADE, (.07 + .05 * s.n(.35) + .04 * s.n(.06)) * (1 - bed)); s.over(DUST, .16 * ss(s.n(.16) + .5 * s.n(.03), .2, 1.8))
    s.rust(-.55 + .95 * ss(edge, .72, .92) + .75 * ss(.10 - np.abs(s.u - 3.14), 0, .08) + .55 * bed + .5 * ss(s.u, 4.30, 4.5), .9)
    s.chips([(4.50 - R.exponential(.16), 1 + R.uniform(-.85, .85)) for _ in range(420)], .0014, .0042); s.over(MUD, bed * (.30 + .12 * s.n(.12) + .10 * s.n(.02)))
    for _ in range(190): s.scratch(R.uniform(.15, 1.6), 1 + R.uniform(-.72, .72), R.uniform(.1, .6) * R.choice((-1, 1)), R.normal(0, .05), R.uniform(.0008, .0026), PRIMER if R.random() < .6 else RUST, R.uniform(.4, .8))
    s.done()
    for at in (FRONT, REAR):
        s = View(at, 2.04, 1.9); rear = at == REAR; s.over(FADE, .07 + .04 * s.n(.4)); s.film(1.12 if rear else .80, 1. if rear else .8); s.rust(-.75 + 1.1 * ss(.52 - s.v, 0, .12) + .5 * ss(np.abs(s.u - 1.02), .78, .95))
        s.chips([(R.uniform(.05, 2.), R.triangular(.3, .6, 1.1)) for _ in range(90 if rear else 380)])
        if rear:
            for _ in range(40): s.scratch(R.uniform(.25, 1.7), 1.06 - R.exponential(.06), R.normal(0, .08), -R.uniform(.02, .14), R.uniform(.0007, .0018), PRIMER, R.uniform(.4, .75))   # loading crates over the gate
        s.done()
    # the engine bay's walls and the wheels' own faces do not share it: heavy dust, grease to the bottom, oil mist
    s = View(BAY, 1.65, 1.9); s.over(DUST, .34 + .12 * s.n(.15) + .08 * s.n(.03)); s.over(GREASE, .78 * ss(.62 - s.v + .09 * s.n(.14) + .05 * s.n(.02, .2), 0, .42)); s.over(GREASE, .34 * ss(s.n(.016, .26) * .7 + .7 * s.n(.15), .7, 2.4))
    s.rust(-.35); s.chips([(R.uniform(0, 1.6), R.uniform(0, 1.)) for _ in range(160)]); s.done()
    # an empty place takes its neighbours' colour, or the smaller copies of the sheet would ring dark round every mark
    c, w = rgb * A[..., None], A.copy()
    for g in (4, 24): k = gaussian_filter(w, g); m = np.stack([gaussian_filter(c[..., i], g) for i in range(3)], -1); rgb = np.where((A < .02)[..., None] & (k > 1e-4)[..., None], m / np.maximum(k, 1e-4)[..., None], rgb); 
    rgb = np.where((rgb.sum(-1) < .02)[..., None], MUD, rgb)
    return rgb, A

if __name__ == '__main__':
    import os, sys
    from PIL import Image
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'car')
    rgb, A = sheet(); put = lambda a: np.rint(np.clip(a, 0, 1)[::-1] * 255).astype(np.uint8)   # the sheet's first row is the ground, a picture's the sky
    Image.fromarray(put(np.dstack([rgb, A])), 'RGBA').save(os.path.join(out, 'car_wear.png'))
    Image.fromarray(put(.26 + .68 * np.clip(A * 1.3, 0, 1)), 'L').resize((2048, 2048), Image.LANCZOS).save(os.path.join(out, 'car_wear_rough.png')); print('WEAR OK', round(float(A.mean()), 3))
