"""
The town's ten houses, the mill and the boathouse in clay, outside: fat clapboards, shingles under snow, shutters, window boxes, porches, and at each door
something of whoever lives there (data/town_homes.gd). The glass, the front room and the door's hinge are town_map.py's bld(),
on the same measurements (town_houses.py repeats what its dice gave each house); clay_shop.py explains how a building is built.
    blender -b --factory-startup --python blender/build_houses.py -- house01 [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from town_houses import HOUSES
from clay_front import *

KEY = next(a for a in sys.argv if a in HOUSES); h = HOUSES[KEY]; HOME, MILL, BOAT = KEY.startswith('house'), KEY == 'mill', KEY == 'boathouse'
SEED, DX = sum(map(ord, KEY)), getattr(h, 'dx', 0)
FL, OV, SH, DW, DH, TRIM = .35, .35, getattr(h, 'sh', 2.8), 1.05, 2.15, 0xEFE3C8
W2, D, TOP, PA = h.w / 2, h.d, FL + h.st * SH, math.radians(h.pitch)
SIDE = h.roof == 'side'; U, V, YAW = (W2, D / 2, 0) if SIDE else (D / 2, W2, 90)      # half length along the ridge, half span across it
RISE = V * math.tan(PA); EAVE = TOP - OV * math.tan(PA)
def dark(c, t): return (*(np.array(rgb(c)) * t),)
def tone(c, t): r = [(c >> s) & 255 for s in (16, 8, 0)]; return sum(int(max(0, min(255, v * t))) << s for v, s in zip(r, (16, 8, 0)))
cream = wood(TRIM, tone(TRIM, .86), 7, .35)

# the windows, as bld() lays them: (axis, along, wall side, sill height, width, height, shutters, window box)
WIN = []; wx = min(2.4, W2 - 1.15); fw = 1.5 if h.w >= 7.5 else 1.3
for k in range(h.st):
    zb = FL + k * SH + .85
    if k == 0 and not HOME: pass   # the mill's door and wheel, the boathouse's big doors
    elif k == 0: WIN += [('x', g * wx, 0, zb, fw, 1.3, bool(h.shut), True) for g in (-1, 1)]
    else: WIN += [('x', float(x), 0, zb, .9, 1.3, bool(h.shut), False) for x in np.linspace(-W2 + 1.2, W2 - 1.2, max(2, int(round((h.w - 1.2) / 2.3))))]
    ys = (D - 1.3,) if h.st == 1 and HOME else np.linspace(1.4, D - 1.4, max(1, int((D - 1.5) / 2.6)))
    WIN += [('y', float(y), g, zb, .9, 1.3, False, False) for g in (-1, 1) for y in ys]
if SIDE: WIN += [('y', D / 2, g, TOP + .15, .7, .8, False, False) for g in h.gables]
else: WIN += [('x', 0, 0, TOP + .25, .8, .9, False, False)]
WALL = Walls(W2, D, [(a - w / 2, a + w / 2, z, z + t) for ax, a, g, z, w, t, *_ in WIN if ax == 'x'] + [(DX - DW / 2, DX + DW / 2, FL - .3, FL + DH)] * (not BOAT), [(g, a - w / 2, a + w / 2, z, z + t) for ax, a, g, z, w, t, *_ in WIN if ax == 'y'])
def top(x, y):   # the walls' top: level under the eaves, up to the ridge in the gables
    v = np.abs(y - D / 2) if SIDE else np.abs(x); return TOP + np.maximum(V - v, 0) * math.tan(PA) + .02

OUT_ = Shop(KEY.capitalize()); piece, glows = OUT_.piece, OUT_.glows
# ---------------------------------------------------------------- the body
STONE = FL + SH if MILL else FL   # how high the fieldstone goes: the mill's whole ground floor
@piece('siding', 7, 9500, (0, 0, 0, 0), vox=.0027, hide=WALL.hidden())
def _(c): WALL.boards(c, h.side, tone(h.side, .82), tone(h.side, 1.16), STONE, top, TOP + RISE)
@piece('footing', 6, 11000 if MILL else 3600, (0, 0, 0, 0), vox=.0028, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, STONE, z0=-.4)
@piece('trim', 6.5, 2600, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.03)
def _(c):
    for g in (-1, 1):
        for y in (.05, D - .05): c.box((g * (W2 - .05), y, STONE - .03), (.24, .24, TOP - STONE + .02), cream, .035)
        if SIDE: c.box((0, D / 2 + g * D / 2, TOP - .20), (h.w + .06, .15, .18), cream, .03)
        else: c.box((g * W2, D / 2, TOP - .20), (.15, D + .06, .18), cream, .03)
        if MILL: continue
        c.box((g * W2, D / 2, FL - .05), (.17, D + .1, .10), cream, .03); c.box((g * (W2 / 2 + DW / 4 + .1), 0, FL - .05), (W2 - DW / 2 - .15, .17, .10), cream, .03)
    if not MILL: c.box((0, D, FL - .05), (h.w + .1, .17, .10), cream, .03)
    if h.st == 2: [c.box((0, y, FL + SH - .06), (h.w + .04, .14, .13), cream, .03) for y in (0, D)]; [c.box((g * W2, D / 2, FL + SH - .06), (.14, D + .04, .13), cream, .03) for g in (-1, 1)]

# ---------------------------------------------------------------- the roof: one slope, turned round for the other
L = (V + OV) / math.cos(PA)
def shingles(c, X, L, bare, snow=.075, th=.07):
    """A slope lying flat: x across, y up it, the eave at -L/2. Fat wooden shingles, and snow from `bare` metres up."""
    def cell(x, y): r = np.floor((y + L / 2) / .30); u = x / .34 + .5 * (r % 2) + .13 * np.sin(r * 5); return u, r, hash2(np.floor(u), r + 5)
    def d(x, y, z):
        u, r, q = cell(x, y); t = (y + L / 2) / .30 - r; lift = .045 * (1 - t) - .022 * (1 - ss(np.abs(u % 1 - .5), .5, .42)) + .012 * q
        return smax(soft([np.abs(x) - X, np.abs(y) - L / 2, np.abs(z) - th], .02), z - .035 - lift, .008)
    c.P(d, of(lambda x, y, z: (lambda q: mix(pick((h.roofc, tone(h.roofc, 1.22), tone(h.roofc, .84)), q[2]), tone(h.roofc, 1.4), .25 * ss(noise(x, y, z, 6), 0, 1)))(cell(x, y)), 'wood', 0), (-X - .02, X + .02, -L / 2 - .02, L / 2 + .02, -th - .03, .12), .006)
    c.P(lambda x, y, z: smax(np.abs(z - .06 - snow) - snow - .03 * noise(x, y, z * 0, 1.8), np.maximum(np.abs(x) - X + .04, np.maximum(y - L / 2 - .04, -y - L / 2 + bare + .16 * np.sin(x * 1.7 + 1) + .08 * np.sin(x * 4.3))), .09), snowy, (-X, X, -L / 2, L / 2 + .05, .0, .16 + 2 * snow), .025)
both = lambda: ((0, D / 2, 0, YAW), (0, D / 2, 0, YAW + 180))
@piece('roof', 8, 3700, *both(), vox=.0028, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (np.abs(x) < U - .1) & (y > -V + .1))
def _(c):
    with c.at((0, -(V + OV) / 2, (EAVE + TOP + RISE) / 2 + .10), ax=h.pitch): shingles(c, U + OV, L, .55)
    c.rod((-U - OV + .10, 0, TOP + RISE + .24), (U + OV - .10, 0, TOP + RISE + .24), .13, snowy, k=.12)
@piece('eaves', 7, 2300, *both(), vox=.0028)
def _(c):   # the gutter board, its icicles, and the boards up one gable
    c.box((0, -V - OV + .05, EAVE - .10), (2 * (U + OV) - .06, .07, .20), cream, .025)
    icicles(c, -U - OV + .16, U + OV - .1, -V - OV + .03, EAVE - .08, .37, .08, .30, .036, SEED)
    for g in (-1, 1):
        with c.at((U + OV - .05, g * (V + OV) / 2, (EAVE + TOP + RISE) / 2 - .02), ax=-g * h.pitch): c.box((0, 0, -.12), (.08, L + .02, .24), cream, .03); c.box((.015, 0, .07), (.12, L + .04, .06), cream, .025)
    with c.at((U + OV - .02, 0, TOP + RISE - .52), az=90): c.lathe([(0, .44), (.05, .44), (.07, .30), (.045, .22), (.06, .12), (0, .0)], cream, (0, 0, 0), .01)
    for g in (-1, 1): c.rod((U + .03, g * (V - .25), TOP - .32), (U + OV - .06, g * (V - .02), TOP - .04), .05, cream)
def chimney(c):
    t = h.chim[3] - h.chim[2]; B = (0x9E4E38, 0x7E3A2A, 0xB0604A, 0x8A4432) if SEED % 3 and not MILL else STONES
    bricks(c, (0, 0, 0), (.58, .54, t - .12), B, 0xB8AE9C); bricks(c, (0, 0, t - .14), (.70, .66, .17), B, 0xB8AE9C); snowcap(c, -.33, .33, -.31, .31, t + .02, .10, .045, .014, 9)
    c.lathe([(0, t), (.10, t), (.085, t + .26), (.11, t + .29), (.11, t + .33), (.075, t + .33), (.07, t + .22), (0, t + .22)], 0xB4663E, (0, 0, 0), .008)

if h.chim: piece('chimney', 3.2, 2000, (h.chim[0], h.chim[1], h.chim[2] - .1, 0))(chimney)

# ---------------------------------------------------------------- windows
def at_win(w): ax, a, g, z = w[:4]; return (a, 0, z, 0) if ax == 'x' else (g * W2, a, z, 90 * g)
def shutter(c, x, t):
    s = wood(h.shut, tone(h.shut, .78), 9, .5); c.box((x, -.085, -.02), (.34, .075, t + .04), s, .02)
    for z0, z1 in ((.06, t * .52), (t * .60, t - .08)): [c.box((x, -.125, z), (.22, .030, .048), s, .012) for z in np.arange(z0, z1, .082)]
    c.ball((x, -.13, t * .56), (.022, .015, .022), IRON)
def window(name, group, tris):
    ax, a, g, z, w, t, shut, box = group[0]
    @piece(name, 2.6 if w > 1 else 2.2, tris, *[at_win(q) for q in group])
    def _(c):
        casing(c, w, t, cream); sash(c, w, t, 3 if w > 1.4 else 2, y=-.03, t=.07, col=TRIM); c.box((0, -.035, t * .58), (w - .06, .055, .055), TRIM, .02)
        if shut: [shutter(c, q * (w / 2 + .29), t) for q in (-1, 1)]
        if box:
            b = grain(0x7A5236, 0x54351F, 0, 40, .5); c.box((0, -.21, -.36), (w + .14, .24, .23), b, .025); c.box((0, -.21, -.15), (w + .20, .28, .035), b, .014); [c.rod((q * w * .36, -.02, -.44), (q * w * .36, -.24, -.35), .018, IRON) for q in (-1, 1)]
            rng = np.random.default_rng(SEED)
            for i, x in enumerate(np.linspace(-w / 2 + .05, w / 2 - .05, 9)): sprigs(c, (x, -.21, -.09 + .02 * (i % 2)), .062, 26, i + 3, long=(.03, .07)); c.ball((x + .05, -.31, -.06 + rng.uniform(-.03, .03)), .021, BERRY)
            for x in np.linspace(-w / 2 + .15, w / 2 - .15, 4): c.ball((x, -.20, -.015), (.12, .08, .035), snowy, .02)
sig = {}
for q in WIN: sig.setdefault((q[4], q[6], q[7]), []).append(q)
for i, ((w, s, b), q) in enumerate(sig.items()): window('win%d' % i, q, 4200 if b else 1700 if s else 850)

# ---------------------------------------------------------------- the door
if BOAT: piece, glows = (lambda *a, **k: lambda f: f), (lambda *a, **k: lambda f: f)   # it has its own big doors: none of these
@piece('door', 2.4, 3400 if h.wreath else 1800, (DX - DW / 2, .05 if HOME else -.01, FL, 0))
def _(c):   # hangs on bld()'s HomeDoor hinge (town_home.gd)
    s = wood(h.door, tone(h.door, .8), 8, .45); m = DW / 2; c.box((m, 0, .005), (DW - .04, .07, 2.12), s, .02)
    for x in (m - .22, m + .22):
        for z, t in ((.33, .42), (.93, .30)):
            with c.at((x, -.012, z + .02)): moulding(c, .27, t, s, .05)
    for g in (-1, 1): c.box((m + g * .22, -.045, 1.38), (.06, .06, .54), s, .018); c.box((m, -.045, 1.38 if g < 0 else 1.88), (.48, .06, .06), s, .018)
    c.box((m, -.052, 1.40), (.028, .04, .50), s, .01); c.ball((DW - .14, -.075, 1.0), .042, BRASS)
    c.box((DW - .14, -.04, .90), (.075, .02, .20), BRASS, .01); c.ball((DW - .14, .07, 1.0), .038, BRASS); c.box((m, -.04, .05), (DW - .16, .02, .15), BRASS, .008)
    if h.wreath:
        with c.at((m, -.075, 1.62)): leaf_wreath(c, .17, SEED)
@piece('doorcase', 3.4, 1900, (DX, 0, FL, 0))
def _(c):
    for g in (-1, 1): c.box((g * (DW / 2 + .09), -.04, -.02), (.17, .13, DH + .04), cream, .03); c.box((g * (DW / 2 + .09), -.055, -.02), (.21, .16, .22), cream, .03); c.box((g * (DW / 2 + .09), -.055, DH - .10), (.21, .16, .09), cream, .025)
    c.box((0, -.05, DH), (DW + .42, .16, .17), cream, .03); c.box((0, -.09, DH + .16), (DW + .56, .25, .06), cream, .022)
    if not h.porch: c.slab([(-.70, DH + .22), (.70, DH + .22), (0, DH + .50)], .15, cream, (0, -.05, 0), .025); c.ball((0, -.13, DH + .31), (.06, .025, .06), tone(h.door, 1)); c.P(lambda x, y, z: np.maximum(np.abs(z - (DH + .52 - .40 * np.abs(x))) - .035 - .01 * noise(x, y, z, 9), np.maximum(np.abs(x) - .70, np.abs(y + .07) - .12)), snowy, (-.74, .74, -.2, .06, DH + .18, DH + .6), .03)
LX = DW / 2 + .32
@piece('lantern', 1.6, 900, (DX + LX, 0, FL + 1.80, 0))
def _(c): lantern(c)
@glows('PorchFlame', 0xFFC878, 3.0, 1.6, 120, (DX + LX, 0, FL + 1.80, 0))
def _(c): lantern_flame(c)
if not h.porch:
    @piece('steps', 3, 1100, (DX, 0, 0, 0))
    def _(c): steps(c, DW, FL); doormat(c, -.215, FL - .01, .78, 0xA57C48, h.door)
else:
    PW, PD = min(h.w - .6, 4.4), 1.9; deck = grain(0x86603E, 0x5C3E26, 1, 34, .5)
    @piece('porch', 5, 7600, (0, 0, 0, 0), vox=.0027)
    def _(c):
        for x in np.arange(-PW / 2 + .09, PW / 2, .183): c.box((x, -PD / 2 - .02, FL - .07), (.170, PD + .06, .07), deck, .014)
        c.box((0, -PD + .03, .02), (PW - .04, .07, FL - .08), cream, .02); [c.box((g * (PW / 2 - .03), -PD / 2, .02), (.07, PD - .1, FL - .08), cream, .02) for g in (-1, 1)]
        for k in range(2): c.box((0, -PD - .18 - k * .30, -.15), (1.5, .34, FL - .11 - k * .13 + .15), stony(STONES[0], STONES[1], 9, .6), .04, .01, .006)
        doormat(c, -.24, FL - .002, .8, 0xA57C48, h.door)
        for x in (-PW / 2 + .12, -.78, .78, PW / 2 - .12):
            c.lathe([(0, 0), (.085, 0), (.085, .16), (.055, .20), (.07, .5), (.05, 1.0), (.045, 1.9), (.075, 1.96), (.075, 2.02), (.05, 2.05), (.085, 2.12), (.085, 2.30), (0, 2.30)], cream, (x, -PD + .12, FL), .01)
        for a, b in ((-PW / 2 + .12, -.78), (.78, PW / 2 - .12)):
            m = (a + b) / 2; [c.box((m, -PD + .12, FL + z), (b - a, .09, .06), cream, .02) for z in (.14, .80)]; [c.rod((x, -PD + .12, FL + .17), (x, -PD + .12, FL + .82), .027, cream) for x in np.arange(a + .16, b - .08, .165)]
            for g in (-1, 1):
                with c.at((a if g < 0 else b, -PD + .12, FL + 2.10)): c.line([(-g * .05, 0, -.18), (-g * .10, 0, -.06), (-g * .24, 0, .04)], .03, cream)
        for g in (-1, 1):
            [c.box((g * (PW / 2 - .12), -PD / 2 - .02, FL + z), (.09, PD - .3, .06), cream, .02) for z in (.14, .80)]; [c.rod((g * (PW / 2 - .12), y, FL + .17), (g * (PW / 2 - .12), y, FL + .82), .027, cream) for y in np.arange(-PD + .32, -.1, .175)]
        c.box((0, -PD + .12, FL + 2.28), (PW + .1, .16, .16), cream, .03)
    @piece('porchroof', 5, 2600, (0, 0, 0, 0), vox=.0027)
    def _(c):
        a = math.degrees(.24); q = PD + .42
        with c.at((0, -PD / 2 - .08, FL + 2.64), ax=a): shingles(c, PW / 2 + .2, q, .30, .06, .05)
        ze = FL + 2.64 - math.sin(.24) * q / 2; icicles(c, -PW / 2 - .1, PW / 2 + .15, -PD / 2 - .08 - math.cos(.24) * q / 2 + .04, ze - .02, .33, .06, .20, .032, 9)
        c.box((0, -.05, FL + 2.88), (PW + .3, .10, .10), cream, .025)

# ---------------------------------------------------------------- the yard
piece, glows = OUT_.piece, OUT_.glows
@piece('drift', 2, 260, *drifts_at(W2, D))
def _(c): drift(c)
if h.shrubs:
    y = -.72 - (1.9 if h.porch else 0)
    @piece('shrub', 2, 2300, *[(g * (W2 - .5), y, 0, 40 * g) for g in (-1, 1)], block=True)
    def _(c): boxbush(c)
def put(tris, x, y, yaw=0, S=2.4): return piece('own', S, tris, (x, y, 0, yaw), block=True)
PY = -.62 if KEY in ('house03', 'house08') else -.46; PX = PW / 2 + (.85 if h.w > 7 else .62) if h.porch and KEY != 'house14' else W2 - 1.35 if h.shrubs and not h.porch else W2 - .75   # by the wall, under the right-hand window
oak = grain(0x9A6C42, 0x6A4526, 0, 40, .5)
def sack(c, x, y, r=.15, t=.40):   # a slumped cloth sack tied at the neck
    w = lambda X, Y, Z: mix(paint(len(X), 0xE4D8BC), 0xC4B38E, .5 * ss(noise(X, Y, Z, 11), -.1, .8))
    c.P(lambda X, Y, Z: rbox(X, Y, Z, (x, y, t / 2), (r * (1 - .18 * 1), r * .72, t / 2), .075) - .014 * noise(X, Y, Z, 8), w, (x - r - .05, x + r + .05, y - r - .05, y + r + .05, -.02, t + .06), .02)
    c.lathe([(0, 0), (.045, 0), (.045, .03), (.085, .10), (.06, .105), (0, .07)], w, (x, y, t - .01), .008); c.torus((x, y, t + .02), .048, .013, 0x8A5A32); c.box((x, y - r * .72 - .012, t * .36), (r * .9, .014, .11), 0x8E3B35, .006)
def bucket(c, at, col, r=.13, t=.24): c.lathe([(0, 0), (r * .8, 0), (r, t), (r * .9, t), (r * .72, .03), (0, .03)], col, at, .006); x, y, z = at; c.line([(x - r, y, z + t), (x, y - .03, z + t + .13), (x + r, y, z + t)], .009, IRON, n=8)
def own_house01(c):   # Bram, the snowplough driver: a road cone, his wide shovel and a tub of grit
    c.box((-.34, 0, 0), (.34, .34, .035), 0xC8551E, .012); c.lathe([(0, .03), (.13, .03), (.035, .52), (0, .53)], lambda x, y, z: mix(paint(len(x), 0xE8692A), 0xF4EFE4, ((z > .20) & (z < .32)).astype(float)), (-.34, 0, 0), .010)
    c.lathe([(0, 0), (.20, 0), (.22, .40), (.24, .40), (.24, .45), (0, .47)], 0xE0A62C, (.12, .06, 0), .012); c.ball((.12, .06, .46), (.20, .20, .05), snowy, .02)
    with c.at((.50, .16, .02), ax=-12): c.rod((0, 0, .36), (0, 0, 1.10), .018, oak); c.box((0, 0, 1.09), (.15, .035, .035), IRON, .01); c.box((0, -.02, .0), (.46, .035, .36), 0x3E6FA8, .02)
def own_house02(c):   # Walt the grocer and Pip: a sled against the wall, a crate of apples
    for k in range(4): c.box((-.28, .02, .06 + k * .105), (.52, .40, .085), oak, .012)
    [c.box((-.28 + g * .24, g2 * .18 + .02, .02), (.045, .045, .46), oak, .008) for g in (-1, 1) for g2 in (-1, 1)]; rng = np.random.default_rng(4)
    for i in range(16): c.ball((-.28 + rng.uniform(-.19, .19), .02 + rng.uniform(-.13, .13), .47 + rng.uniform(0, .05)), .058, (0xB8352A, 0xC94A32, 0x9AA83E)[i % 3])
    with c.at((.42, .18, .0), ax=-13):
        for x in (-.12, 0, .12): c.box((x, 0, .16), (.10, .028, .86), 0xB83A2E if x else 0xE9DEC4, .012)
        [c.line([(g * .19, .05, .02), (g * .19, .05, .9), (g * .19, .0, 1.06), (g * .17, -.09, 1.10)], .016, IRON) for g in (-1, 1)]; [c.box((0, .03, z), (.42, .035, .06), oak, .01) for z in (.30, .85)]
def own_house03(c):   # Agnes, the postmistress: her own blue letter box, two parcels waiting
    c.rod((.28, 0, -.1), (.28, 0, .78), .045, oak); c.box((.28, 0, .74), (.24, .44, .04), oak, .01)
    c.P(lambda x, y, z: np.maximum(np.where(z > .90, np.hypot(x - .28, z - .90) - .115, np.maximum(np.abs(x - .28) - .115, .78 - z)), np.abs(y) - .21), 0x34598C, (.14, .42, -.23, .23, .76, 1.04), .012)
    c.box((.28, -.215, .80), (.17, .015, .17), 0x2A4870, .01); c.ball((.28, -.235, .94), .015, BRASS); c.box((.41, -.02, .92), (.014, .03, .17), 0xC23A2E, .005); c.box((.41, .03, 1.05), (.014, .12, .06), 0xC23A2E, .005); snowcap(c, .17, .39, -.21, .21, 1.0, .07, .03, .01, 9)
    for x, y, z, a, b, t, q in ((-.32, 0, 0, .44, .34, .26, 0xB98A58), (-.36, .02, .26, .30, .24, .17, 0xC89C68)): c.box((x, y, z), (a, b, t), q, .015); c.box((x, y, z - .002), (.035, b + .012, t + .008), 0xE8E0CC, .006); c.box((x, y, z - .002), (a + .012, .035, t + .008), 0xE8E0CC, .006)
def own_house04(c):   # Gus from the hardware store: a birdhouse on a post, a saw horse with a plank on it
    c.rod((.42, -.25, -.1), (.42, -.25, 1.05), .04, oak); c.box((.42, -.25, 1.04), (.24, .24, .27), 0x4F7F8C, .015); c.ball((.42, -.372, 1.19), (.042, .02, .042), 0x2A2320); c.rod((.42, -.36, 1.11), (.42, -.44, 1.11), .011, oak)
    for g in (-1, 1):
        with c.at((.42 + g * .085, -.25, 1.37), ay=g * 42): c.box((0, 0, -.015), (.25, .32, .035), 0xB4472F, .01); c.box((0, 0, .02), (.22, .29, .035), snowy, .015)
    for x in (-.52, -.02): [c.rod((x + g2 * .02, g * .22, .0), (x, g * .03, .52), .026, oak) for g in (-1, 1) for g2 in (-1, 1)]
    c.box((-.27, 0, .50), (.72, .085, .08), oak, .014); c.box((-.22, 0, .585), (.95, .17, .035), 0xC99A62, .01); c.box((-.45, 0, .62), (.24, .02, .11), 0xB8BCC0, .006); c.box((-.30, 0, .62), (.11, .035, .11), oak, .018)
def own_house06(c):   # Rosie, the baker: a gingerbread man to greet you, a sack of flour and a loaf basket
    B = 0xA8662E; c.box((-.25, .06, 0), (.50, .10, .04), oak, .01)
    c.ball((-.25, .06, .74), (.155, .045, .155), B, .02); c.rod((-.25, .06, .30), (-.25, .06, .58), .115, B, k=.03); [c.rod((-.25, .06, .50), (-.25 + g * .26, .06, .56), .062, B, k=.03) for g in (-1, 1)]; [c.rod((-.25, .06, .32), (-.25 + g * .13, .06, .08), .070, B, k=.03) for g in (-1, 1)]
    for g in (-1, 1): c.ball((-.25 + g * .055, .005, .78), .017, 0x2A2320); c.torus((-.25 + g * .24, .055, .555), .058, .012, 0xF6F0E4, axis=0)
    c.line([(-.25 + .075 * math.sin(a), .004, .735 - .06 * math.cos(a)) for a in np.linspace(-1.1, 1.1, 9)], .011, 0xF6F0E4, n=1); [c.ball((-.25, -.055, z), .020, 0xC23A2E) for z in (.40, .50)]
    sack(c, .30, .06, .17, .42)
def own_house08(c):   # Otto, the old miller: a worn millstone against the wall, two flour sacks
    s = stony(STONES[2], STONES[0], 14, .6)
    with c.at((-.12, .10, .43), ax=-12):
        c.P(lambda x, y, z: smax(np.maximum(np.hypot(x, z) - .42 + .012 * noise(x, y, z, 9), np.abs(y) - .07), .075 - np.hypot(x, z), .02) + .010 * (1 - ss(np.abs((np.arctan2(z, x) * 8 / math.pi) % 1 - .5), .04, .12)) * (y < -.05), s, (-.46, .46, -.10, .10, -.46, .46), .01)
        c.torus((0, 0, 0), .42, .022, IRON, axis=1)
    sack(c, .46, .0, .15, .38); sack(c, .77, .10, .14, .35)
def own_house09(c):   # Ray and Dell Hollis: spare tyres, a red toolbox, an oil can
    for k in range(3): c.torus((-.18 + .02 * (k % 2), .02, .085 + k * .165), .205, .082, 0x2E2C2C); c.torus((-.18 + .02 * (k % 2), .02, .085 + k * .165), .285, .018, 0x3C3A3A)
    c.torus((-.18, .02, .54), .20, .05, snowy, k=.04); c.box((.40, .0, 0), (.44, .22, .20), 0xB8322A, .02); c.box((.40, 0, .195), (.46, .24, .06), 0x9A2822, .02); c.line([(.28, 0, .25), (.30, 0, .33), (.50, 0, .33), (.52, 0, .25)], .014, IRON); c.box((.40, -.115, .17), (.06, .02, .06), BRASS, .008)
    c.lathe([(0, .25), (.055, .25), (.055, .36), (.012, .42), (.012, .50), (0, .51)], 0x3E6FA8, (.62, .16, -.25), .005)
def own_house12(c):   # Hazel the knitter and June from the coffee house: a basket of yarn, a coffee sack with a little fir
    c.lathe([(0, 0), (.20, 0), (.25, .22), (.27, .22), (.27, .26), (.22, .26), (.18, .04), (0, .04)], lambda x, y, z: mix(paint(len(x), 0xB98A52), 0x84592E, .7 * ss(np.sin(z * 190) * np.sin(np.arctan2(y, x + .26) * 22), 0, .6)), (-.26, 0, 0), .008)
    for i, (x, y, z, r, q) in enumerate(((-.36, -.05, .27, .10, 0xC2453A), (-.17, -.07, .27, .10, 0x4F7FA8), (-.26, .10, .28, .10, 0xE0A83E), (-.26, 0, .37, .095, 0x6E9A62))):
        c.ball((x, y, z), r, lambda X, Y, Z, q=q, i=i: mix(paint(len(X), q), 0xF2EAD8, .35 * ss(np.sin((X * (1 + i % 2) + Y * 1.4 - Z) * 150), .2, .9)))
    [c.rod((-.24 + g * .02, 0, .40), (-.24 + g * .20, -.05, .64), .010, 0xD8B47A) for g in (-1, 1)]
    c.ball((.36, .02, .15), (.19, .17, .18), 0xB8935E, .03); c.torus((.36, .02, .29), .13, .035, 0xA57F4C); c.text('JUNE', (.36, -.155, .15), .07, 0x5A3822, .012)
    for z, r in ((.38, .19), (.50, .15), (.61, .10), (.69, .055)): c.lathe([(0, -.06), (r, -.06), (r * .5, .06), (0, .12)], GREEN, (.36, .02, z), .012); c.ball((.36, .02, z + .055), (r * .62, r * .62, .03), snowy, .02)
def own_house14(c):   # Mara, the retired teacher, and Dot: a little library on a post for whoever walks by
    c.rod((0, 0, -.1), (0, 0, .82), .05, oak); c.box((0, 0, .80), (.50, .36, .04), oak, .012); g_ = wood(0x5E8A7A, 0x456A5C)
    c.box((0, .14, .84), (.46, .03, .40), g_, .01); [c.box((g * .22, 0, .84), (.03, .30, .40), g_, .01) for g in (-1, 1)]; c.box((0, 0, 1.02), (.42, .28, .02), g_, .006); rng = np.random.default_rng(2)
    for z in (.84, 1.04):
        x = -.19
        while x < .17: t = rng.uniform(.024, .045); c.box((x + t / 2, -.02, z), (t - .003, .17, rng.uniform(.12, .165)), (0xB8433A, 0x3E6FA8, 0xD8A63A, 0x6E4A7C, 0xE6DAC0, 0x4F7F5A)[rng.integers(6)], .005); x += t
    for g in (-1, 1):
        with c.at((g * .145, 0, 1.33), ay=g * 34): c.box((0, 0, -.02), (.37, .44, .04), 0xB4472F, .012); c.box((0, 0, .02), (.33, .40, .045), snowy, .02)
    c.slab([(-.23, 1.23), (.23, 1.23), (0, 1.39)], .03, g_, (0, -.14, 0), .008)
def own_house15(c):   # Elias, the ice fisher, and Theo: rods and an auger on the wall, a bucket and two fish
    for x, a in ((.46, 2), (.60, -2)):
        with c.at((x, .16, .02), ax=-8, ay=a): c.rod((0, 0, 0), (0, 0, .30), .020, 0xC49A62); c.rod((0, 0, .28), (0, 0, 1.30), .011, oak, .007); c.torus((0, -.045, .24), .035, .014, IRON, axis=0)
    with c.at((-.18, .10, .02), ax=-9):
        c.rod((0, 0, .02), (0, 0, .60), .016, IRON); c.line([(.085 * math.cos(t), .085 * math.sin(t), .03 + .032 * t) for t in np.linspace(0, 11, 40)], .020, 0x4F7FA0, n=1); c.line([(0, 0, .60), (.13, -.02, .60), (.13, -.02, .72)], .016, IRON); c.ball((.13, -.02, .74), .032, oak)
    bucket(c, (.22, -.06, 0), 0xA8B0B4, .16, .28)
    for g in (-1, 1): c.ball((.22 + g * .05, -.06, .30), (.035, .05, .12), 0x7F98A2, .01); c.slab([(-.05, 0), (.05, 0), (.0, -.06)], .015, 0x6A828C, (.22 + g * .05, -.06, .44), .006)
if HOME: f = globals()['own_' + KEY]; put(4200, -PX if KEY in ('house02', 'house08', 'house14') else PX, PY - (2.0 if KEY == 'house14' else 0), S=2.4)(f)

if MILL:
    WX, WY, WZ, WR = 1.6, -1.1, .85, 2.0; wet = grain(0x6B4630, 0x432B1C, 0, 30, .5)
    @piece('wheel', 4.4, 7600, (0, 0, 0, 0), vox=.0027)
    def _(c):   # two rims, eight spokes a side, sixteen buckets, ice on it
        for y in (-.70, -1.50):
            c.torus((WX, y, WZ), WR, .075, wet, axis=1); c.torus((WX, y, WZ), WR - .32, .05, wet, axis=1)
            for k in range(8): a = k * tau / 8 + .2; c.rod((WX, y, WZ), (WX + WR * math.cos(a), y, WZ + WR * math.sin(a)), .052, wet)
        c.rod((WX, .05, WZ), (WX, -1.66, WZ), .13, IRON); c.rod((WX, -1.62, WZ), (WX, -1.74, WZ), .20, wood(0x5A5450, 0x3E3A38))
        for k in range(16):
            a = k * tau / 16
            with c.at((WX + (WR - .15) * math.cos(a), WY, WZ + (WR - .15) * math.sin(a)), ay=-math.degrees(a)): c.box((0, 0, -.03), (.42, .92, .065), wet, .02); c.box((-.16, 0, .0), (.06, .92, .20), wet, .02)
        rng = np.random.default_rng(4)
        for k in range(16):
            a = math.pi + .15 + k * .19; x, z = WX + WR * math.cos(a), WZ + WR * math.sin(a)
            if z > .2: c.rod((x, WY + rng.uniform(-.35, .35), z), (x, WY + rng.uniform(-.1, .1), z - rng.uniform(.2, .5)), .05, ICE, .012, k=.04)
        c.P(lambda x, y, z: smax(np.abs(np.hypot(x - WX, z - WZ) - WR - .10) - .05 - .02 * noise(x, y, z, 4), np.maximum(np.abs(y - WY) - .44, WZ + 1.72 - z), .06), snowy, (WX - 1.3, WX + 1.3, WY - .5, WY + .5, WZ + 1.6, WZ + WR + .25), .03)
    @piece('hoist', 2.6, 1900, (0, 0, 0, 0))
    def _(c):   # new: the beam over the loft window, its pulley, a sack on the rope
        z = TOP + 1.55; c.box((0, -.42, z), (.16, .95, .18), wood(0x6E4A30, 0x4A301E), .03); c.torus((0, -.74, z - .14), .11, .035, IRON, axis=0); snowcap(c, -.08, .08, -.86, .0, z + .18, .06, .03, .01, 9)
    @piece('sacks', 2.6, 2600, (-3.05, -.50, 0, 0), block=True)
    def _(c): sack(c, -.17, .05, .19, .50); sack(c, .22, .0, .18, .46); c.ball((-.17, .05, .60), (.10, .09, .03), snowy, .02)
if BOAT:
    @piece('bigdoors', 3.4, 4600, (0, 0, FL, 0))
    def _(c):
        s = grain(h.door, tone(h.door, .72), 2, 26, .5)
        for g in (-1, 1):
            for k in range(5): c.box((g * (.165 + k * .285), -.06, .02), (.272, .08, 2.58), s, .02)
            for z in (.10, 1.28, 2.44): c.box((g * .74, -.115, z), (1.40, .06, .13), cream, .02)
            for z0, z1 in ((.20, 1.30), (1.40, 2.46)): c.line([(g * .10, -.115, z0 if z0 < 1 else z1), (g * 1.38, -.115, z1 if z0 < 1 else z0)], .058, cream, n=1)
            for z in (.16, 2.50): c.box((g * 1.30, -.16, z - .03), (.34, .03, .07), IRON, .012)
            c.line([(g * .10, -.15, 1.05), (g * .10, -.20, 1.10), (g * .10, -.20, 1.24), (g * .10, -.15, 1.29)], .018, IRON); c.box((g * 1.56, -.04, -.02), (.18, .14, 2.72), cream, .03)
        c.box((0, -.05, 2.66), (3.44, .17, .19), cream, .03); c.box((0, -.09, 2.85), (3.56, .26, .06), cream, .022); snowcap(c, -1.72, 1.72, -.2, .02, 2.90, .08, .04, .015, 5)
    @piece('dock', 4, 1900, (0, 0, 0, 0))
    def _(c):
        q = grain(0x8A6A4E, 0x5F4632, 0, 26, .5)
        for k in range(9): c.box((.02 * math.sin(k * 7), -.3 - k * .32, FL - .09), (3.0, .29, .085), q, .02)
        for g in (-1, 1): c.box((g * 1.2, -1.55, FL - .22), (.12, 2.7, .14), q, .02); [(c.rod((g * 1.42, y, -.9), (g * 1.42, y, FL + .34), .085, q), c.ball((g * 1.42, y, FL + .36), (.11, .11, .05), snowy, .02)) for y in (-.7, -2.75)]
        rope(c, [(1.42, -.7, FL + .22), (1.44, -1.7, FL + .02), (1.42, -2.75, FL + .22)], .022)
    @piece('canoe', 3.4, 3200, (W2 + .34, 4.55, FL + .92, 90))
    def _(c):   # on two brackets along the right wall, keel out
        half = lambda x: .30 * np.sqrt(np.maximum(1 - (x / 1.46) ** 2, 0)); rise = lambda x: .16 * (np.abs(x) / 1.46) ** 4
        c.P(lambda x, y, z: np.maximum(np.abs(np.sqrt((y / 1.0) ** 2 + ((z - rise(x)) / 1.15) ** 2) - half(x)) - .022, z - rise(x) - .02), lambda x, y, z: mix(paint(len(x), 0x3E6B4A), 0xE6DAC0, ((z - rise(x)) > -.055).astype(float)), (-1.5, 1.5, -.33, .33, -.38, .2), .01)
        for x in (-.7, 0, .7): c.box((x, 0, -.06), (.14, .50, .03), oak, .01)
        for x in (-.8, .8): c.box((x, .06, -.40), (.07, .60, .06), oak, .015); c.line([(x, .32, -.68), (x, -.18, -.38)], .026, oak, n=1)
        c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - 1.05, np.sqrt(y ** 2 + (z + .05) ** 2) - half(x) + .02), np.abs(z + .02) - .04 - .02 * noise(x, y, z * 0, 5), .03), snowy, (-1.1, 1.1, -.3, .3, -.1, .06), .02)
    @piece('ring', 2, 900, (W2 + .10, 2.62, FL + 1.55, 90))
    def _(c):
        c.torus((0, 0, 0), .29, .085, lambda x, y, z: mix(paint(len(x), 0xD04A3A), 0xF4EFE4, (np.abs((np.arctan2(z, x) / (math.pi / 2) + .5) % 1 - .5) < .17).astype(float)), axis=1); c.torus((0, 0, 0), .39, .013, 0xC9A66A, axis=1); c.rod((0, .06, .36), (0, -.04, .40), .015, IRON)
    @piece('buoys', 2.2, 2300, (-2.45, 0, FL + 1.85, 0))
    def _(c):   # new: three painted floats and a coil of rope by the doors
        c.box((0, -.05, 0), (.86, .06, .09), oak, .015)
        for x, l, a, b in ((-.30, .30, 0xE0A62C, 0x2E4A6E), (0, .46, 0xC23A2E, 0xF0E8D8), (.30, .24, 0x4F8F8A, 0xF0E8D8)):
            c.rod((x, -.12, .03), (x, -.12, -l), .009, 0xC9A66A); c.ball((x, -.13, -l - .15), (.085, .085, .16), lambda X, Y, Z, l=l, a=a, b=b: mix(paint(len(X), a), b, (np.abs(Z + l + .15) < .05).astype(float)), .01); c.rod((x, -.08, .04), (x, -.15, .04), .014, IRON)
    @piece('oars', 2.8, 1300, (2.42, -.10, FL - .30, 0))
    def _(c):   # new: two oars leaning in the corner
        for x, a in ((-.13, 4), (.13, -4)):
            with c.at((x, -.02, .02), ax=-4, ay=a): c.rod((0, 0, .5), (0, 0, 2.05), .024, oak); c.box((0, 0, .02), (.15, .030, .56), 0xE6DAC0, .015); c.box((0, 0, .10), (.154, .034, .10), 0xC23A2E, .015)
    @piece('lantern', 1.6, 900, (1.90, 0, FL + 2.25, 0))
    def _(c): lantern(c)
    @glows('PorchFlame', 0xFFC878, 3.0, 1.6, 120, (1.90, 0, FL + 2.25, 0))
    def _(c): lantern_flame(c)

VIEWS = {'front': ((0, -9.5, 3.2), (0, 0, 2.4 if h.st == 1 else 3.6)), 'left': ((-9, -7, 4), (0, 2.5, 2.6)), 'right': ((9, -7, 5), (0, 2.5, 2.8)), 'back': ((7, D + 9, 5), (0, D / 2, 3)), 'door': ((1.2, -3.4, 1.8), (.2, 0, 1.5)), 'own': ((PX * (-1 if KEY in ('house02', 'house08', 'house14') else 1), -3.0 - (2 if KEY == 'house14' else 0), 1.5), (PX * (-1 if KEY in ('house02', 'house08', 'house14') else 1), -.4, .6)), 'side': ((9, 3, 2.6), (0, 4, 1.8)), 'win': ((-wx, -2.4, 1.7), (-wx, 0, 1.6))}
if __name__ == '__main__': OUT_.build('clay_' + KEY, views=VIEWS, movers={'door': 'HomeLeafClay'} if HOME else {}, size=2048)
