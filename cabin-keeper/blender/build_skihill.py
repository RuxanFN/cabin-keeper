"""
The old ski hill west of Pine Hollow (docs/superpowers/specs/2026-12-28-ski-hill-design.md), in clay: godot/assets/models/clay_ski.glb (the lift) and
clay_ski_lodge.glb (the lodge, sheds, sign). The trail map's picture is painted by paint_skimap.py.
Shaped live through the Blender MCP (Kevin, 2026-12-28); this is what made it. See fair_kit.py for how to run it.
    blender -b --factory-startup --python build_skihill.py [-- --only Chair,Tower --preview prefix]
Metres, Z up, fronts face -Y (Godot +Z), feet on z 0 unless said. Lettering is painted flat.
  ChairRed/Teal/Gold  its grip on the cable at the origin, the seat SEAT below it, facing -Y; ChairSnow lies on it; Bar turns at BAR_AT.
                      Its hanger passes a tower on -X, so chairs go round with that side out: uphill at Blender x +HALF, down at -HALF
  Tower               the cable's two sides run at x +-HALF, z TALL; LampTower is its glass; its foot runs 1.5 m into the ground
  Station             the motor shed: the axle over the origin, the cable at z CABLE, uphill is +Y; BullLow turns on the axle
  Motor, Fit_*        the motor at its foot; the three parts in place, same origin. Lever turns at its foot. Part_*: the parts lying loose
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fair_kit import *
K, LODGE, YARD, FROST, SLOPE = Kit('Ski'), Kit('SkiLodge'), Kit('SkiYard'), Kit('SkiFrost'), Kit('SkiSlope'); part, bulbs = K.part, K.bulbs   # LODGE: the buildings and the sign, on a map of their own
SEAT, HALF, TALL, CABLE, BAR_AT = 2.2, 2.2, 7.0, 3.0, (0, .20, -1.72)
STEEL, STEEL2, RUST = 0x56786C, 0x3C574E, 0x8A4B2C
_cut = {}
def flakes(k, axis, f, seed=0):   # where the top coat has gone, 0 to 1, and a thin dark lip round each flake: k of the whole, long along the axis
    q = [1.9, 1.9, 1.9]; q[axis] = .42
    def n(x, y, z):
        a, b, c = x * q[0] + seed, y * q[1], z * q[2]; return noise(a, b, c, f) + .55 * noise(a, b, c, f * 2.7) + .30 * noise(a, b, c, f * 7)
    key = (k, axis, f, seed)
    if key not in _cut: r = np.random.default_rng(1).uniform(-3, 3, (3, 40000)); _cut[key] = float(np.quantile(n(*r), 1 - k))
    t = _cut[key]
    def at(x, y, z): v = n(x, y, z); return ss(v, t, t + .05), ss(v, t - .10, t) * (1 - ss(v, t, t + .05))
    return at
def steel(k=.35):   # old green paint, rust where it has flaked off, brighter in the middle of a patch
    base = shade(STEEL, STEEL2, 5, .5); fl = flakes(.42 * k, 2, 6)
    def c(x, y, z): on, lip = fl(x, y, z); r = mix(paint(len(x), RUST), 0x5E2F1E, ss(noise(x, y, z, 34), -.3, .8)); r = mix(r, 0xB46A3A, .6 * ss(noise(x, y, z, 15), .3, .9)); return mix(base(x, y, z) * (1 - on)[:, None] + r * on[:, None], 0x2C2420, .55 * lip)
    return c
def iron(): return shade(0x55585C, 0x3A3C40, 9, .5)
def faded(a, k=.30, axis=0, f=5, seed=0):   # paint flaked off down to the grey wood, along its grain
    top = grain(a, mixhex(a, .80), axis, 60, .35); under = grain(0x9A8A76, 0x64574A, axis, 90, .8); fl = flakes(.62 * k, axis, f, seed)
    def c(x, y, z): on, lip = fl(x, y, z); return mix(top(x, y, z) * (1 - on)[:, None] + under(x, y, z) * on[:, None], mixhex(a, .38), .6 * lip)
    return of(c, 'wood', axis)

# ---------------------------------------------------------------- the chair
def chair(col):
    def f(c):
        g = steel(.25)
        c.box((0, 0, -.035), (.09, .30, .09), iron(), .025); c.cyl((0, 0, .03), .035, .07, iron(), .01)                       # the grip's jaw on the cable
        c.line([(-.03, 0, -.02), (-.14, .02, -.06), (-.17, .04, -.24), (-.14, .12, -.46), (-.03, .21, -.66), (0, .23, -.80)], .036, g, n=8)   # its hanger, round the outside of the towers' wheels and bent back so the chair hangs level
        c.rod((-.62, .23, -.80), (.62, .23, -.80), .032, g)
        for s in (-1, 1):
            c.line([(s * .62, .23, -.80), (s * .66, .24, -1.2), (s * .66, .22, -1.75), (s * .66, .17, -SEAT - .05)], .027, g)     # the side frames...
            c.line([(s * .66, .17, -SEAT - .05), (s * .66, -.10, -SEAT - .07), (s * .66, -.33, -SEAT - .03)], .027, g)
            c.line([(s * .66, .21, -1.90), (s * .66, -.05, -1.92), (s * .66, -.25, -1.96), (s * .66, -.30, -SEAT - .03)], .022, g); c.box((s * .66, -.06, -1.905), (.075, .34, .035), faded(col, .5, 1, 14, s), .015)   # ...an arm rest
        for i in range(4): c.box((0, -.27 + i * .135, -SEAT - .045), (1.36, .118, .045), faded(col, .36, 0, 11, i * 1.7), .016)                     # two seats wide
        for i in range(4):
            with c.at((0, .205 + .012 * i, -2.06 + i * .125), ax=-7): c.box((0, 0, 0), (1.34, .040, .108), faded(col, .28, 0, 11, 9 + i * 2.3), .015)
        for s in (-1, 1): [c.ball((s * .52, .180 + .012 * i, -2.005 + i * .125), .013, IRON) for i in range(4)]
    return f
for nm, col in (('Red', 0xB04436), ('Teal', 0x4A858A), ('Gold', 0xD79F45)): part('Chair' + nm, 1.5, 2600, .0030)(chair(col))
@part('ChairSnow', 1.5, 420, .0036)
def _(c):
    top = lambda x, y: -SEAT + .035 + .060 * np.sqrt(np.clip(1 - (x / .64) ** 4, 0, 1)) + .022 * noise(x, y, x * 0, 5) + .05 * ss(y, -.10, .12)   # drifted up against the backrest
    c.P(lambda x, y, z: smax(z - top(x, y), smax(np.abs(x) - .60 - .03 * noise(x, y, z * 0, 9), np.maximum(y - .135, -.31 - .02 * noise(x, y * 0, z * 0, 8) - y), .05), .035), snowy, (-.68, .68, -.38, .16, -SEAT - .01, -SEAT + .20), .02)
    c.rod((-.55, .245, -1.555), (.52, .245, -1.555), .035, snowy, .028, k=.03)
@part('Bar', 1.5, 700, .0030)
def _(c):   # down across your lap, a rest for your boots under it; the origin is its hinge
    for s in (-1, 1): c.line([(s * .60, 0, 0), (s * .60, -.25, .02), (s * .59, -.52, -.08)], .019, iron())
    c.rod((-.59, -.52, -.08), (.59, -.52, -.08), .022, faded(0x8E6B45)); c.line([(0, -.52, -.08), (0, -.58, -.45), (0, -.56, -.86)], .018, iron()); c.rod((-.36, -.56, -.86), (.36, -.56, -.86), .022, iron())

# ---------------------------------------------------------------- a tower
def sheaves(c, g, z, n=4):   # the little wheels the cable runs over, on a rocking beam to their inside: chairs' hangers pass outside
    x = g * HALF; L = .34 * (n - 1); c.box((x - g * .10, 0, z - .19), (.05, L + .30, .10), steel(), .02)
    for i in range(n): c.torus((x, -L / 2 + i * .34, z - .115), .085, .026, iron(), axis=0); c.rod((x + g * .02, -L / 2 + i * .34, z - .115), (x - g * .11, -L / 2 + i * .34, z - .115), .035, 0x33363A)
@part('Tower', 7.6, 5200, .0024)
def _(c):
    g = steel(.4); c.cyl((0, 0, -1.6), .52, 1.85, stony(0x9A948A, 0x77716A), .06); c.cyl((0, 0, .20), .34, .07, iron(), .02); [c.ball((.27 * math.cos(a), .27 * math.sin(a), .30), .035, 0x3A3C40) for a in np.arange(8) * tau / 8]
    c.cyl((0, 0, .22), .215, TALL - .55, g, .03, r1=.155); [c.torus((0, 0, z), .205 - .010 * z * .8, .022, g) for z in (2.4, 4.6)]
    c.box((0, 0, TALL - .46), (2 * HALF - .16, .20, .20), g, .05); [c.rod((s * .08, 0, TALL - 1.25), (s * 1.25, 0, TALL - .42), .050, g) for s in (-1, 1)]
    for s in (-1, 1): sheaves(c, s, TALL); c.box((s * (HALF - .11), 0, TALL - .32), (.07, .14, .16), g, .02)
    for i in range(14): c.rod((-.17, -.25, .75 + i * .40), (.17, -.25, .75 + i * .40), .016, iron())
    for s in (-1, 1): c.rod((s * .17, -.25, .60), (s * .17, -.25, 6.1), .018, iron())
    c.line([(0, -.10, TALL - .36), (0, -.45, TALL - .22), (0, -.70, TALL - .42)], .030, iron()); c.lathe([(0, 0), (.21, -.10), (.23, -.10), (.09, .07), (0, .09)], shade(0x3F6156, 0x2E4940, 6, .4), (0, -.70, TALL - .50), .010)   # an enamel shade
    snowcap(c, -HALF + .2, HALF - .2, -.10, .10, TALL - .275, .11, .05, .018, 4); c.ball((0, -.70, TALL - .39), (.13, .13, .06), snowy, .03); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .16), (.80, .72, .26)) - .04 * noise(x, y, z * 0, 3), snowy, (-.95, .95, -.9, .9, -.1, .5), .06)
bulbs('LampTower', [(0, -.70, TALL - .60, .085, WARM, 0)]); K.extra['LampTower'] = lambda: lamps(K.lamps['LampTower'])

# ---------------------------------------------------------------- the motor shed, its wheel, the way on
OLD, OLD2, TRIM = 0x7F6B57, 0x57473A, 0xC9BBA0     # boards gone grey-brown, their trim's old cream
def boards(col=OLD, col2=OLD2, ax=0, w=.24, run=2, grey=.42):   # planks side by side along `ax`, each its own shade and running along `run`, its grain down it, nailed where it crosses a rail
    g = grain(col, col2, run, 70, .8)
    def f(x, y, z):
        p = (x, y, z); u = p[ax] / w; n = np.floor(u); h = hash2(n, n * 0 + 5); d = np.abs(u % 1 - .5); l = p[run] + .13 * h
        q = [x, y, z]; q[run] = q[run] + 7 * h; c = mix(g(*q), 0xAFA294, grey * h); c = mix(c, col2, .35 * ss(hash2(n, n * 0 + 9), .5, 1)); c = mix(c, 0xB3A694, .83 * grey * ss(noise(x * (1 if run == 0 else 3), y * (1 if run == 1 else 3), z * (1 if run == 2 else 3), 3), .2, .9))
        nail = np.hypot((d - .27) * w, (l / .95 % 1 - .5) * .95); c = mix(c, 0x2B2420, .85 * (1 - ss(nail, .010, .016))); c = mix(c, 0x6A4A38, .5 * (1 - ss(nail, .015, .05)) * (l % .95 < .475)); return mix(c, 0x2A201A, .85 * ss(d, .455, .485))
    return of(f, 'wood', run)
def ices(c, ax, a, b, at, z, step, lo, hi, seed):   # icicles in a row along x (ax 0) or y: a wide foot up under the eave, a wavy taper, no two alike
    rng = np.random.default_rng(seed)
    for t in np.arange(a, b, step):
        t += rng.uniform(-.1, .1) * step; l = rng.uniform(lo, hi) * (1.35 if rng.random() < .2 else 1); r = rng.uniform(.026, .038) * (.7 + l); m = rng.uniform(-.012, .012); P = lambda u, h: (u, at, h) if ax == 0 else (at, u, h)
        c.line([P(t, z + .05), P(t + m, z - .35 * l), P(t, z - .7 * l), P(t + m * .5, z - l)], r * 1.3, ICE, .005, n=6, k=.012)
        if rng.random() < .45: c.line([P(t + .055, z + .04), P(t + .055, z - .4 * l)], r * .9, ICE, .005, n=4, k=.012)
def gable(c, W, y0, y1, z, T, col, snow=.16, over=.4):   # a roof with its ridge along y: half width W at height z, slope T
    top = lambda x: z + (W - np.abs(x)) * T; k = 1 / math.sqrt(1 + T * T); X = W + over; m = (y0 + y1) / 2; h = (y1 - y0) / 2; box = (-X - .1, X + .1, y0 - .1, y1 + .1, z - over * T - .3, z + W * T + .7)
    c.P(lambda x, y, z_: smax(np.abs(z_ - top(x)) * k - .06, np.maximum(np.abs(x) - X, np.abs(y - m) - h), .02), boards(0x5E4236, 0x40302A, 1, .30, 0, .12), box)
    c.P(lambda x, y, z_: smax(np.abs(z_ - top(x) - .06 / k - snow) * k - snow * k - .05 * noise(x, y, z_ * 0, 1.6), np.maximum(np.abs(x) - X + .05, np.abs(y - m) - h + .05), .14), snowy, box, .05)
@LODGE.part('Station', 9.5, 11000, .0024)
def _(c):   # four posts and a roof over the wheel
    g = grain(OLD, OLD2, 2, 30, .5); W, Y0, Y1, H = 3.75, -3.6, 3.4, 4.3
    c.box((0, -.10, -1.2), (2 * W + .5, Y1 - Y0 + .5, 1.20), stony(0x8F897F, 0x6C675F), .06); c.box((0, -.10, -.02), (2 * W + .3, Y1 - Y0 + .3, .09), boards(0x8E7860, 0x5E4B3A, 0, .28, 1), .02)
    for s in (-1, 1):
        for y in (Y0 + .2, Y1 - .2):
            c.box((s * W, y, 0), (.26, .26, H), g, .03); c.rod((s * W, y + (.9 if y < 0 else -.9), H - .12), (s * W, y, H - 1.05), .070, g); c.rod((s * (W - .95), y, H - .12), (s * W, y, H - 1.05), .070, g)
        c.box((s * W, -.10, H - .12), (.24, Y1 - Y0 + .5, .26), grain(OLD, OLD2, 1, 30, .5), .03)
    for y in (Y0 + .2, 0, Y1 - .2): c.box((0, y, H - .10), (2 * W + .3, .24, .26), grain(OLD, OLD2, 0, 30, .5), .03)
    for y in (Y0 + .16, Y1 - .16): c.slab([(-W, H + .1), (W, H + .1), (0, H + .1 + W * .55 - .05)], .10, boards(), (0, y, .06), .01)
    gable(c, W, Y0 - .5, Y1 + .5, H + .16, .55, 0)
    c.cyl((0, 0, CABLE + .12), .13, H - CABLE - .1, iron(), .02); c.box((0, 0, H - .32), (.60, .60, .22), iron(), .03)                    # the axle hangs from the middle beam
    ices(c, 1, Y0 - .3, Y1 + .4, -W - .30, H - .04, .42, .12, .36, 4); ices(c, 1, Y0 - .3, Y1 + .4, W + .30, H - .04, .45, .12, .32, 8)   # off the eaves
@part('BullLow', 5.2, 3800, .0026)
def _(c):   # the great wheel: a grooved rim, eight spokes
    g = steel(.45); R = HALF; c.torus((0, 0, 0), R - .07, .075, g); c.torus((0, 0, .075), R - .02, .030, g); c.torus((0, 0, -.075), R - .02, .030, g); c.cyl((0, 0, -.14), .26, .28, g, .03); c.torus((0, 0, 0), .62, .035, g)
    for a in np.arange(8) * tau / 8: c.rod((.2 * math.cos(a), .2 * math.sin(a), 0), ((R - .1) * math.cos(a), (R - .1) * math.sin(a), 0), .050, g)
K.node('BullTop', ('BullLow', Matrix()))
@part('TopFrame', 7.4, 5200, .0026)
def _(c):   # up top the wheel stands in the open on a steel trestle; downhill is -Y
    g = steel(.4)
    c.box((0, .2, -1.6), (3.0, 3.4, 1.72), stony(0x8F897F, 0x6C675F), .06); c.cyl((0, 0, .1), .20, CABLE - .22, g, .03); [c.rod((s * 1.15, 1.4 * t, .1), (s * .1, .1 * t, CABLE - .55), .085, g) for s in (-1, 1) for t in (-1, 1)]
    c.box((0, 0, CABLE - .34), (.62, .62, .20), g, .04); snowcap(c, -1.4, 1.4, -1.35, 1.8, .11, .14, .06, .03, 3)

# ---------------------------------------------------------------- the motor and what is missing from it
G0, P0 = (.62, -.36, .98), (-.52, -.38, .92)   # the gear's shaft and the belt's low pulley, on the front
def cog(c, at, r, n, col, th=.09):   # a gear standing up, facing -Y
    x0, y0, z0 = at
    def d(x, y, z): u, w = x - x0, z - z0; q = np.hypot(u, w); a = np.arctan2(w, u); t = r + .045 * ss(np.cos(a * n), -.25, .25); return smax(smax(q - t, np.abs(y - y0) - th / 2, .012), .055 - q, .01)
    c.P(d, col, (x0 - r - .07, x0 + r + .07, y0 - th, y0 + th, z0 - r - .07, z0 + r + .07))
    for a in np.arange(5) * tau / 5: c.ball((x0 + .62 * r * math.cos(a), y0 - th / 2, z0 + .62 * r * math.sin(a)), (.045, .012, .045), 0x2E3033)
def belt(c, a, b, r, w=.10): c.P(lambda x, y, z: smax(np.abs(cap(x, y * 0, z, (a[0], 0, a[1]), (b[0], 0, b[1]), r, r)) - .014, np.abs(y - P0[1]) - w / 2, .006), lambda x, y, z: mix(shade(0x4A3428, 0x2F211A, 14, .5)(x, y, z), 0x8E6B45, .5 * (np.abs(y - P0[1]) > w / 2 - .018)), (min(a[0], b[0]) - r - .03, max(a[0], b[0]) + r + .03, P0[1] - w, P0[1] + w, min(a[1], b[1]) - r - .03, max(a[1], b[1]) + r + .03))
@part('Motor', 3, 6200, .0026)
def _(c):   # a fat old engine on a bed of timbers: a finned block, a tank, a gauge; the front shows two bare shafts and a keyhole
    red_ = lambda x, y, z: mix(shade(0xA8483A, 0x7E3328, 6, .5)(x, y, z), 0x55585C, .5 * ss(noise(x, y, z, 10), .3, .9))
    for s in (-1, 1): c.box((s * .62, .10, 0), (.20, 1.25, .20), grain(OLD, OLD2, 1, 30, .5), .03)
    c.box((0, .12, .18), (1.60, .84, .16), iron(), .03); c.box((0, .12, .32), (1.42, .70, .52), red_, .09); [c.box((x, .12, .84), (.045, .62, .30), iron(), .015) for x in np.arange(-.50, .55, .125)]; c.box((0, .12, .84), (1.16, .46, .24), red_, .05)
    with c.at((0, .16, 1.38), ay=90): c.lathe([(0, -.46), (.17, -.46), (.21, -.40), (.21, .40), (.17, .46), (0, .46)], shade(0x3F6156, 0x2E4940, 6, .4), r=.02)
    c.cyl((.12, .16, 1.56), .045, .05, BRASS, .01); [c.box((x, .16, 1.10), (.05, .30, .12), iron(), .015) for x in (-.3, .3)]
    c.line([(-.60, .30, .60), (-.86, .34, .75), (-.90, .34, 1.40), (-.90, .34, 2.05)], .055, shade(0x4A4D52, RUST, 8, .7)); c.cyl((-.90, .34, 2.02), .085, .05, iron(), .01)
    c.rod((G0[0], .10, G0[2]), (G0[0], G0[1] - .10, G0[2]), .050, STEEL2); c.box((G0[0], -.16, G0[2] - .20), (.30, .14, .40), red_, .04)                         # the bare shaft the gear goes on
    c.rod((P0[0], .10, P0[2]), (P0[0], P0[1] - .06, P0[2]), .045, STEEL2); c.box((P0[0], -.16, P0[2] - .20), (.30, .14, .40), red_, .04)
    with c.at((P0[0], P0[1] + .06, P0[2]), ax=90): c.cyl((0, 0, 0), .15, .12, iron(), .02)                                                                          # the belt's low pulley...
    c.rod((P0[0], .15, 1.92), (P0[0], P0[1] - .06, 1.92), .040, STEEL2); c.rod((P0[0], .15, 1.1), (P0[0], .15, 1.98), .055, steel())
    with c.at((P0[0], P0[1] + .06, 1.92), ax=90): c.cyl((0, 0, 0), .15, .12, iron(), .02)                                                                           # ...and its high one
    c.box((.05, -.27, .50), (.34, .06, .30), shade(0xC9BBA0, 0xA89878, 8, .5), .02)
    with c.at((.12, -.30, .70), ax=90): c.torus((0, 0, 0), .040, .010, BRASS); c.cyl((0, 0, -.004), .030, .008, 0x1E1A18, .002)                                      # the keyhole
    with c.at((-.05, -.30, .68), ax=90): c.torus((0, 0, 0), .055, .011, BRASS); c.cyl((0, 0, -.004), .050, .010, CREAM, .002)                                       # a gauge
    c.rod((-.05, -.315, .68), (-.075, -.315, .715), .005, 0xA8322A)
@part('Fit_belt', 3, 700, .0022)
def _(c): belt(c, (P0[0], P0[2]), (P0[0], 1.92), .165)
@part('Fit_gear', 3, 900, .0022)
def _(c): cog(c, (G0[0], G0[1] - .02, G0[2]), .25, 14, shade(0xB08A4A, 0x7A5C30, 10, .5)); c.ball((G0[0], G0[1] - .10, G0[2]), .040, IRON)
def key(c, tag):   # a big brass key; its red tag hangs on a string from the ring, toward `tag`
    c.torus((0, 0, .115), .042, .012, BRASS, axis=1); c.rod((0, 0, .072), (0, 0, -.05), .011, BRASS); [c.box((.020, 0, z), (.036, .012, .016), BRASS, .003) for z in (-.050, -.020)]
    t = np.array(tag, float); a = np.array((0, 0, .115)) + t * (.042 if t[0] else .006); c.line([tuple(a), tuple(a + t * .035 + (.004, 0, .004)), tuple(a + t * .07)], .005, 0xE9DDC0)
    m = a + t * .105; h = np.where(np.abs(t) > .5, .044, (.030, .030, .030)); h[int(np.argmin(np.abs(t) + (0, -1e-6, 0)))] = .007; c.box((m[0], m[1], m[2] - h[2]), tuple(2 * h), RED, .005)
@part('Fit_key', 1.2, 500, .0026)
def _(c):
    with c.at((.12, -.36, .70), ax=90): key(c, (0, -1, 0))
@part('Lever', 2, 900, .0028)
def _(c):   # throws toward you; it turns at its foot
    c.rod((0, 0, 0), (0, 0, 1.12), .026, steel(.3)); c.ball((0, 0, 1.18), (.058, .058, .068), RED); c.box((0, 0, -.05), (.10, .10, .12), iron(), .02)
@part('LeverBox', 2, 900, .0028)
def _(c): c.box((0, 0, -.05), (.34, .52, .30), steel(.4), .04); c.box((0, 0, .235), (.10, .42, .03), 0x26282B, .01)
@part('Part_belt', 1.3, 800, .0026)
def _(c):   # coiled and tied
    [c.torus((.02 * math.sin(i * 2), .02 * math.cos(i * 3), .05 + .055 * i), .23 - .012 * (i % 2), .034, shade(0x4A3428, 0x2F211A, 14, .5), flat=.9) for i in range(4)]; [c.line([(.17 * s, 0, .0), (.30 * s, 0, .12), (.17 * s, 0, .27), (.15 * s, 0, .10), (.17 * s, 0, .0)], .012, 0xC9A66A) for s in (-1, 1)]
@part('Part_gear', 1.3, 900, .0026)
def _(c): cog(c, (0, 0, .30), .25, 14, shade(0xB08A4A, 0x7A5C30, 10, .5))
@part('Part_key', .5, 500, .0030)
def _(c): key(c, (1, 0, 0))

# ---------------------------------------------------------------- the lodge, shut for years: front to -Y, its porch on that side
LW, LD, LH, LT, FLOOR = 5.0, 6.6, 3.3, .78, .45
DOOR, WINS = (-.62, .62, 2.5), [(-4.1, -1.7, 1.25, 2.75), (1.7, 4.1, 1.25, 2.75)]
def door_(x, z): return (np.abs(x) < DOOR[1]) & (z < DOOR[2] + FLOOR)
@LODGE.part('LodgeWalls', 10.6, 15000, .0016, node=False, hide=lambda x, y, z, n: (np.abs(x) < LW - .3) & (y > .3) & (y < LD - .3) & (z < LH + .3))
def _(c):
    b0, b1 = boards(0x86664A, 0x5B432F, 0, .27), boards(0x86664A, 0x5B432F, 1, .27); tr = faded(TRIM, .4, 2)
    c.box((0, LD / 2, -1.3), (2 * LW + .24, LD + .24, 1.3 + FLOOR), stony(0x8F897F, 0x6C675F), .08)
    c.box((0, .10, FLOOR), (2 * LW, .20, LH - FLOOR), b0, .02); c.box((0, LD - .10, FLOOR), (2 * LW, .20, LH - FLOOR), b0, .02); [c.box((s * (LW - .10), LD / 2, FLOOR), (.20, LD, LH - FLOOR), b1, .02) for s in (-1, 1)]
    for y in (.10, LD - .10): c.slab([(-LW + .02, LH - .05), (LW - .02, LH - .05), (0, LH + LW * LT - .08)], .18, b0, (0, y, 0), .01)
    for s in (-1, 1):
        for y in (0, LD): c.box((s * LW, y, FLOOR), (.26, .26, LH - FLOOR), tr, .04)
    for a, b, z0, z1 in WINS:   # dark panes in worn frames
        m = (a + b) / 2; c.box((m, -.01, z0), (b - a, .06, z1 - z0), 0x26303A, .01); [c.box((x, -.05, z0 - .05), (.13, .12, z1 - z0 + .10), tr, .025) for x in (a, b)]; [c.box((m, -.05, z), (b - a + .24, .13, .13), tr, .025) for z in (z0 - .10, z1)]; c.box((m, -.05, z0), (.07, .09, z1 - z0), tr, .02); c.box((m, -.05, (z0 + z1) / 2), (b - a, .09, .06), tr, .02)
        snowcap(c, a - .08, b + .08, -.13, .0, z0 + .03, .09, .035, .012, 6)
    c.box((0, -.02, FLOOR), (1.24, .10, DOOR[2]), boards(0x4F6F66, 0x37504A, 0, .206), .02); [c.box((s * .69, -.04, FLOOR), (.15, .15, DOOR[2] + .10), tr, .025) for s in (-1, 1)]; c.box((0, -.04, FLOOR + DOOR[2]), (1.62, .17, .17), tr, .03); c.ball((.46, -.11, FLOOR + 1.08), .045, BRASS)
@LODGE.part('LodgeNotice', 1.0, 500, .0022, node=False)
def _(c):   # a notice nobody took down, painted flat on a board; its middle on the origin, facing -Y
    F = os.path.join(HERE, 'fonts', FONTS['round']); L = [(word(t, h, F), z) for t, h, z in (('CLOSED', .115, .060), ('FOR THE SEASON', .046, -.045), ('SEE YOU NEXT WINTER', .034, -.105))]; worn = flakes(.07, 0, 20, 2); bd = faded(0xDCCFB2, .25, 0, 14, 5)
    def face(x, y, z):
        q = bd(x, y, z); ink = np.max([1 - ss(f(x, z - h), -.0015, .0015) for f, h in L], 0) * (1 - worn(x, y, z)[0]); q = mix(q, 0x7E2A22, ink * (y < 0)); e = np.minimum(.325 - np.abs(x), .165 - np.abs(z)); return mix(q, 0x7E2A22, .9 * (np.abs(e - .018) < .004))
    c.box((0, 0, -.165), (.65, .022, .33), face, .006, .001); [c.ball((g * .29, -.013, h), .008, IRON) for g in (-1, 1) for h in (-.13, .13)]
@LODGE.part('LodgeSkis', 2.4, 1500, .0024, node=False)
def _(c):   # crossed on the gable; the origin is where they cross
    for s in (-1, 1):
        col = faded((0xB04436, 0xD79F45)[s > 0], .3, 2)
        with c.at((0, -.05 - .04 * (s > 0), 0), ay=s * 33):
            c.slab([(-.060, -1.05), (.060, -1.05), (.055, 0), (.066, .82), (.030, 1.00), (0, 1.05), (-.030, 1.00), (-.066, .82), (-.055, 0)], .026, col, r=.008); c.line([(0, 0, .80), (0, -.015, .98), (0, -.10, 1.16)], .034, col, .012, k=.02)
            c.box((0, -.03, -.17), (.10, .035, .24), IRON, .012); c.box((0, -.05, -.02), (.12, .05, .035), 0x7A3B2A, .01); [c.ball((x, -.055, -.02), .012, BRASS) for x in (-.04, .04)]
@LODGE.part('LodgeIce', 4.5, 3000, .0024, node=False)
def _(c): ices(c, 0, -LW - .1, LW + .1, -2.3 - .33, 2.99, .47, .10, .34, 9)
@LODGE.part('LodgeIceL', 4.5, 1300, .0024, node=False)
def _(c): ices(c, 1, -.5, LD + .4, -LW - .48, LH - .42, .55, .08, .26, 3)
@LODGE.part('LodgeIceR', 4.5, 1300, .0024, node=False)
def _(c): ices(c, 1, -.5, LD + .4, LW + .48, LH - .42, .55, .08, .26, 7)
@LODGE.part('LodgeRoof', 12, 7000, .0020, node=False)
def _(c): gable(c, LW, -.65, LD + .6, LH + .05, LT, 0, .22, .6)
@LODGE.part('LodgePorch', 10.6, 11000, .0016, node=False)
def _(c):
    P, H = 2.3, 2.95; g = grain(OLD, OLD2, 2, 30, .5); gx = grain(OLD, OLD2, 0, 30, .5); tr = faded(TRIM, .4, 2)
    c.box((0, -P / 2, FLOOR - .10), (2 * LW + .1, P, .10), boards(0x8E7860, 0x5E4B3A, 0, .24, 1), .02); [c.box((x, -P + .12, -.9), (.24, .24, .9 + FLOOR), g, .03) for x in (-LW + .15, -1.5, 1.5, LW - .15)]
    for x in (-LW + .15, -1.5, 1.5, LW - .15): c.box((x, -P + .12, FLOOR), (.20, .20, H - FLOOR), g, .03); [c.rod((x, -P + .12, H - .62), (x + s * .52, -P + .12, H - .06), .050, g) for s in (-1, 1) if abs(x + s * .52) < LW]
    c.box((0, -P + .12, H - .10), (2 * LW + .1, .20, .20), gx, .03)
    for a, b in ((-LW + .15, -1.5), (1.5, LW - .15)):
        for z in (.42, .92): c.box(((a + b) / 2, -P + .12, FLOOR + z), (b - a, .08, .10), tr, .02)
        for x in np.arange(a + .3, b - .1, .32): c.box((x, -P + .12, FLOOR + .10), (.07, .05, .84), tr, .015)
    for i in range(3):   # three steps: a tread with a lip over a set-back riser, between two sawn sides
        z = FLOOR * (3 - i) / 4; y = -P - .20 - .32 * i
        for k in (-1, 1): c.box((0, y + k * .085, z - .055), (2.62, .160, .055), grain((0x8E7860, 0x7F6B57)[(i + k) % 2], 0x5E4B3A, 0, 70, .8), .014, .001)
        c.box((0, y + .13, z - .055 - FLOOR / 4), (2.40, .035, FLOOR / 4), grain(0x6A5848, 0x4A3B30, 0, 70, .8), .008, .001)
    for g in (-1, 1): c.P(lambda x, y, z, g=g: smax(np.abs(x - g * 1.22) - .035, smax(z - (FLOOR * .75 - .06 + (y + P + .20) * FLOOR / 4 / .32), np.maximum(-P - .98 - y, y + P + .01), .01), .01), grain(0x6A5848, 0x4A3B30, 1, 70, .8), (g * 1.22 - .05, g * 1.22 + .05, -P - 1.0, -P + .02, -.5, FLOOR))
    a = math.atan2(.42, P + .5); box = (-LW - .5, LW + .5, -P - .6, .15, H - .1, H + 1.1); top = lambda y: H + .10 + (y + P + .4) * math.tan(a)
    c.P(lambda x, y, z: smax(np.abs(z - top(y)) - .05, np.maximum(np.abs(x) - LW - .25, np.abs(y + P / 2 + .17) - P / 2 - .23), .02), boards(0x5E4236, 0x40302A, 0, .30, 1, .12), box)
    c.P(lambda x, y, z: smax(np.abs(z - top(y) - .19) - .14 - .04 * noise(x, y, z * 0, 1.6), np.maximum(np.abs(x) - LW - .20, np.abs(y + P / 2 + .17) - P / 2 - .19), .11), snowy, box, .05)
    c.P(lambda x, y, z: ell(x, y, z, (3.3, -.35, FLOOR), (1.5, .55, .42)) - .05 * noise(x, y, z * 0, 2.5), snowy, (1.6, 5.0, -1.1, .1, FLOOR - .02, FLOOR + .55), .06)                 # snow blown in at one end
    with c.at((-3.0, -.55, FLOOR)): c.box((0, 0, .40), (1.7, .40, .06), gx, .02); [c.box((s * .68, 0, 0), (.10, .34, .40), g, .02) for s in (-1, 1)]
@LODGE.part('LodgeStack', 5, 2600, .0026, node=False)
def _(c): bricks(c, (0, 0, 0), (1.0, .86, 4.3), STONES, MORTAR, .30, .17); c.box((0, 0, 4.26), (1.18, 1.04, .15), stony(0x8F897F, 0x6C675F), .04); snowcap(c, -.52, .52, -.45, .45, 4.40, .15, .07, .02, 5)
LODGE.node('Lodge', ('LodgeWalls', Matrix()), ('LodgeRoof', Matrix()), ('LodgePorch', Matrix()), ('LodgeIce', Matrix()), ('LodgeIceL', Matrix()), ('LodgeIceR', Matrix()), ('LodgeNotice', to(0, -.095, FLOOR + 1.66) @ turn('Y', 3)), ('LodgeSkis', to(0, -.03, LH + 1.55)), ('LodgeStack', to(2.7, LD - 1.5, LH + .6)))
@LODGE.part('LodgeBoards', 5, 3400, .0024)
def _(c):   # nailed up in a hurry: no two at one angle
    rng = np.random.default_rng(12)
    for a, b, z0, z1 in WINS:
        for i in range(4):
            with c.at(((a + b) / 2, -.15 - .02 * (i % 2), z0 + .16 + i * .37), ay=rng.uniform(-7, 7)): L = b - a + rng.uniform(.25, .5); c.box((0, 0, -.12), (L, .045, .24), grain(0xB08C62, 0x7E6040, 0, 26, .5), .015); [c.ball((s * (L / 2 - .12), -.03, z), .018, IRON) for s in (-1, 1) for z in (-.05, .05)]
    for z, t in ((1.05, 9), (2.27, -7)):
        with c.at((0, -.16, FLOOR + z - .2), ay=t): c.box((0, 0, -.11), (1.75, .045, .22), grain(0xB08C62, 0x7E6040, 0, 26, .5), .015); [c.ball((s * .76, -.03, 0), .018, IRON) for s in (-1, 1)]

# ---------------------------------------------------------------- the sign by the road, the trail map on the porch
@LODGE.part('Sign', 4, 6200, .0022)
def _(c):   # sunk in a drift, one post leaning; SKI HILL painted on, half worn off
    f = word('SKI HILL', .44, os.path.join(HERE, 'fonts', FONTS['round'])); g = grain(OLD, OLD2, 2, 30, .5); bd = faded(0x3F6C78, .55); worn = flakes(.10, 0, 11, 4)
    def face(x, y, z): q = bd(x, y, z); q = mix(q, 0x2A1F18, .6 * (np.abs(((z - .95) / .36) % 1 - .5) > .47)); return mix(q, 0xEFE3CA, (1 - ss(f(x, z - 1.62), -.006, .006)) * (1 - worn(x, y, z)[0]) * (y < -.02))
    with c.at((0, 0, 0), ay=-4):
        c.box((0, -.05, .95), (3.4, .10, 1.44), face, .04); [c.box((s * 1.45, .08, -.9), (.20, .18, 3.5), g, .04) for s in (-1, 1)]; [c.box((0, .04, z), (3.5, .06, .13), g, .02) for z in (1.15, 2.05)]; snowcap(c, -1.68, 1.68, -.13, .16, 2.38, .20, .08, .03, 4); [c.ball((s * 1.45, .08, 2.62), (.17, .16, .12), snowy, .04) for s in (-1, 1)]
    top = lambda x, y: 1.20 * np.exp(-((x - .5) / 1.25) ** 2 - ((y + .15) / .62) ** 2) + .75 * np.exp(-((x + 1.3) / .7) ** 2 - ((y + .1) / .5) ** 2) + .07 * noise(x, y, x * 0, 1.8) - .32   # two drifts blown against it
    c.P(lambda x, y, z: smax((z - top(x, y)) * .62, -.6 - z, .05), snowy, (-2.9, 3.3, -1.7, 1.4, -.65, 1.15), .10)
PLACES = ((-.58, 'GARAGE'), (0, 'MINE'), (.58, 'BAIT SHOP'))
@part('TrailMap', 2.2, 2600, .0026)
def _(c):   # the frame and its paper; the picture (paint_skimap.py, 2 W by H + .04, its bottom on z 0) is laid on it in the game. Its middle bottom at the origin, facing -Y
    W, H = .92, 1.10; fr = grain(OLD, OLD2, 0, 30, .5)
    c.box((0, -.02, 0), (2 * W, .05, H + .04), 0xE4D6B4, .01); [c.box((s * W, -.03, -.05), (.09, .10, H + .14), grain(OLD, OLD2, 2, 30, .5), .02) for s in (-1, 1)]; [c.box((0, -.03, z), (2 * W + .09, .10, .09), fr, .02) for z in (-.05, H + .01)]
def ring(x, z):   # a wobbly pencil ring, just proud of the paper
    def f():
        L = [(x + (.170 + .010 * math.sin(3 * a + x * 9)) * math.cos(a), z + (.092 + .006 * math.cos(2 * a)) * math.sin(a)) for a in np.linspace(0, tau * 1.08, 40)]; V, F = [], []
        for i, (a, b) in enumerate(L): p = L[min(i + 1, 39)]; q = L[max(i - 1, 0)]; u, w = p[0] - q[0], p[1] - q[1]; m = math.hypot(u, w); V += [(a - w / m * .006, -.047, b + u / m * .006), (a + w / m * .006, -.047, b - u / m * .006)]
        F = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(39)]; o = mesh_of('ring', V, F); o.data.materials.append(bpy.data.materials.get('Pencil') or principled('Pencil', 0x3A3632, .9)[0]); return o
    return f
K.extra.update({'Mark_belt': ring(-.58, .240), 'Mark_gear': ring(0, .240), 'Mark_key': ring(.58, .240)})
@LODGE.part('TopHut', 4.4, 6200, .0024)
def _(c):   # up top: three walls, a bench, a roof under a fat cap of snow
    W, D, H = 1.6, 1.9, 2.3; [c.box((s * W, D / 2, -1.0), (.16, D, H + 1.0), boards(OLD, OLD2, 1), .02) for s in (-1, 1)]; c.box((0, D, -1.0), (2 * W + .16, .16, H + 1.0), boards(), .02); c.box((0, D / 2, -1.0), (2 * W, D, 1.06), boards(0x8E7860, 0x5E4B3A, 0, .28, 1), .02)
    c.box((0, D - .35, .42), (2 * W - .2, .46, .07), grain(OLD, OLD2, 0, 30, .5), .02); [c.box((x, D - .35, 0), (.10, .38, .42), grain(OLD, OLD2, 2, 30, .5), .02) for x in (-1.2, 0, 1.2)]; [c.slab([(-W, H - .02), (W, H - .02), (0, H + W * .6 - .06)], .12, boards(), (0, y, 0), .01) for y in (.06, D)]; gable(c, W, -.45, D + .35, H + .04, .6, 0, .17, .32)

def post(c, x, y, z0, z1, r=.075, cap=True):   # a round sawn post, its own lean of grain, a cap of snow
    c.P(lambda X, Y, Z: smax(np.hypot(X - x, Y - y) - r + .006 * np.sin(Z * 5 + x * 7), np.maximum(z0 - Z, Z - z1), .02), grain(OLD, OLD2, 2, 40, .7), (x - r - .02, x + r + .02, y - r - .02, y + r + .02, z0, z1 + .02))
    if cap: c.ball((x, y, z1 + .012), (r * 1.25, r * 1.25, r * .8), SNOW)
def snowline(c, a, b, r=.045):   # a low ridge of snow lying along a rail
    a, b = np.array(a, float), np.array(b, float); lo, hi = np.minimum(a, b) - r * 1.6, np.maximum(a, b) + r * 1.6
    c.P(lambda x, y, z: smax(cap(x, y, z, a, b, r * 1.15, r * 1.15) + .014 * np.sin((x + y) * 6.3) * np.sin((x + y) * 2.1 + 1), min(a[2], b[2]) - .004 - z, .01), SNOW, (lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
@LODGE.part('SkiFence', 1.7, 2200, .0016)
def _(c):   # three metres of it, the left post on the origin; the next length brings the right one
    post(c, 0, 0, -.9, 1.42)
    for i, z in enumerate((.34, .72, 1.10)):
        d = (-.030, .026, -.020)[i]; bow = lambda x, d=d: d * np.sin(np.clip(x, 0, 3) * math.pi / 3); c.P(lambda x, y, z_, z=z, bow=bow: smax(np.maximum(np.abs(y + .088) - .022, np.abs(z_ - z - bow(x)) - .072 - .006 * np.sin(x * math.tau / 3 + z * 9)), np.abs(x - 1.5) - 1.53, .012), faded(0xA8433A, .55, 0, 9, i * 3.1), (-.06, 3.06, -.13, -.05, z - .14, z + .14))
        r = .036; c.P(lambda x, y, z_, z=z, bow=bow: smax(np.hypot(y + .088, z_ - z - .070 - bow(x)) - r - .010 * np.sin(x * math.tau / 3 * 4) * np.sin(x * math.tau / 3 + z * 5), np.maximum(z + .064 + bow(x) - z_, np.abs(x - 1.5) - 1.51), .008), SNOW, (-.02, 3.02, -.15, -.03, z + .02, z + .16)); [c.ball((0, -.114, z + k), .011, IRON) for k in (-.03, .03)]
    c.ball((.1, 0, -.02), (.34, .30, .13), SNOW)
@LODGE.part('StartGate', 2.4, 2600, .0018)
def _(c):   # where the run begins: two striped poles with a pennant each, 4 m between them
    for g in (-1, 1):
        c.P(lambda x, y, z, g=g: smax(np.hypot(x - g * 2, y) - .055, np.maximum(-.9 - z, z - 2.6), .015), lambda x, y, z: mix(faded(0xB23A32, .18, 2, 8, 1)(x, y, z), 0xE9E4D8, ss(np.sin(z * 2 * math.pi / .8), -.05, .05)), (g * 2 - .08, g * 2 + .08, -.08, .08, -.9, 2.62))
        c.ball((g * 2, 0, 2.63), .075, 0xD9A441); c.ball((g * 2, 0, -.02), (.42, .40, .17), SNOW)
        def flag(x, y, z, g=g): u = (x * g - 1.95) / .72; return smax(np.abs(y - .045 * np.sin(u * 5.5) * u) - .011, np.maximum(np.abs(z - 2.32) - .20 * (1 - u), np.maximum(-u, u - 1)), .006)
        c.P(flag, faded(0xD9A441, .15, 0, 12, 4 + g), (min(g * 1.95, g * 2.68), max(g * 1.95, g * 2.68), -.08, .08, 2.1, 2.54))
@LODGE.part('Lookout', 4.2, 8200, .0022)
def _(c):   # the deck at the top: planks on stout legs, a rail on three sides, open at the back; the view is at -Y
    W, D = 2.4, 1.7; c.box((0, 0, -.12), (2 * W, 2 * D, .12), boards(0x8E7860, 0x5E4B3A, 0, .24, 1), .015, .002)
    c.box((0, -D + .06, -.34), (2 * W, .12, .22), grain(OLD, OLD2, 0, 30, .6), .015); [c.box((g * (W - .06), 0, -.34), (.12, 2 * D, .22), grain(OLD, OLD2, 1, 30, .6), .015) for g in (-1, 1)]
    at = [(-W + .1, -D + .1), (-W / 3, -D + .1), (W / 3, -D + .1), (W - .1, -D + .1), (-W + .1, .05), (W - .1, .05), (-W + .1, D - .1), (W - .1, D - .1)]
    for x, y in at: post(c, x, y, -3.0, 1.12)
    for z, r in ((1.02, .055), (.66, .038), (.34, .038)):
        c.rod((-W + .1, -D + .1, z), (W - .1, -D + .1, z), r, grain(OLD, OLD2, 0, 40, .7)); [c.rod((g * (W - .1), -D + .1, z), (g * (W - .1), D - .1, z), r, grain(OLD, OLD2, 1, 40, .7)) for g in (-1, 1)]
    snowline(c, (-W + .2, -D + .1, 1.066), (W - .2, -D + .1, 1.066)); [snowline(c, (g * (W - .1), -D + .2, 1.066), (g * (W - .1), D - .2, 1.066)) for g in (-1, 1)]
    for g in (-1, 1): c.rod((g * (W - .12), -D + .12, -1.5), (g * (W - 1.1), -D + .12, -.30), .05, grain(OLD, OLD2, 2, 40, .7))
    c.ball((W - .55, -D + .45, .0), (.55, .42, .13), SNOW); c.ball((-W + .4, D - .5, .0), (.40, .55, .10), SNOW)
    [c.box((g * .70, D + .17, -.42), (.07, .40, .30), grain(OLD, OLD2, 1, 40, .7), .012) for g in (-1, 1)]   # the step hangs off the deck on two cheeks
    c.box((0, D + .20, -.32), (1.5, .42, .07), grain(0x8E7860, 0x5E4B3A, 0, 60, .8), .012); [c.box((g * .62, D + .20, -1.4), (.09, .34, 1.1), grain(OLD, OLD2, 2, 40, .7), .012) for g in (-1, 1)]

# ---------------------------------------------------------------- what stands about the lot (Kevin, 2026-12-28: "fill it out and give it some life")
RED, FNT = 0xB85A34, os.path.join(HERE, 'fonts', FONTS['round'])
@YARD.part('Groomer', 5.4, 15000, .0020)
def _(c):   # the hill's old snow groomer, nose to -Y: two wide tracks, a cab, a blade, a roller to comb the snow behind it
    pt = faded(RED, .34, 1, 7, 2); dark = shade(0x2A2B2D, 0x17181A, 9, .5); g = iron(); rub = shade(0x35332F, 0x201F1D, 12, .5)
    for s in (-1, 1):
        X = s * .98; y0, y1, zc, R = -1.45, 1.45, .46, .40
        loop = lambda y, z: np.hypot(y - np.clip(y, y0, y1), z - zc) - R
        c.P(lambda x, y, z, X=X: smax(np.abs(loop(y, z)) - .035, np.abs(x - X) - .36, .015), rub, (X - .4, X + .4, y0 - R - .1, y1 + R + .1, .0, zc + R + .1))
        def cleat(x, y, z, X=X):   # bars across the belt, every .19 m of its length
            a = np.arctan2(z - zc, y - np.sign(y) * y1); l = np.where(np.abs(y) <= y1, y, np.sign(y) * y1 + a * R); return smax(np.maximum(np.abs(loop(y, z) - .055) - .035, np.abs((l / .19) % 1 - .5) * .19 - .030), np.abs(x - X) - .39, .01)
        c.P(cleat, g, (X - .42, X + .42, y0 - R - .15, y1 + R + .15, -.06, zc + R + .15))
        for i, y in enumerate(np.linspace(y0, y1, 5)): r = .27 if i in (0, 4) else .23; c.torus((X + s * .12, y, zc - (.36 - r) * (i not in (0, 4))), r - .05, .055, rub, 0); c.rod((X - .2, y, zc - (.36 - r) * (i not in (0, 4))), (X + s * .03, y, zc - (.36 - r) * (i not in (0, 4))), .13, pt); c.ball((X + s * .19, y, zc - (.36 - r) * (i not in (0, 4))), .05, IRON)
    c.box((0, .05, .55), (1.30, 3.5, .34), dark, .05); c.box((0, .1, .88), (2.62, 3.30, .10), pt, .03)                       # the frame, the deck over the tracks
    W, Z0, Z1 = .92, .96, 2.38; front = lambda z: -1.32 + .22 * np.clip((z - 1.55) / .8, 0, 1)
    glass = lambda x, y, z: ((np.abs(x) < .78) & (z > 1.60) & (z < 2.16)) | ((np.abs(y + .62) < .44) & (z > 1.60) & (z < 2.16))
    def cab(x, y, z):
        q = pt(x, y, z); fr = np.maximum(np.where(np.abs(np.abs(x) - W) < .09, np.abs(y + .62) - .44, np.abs(x) - .78), np.abs(z - 1.88) - .28)
        q = mix(q, 0x1D2A35, 1 - ss(fr, -.012, 0)); q = mix(q, 0x7F98A8, .35 * (fr < -.02) * ss(np.sin((x + y + z) * 5), .55, .9)); q = mix(q, 0x23211F, .9 * (ss(fr, -.004, .004) * (1 - ss(fr, .030, .038))))
        door = np.maximum(np.abs(y + .62) - .52, np.abs(z - 1.62) - .62); return mix(q, 0x3A1E14, .8 * (np.abs(door) < .008) * (np.abs(x) > .8))
    c.P(lambda x, y, z: smax(smax(np.abs(x) - W, np.maximum(front(z) - y, y - .10), .10), np.abs(z - (Z0 + Z1) / 2) - (Z1 - Z0) / 2, .08), cab, (-W - .05, W + .05, -1.4, .2, Z0 - .05, Z1 + .05))
    c.box((0, -1.62, .96), (1.45, .66, .50), pt, .10); [c.box((0, -1.955, 1.06 + i * .075), (.80, .02, .035), dark, .008) for i in range(5)]      # its nose and grille
    for s in (-1, 1): c.P(lambda x, y, z, s=s: smax(np.hypot(x - s * .57, z - 1.28) - .105, np.abs(y + 1.95) - .05, .02), lambda x, y, z, s=s: mix(paint(len(x), 0xE8DDB8), 0x55585C, ss(np.hypot(x - s * .57, z - 1.28), .078, .084)), (s * .57 - .12, s * .57 + .12, -2.02, -1.88, 1.15, 1.41)); c.box((s * .98, -1.12, 1.95), (.06, .16, .22), dark, .02)
    c.rod((.62, .30, .95), (.62, .30, 2.25), .055, steel(.7)); c.rod((.62, .30, 2.22), (.62, .46, 2.36), .055, steel(.7)); c.ball((0, -.6, 2.47), (.09, .09, .10), 0xD98A2E)                               # the exhaust, the lamp on its roof
    c.box((0, .98, .98), (1.75, 1.45, .06), boards(0x8E7860, 0x5E4B3A, 0, .20, 1), .01); [c.box((s * .88, .98, .98), (.05, 1.45, .34), pt, .015) for s in (-1, 1)]; c.box((0, .28, .98), (1.75, .05, .34), pt, .015)
    c.torus((-.42, 1.05, 1.13), .20, .045, 0xB99A66); c.torus((-.40, 1.03, 1.21), .19, .045, 0xAD8E5C); c.box((.35, 1.2, 1.04), (.52, .38, .34), faded(0x4A858A, .3), .02)                             # rope, a toolbox
    def blade(x, y, z): r = np.hypot(y + 2.02, z - .50); return smax(np.maximum(np.abs(r - .46) - .028, np.abs(x) - 1.38), np.maximum(y + 2.10, np.abs(z - .46) - .42), .01)
    c.P(blade, faded(0xD79F45, .5, 0, 7, 6), (-1.42, 1.42, -2.55, -2.05, 0, .92)); [c.rod((s * .55, -2.44, .42), (s * .50, -1.5, .62), .055, steel(.5)) for s in (-1, 1)]
    c.rod((-1.25, 2.32, .30), (1.25, 2.32, .30), .24, steel(.8)); [c.torus((x, 2.32, .30), .245, .022, steel(.6), 0) for x in np.linspace(-1.2, 1.2, 13)]; [c.rod((s * .7, 1.75, .74), (s * 1.0, 2.32, .32), .05, steel(.5)) for s in (-1, 1)]
    snowcap(c, -.86, .86, -1.20, .04, 2.37, .20, .09, .04, 3); snowcap(c, -.66, .66, -1.90, -1.36, 1.45, .12, .06, .03, 4); [c.ball((s * 1.05, .9, 1.0), (.30, .95, .12), snowy, .04) for s in (-1, 1)]
    drift = lambda x, y: .74 * np.exp(-((x + 1.5) / .75) ** 2 - ((y - .5) / 1.5) ** 2) + .50 * np.exp(-((x - .5) / 1.4) ** 2 - ((y + 2.4) / .55) ** 2) + .05 * noise(x, y, x * 0, 1.8) - .24
    c.P(lambda x, y, z: smax((z - drift(x, y)) * .62, -.5 - z, .05), snowy, (-3.2, 2.6, -3.6, 3.2, -.5, .75), .08)
B, BH = .95, 2.15
@YARD.part('Booth', 3.8, 9000, .0018)
def _(c):   # the ticket booth: a counter window to -Y, TICKETS over it, a door round the back
    wall = boards(0x4E7C80, 0x38595D, 0, .19, 2, .75); side = boards(0x4E7C80, 0x38595D, 1, .19, 2, .75); tr = faded(TRIM, .4, 0); t = word('TICKETS', .19, FNT); worn = flakes(.05, 0, 13, 11)
    c.box((0, 0, -.6), (2 * B + .16, 2 * B + .16, .66), stony(0x8F897F, 0x6C675F), .04)
    hole = lambda x, z: np.maximum(np.abs(x) - .62, np.abs(z - 1.42) - .36)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - B, np.maximum(np.abs(y + B) - .05, np.abs(z - BH / 2) - BH / 2)), -hole(x, z), .008), wall, (-B, B, -B - .06, -B + .06, 0, BH))
    [c.box((s * B, 0, 0), (.10, 2 * B, BH), side, .012) for s in (-1, 1)]; c.box((0, B, 0), (2 * B, .10, BH), wall, .012); c.box((0, 0, .02), (2 * B, 2 * B, .08), boards(0x8E7860, 0x5E4B3A, 0, .2, 1), .01)
    c.box((0, B + .055, .06), (.78, .05, 1.92), boards(0x7A4A36, 0x553427, 0, .16, 2, .6), .012); c.ball((.28, B + .105, 1.02), .032, BRASS)
    [c.box((s * B, y * B, 0), (.13, .13, BH), faded(TRIM, .4, 2), .015) for s in (-1, 1) for y in (-1, 1)]; [c.box((s * .66, -B - .05, 1.02), (.09, .06, .80), faded(TRIM, .4, 2), .012) for s in (-1, 1)]; c.box((0, -B - .05, 1.79), (1.5, .07, .09), tr, .012)
    c.box((0, -B - .10, .98), (1.62, .40, .06), grain(0x8E7860, 0x5E4B3A, 0, 60, .8), .014); [c.rod((s * .6, -B - .24, .98), (s * .6, -B - .02, .70), .025, iron()) for s in (-1, 1)]
    bd = faded(0xB04436, .35, 0, 9, 3); c.box((0, -B - .10, BH - .20), (1.72, .05, .34), lambda x, y, z: mix(mix(bd(x, y, z), 0xEFE3CA, (1 - ss(t(x, z - BH + .03), -.004, .004)) * (1 - worn(x, y, z)[0]) * (y < -B - .11)), 0xEFE3CA, .85 * (np.abs(np.minimum(.86 - np.abs(x), .17 - np.abs(z - BH + .03)) - .024) < .006)), .012)
    c.box((0, .25, .62), (1.5, .5, .06), grain(0x8E7860, 0x5E4B3A, 0, 60, .8), .012); c.box((-.35, .25, .68), (.34, .26, .24), steel(.3), .03); c.torus((.35, .2, .74), .05, .022, 0xD79F45)                    # behind the hatch: a shelf, the till, a roll of tickets
    top = lambda y: BH + .30 - .20 * y; k = .98
    c.P(lambda x, y, z: smax(np.abs(z - top(y)) * k - .045, np.maximum(np.abs(x) - B - .24, np.abs(y) - B - .34), .015), boards(0x5E4236, 0x40302A, 0, .24, 1, .12), (-1.3, 1.3, -1.4, 1.4, BH - .1, BH + .7))
    c.P(lambda x, y, z: smax(np.abs(z - top(y) - .16) - .115 - .035 * noise(x, y, z * 0, 2), np.maximum(np.abs(x) - B - .20, np.abs(y) - B - .30), .09), snowy, (-1.3, 1.3, -1.4, 1.4, BH, BH + .95), .04)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(np.abs(x) - B) - .05, np.abs(y) - B), np.maximum(BH - .02 - z, z - top(y) + .03)), side, (-B - .06, B + .06, -B, B, BH - .05, BH + .55)); c.box((0, -B, BH - .02), (2 * B, .10, .46), wall, .01); c.box((0, B, BH - .02), (2 * B, .10, .12), wall, .01)
    ices(c, 0, -B - .1, B + .1, -B - .32, BH + .46, .27, .07, .22, 6)
    c.P(lambda x, y, z: smax((z - (.55 * np.exp(-((x - 1.3) / .55) ** 2 - ((y - .2) / .9) ** 2) - .12 + .04 * noise(x, y, x * 0, 2))) * .65, -.4 - z, .05), snowy, (.5, 2.7, -1.7, 2.0, -.4, .55), .07)
@YARD.part('BoothHatch', 1.6, 1200, .0014)
def _(c):   # over the counter window; hinged along its top edge, which is the origin
    c.box((0, 0, -.74), (1.22, .035, .74), boards(0x7A4A36, 0x553427, 0, .15, 2, .6), .008); [c.box((0, -.026, z), (1.16, .02, .07), faded(TRIM, .4, 0), .006) for z in (-.66, -.16)]; [c.box((s * .42, -.03, -.05), (.05, .03, .16), IRON, .006) for s in (-1, 1)]
@YARD.part('SkiRack', 2.7, 8200, .0015)
def _(c):   # a rail to lean skis on, and what people left: four pairs and some poles
    g = grain(OLD, OLD2, 0, 40, .7); gz = grain(OLD, OLD2, 2, 40, .7)
    for s in (-1, 1): c.rod((s * 1.2, -.34, -.3), (s * 1.2, .02, 1.16), .050, gz); c.rod((s * 1.2, .38, -.3), (s * 1.2, -.02, 1.16), .050, gz); c.rod((s * 1.2, -.24, .22), (s * 1.2, .26, .22), .035, grain(OLD, OLD2, 1, 40, .7))
    c.rod((-1.36, 0, 1.10), (1.36, 0, 1.10), .050, g); c.rod((-1.3, -.24, .22), (1.3, -.24, .22), .036, g); [c.rod((x, -.10, 1.10), (x, .10, 1.13), .016, g) for x in np.linspace(-1.05, 1.05, 11)]
    for x, col, lean, L in ((-.86, 0xB04436, 3, 1.72), (-.36, 0xD79F45, -4, 1.60), (.30, 0x4A858A, 2, 1.80), (.86, 0xE4DAC4, 6, 1.52)):
        for s in (-1, 1):
            cl = faded(col, .30, 2, 9, x * 3 + s)
            with c.at((x + s * .055, -.40, .02), ax=-17, ay=lean + s * 1.2):
                c.slab([(-.040, 0), (.040, 0), (.034, L * .5), (.044, L * .86), (.022, L * .97), (0, L), (-.022, L * .97), (-.044, L * .86), (-.034, L * .5)], .020, cl, r=.006); c.line([(0, 0, L * .92), (0, -.018, L * .99), (0, -.085, L * 1.07)], .020, cl, .008, k=.015)
                c.box((0, -.022, L * .40), (.066, .030, .17), IRON, .008); c.box((0, -.038, L * .44), (.080, .035, .026), 0x7A3B2A, .007); c.box((0, -.0115, L * .70), (.060, .003, .05), 0xEFE3CA, .001)
    for x, l in ((-.10, 5), (.02, -3), (.60, 8)):
        with c.at((x, -.36, .0), ax=-16, ay=l): c.rod((0, 0, 0), (0, 0, 1.18), .009, 0xB99A66); c.rod((0, 0, 1.08), (0, 0, 1.20), .017, 0x2A2B2D); c.torus((0, 0, .09), .055, .007, 0x7A3B2A)
    snowline(c, (-1.32, 0, 1.145), (1.32, 0, 1.145), .036); c.P(lambda x, y, z: smax((z - (.17 * np.exp(-((y + .30) / .34) ** 2 - (x / 1.4) ** 4) - .06 + .03 * noise(x, y, x * 0, 3))) * .7, -.3 - z, .04), snowy, (-1.9, 1.9, -1.2, .7, -.3, .2), .05)
@YARD.part('Signpost', 2.6, 4200, .0014)
def _(c):   # which way to what; arrows painted flat, the boards cut to a point
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .075 + .006 * np.sin(z * 5), np.maximum(-.8 - z, z - 2.35), .02), grain(OLD, OLD2, 2, 40, .7), (-.1, .1, -.1, .1, -.8, 2.37)); c.ball((0, 0, 2.37), (.12, .12, .08), snowy)
    for i, (t, col, az, d) in enumerate((('LIFT', 0xB04436, -12, 1), ('SKI RUN', 0x3F6C78, 14, 1), ('LODGE', 0xC08A38, 5, -1))):
        f, bd = word(t, .135, FNT), faded(col, .35, 0, 10, 3 * i); z = 2.02 - i * .33
        with c.at((0, -.10, z), az=az, ay=(-3, 2, -2)[i]):
            c.slab([(-.50 * d, -.125), (.42 * d, -.125), (.60 * d, 0), (.42 * d, .125), (-.50 * d, .125)][::d], .040, lambda x, y, z, f=f, bd=bd, d=d: mix(bd(x, y, z), 0xEFE3CA, (1 - ss(f(x + .03 * d, z), -.003, .003)) * (y < -.005)), r=.008); snowline(c, (-.46 * d, 0, .130), (.40 * d, 0, .130), .024); [c.ball((0, -.024, h), .012, IRON) for h in (-.085, .085)]
    c.P(lambda x, y, z: smax((z - (.24 * np.exp(-(x / .42) ** 2 - ((y + .05) / .38) ** 2) - .06)) * .7, -.3 - z, .04), snowy, (-1.0, 1.0, -1.0, .9, -.3, .22), .05)

@FROST.part('GearIce', 2.4, 3600, .0030)
def _(c):   # a seep that froze as it ran down the mine's wall, in ribs, and caught Part_gear; the origin is the gear's middle, its face at y -.045, the rock behind
    rng = np.random.default_rng(5)
    ribs = [(x + rng.uniform(-.02, .02), .52 - 1.1 * x * x + rng.uniform(-.10, .10), -.28 - .62 * math.exp(-((x + .06) / .27) ** 2) - rng.uniform(0, .22), rng.uniform(.075, .115)) for x in np.arange(-.50, .51, .112)]   # x, top, tip, half width
    def seep(x, y, z):
        d = np.full(len(x), 9.0); wob = .018 * noise(x, y * 0, z, 3.5)
        for i, (x0, top, tip, r) in enumerate(ribs):
            w = r * np.clip((z - tip) / .42, .04, 1) ** .8 * (1 - .45 * ss(z, top - .25, top)); q = np.minimum(y - .10, 0)   # runs back into the rock
            d = smin(d, smax((np.hypot(x - x0 - wob, q) - w) * .85, np.maximum(z - top, tip - z), .03), .035)
        lap = np.sqrt(((x + .20) / .17) ** 2 + ((y - .02) / .125) ** 2 + ((z + .19) / .15) ** 2) - 1; drip = np.sqrt(((x - .10) / .075) ** 2 + ((y - .02) / .10) ** 2 + ((z - .27) / .17) ** 2) - 1   # where it closed over the gear
        d = smin(smin(d, lap * .12, .06), drip * .075, .05); return smax(d + .006 * noise(x, y, z, 14), y - .55, .02)
    def col(x, y, z):   # deep blue between the ribs, white where it is thin or frosted
        k = np.min([np.abs(x - a[0]) / a[3] for a in ribs], 0); return mix(mix(paint(len(x), 0x74BDEC), 0x2F7FC0, .8 * ss(k, .35, .85)), 0xCFEAFF, np.clip(.75 * ss(noise(x, y, z, 6) + .9 * z, .25, .9) + .5 * ss(-z, .55, 1.0), 0, 1))
    c.P(seep, col, (-.72, .72, -.16, .60, -1.20, .72))

# ---------------------------------------------------------------- the run (ski_run.gd): what you ski on, and what stands on it
def lay(a, b, t): t = np.clip(t, 0, 1)[:, None]; return a * (1 - t) + b * t   # one painted surface over another
def ski(c, top, rim, art=None):   # one ski lying flat, the boot over the origin, the tip to the front, turned up; `art(x, y, col)` paints its top
    T, B = -1.02, .72; half = lambda y: np.interp(y, [T, -.90, -.62, 0, .55, B], [.041, .045, .047, .037, .043, .036]) * np.sqrt(np.clip(np.minimum((y - T) / .15, (B - y) / .035), 0, 1)); up = lambda y: .150 * np.clip((-y - .66) / .36, 0, 1.1) ** 2
    def col(x, y, z): t = z - up(y); k = top(x, y, z); k = art(x, y, k) if art else k; return lay(mix(paint(len(x), 0x2C2A2A), rim, ss(t, .002, .006)), k, ss(t, .0110, .0130))   # black base, a pale wooden edge, paint on top
    c.P(lambda x, y, z: smax(np.abs(x) - half(y), np.abs(z - .0095 - up(y)) * .92 - .0075, .003), of(col, 'wood', 1), (-.06, .06, T - .01, B + .01, -.002, .20), .001)
    c.box((0, .015, .015), (.066, .30, .012), IRON, .004); c.box((0, -.085, .024), (.092, .085, .030), IRON, .010); [c.ball((s * .024, -.085 + q, .054), .0065, BRASS, .001) for s in (-1, 1) for q in (-.022, .022)]   # the plate and the toe iron
    c.line([(-.050, -.050, .030), (-.050, -.040, .075), (0, -.036, .098), (.050, -.040, .075), (.050, -.050, .030)], .0085, 0x7A4A2A, k=.001); c.box((0, .135, .024), (.060, .050, .026), 0x7A4A2A, .008)
def pole(c, shaft, grip, ring):   # hanging from the hand: the grip's top is the origin
    c.rod((0, 0, -.12), (0, 0, -1.14), .0095, shaft, .0075, .001); c.lathe([(0, .006), (.012, .006), (.019, -.004), (.016, -.030), (.0145, -.070), (.0165, -.115), (.018, -.135), (0, -.135)], grip, r=.002, k=.001)
    c.line([(0, .010, -.012), (.004, .050, -.050), (.006, .062, -.115), (-.002, .030, -.150), (-.004, .012, -.090)], .0042, 0x7A4A2A, k=.0008); c.torus((0, 0, -1.03), .050, .0055, ring); [c.rod((0, 0, -1.03), (.048 * math.cos(a), .048 * math.sin(a), -1.03), .0032, ring) for a in np.arange(4) * tau / 4]; c.rod((0, 0, -1.13), (0, 0, -1.21), .0055, 0x9AA0A6, .0016, .0008)
SLOPE.part('SkiLent', 1.9, 1500, .0014)(lambda c: ski(c, faded(0xA8483A, .42, 1, 9, 2), 0xA88B62, lambda x, y, k: mix(k, 0xD9CDB2, .8 * ss(.0035 - np.abs(np.abs(x) - .012), -.001, .001) * (y > .2) * (y < .62))))
def painted(x, y, k):   # yours: midnight blue; the hill on its tip, snow falling over it, a gold line down the tail
    ridge = lambda q: -.60 - .075 * (1 - np.abs(((q + .021) / .042) % 2 - 1)) - .030 * (1 - np.abs(((q - .004) / .030) % 2 - 1))   # the front is -y
    m = ss(y - ridge(x), -.002, .002) * (y < -.505); k = mix(k, 0x4F8E8C, m); k = mix(k, 0xF4EDDC, m * ss(ridge(x) + .032 + .006 * np.sin(x * 420) - y, -.002, .002)); k = mix(k, 0xE2A63A, ss(.0045 - np.abs(y + .500), -.001, .001))
    k = mix(k, 0xF0C35A, ss(.0125 - np.hypot(x - .012, y + .745), -.001, .001)); u, v = x / .026 + .5 * (np.floor(y / .05) % 2), y / .05; i, j = np.floor(u), np.floor(v)
    k = mix(k, 0xF4EDDC, ss(.0030 - np.hypot((u - i - .5 - .3 * (hash2(i, j) - .5)) * .026, (v - j - .5 - .4 * (hash2(i, j + 7) - .5)) * .05), -.0008, .0008) * (y < -.70) * (np.hypot(x - .012, y + .745) > .02))
    return mix(k, 0xE2A63A, ss(.0042 - np.abs(x), -.001, .001) * (y > .20))
SLOPE.part('SkiOwn', 1.9, 1500, .0014)(lambda c: ski(c, shade(0x27405F, 0x1D3049, 9, .4), 0xD8B880, painted))
SLOPE.part('PoleLent', 1.4, 700, .0014)(lambda c: pole(c, grain(0xB99A66, 0x86683E, 2, 90, .7), 0x2A2B2D, 0x7A3B2A)); SLOPE.part('PoleOwn', 1.4, 700, .0014)(lambda c: pole(c, shade(0x27405F, 0x1D3049, 9, .4), 0xE2A63A, 0xF0E5D0))
def flagpole(col, dark):
    def f(c):   # a bamboo pole with its cloth, leaning a hair, in a kicked-up foot of snow
        c.P(lambda x, y, z: smax(np.hypot(x, y) - .017 - .0035 * np.exp(-((z % .31 - .02) / .012) ** 2), np.maximum(-.5 - z, z - 1.86), .006), grain(0xC9A35C, 0x93702F, 2, 80, .6), (-.03, .03, -.03, .03, -.5, 1.87), .001)
        wave = lambda x, z: .030 * np.sin(x * 8.5 + .6 + z * 1.6) * np.clip(x / .25, 0, 1); hem = lambda x: .016 * np.sin(x * 7 + 1)
        def cloth(x, y, z): e = np.minimum(np.minimum(.60 - x, x - .005), np.minimum(1.78 + hem(x) - z, z - 1.36 - hem(x))); k = mix(shade(col, dark, 7, .4)(x, y, z), dark, .45 * ss(.030 - np.abs(e - .030), .026, .029)); return mix(k, 0xF4EDDC, ss(.115 - np.abs(x - .30) - np.abs(z - 1.57 - hem(x)), -.003, .003))   # hemmed, a pale diamond
        c.P(lambda x, y, z: smax(np.abs(y - wave(x, z)) * .93 - .0055, np.maximum(np.maximum(x - .60, .0 - x), np.maximum(z - 1.78 - hem(x), 1.36 + hem(x) - z)), .005), cloth, (-.01, .62, -.05, .05, 1.32, 1.82), .001)
        for z in (1.42, 1.72): c.torus((0, 0, z), .020, .0055, 0xEFE3CA)
        c.P(lambda x, y, z: smax((z - (.13 * np.exp(-(x * x + y * y) / .045) - .03 - .9 * (x * x + y * y) + .02 * noise(x, y, x * 0, 6))) * .7, -.2 - z, .03), snowy, (-.45, .45, -.45, .45, -.2, .12), .03)
    return f
SLOPE.part('GateRed', 2.5, 1900, .0016)(flagpole(0xC23B30, 0x8C2420)); SLOPE.part('GateBlue', 2.5, 1900, .0016)(flagpole(0x2F6C9C, 0x1E4A72))
KW, KL, KH = 1.75, 3.2, .52   # ski_run.gd JUMP: half its width, its length, its lip
@SLOPE.part('Kicker', 5.4, 3600, .0045)
def _(c):   # a packed ramp, shovelled up: it starts level with the snow at y KL / 2 and ends in a lip at -KL / 2; a line of blue dye along the lip
    def top(x, y): u = np.clip((KL / 2 - y) / KL, 0, 1); return KH * u ** 1.6 * (1 - ss(np.abs(x) + .05 * noise(x, y, x * 0, 4), KW, KW + .62)) * (1 - ss(-y + .04 * noise(x, y * 0, x * 0, 5), KL / 2, KL / 2 + .34))
    def col(x, y, z):
        k = mix(snowy(x, y, z), 0xD5E2F0, .55 * ss(np.sin(x * 46 + .4 * np.sin(y * 3)), .2, .9) * (np.abs(x) < KW - .05) * (y > -KL / 2 + .3))   # raked
        return mix(k, 0x3F86C4, .80 * ss(.050 + .012 * noise(x, y, z, 9) - np.abs(y + KL / 2 - .13), -.018, .010) * (np.abs(x) < KW - .02) * (z > .3))
    c.P(lambda x, y, z: smax((z - top(x, y) + .16 * ss(np.hypot(np.maximum(np.abs(x) - KW, 0), np.maximum(np.abs(y) - KL / 2, 0)), .25, .85)) * .62, -.45 - z, .03), col, (-2.6, 2.6, -2.4, 2.0, -.45, .62), .02)
@SLOPE.part('FinishArch', 10.6, 6000, .0013)
def _(c):   # two tall striped posts and a cloth between them; painted, not raised
    X, f = 4.5, word('FINISH', .46, FNT); sag = lambda x: -.16 * (1 - (x / X) ** 2)
    for g in (-1, 1):
        c.P(lambda x, y, z, g=g: smax(np.hypot(x - g * X, y) - .075 + .005 * np.sin(z * 5), np.maximum(-.9 - z, z - 4.0), .02), lambda x, y, z: mix(faded(0xB23A32, .22, 2, 8, 1)(x, y, z), 0xE9E4D8, ss(np.sin(z * tau / .9), -.05, .05)), (g * X - .1, g * X + .1, -.1, .1, -.9, 4.02))
        c.ball((g * X, 0, 4.05), .11, 0xD9A441); c.ball((g * X, 0, 4.13), (.10, .10, .055), SNOW); c.ball((g * X, 0, -.02), (.62, .56, .24), SNOW); [c.torus((g * X, 0, z), .085, .014, 0xEFE3CA) for z in (3.05, 3.78)]
    def cloth(x, y, z): v = z - 3.42 - sag(x); k = mix(shade(0xB4362C, 0x8C2420, 2.5, .4)(x, y, z), 0xF0E3C6, ss(.024 - np.abs(np.abs(v) - .315), -.003, .003)); e = np.abs(x) - 1.62; return mix(k, 0xF4EDDC, np.maximum(1 - ss(f(x, v), -.003, .003), (np.abs(np.abs(x) - 2.35) + np.abs(v) < .16) * 1.0))
    ripple = lambda x, z: .05 * np.sin(x * 2.6 + z * 1.2) + .018 * np.sin(x * 7 + 2)
    c.P(lambda x, y, z: smax(np.abs(y - ripple(x, z)) * .93 - .021, np.maximum(np.abs(z - 3.42 - sag(x)) - .40, np.abs(x) - 4.38), .008), cloth, (-4.4, 4.4, -.11, .11, 2.8, 3.86), .002)
    for z in (3.05, 3.78): [c.line([(g * X, 0, z), (g * 4.36, 0, z + (.02 if z > 3.4 else -.02))], .012, 0xEFE3CA) for g in (-1, 1)]
@SLOPE.part('Poster', 1.1, 2200, .0010)
def _(c):   # the hill's own travel poster, framed; hangs on a wall at z = its middle, its back on y 0
    W, H = .31, .43; oak_ = [grain(0x7A5436, 0x4E3322, a, 90, .7) for a in (0, 2)]; f1, f2 = word('SKI', .084, FNT), word('PINE HOLLOW', .031, FNT)
    def tri(x, z, a, b, q): s = lambda p, r: (x - r[0]) * (p[1] - r[1]) - (p[0] - r[0]) * (z - r[1]); u, v, w = s(a, b), s(b, q), s(q, a); return ((u <= 0) & (v <= 0) & (w <= 0)) | ((u >= 0) & (v >= 0) & (w >= 0))
    def seg(x, z, a, b, r): return cap(x, x * 0, z, (a[0], 0, a[1]), (b[0], 0, b[1]), r, r)
    def art(x, y, z):
        on = lambda k, col, m: mix(k, col, np.asarray(m, float)); e = lambda d: ss(-d, -.0009, .0009); wob = .006 * noise(x, z * 0, z * 0, 14)
        k = mix(paint(len(x), 0xF2C77E), 0x5E93A8, ss(z, .02, .36)); k = on(k, 0xFBE9BE, e(np.hypot(x + .13, z - .165) - .052))   # an evening sky and its sun
        far = np.interp(x, [-.28, -.20, -.12, -.03, .06, .13, .20, .28], [.05, .115, .070, .150, .215, .130, .165, .08]) + wob; k = on(k, 0x587E97, e(z - far)); k = on(k, 0xF6EEDC, e(z - far) * ss(z - far + .040 + .022 * np.sin(x * 95) + .3 * wob, -.001, .001))   # the peaks, snow on their heads
        hill = .055 - .55 * (x + .02) * (x < .30) * .45 + .012 * np.sin(x * 11) + wob * .5; k = on(k, 0xF7F1E3, e(z - hill)); k = on(k, 0xD5E1E4, e(z - hill + .10 + .30 * np.sin(x * 7 + 1) * .12)); k = on(k, 0xF7F1E3, e(z - hill + .185 + .02 * np.sin(x * 9)))   # the slope in broad flat shades
        for px, pz, s in ((-.262, .02, 1.0), (-.222, -.025, 1.25), (-.268, -.075, 1.5), (.245, -.105, 1.35), (.268, -.17, 1.7), (.205, -.075, .9)):
            for i, (w, h) in enumerate(((.030, .0), (.024, .020), (.016, .038))): m = tri(x, z, (px - w * s, pz + h * s), (px + w * s, pz + h * s), (px, pz + (h + .034) * s)); k = on(k, 0x274B42, m); k = on(k, 0xF4EDDC, m & (z > pz + (h + .020) * s) & (x < px + .002))
        cab = lambda q: .175 - .36 * (q + .28) * .28 + .10; k = on(k, 0x2E3B45, e(np.abs(z - (.205 - .16 * x)) - .0012))   # the lift: its cable, a chair with two on it
        cx = .150; cz = .205 - .16 * cx; k = on(k, 0x2E3B45, e(seg(x, z, (cx, cz), (cx, cz - .045), .0018))); k = on(k, 0xB23A32, e(np.maximum(np.abs(x - cx) - .027, np.abs(z - cz + .058) - .012) - .001)); [k := on(k, q, e(np.hypot(x - cx - o, z - cz + .038) - .0085)) for o, q in ((-.012, 0xE2A63A), (.012, 0x3E7F86))]
        t = np.clip((x + .20) / .24, 0, 1); trail = -.215 + .135 * t + .020 * np.sin(t * 7.5); [k := on(k, 0xA9C0C8, e(np.abs(z - trail - o) - .0016) * (x > -.21) * (x < .02)) for o in (-.006, .006)]   # the tracks behind a skier leaning into a turn
        S = lambda a, b, r: e(seg(x, z, a, b, r)); k = on(k, 0x27405F, S((-.005, -.100), (.125, -.142), .0042)); k = on(k, 0x27405F, S((.010, -.112), (.140, -.156), .0042)); k = on(k, 0x33445C, S((.058, -.112), (.078, -.078), .0125)); k = on(k, 0x33445C, S((.078, -.078), (.050, -.050), .0140))
        k = on(k, 0xC23B30, S((.050, -.050), (.078, .004), .0200)); k = on(k, 0xC23B30, S((.074, -.004), (.112, -.022), .0088)); k = on(k, 0x2A2B2D, S((.114, -.018), (.085, -.128), .0018)); k = on(k, 0x2A2B2D, S((.060, -.006), (.012, -.030), .0016)); k = on(k, 0xF0C6A6, e(np.hypot(x - .094, z - .034) - .0165)); k = on(k, 0xE2A63A, e(np.maximum(np.hypot(x - .092, z - .040) - .0190, .034 - z))); k = on(k, 0xF4EDDC, e(np.hypot(x - .086, z - .061) - .0070)); k = on(k, 0xE2A63A, S((.076, .016), (.030, .030), .0050))
        k = on(k, 0x27405F, z < -.250); k = on(k, 0xE2A63A, e(np.abs(z + .250) - .0022)); k = on(k, 0xF4EDDC, e(f1(x, z + .306))); k = on(k, 0xF0C35A, e(f2(x, z + .369)))
        rim = np.maximum(np.abs(x) - W + .018, np.abs(z) - H + .014); return mix(on(k, 0xF4EDDC, e(-rim)), 0xE6D6B2, .16 * ss(noise(x, x * 0, z, 5), 0, 1))
    c.box((0, -.012, -H), (2 * W, .012, 2 * H), art, .001, .0005)
    for g in (-1, 1): c.box((g * (W + .012), -.018, -H - .034), (.044, .036, 2 * H + .068), oak_[1], .007, .001); c.box((0, -.0185, g * (H + .012) - .022), (2 * W + .06, .034, .044), oak_[0], .007, .001)

@SLOPE.part('SlopeLamp', 5.4, 3000, .0016)
def _(c):   # beside the run, for skiing after dark: an old pole, an iron arm out over the snow at -Y, an enamel shade
    post(c, 0, 0, -.9, 4.55, .095); wire = iron(); g = shade(0x3F6156, 0x2E4940, 6, .4)
    c.line([(0, -.06, 3.62), (0, -.40, 3.98), (0, -.74, 4.30)], .020, wire); c.line([(0, -.05, 4.34), (0, -.55, 4.42), (0, -.92, 4.36), (0, -1.02, 4.22)], .026, wire)
    for z in (3.62, 4.34): c.torus((0, 0, z), .100, .018, wire)
    def enamel(x, y, z): r = np.hypot(x, y + 1.02); return mix(g(x, y, z), 0xF1E6CF, ss(4.12 + .078 - (r - .115) * 1.19 - z, .008, .014))   # cream inside, so the light is not green
    c.lathe([(0, 0), (.27, -.13), (.295, -.13), (.115, .085), (0, .115)], enamel, (0, -1.02, 4.12), .010); c.ball((0, -1.02, 4.25), (.15, .15, .055), SNOW)
    c.box((.10, 0, 1.45), (.07, .17, .26), g, .018); c.line([(.10, 0, 1.70), (.105, 0, 2.9), (.03, -.10, 4.30)], .010, 0x26282B)   # its switch box and the wire up
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.04), (.56, .50, .24)) - .03 * noise(x, y, z * 0, 4), snowy, (-.7, .7, -.65, .65, -.2, .3), .05)
SLOPE.bulbs('SlopeGlass', [(0, -1.02, 4.02, .085, WARM, 0)]); SLOPE.extra['SlopeGlass'] = lambda: lamps(SLOPE.lamps['SlopeGlass'])
@SLOPE.part('Trophy', .42, 3600, .0011)
def _(c):   # the hill's old cup, two-handled, on a walnut foot with a brass plate; stands on z 0
    sil = shade(0xD3D2CC, 0x9A9B9C, 26, .5); wood_ = grain(0x6E4630, 0x442A1C, 0, 90, .7); f = word('PINE HOLLOW', .0092, FNT)
    c.box((0, 0, 0), (.150, .150, .022), wood_, .006, .001); c.box((0, 0, .020), (.122, .122, .052), wood_, .008, .001)
    c.box((0, -.0615, .032), (.100, .004, .028), lambda x, y, z: mix(paint(len(x), 0xC79A48), 0x3A2A18, ss(-f(x, z - .046), -.0006, .0006)), .0015, .0004)
    c.lathe([(0, 0), (.044, 0), (.046, .008), (.020, .020), (.0125, .040), (.0200, .052), (.0125, .064), (.0180, .072), (.0300, .083), (.0420, .096), (.0520, .111), (.0595, .128), (.0650, .147), (.0695, .168), (.0735, .188), (.0790, .206), (.0740, .209), (.0670, .178), (.0540, .128), (0, .100)], sil, (0, 0, .071), .0015)
    c.torus((0, 0, .235), .0715, .0040, 0xC79A48)
    for g in (-1, 1): c.line([(g * .066, 0, .250), (g * .104, 0, .262), (g * .118, 0, .228), (g * .098, 0, .188), (g * .052, 0, .180)], .0068, sil)

VIEWS = {'chair': ((-2.2, -3.4, -.9), (0, 0, -1.4)), 'tower': ((-6, -9, 3.0), (0, 0, 3.6)), 'lamp': ((-3.6, -6.4, 2.9), (0, -.4, 2.3)), 'cup': ((-.28, -.62, .30), (0, 0, .14))}
if __name__ == '__main__' and '--live' not in sys.argv:   # `-- lift` or `-- lodge` for one of them
    w = [a for a in A if a in ('lift', 'lodge', 'yard', 'frost', 'slope')]
    for n, k, f in (('lift', K, 'clay_ski'), ('lodge', LODGE, 'clay_ski_lodge'), ('yard', YARD, 'clay_ski_yard'), ('frost', FROST, 'clay_ski_frost'), ('slope', SLOPE, 'clay_ski_slope')):
        if not w or n in w: k.build(f, 1024 if n == 'frost' else 4096, VIEWS)
