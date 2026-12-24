"""
What fills the town's yards and empty corners, in clay (Christian, 2026-12-22: "add in stuff to fill in the empty spaces outside"): fences, letter boxes,
snowmen, a playground, a fir lot, woodpiles, a fire ring and more. town_map.py's YARDS says where each stands and checks that it is clear of the
roads, walks, water, buildings and trees; run build_town.py after changing it, then this. Each has its own hull (Block_...) to bump into.
    blender -b --factory-startup --python blender/build_yards.py -- [--out dir] [--preview prefix --only a,b --views row0] [--row: preview them all in rows]
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

AT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/data/town_layout.json'), encoding='utf8'))['props']   # 'Yard_<name>' -> [[x, y, z, yaw in degrees]]
SHOP = Shop('Yards'); ROW, N = '--row' in sys.argv, [0]; WHERE = {}
WHITE, WHITE2, WOOD, WOOD2, RED, RED2, BLUE, YEL, TEAL = 0xEFE8DA, 0xD3C8B2, 0x8A5C3A, 0x5E3C24, 0xB4352C, 0x842520, 0x3E6FA8, 0xE0A83E, 0x2F6F73
cream, oak, pale, iron = wood(WHITE, WHITE2, 7, .4), lambda ax=0: grain(WOOD, WOOD2, ax, 34, .5), lambda ax=0: grain(0xB4875A, 0x80582F, ax, 34, .5), wood(0x34373A, 0x1E2022, 9, .5)
red, coal = wood(RED, RED2, 8, .4), 0x2A2624
def thing(name, S, tris, vox=.0028, block=True):
    def reg(f):
        P = AT.get('Yard_' + name, []); i = N[0]; N[0] += 1
        if ROW: P = [((i % 5) * 4.4, (i // 5) * 6.0, 0, 0)]
        if P: WHERE[name] = P; SHOP.piece(name, S, tris, *[tuple(p) for p in P], vox=vox, block=block, hide=lambda x, y, z, n: (n[:, 2] < -.8) & (z < .02))(f)
        return f
    return reg
def on(c, x, y, z, r, rz=.05): c.ball((x, y, z), (r, r * .8, rz), snowy, .03)      # a pat of snow
def foot(c, w, d): c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.03), (w, d, .11)) - .02 * noise(x, y, z * 0, 5), snowy, (-w - .05, w + .05, -d - .05, d + .05, -.06, .13), .03)   # snow heaped at its foot

# ---------------------------------------------------------------- snow people and a fort
def snowman(c, s, hat, scarf, arms=True):
    for z, r in ((.30, .36), (.82, .27), (1.22, .19)): c.P(lambda x, y, Z, z=z, r=r: ell(x, y, Z, (0, 0, z * s), (r * s, r * s, r * .93 * s)) - .012 * noise(x, y, Z, 9), snowy, (-r * s - .03, r * s + .03, -r * s - .03, r * s + .03, (z - r) * s - .03, (z + r) * s + .03), .03)
    for x in (-.065, .065): c.ball((x * s, -.178 * s, 1.27 * s), .023 * s, coal)
    c.rod((0, -.17 * s, 1.215 * s), (.02 * s, -.40 * s, 1.20 * s), .036 * s, 0xE0762C, .010 * s); [c.ball((.085 * s * math.sin(a), -(.182 - .02 * abs(a)) * s, (1.155 - .045 * math.cos(a)) * s), .012 * s, coal) for a in (-1.1, -.55, 0, .55, 1.1)]
    for z in (.72, .84, .95): c.ball((0, -.262 * s + (z - .82) ** 2 * .9, z * s), .022 * s, coal)
    c.torus((0, 0, 1.045 * s), .165 * s, .046 * s, scarf, k=.02); c.box((.10 * s, -.235 * s, .72 * s), (.095 * s, .045 * s, .33 * s), scarf, .018)
    if arms: [c.line([(g * .24 * s, 0, .90 * s), (g * .46 * s, -.03, 1.04 * s), (g * .60 * s, -.02, 1.20 * s)], .017 * s, oak(2)) for g in (-1, 1)]; [c.rod((g * .50 * s, -.03, 1.08 * s), (g * .66 * s, -.05, 1.08 * s), .011 * s, oak(2)) for g in (-1, 1)]
    hat(c, 1.36 * s, s)
def tophat(c, z, s): c.cyl((0, 0, z), .20 * s, .026 * s, coal, .01); c.cyl((0, 0, z), .125 * s, .23 * s, coal, .02); c.torus((0, 0, z + .045 * s), .127 * s, .017 * s, RED)
def beanie(c, z, s): c.ball((0, 0, z - .02), (.175 * s, .175 * s, .15 * s), stripes(BLUE, WHITE, .09, 2)); c.torus((0, 0, z - .015), .165 * s, .032 * s, 0x2F5688); c.ball((0, 0, z + .145 * s), .052 * s, WHITE, .01)
def bucket_hat(c, z, s): c.lathe([(0, .0), (.165 * s, 0), (.12 * s, .22 * s), (0, .22 * s)], wood(0xA8B0B4, 0x7E878E, 9, .5), (.01, 0, z - .02), .01)
@thing('snowman', 1.9, 3000)
def _(c): foot(c, .52, .46); snowman(c, 1.0, tophat, stripes(RED, WHITE, .10, 2))
@thing('snowkids', 2.2, 4200)
def _(c):
    foot(c, .85, .45)
    with c.at((-.38, 0, 0), az=-10): snowman(c, .86, beanie, YEL)
    with c.at((.40, .02, 0), az=14): snowman(c, .62, bucket_hat, 0x4F7F5A, False)
@thing('fort', 3.2, 3600)
def _(c):   # a curved wall of snow blocks, a flag, snowballs ready
    f = lambda x, y, z: (np.arctan2(x, -y), np.hypot(x, y)); b = lambda x, y, z: (lambda q, r: (np.minimum((.5 - np.abs((q * 4.0 + .5 * (r % 2)) % 1 - .5)) * .36, .13 - np.abs((z / .26) - r - .5) * .26), r))(f(x, y, z)[0], np.floor(z / .26))
    c.P(lambda x, y, z: smax(np.maximum(np.abs(f(x, y, z)[1] - 1.42) - .17 - .035 * ss(b(x, y, z)[0], 0, .04), np.abs(f(x, y, z)[0]) - 1.15), z - .78 - .13 * np.sign(np.sin(f(x, y, z)[0] * 9)) , .04), lambda x, y, z: mix(snowy(x, y, z), 0xB4C6DC, .6 * (1 - ss(b(x, y, z)[0], .0, .035))), (-1.65, 1.65, -1.65, .1, -.05, .98), .02)
    c.rod((-.95, -1.08, .6), (-.95, -1.08, 1.75), .022, pale(2)); c.slab([(0, 0), (.46, -.10), (0, -.27)], .025, red, (-.94, -1.08, 1.72), .008)
    for i, (x, y, z) in enumerate(((0, 0, 0), (.17, .02, 0), (-.16, .03, 0), (.08, -.14, 0), (-.09, -.13, 0), (.01, -.05, .13))): c.ball((x + .2, y - .75, z + .07), .088, snowy, .02)

# ---------------------------------------------------------------- fences, letter boxes, walls
def pickets(c, n, z0=-.04):   # n white pickets on two rails, snow on the tips
    L = n * .225
    for z in (.26, .62): c.box((0, .03, z), (L + .015, .045, .085), cream, .014)
    for i in range(n): x = (i - (n - 1) / 2) * .225; h = .88 if i % 2 else .94; c.box((x, -.01, z0), (.115, .038, h), cream, .014); c.slab([(x - .0575, h + z0 - .01), (x + .0575, h + z0 - .01), (x, h + z0 + .09)], .038, cream, (0, -.01, 0), .012); c.ball((x, -.01, h + z0 + .075), (.042, .034, .024), snowy, .01)
    snowcap(c, -L / 2, L / 2, .015, .06, .70, .045, .02, .006, 6)
for n_, name_, S_, tris_ in ((9, 'picket', 2.4, 950), (3, 'picket3', 1.4, 330), (1, 'picket1', 1.4, 130)):   # town_map.py HOUSE_YARDS makes each side up from these
    @thing(name_, S_, tris_)
    def _(c, n=n_): pickets(c, n)
@thing('fencepost', 1.4, 180)
def _(c): c.box((0, .01, -.1), (.115, .115, 1.12), cream, .014); c.box((0, .01, 1.0), (.155, .155, .035), cream, .012); c.ball((0, .01, 1.045), (.070, .070, .040), snowy, .02)
@thing('gate', 1.4, 520)
def _(c):   # one leaf, standing open
    pickets(c, 4, .06); c.rod((-.41, .045, .30), (.41, .045, .66), .022, cream)
    for z in (.30, .66): c.box((-.36, -.034, z), (.20, .012, .035), iron, .004)
@thing('rail', 2.8, 1300)
def _(c):   # split rails between two posts
    for x in (-1.15, 1.15): c.rod((x, 0, -.1), (x, 0, 1.0), .075, oak(2)); on(c, x, 0, 1.0, .085)
    for z, a in ((.34, .02), (.62, -.02), (.88, .015)): c.rod((-1.28, .0, z - a), (1.28, .0, z + a), .048, pale(0))
    snowcap(c, -1.05, 1.05, -.035, .035, .915, .055, .025, .008, 5)
for i, q in enumerate((RED, BLUE, YEL)):
    @thing('mailbox%d' % i, 1.6, 1300, vox=.003)
    def _(c, q=q):   # on a post, its flag up, snow on its back
        c.rod((0, .05, -.1), (0, .05, 1.0), .05, oak(2)); c.box((0, 0, .96), (.21, .42, .04), oak(1), .01); c.rod((0, .07, .66), (0, -.12, .95), .025, oak(2))
        c.P(lambda x, y, z: np.maximum(np.where(z > 1.12, np.hypot(x, z - 1.12) - .115, np.maximum(np.abs(x) - .115, 1.0 - z)), np.abs(y) - .22), wood(q, mixhex(q, .75), 9, .4), (-.13, .13, -.24, .24, .98, 1.25), .014)
        c.box((0, -.224, 1.015), (.17, .014, .17), mixhex(q, .8), .01); c.ball((0, -.24, 1.17), .017, BRASS); c.box((.125, -.03, 1.12), (.016, .035, .19), RED if q != RED else WHITE, .006); c.box((.125, .02, 1.26), (.016, .13, .07), RED if q != RED else WHITE, .006); snowcap(c, -.09, .09, -.21, .21, 1.225, .07, .03, .01, 8); foot(c, .22, .22)
@thing('drystone', 3, 2200)
def _(c):   # a low field wall
    b = lambda x, z: (lambda r: (lambda u: (np.minimum((.5 - np.abs(u % 1 - .5)) * .40, .085 - np.abs(z / .17 - r - .5) * .17), hash2(np.floor(u), r + 3)))(x / .40 + .37 * r + .1 * np.sin(r * 5)))(np.floor(z / .17))
    c.P(lambda x, y, z: soft([np.abs(x) - 1.22, np.abs(y) - .19 - (.02 + .035 * b(x, z)[1]) * ss(b(x, z)[0], .0, .04) + .03 + .05 * z, np.abs(z - .27) - .33], .03), lambda x, y, z: mix(pick(STONES, b(x, z)[1]), 0x5E5A56, .8 * (1 - ss(b(x, z)[0], .003, .022))), (-1.3, 1.3, -.28, .28, -.08, .62), .008); snowcap(c, -1.16, 1.16, -.13, .13, .58, .11, .05, .02, 4)

# ---------------------------------------------------------------- a playground
@thing('swings', 3.8, 2600)
def _(c):
    for g in (-1, 1): [c.rod((g * 1.55, y, -.05), (g * 1.35, 0, 2.15), .055, red) for y in (-.72, .72)]; c.rod((g * 1.50, -.42, .85), (g * 1.50, .42, .85), .035, red)
    c.rod((-1.45, 0, 2.17), (1.45, 0, 2.17), .06, wood(YEL, 0xB97F22, 9, .4)); snowcap(c, -1.3, 1.3, -.04, .04, 2.22, .06, .03, .008, 5)
    for x, sw in ((-.62, .0), (.62, .12)): c.box((x, sw, .47), (.50, .20, .045), oak(0), .016); [c.rod((x + g * .21, sw, .50), (x + g * .21, 0, 2.15), .013, iron) for g in (-1, 1)]; on(c, x - .06, sw, .52, .15, .03)
@thing('slide', 3.4, 2900)
def _(c):   # its chute runs to -Y
    c.box((0, .95, 1.36), (.62, .56, .06), oak(0), .015); [c.rod((g * .27, y, -.05), (g * .27, y, 1.95 if y > 1 else 1.38), .042, wood(BLUE, 0x2C5284, 9, .4)) for g in (-1, 1) for y in (.72, 1.18)]; [c.rod((g * .27, 1.18, 1.92), (g * .27, .66, 1.72), .034, wood(BLUE, 0x2C5284, 9, .4)) for g in (-1, 1)]
    [c.rod((-.27, 1.18 + (1.36 - z) * .28, z), (.27, 1.18 + (1.36 - z) * .28, z), .030, red) for z in (.25, .53, .81, 1.09)]; [c.rod((g * .27, 1.20, 1.36), (g * .27, 1.56, 0), .036, red) for g in (-1, 1)]
    h = lambda y: np.interp(y, (-1.35, -.95, .60, .75), (.24, .30, 1.36, 1.40)); c.P(lambda x, y, z: smax(np.minimum(np.abs(z - h(y)) * .82 - .022, np.maximum(np.abs(np.abs(x) - .27) - .026, np.abs(z - h(y) - .07) * .82 - .085)), np.maximum(np.abs(x) - .30, np.maximum(-1.35 - y, y - .74)), .02), wood(YEL, 0xC08A28, 8, .4), (-.33, .33, -1.4, .8, .15, 1.6), .012)
    c.P(lambda x, y, z: smax(np.abs(z - h(y) - .035) - .035 - .02 * noise(x, y, z * 0, 5), np.maximum(np.abs(x) - .22, np.maximum(-1.30 - y, y + .45)), .03), snowy, (-.25, .25, -1.35, -.4, .2, .9), .02); c.rod((0, -1.0, -.05), (0, -1.0, .27), .04, iron)
@thing('seesaw', 3, 1800)
def _(c):
    [c.rod((0, g * .30, -.03), (0, g * .10, .50), .045, wood(TEAL, 0x204F52, 9, .4)) for g in (-1, 1)]; c.rod((0, -.18, .50), (0, .18, .50), .05, wood(TEAL, 0x204F52, 9, .4))
    with c.at((0, 0, .55), ay=13):
        c.box((0, 0, 0), (2.7, .24, .05), red, .02); [c.line([(g * .92, -.10, .04), (g * .92, -.10, .26), (g * .92, .10, .26), (g * .92, .10, .04)], .018, iron) for g in (-1, 1)]; [c.box((g * 1.18, 0, .045), (.26, .25, .03), oak(1), .01) for g in (-1, 1)]; snowcap(c, -.6, .7, -.08, .08, .05, .05, .025, .01, 5)

# ---------------------------------------------------------------- firs for sale, a sleigh, firewood
@thing('fir', 2.0, 2400)
def _(c):   # a cut fir in a stand, strung with bulbs
    c.rod((0, 0, 0), (0, 0, .4), .05, oak(2)); [c.box((0, 0, .0), (.62, .09, .06) if k else (.09, .62, .06), oak(k), .012) for k in (0, 1)]
    for k, (z, r) in enumerate(((.34, .56), (.68, .46), (1.00, .36), (1.29, .26), (1.55, .16))):
        c.P(lambda x, y, Z, z=z, r=r, k=k: smax((np.hypot(x, y) - (r * np.clip(1 - (Z - z) / (r * 1.05), 0, 1)) * (1 + .13 * np.sin(np.arctan2(y, x) * 9 + k * 2))) * .6, z - Z, .04), wood((GREEN, GREEN3)[k % 2], GREEN2, 12, .6), (-r * 1.2, r * 1.2, -r * 1.2, r * 1.2, z - .02, z + r * 1.1), .02)
        [c.ball((r * .86 * math.cos(a), r * .86 * math.sin(a), z + .09), (.12 * r / .4, .10 * r / .4, .045), snowy, .02) for a in np.arange(3) * 2.1 + k]
        [c.ball((r * .97 * math.cos(a), r * .97 * math.sin(a), z + .045), .030, (RED, YEL, BLUE)[(i + k) % 3]) for i, a in enumerate(np.arange(5) * tau / 5 + k * .6 + .4)]
    c.ball((0, 0, 1.80), .05, 0xE8C050); [c.rod((0, 0, 1.80), (.10 * math.sin(a), 0, 1.80 + .10 * math.cos(a)), .022, 0xE8C050, .006) for a in np.arange(5) * tau / 5]
@thing('firsign', 2.4, 2600)
def _(c):
    [c.rod((g * .78, 0, -.1), (g * .78, 0, 2.0), .055, oak(2)) for g in (-1, 1)]; c.box((0, -.02, 1.15), (1.72, .07, .72), wood(0x2E5A3E, 0x20422C, 8, .4), .03); c.box((0, -.045, 1.20), (1.60, .05, .62), oak(0), .02); c.text('FRESH', (0, -.075, 1.64), .20, WHITE, .024); c.text('CUT FIRS', (0, -.075, 1.38), .20, WHITE, .024); snowcap(c, -.82, .82, -.05, .04, 1.87, .08, .035, .012, 5)
@thing('sleigh', 3.2, 4200)
def _(c):   # a red sleigh with parcels, its front to +X
    for g in (-1, 1): c.line([(-1.05, g * .36, .06), (.75, g * .36, .05), (1.12, g * .36, .16), (1.22, g * .36, .42), (1.05, g * .36, .52)], .032, iron); [c.rod((x, g * .36, .07), (x, g * .32, .36), .024, iron) for x in (-.7, 0, .55)]
    side = [(-1.0, .34), (.70, .34), (1.02, .62), (.92, .84), (.66, .66), (.05, .62), (-.45, .82), (-.98, 1.18), (-1.12, 1.10)]
    [c.slab(side, .07, red, (0, g * .36, 0), .02) for g in (-1, 1)]; c.box((-.08, 0, .33), (1.75, .70, .06), oak(0), .015); c.box((-.95, 0, .36), (.09, .70, .72), red, .03); c.box((-.62, 0, .40), (.52, .66, .20), wood(0x4F6B5A, 0x35493D, 9, .4), .05)
    [c.line([(x, g * .402, z + .03) for x, z in side[4:8]], .018, BRASS) for g in (-1, 1)]
    for x, y, w, d, h, q, r in ((.10, -.12, .36, .30, .30, BLUE, WHITE), (.42, .14, .30, .32, .24, YEL, RED), (.12, .20, .26, .24, .20, 0x4F7F5A, RED)): c.box((x, y, .39), (w, d, h), q, .015); c.box((x, y, .388), (.05, d + .012, h + .010), r, .006); c.box((x, y, .388), (w + .012, .05, h + .010), r, .006); [c.ball((x + g * .05, y, .39 + h + .02), (.055, .03, .028), r) for g in (-1, 1)]
    snowcap(c, -1.0, -.88, -.3, .3, 1.07, .06, .03, .01, 5)
@thing('woodpile', 2.8, 4200)
def _(c):   # split logs between posts under a little roof
    for x in (-1.05, 1.05): [c.rod((x, y, -.05), (x, y, 1.35 if y < 0 else 1.55), .05, oak(2)) for y in (-.28, .28)]
    bark = lambda X, Y, Z: mix(mix(paint(len(X), 0x7A583A), 0x54381F, .5 * ss(noise(X, Y, Z, 14), 0, 1)), 0xE2C090, (np.abs(Y) > .285).astype(float)); rng = np.random.default_rng(3)
    for k in range(6):
        for i in range(12 - k % 2): x = -.92 + i * .167 + .083 * (k % 2); r = .078 + rng.uniform(-.008, .006); c.rod((x, -.29 + rng.uniform(-.03, .01), .09 + k * .158), (x, .29, .09 + k * .158), r, bark, k=.008)
    with c.at((0, 0, 1.47), ax=19): c.box((0, 0, 0), (2.5, .95, .05), oak(0), .015); snowcap(c, -1.2, 1.2, -.42, .44, .045, .13, .06, .02, 3)
@thing('chopping', 1.8, 2100)
def _(c):   # the block, the axe in it, a few splits
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .27 - .015 * np.sin(np.arctan2(y, x) * 9), np.abs(z - .2) - .25, .02), lambda x, y, z: np.where((z > .43)[:, None], mix(paint(len(x), 0xDDB988), 0xA87C4C, .6 * ss(np.sin(np.hypot(x, y) * 90), .3, 1)), mix(paint(len(x), 0x7A583A), 0x54381F, .5 * ss(np.sin(np.arctan2(y, x) * 16), 0, 1))), (-.32, .32, -.32, .32, -.06, .47), .008)
    with c.at((.05, 0, .44), ay=-38): c.rod((0, 0, .02), (0, 0, .72), .020, pale(2)); c.box((-.06, 0, .0), (.20, .035, .14), wood(0xB8BEC4, 0x7E878E, 9, .5), .012)
    for x, y, a in ((.52, -.10, 20), (.48, .16, -35), (-.50, -.12, 70)):
        with c.at((x, y, .07), az=a): c.rod((-.19, 0, 0), (.19, 0, 0), .07, lambda X, Y, Z: mix(paint(len(X), 0xC79A66), 0x7A583A, ss(noise(X, Y, Z, 8), -.1, .5)))
    foot(c, .42, .40)

# ---------------------------------------------------------------- garden things
@thing('birdtable', 1.7, 2200)
def _(c):   # a feeder on a post, a cardinal and a chickadee at it
    c.rod((0, 0, -.1), (0, 0, 1.15), .045, oak(2)); [c.rod((g * .16, 0, 1.13), (0, 0, .92), .02, oak(2)) for g in (-1, 1)]; c.box((0, 0, 1.13), (.52, .42, .04), oak(0), .012); [c.box((0, g * .20, 1.15), (.52, .025, .06), oak(0), .008) for g in (-1, 1)]; [c.rod((x, y, 1.16), (x, y, 1.46), .018, oak(2)) for x in (-.2, .2) for y in (-.15, .15)]
    for g in (-1, 1):
        with c.at((g * .15, 0, 1.53), ay=g * 32): c.box((0, 0, -.02), (.40, .50, .035), wood(TEAL, 0x204F52, 9, .4), .012); c.box((-g * .0, 0, .015), (.34, .45, .05), snowy, .022)
    c.ball((0, 0, 1.175), (.18, .13, .022), 0xC9A46A, .01)
    for x, y, q, s in ((.13, -.12, RED, 1), (-.14, -.06, 0x8A8F94, .8)): c.ball((x, y, 1.245), (.05 * s, .07 * s, .055 * s), q); c.ball((x, y - .05 * s, 1.31), .038 * s, q); c.rod((x, y - .085 * s, 1.308), (x, y - .12 * s, 1.302), .012 * s, 0xE0912E, .003); c.rod((x, y + .05 * s, 1.24), (x, y + .15 * s, 1.215), .018 * s, q); c.ball((x, y - .072 * s, 1.31), .024 * s, coal)
@thing('well', 2.4, 3600)
def _(c):   # a wishing well
    b = lambda x, y, z: (lambda r: (lambda u: (np.minimum((.5 - np.abs(u % 1 - .5)) * .30, .08 - np.abs(z / .16 - r - .5) * .16), hash2(np.floor(u), r)))((np.arctan2(y, x) / tau) * 13 + .5 * (r % 2)))(np.floor(z / .16))
    c.P(lambda x, y, z: soft([np.abs(np.hypot(x, y) - .52) - .10 - .03 * ss(b(x, y, z)[0], 0, .03), np.abs(z - .33) - .36], .02), lambda x, y, z: mix(pick(STONES, b(x, y, z)[1]), 0x5E5A56, .8 * (1 - ss(b(x, y, z)[0], .003, .02))), (-.7, .7, -.7, .7, -.05, .71), .008); c.cyl((0, 0, .25), .45, .05, 0x3E5E74, .01)
    [c.rod((g * .60, 0, .3), (g * .60, 0, 1.75), .05, oak(2)) for g in (-1, 1)]; c.rod((-.72, 0, 1.38), (.72, 0, 1.38), .045, pale(0)); c.line([(.72, 0, 1.38), (.80, 0, 1.38), (.80, 0, 1.20), (.90, 0, 1.20)], .018, iron); c.rod((0, 0, 1.38), (0, 0, 1.02), .012, 0xC9A66A); c.torus((0, 0, 1.38), .055, .018, 0xC9A66A, axis=0); c.lathe([(0, .80), (.10, .80), (.13, 1.0), (.115, 1.0), (.09, .82), (0, .82)], oak(2), r=.008)
    for g in (-1, 1):
        with c.at((0, g * .30, 1.80), ax=-g * 38): c.box((0, 0, -.02), (1.62, .80, .045), red, .015); snowcap(c, -.76, .76, -.36, .36, .02, .09, .045, .015, 4)
    [on(c, .52 * math.cos(a), .52 * math.sin(a), .69, .17) for a in (.7, 2.3, 3.9, 5.2)]
@thing('scarecrow', 2.0, 3000)
def _(c):   # left out in the garden with a scarf on
    c.rod((0, .02, -.1), (0, .02, 1.5), .035, oak(2)); c.rod((-.62, .02, 1.12), (.62, .02, 1.12), .028, oak(0)); p = check(RED, 0x6E2620, .11, (0, 2))
    c.P(lambda x, y, z: soft([np.abs(x) - .20 - .05 * (1.15 - z), np.abs(y) - .10, np.abs(z - .88) - .30], .06), p, (-.33, .33, -.18, .18, .52, 1.24), .02); [c.rod((g * .18, 0, 1.12), (g * .54, 0, 1.10), .072, p, k=.02) for g in (-1, 1)]; [c.rod((g * .11, 0, .60), (g * .13, 0, .18), .085, wood(0x3E5A7A, 0x2C4058, 9, .4), k=.02) for g in (-1, 1)]
    st = 0xE0B85E; [c.rod((g * .56, 0, 1.10), (g * (.68 + .02 * k), -.05 + .05 * k, 1.04 + .05 * k), .014, st) for g in (-1, 1) for k in range(3)]; [c.rod((g * .13, 0, .18), (g * .13 + dx, -.03, .06), .014, st) for g in (-1, 1) for dx in (-.05, 0, .05)]
    c.ball((0, -.01, 1.40), (.145, .135, .155), wood(0xE4CFA0, 0xC4A870, 10, .4)); c.torus((0, 0, 1.24), .13, .040, stripes(TEAL, WHITE, .08), k=.02); [c.ball((x, -.137, 1.43), .017, coal) for x in (-.05, .05)]; c.line([(-.06, -.13, 1.355), (0, -.14, 1.34), (.06, -.13, 1.355)], .007, coal); c.cyl((0, 0, 1.51), .23, .022, st, .01); c.lathe([(0, 1.52), (.13, 1.52), (.09, 1.69), (0, 1.71)], st, r=.02); on(c, 0, 0, 1.71, .08, .03)
@thing('garden', 3.0, 3800)
def _(c):   # two raised beds asleep under snow, kale and leeks still up
    for x in (-.78, .78):
        [c.box((x, y, -.04), (1.28, .06, .34), oak(0), .015) for y in (-.50, .50)]; [c.box((x + g * .62, 0, -.04), (.06, 1.0, .34), oak(1), .015) for g in (-1, 1)]; c.P(lambda X, y, z, x=x: smax(np.maximum(np.abs(X - x) - .60, np.abs(y) - .48), z - .25 - .03 * noise(X, y, z * 0, 5), .03), snowy, (x - .63, x + .63, -.5, .5, .1, .32), .02)
    for x, y, k in ((-1.15, -.2, 0), (-.80, -.22, 1), (-.45, -.18, 2), (-1.0, .2, 3), (-.6, .22, 4)): [c.ball((x + .10 * math.cos(a), y + .10 * math.sin(a), .33 + .02 * (i % 3)), (.075, .055, .05), (GREEN3, 0x6E9A62, 0x5E7A8A)[(i + k) % 3], .012) for i, a in enumerate(np.arange(7) * tau / 7)]; c.ball((x, y, .37), .06, GREEN3, .01)
    for i in range(6): x = .35 + i * .17; c.rod((x, -.22, .24), (x, -.22, .40), .024, WHITE); [c.line([(x, -.22, .40), (x + g * .06, -.22, .52), (x + g * .13, -.22, .50)], .014, GREEN3) for g in (-1, 1)]
    for x in (.5, 1.0): c.P(lambda X, y, z, x=x: np.maximum(np.abs(np.hypot(np.hypot(X - x, y - .20), np.maximum(z - .40, 0)) - .15) - .010, .24 - z), 0xCFE2EE, (x - .18, x + .18, .02, .38, .22, .58), .003); c.ball((x, .20, .57), .025, 0x7E9AAA)
    c.rod((-.02, .35, .0), (.05, .42, 1.0), .018, pale(2)); c.box((.05, .42, .98), (.13, .03, .03), oak(0), .01); c.box((-.02, .35, -.02), (.17, .03, .20), iron, .012)
@thing('clothesline', 4.0, 3200)
def _(c):   # quilts frozen on the line
    for g in (-1, 1): c.rod((g * 1.75, 0, -.1), (g * 1.75, 0, 1.95), .055, cream); c.rod((g * 1.75, -.32, 1.85), (g * 1.75, .32, 1.85), .035, cream); on(c, g * 1.75, 0, 1.96, .07)
    c.line([(x, 0, 1.86 - .10 * math.cos(x / 1.75 * pi / 2)) for x in np.linspace(-1.75, 1.75, 11)], .010, 0x8A8478)
    for x, w, h, q in ((-.92, .92, .98, 'a'), (.10, .74, .80, 'b'), (.98, .70, 1.02, 'c')):
        col = {'a': check(RED, WHITE, .23, (0, 2)), 'b': lambda X, y, z: mix(paint(len(X), WHITE), BLUE, ((np.abs((X * 5) % 1 - .5) + np.abs((z * 5) % 1 - .5)) < .34).astype(float)), 'c': stripes(YEL, 0x4F7F5A, .25, 2)}[q]
        c.P(lambda X, y, z, x=x, w=w, h=h: smax(np.abs(y - .035 * np.sin((X - x) * 9) * ss(1.7 - z, 0, .5)) - .016, np.maximum(np.abs(X - x) - w / 2, np.maximum(1.80 - h - z, z - 1.80)), .012), col, (x - w / 2 - .01, x + w / 2 + .01, -.07, .07, 1.79 - h, 1.82), .004); [c.box((x + g * w * .38, -.012, 1.75), (.022, .035, .09), pale(2), .005) for g in (-1, 1)]
@thing('bushes', 2.4, 2600)
def _(c):   # three clipped evergreens in a row
    for x, y, r in ((-.68, .02, .36), (.02, -.04, .44), (.72, .03, .34)):
        with c.at((x, y, 0)): shrub(c, (0, 0, r * .85), r, int(9 + x * 5))
@thing('boulders', 2.4, 1500)
def _(c):
    for x, y, r, h in ((-.38, .05, .52, .46), (.40, -.10, .40, .32), (.12, .34, .30, .24)): c.P(lambda X, Y, Z, x=x, y=y, r=r, h=h: (ell(X, Y, Z, (x, y, h * .35), (r, r * .8, h)) - .06 * noise(X + x, Y, Z, 3.2) - .02 * noise(X, Y + x, Z, 8)) * .8, stony(STONES[2], STONES[1], 4, .7), (x - r - .1, x + r + .1, y - r - .1, y + r + .1, -.1, h * 1.5), .02); c.ball((x, y, h * 1.28), (r * .72, r * .55, .09), snowy, .05)

# ---------------------------------------------------------------- sitting out, and the town's own things
@thing('picnic', 2.8, 2300)
def _(c):
    for y in (-.28, -.09, .10, .29): c.box((0, y, .72), (1.8, .175, .05), oak(0), .016)
    for g in (-1, 1): [c.box((0, g * (.68 + k * .16), .42), (1.8, .145, .045), oak(0), .016) for k in (0, 1)]; [c.rod((x, g * .72, -.03), (x, g * .16, .72), .045, oak(2)) for x in (-.62, .62)]
    [c.box((x, 0, .37), (.07, 1.62, .06), oak(1), .015) for x in (-.62, .62)]; snowcap(c, -.80, .15, -.30, .30, .765, .09, .045, .02, 4); snowcap(c, -.2, .82, .62, .88, .46, .06, .03, .01, 5); snowcap(c, -.8, .5, -.88, -.62, .46, .06, .03, .01, 5)
@thing('firering', 3.4, 4200)
def _(c):   # logs to sit on round a stone ring, a kettle over it
    for k in range(10): a = k * tau / 10; c.ball((.48 * math.cos(a), .48 * math.sin(a), .08), (.17, .15, .13), stony(STONES[k % 4], 0x5E5A56, 6, .5), .02)
    c.cyl((0, 0, -.02), .42, .05, 0x3A3430, .01); [c.rod((.26 * math.cos(a), .26 * math.sin(a), .06), (-.10 * math.cos(a), -.10 * math.sin(a), .30), .055, wood(0x4A3828, 0x241C18, 9, .6)) for a in (.3, 1.6, 2.9, 4.3, 5.4)]
    [c.rod((.62 * math.cos(a), .62 * math.sin(a), 0), (.03 * math.cos(a), .03 * math.sin(a), 1.35), .026, oak(2)) for a in (.5, 2.6, 4.7)]; c.rod((0, 0, 1.32), (0, 0, .72), .008, iron); c.lathe([(0, .46), (.10, .46), (.12, .54), (.08, .64), (0, .66)], wood(BLUE, 0x2C5284, 9, .4), r=.01); c.line([(-.10, 0, .60), (0, 0, .73), (.10, 0, .60)], .009, iron); c.rod((.09, 0, .53), (.18, 0, .62), .018, BLUE)
    for a in (0, 2.1, 4.2):
        with c.at((1.22 * math.cos(a), 1.22 * math.sin(a), .19), az=math.degrees(a)): c.rod((0, -.55, 0), (0, .55, 0), .18, lambda X, Y, Z: mix(paint(len(X), 0x7A583A), 0x54381F, .6 * ss(noise(X * 2, Y * .4, Z * 2, 9), -.1, .8)), k=.01); snowcap(c, -.10, .10, -.42, .30, .155, .06, .03, .01, 5)
@thing('rowboat', 3.2, 2800)
def _(c):   # upside down on two trestles for the winter
    w = lambda x: .50 * np.sqrt(np.clip(1 - (np.abs(x) / 1.38) ** 2.4, 0, 1)); hh = lambda x, y: .52 + .36 * np.sqrt(np.clip(1 - (y / np.maximum(w(x), .02)) ** 2, 0, 1))
    c.P(lambda x, y, z: smax((z - hh(x, y)) * .6, np.maximum((np.abs(y) - w(x)) * .7, .52 - z), .03), lambda x, y, z: mix(wood(BLUE, 0x2C5284, 8, .4)(x, y, z), WHITE, (z < .60).astype(float)), (-1.42, 1.42, -.54, .54, .48, .92), .008); c.rod((-1.25, 0, .84), (1.25, 0, .84), .032, WHITE, k=.02)
    c.P(lambda x, y, z: smax(np.abs(z - hh(x, y) - .02) - .05 - .02 * noise(x, y, z * 0, 4), np.maximum(np.abs(x) - 1.0, np.abs(y) - .26), .05), snowy, (-1.05, 1.05, -.3, .3, .7, 1.02), .03)
    for x in (-.75, .75): c.box((x, 0, .44), (.09, 1.05, .09), oak(1), .015); [c.rod((x + dx, g * .40, -.05), (x, g * .36, .46), .032, oak(2)) for g in (-1, 1) for dx in (-.16, .16)]
    c.rod((-.9, -.62, .06), (.75, -.60, .05), .024, pale(0)); c.box((.98, -.60, .02), (.50, .15, .035), pale(0), .015)
@thing('cart', 2.8, 4200)
def _(c):   # a hay cart, bales on it
    c.box((0, 0, .58), (1.7, .92, .07), oak(0), .015); [c.box((0, g * .46, .62 + k * .15), (1.7, .04, .11), oak(0), .012) for g in (-1, 1) for k in (0, 1)]; [c.rod((g * .80, g2 * .46, .58), (g * .80, g2 * .46, .98), .03, oak(2)) for g in (-1, 1) for g2 in (-1, 1)]
    for g in (-1, 1): c.torus((-.15, g * .60, .42), .39, .045, red, axis=1); c.torus((-.15, g * .60, .42), .44, .018, iron, axis=1); c.ball((-.15, g * .60, .42), (.09, .08, .09), red); [c.rod((-.15, g * .60, .42), (-.15 + .38 * math.cos(a), g * .60, .42 + .38 * math.sin(a)), .024, red) for a in np.arange(8) * tau / 8]; c.rod((.80, g * .30, .60), (1.75, g * .24, .12), .030, oak(0))
    c.rod((-.15, -.6, .42), (-.15, .6, .42), .035, iron); hay = lambda x, y, z: mix(mix(paint(len(x), 0xDDB45E), 0xA87C34, .6 * ss(np.sin(z * 120 + 6 * np.sin(x * 14)), .1, .9)), 0xF0D48A, .5 * ss(noise(x, y, z, 20), .2, .8))
    for x, y, z, a in ((-.40, 0, .65, 0), (.36, 0, .65, 0), (-.02, .02, 1.02, 6)):
        with c.at((x, y, z), az=a): c.box((0, 0, 0), (.70, .72, .36), hay, .05, .01, .01); [c.box((g * .18, 0, -.004), (.022, .73, .37), RED, .008) for g in (-1, 1)]
    snowcap(c, -.30, .26, -.30, .32, 1.37, .09, .045, .02, 4)
@thing('notice', 2.2, 3200)
def _(c):   # the town's notice board under a little roof
    [c.rod((g * .72, 0, -.1), (g * .72, 0, 1.95), .055, oak(2)) for g in (-1, 1)]; c.box((0, .0, .85), (1.36, .05, .92), wood(0xB98A5A, 0x8E6238, 12, .5), .01); [c.box((0, -.02, z), (1.46, .09, .08), oak(0), .016) for z in (.80, 1.74)]
    for x, z, w, h, q, a in ((-.45, 1.35, .30, .32, WHITE, 4), (-.10, 1.38, .26, .30, 0xE8C8B8, -5), (.30, 1.30, .38, .42, 0xF2E6B8, 2), (-.42, .95, .26, .30, 0xCFE2EE, -3), (-.05, .93, .32, .34, WHITE, 5), (.42, .92, .22, .26, 0xD8E8C8, -4)):
        with c.at((x, -.035, z), ay=a): c.box((0, 0, 0), (w, .012, h), q, .004); c.ball((0, -.014, h - .03), .015, RED); [c.box((0, -.008, h * t), (w * .72, .006, .014), 0x6A645A, .002) for t in (.25, .42, .59)]
    for g in (-1, 1):
        with c.at((0, g * .17, 1.98), ax=-g * 32): c.box((0, 0, -.02), (1.75, .46, .045), wood(0x3F5A48, 0x2A4032, 8, .5), .015); snowcap(c, -.82, .82, -.19, .19, .02, .08, .04, .012, 4)
@thing('moose', 3.0, 4200, vox=.0026)
def _(c):   # the town's bronze moose on its stone, a wreath round its neck
    c.box((0, 0, -.1), (1.9, .95, .62), stony(0xB9B2A6, 0x958E82, 6, .5), .05, .01, .006); c.box((0, 0, .48), (2.0, 1.05, .10), stony(0xB9B2A6, 0x958E82, 6, .5), .035); c.box((0, -.49, .16), (.86, .03, .22), wood(BRASS, 0x8A6420, 14, .5), .012); c.text('OLD MAPLE', (0, -.508, .27), .105, 0x4A3418, .010); b = wood(0x7E5A38, 0x4A3826, 7, .6)
    c.ball((0, 0, 1.28), (.56, .24, .27), b, .04); c.ball((.36, 0, 1.42), (.30, .22, .28), b, .05); [c.rod((x, g * .13, 1.18), (x + dx, g * .14, .58), .070, b, .048, k=.03) for x, dx in ((-.38, -.02), (.38, .03)) for g in (-1, 1)]; [c.ball((x, g * .14, .60), (.075, .06, .045), b, .01) for x in (-.40, .41) for g in (-1, 1)]
    c.rod((.50, 0, 1.48), (.84, 0, 1.72), .145, b, .11, k=.04); c.ball((.98, 0, 1.70), (.24, .105, .115), b, .04); c.ball((1.17, 0, 1.635), (.12, .095, .10), b, .03); c.rod((.78, 0, 1.52), (.80, 0, 1.36), .045, b, .02, k=.02); c.ball((-.58, 0, 1.36), .055, b, .02)
    for g in (-1, 1): c.rod((.80, g * .10, 1.80), (.74, g * .20, 1.90), .042, b, .02); c.ball((1.0, g * .096, 1.745), .016, coal); c.line([(.86, g * .07, 1.80), (.84, g * .24, 1.92), (.78, g * .42, 1.98)], .035, b); c.P(lambda x, y, z, g=g: smax(np.hypot((x - .72) / .26, (y - g * .56) / .20) * .20 - .20, np.abs(z - 2.03 - .25 * (np.abs(y) - .5)) - .028, .02), b, (.42, 1.02, min(g * .34, g * .78), max(g * .34, g * .78), 1.90, 2.18), .02); [c.rod((.72 + dx, g * .62, 2.05), (.72 + dx * 1.7, g * .80, 2.22), .030, b, .014, k=.015) for dx in (-.16, 0, .16)]
    c.torus((.60, 0, 1.52), .22, .050, GREEN2, axis=0, k=.02); [c.ball((.64, .22 * math.cos(a), 1.52 + .22 * math.sin(a)), .028, RED) for a in np.arange(7) * tau / 7]; snowcap(c, -.42, .12, -.12, .12, 1.52, .07, .035, .01, 5); [on(c, x, y, .59, .16) for x, y in ((-.78, -.3), (.05, .32), (.82, -.25))]
@thing('bikes', 2.2, 3000)
def _(c):   # a rack with a red bicycle left in it
    [c.line([(x, -.0, -.03), (x, 0, .62), (x + .16, 0, .72), (x + .32, 0, .62), (x + .32, 0, -.03)], .026, wood(0x9AA4AA, 0x6E777D, 9, .5)) for x in (-.78, -.16, .46)]; c.rod((-.9, 0, .03), (.9, 0, .03), .024, iron)
    with c.at((.02, -.28, 0), ay=0, ax=-6):
        for x in (-.52, .52): c.torus((x, 0, .33), .30, .026, coal, axis=1); [c.rod((x, 0, .33), (x + .29 * math.cos(a), 0, .33 + .29 * math.sin(a)), .006, 0xB4BCC2) for a in np.arange(8) * tau / 8]
        for p, q in (((-.52, 0, .33), (-.16, 0, .72)), ((-.52, 0, .33), (-.06, 0, .30)), ((-.06, 0, .30), (-.19, 0, .80)), ((-.06, 0, .30), (.38, 0, .74)), ((-.16, 0, .70), (.38, 0, .76)), ((.52, 0, .33), (.36, 0, .92))): c.rod(p, q, .022, red)
        c.ball((-.20, 0, .84), (.13, .07, .035), oak(0)); c.line([(.22, -.26, .92), (.36, -.12, .96), (.36, .12, .96), (.22, .26, .92)], .018, iron); c.box((.56, 0, .74), (.24, .30, .20), wood(0xC39A5E, 0x8A6232, 40, .6), .02); on(c, .56, 0, .94, .12); on(c, -.20, 0, .87, .09, .025)
@thing('doghouse', 2.0, 2600)
def _(c):
    c.box((0, 0, 0), (.72, .86, .56), wood(RED, RED2, 8, .4), .02); c.slab([(-.36, .54), (.36, .54), (0, .92)], .84, wood(RED, RED2, 8, .4), r=.015); c.P(lambda x, y, z: np.maximum(np.where(z > .30, np.hypot(x, z - .30) - .19, np.maximum(np.abs(x) - .19, .04 - z)), np.abs(y + .44) - .025), 0x2A2018, (-.21, .21, -.48, -.40, .02, .51), .006); c.torus((0, -.445, .30), .20, .024, cream, axis=1); c.text('MOSS', (0, -.435, .62), .105, WHITE, .012)
    for g in (-1, 1):
        with c.at((g * .215, 0, .755), ay=g * 46.5): c.box((0, 0, -.015), (.62, 1.02, .045), wood(0x4A505A, 0x343A42, 8, .5), .012); snowcap(c, -.26, .27, -.46, .46, .025, .08, .04, .015, 4)
    c.lathe([(0, 0), (.13, 0), (.11, .08), (.09, .08), (.08, .03), (0, .03)], BLUE, (.62, -.42, 0), .008); c.rod((.50, -.70, .04), (.66, -.62, .04), .022, WHITE); [c.ball(p, .032, WHITE) for p in ((.49, -.68, .04), (.49, -.73, .04), (.67, -.60, .04), (.68, -.64, .04))]

VIEWS = {'row%d' % r: ((8.8, r * 6.0 - 9.0, 3.6), (8.8, r * 6.0, .7)) for r in range(8)}; VIEWS['gate'] = ((17.0, 40.4, 1.7), (15.6, 43.6, .6)); VIEWS['corner'] = ((9.0, 44.5, 1.6), (12.0, 47.0, .5))   # house03's front gate and a corner of its fence, in place
if __name__ == '__main__': SHOP.build('clay_yards', views=VIEWS)
