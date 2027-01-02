"""
The big payoffs (Kevin, 2027-01-02; docs/superpowers/specs/2027-01-02-*-design.md): the four tip jars, the hammer and the glass they break into
(scripts/tip_jar.gd), the golden guest's purse (scripts/golden_guest.gd) and the firework rockets (scripts/fireworks.gd).

  blender.exe -b --factory-startup --python build_payoffs.py -- payoffs [--out <dir>] [--only Tipjar_0] [--preview <png>]

The kit and the export are build_clay_props.py's. A part named Glass gets its see-through material in the game.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
SETS.clear(); RES.update(payoffs=2048)
GLASS = lumpy(0xCFE3E4, 0xB4D0D4, .4, 30)
TWINE = lumpy(0xC9A66B, 0x8F6C3C, .7, 180)
JARS = ((.074, .165, .056), (.088, .205, .062), (.104, .250, .074), (.120, .300, .070))   # middle's radius, height, neck's radius: as tip_jar.gd JARS

LETTERS = {'T': ('11111', '00100', '00100', '00100', '00100', '00100', '00100'), 'I': ('111', '010', '010', '010', '010', '010', '111'),
           'P': ('11110', '10001', '10001', '11110', '10000', '10000', '10000'), 'S': ('01111', '10000', '10000', '01110', '00001', '00001', '11110')}
def tips():   # the word in the game's own pixel letters: rows from the top
    rows = ['0'.join(LETTERS[l][j] for l in 'TIPS') for j in range(7)]
    return np.array([[int(v) for v in r] for r in rows])
WORD = tips()
def lettered(cx, cz, px):   # 1 where the word is, seen from -Y
    def f(x, z):
        i = np.floor((x - cx) / px + WORD.shape[1] / 2).astype(int); j = np.floor((cz - z) / px + 3.5).astype(int)
        ok = (i >= 0) & (i < WORD.shape[1]) & (j >= 0) & (j < 7); return np.where(ok, WORD[np.clip(j, 0, 6), np.clip(i, 0, WORD.shape[1] - 1)], 0)
    return f

def jar(i):
    R, H, N = JARS[i]; t = .0062
    @prop('payoffs', 'Tipjar_%d' % i, .0015)
    def _(p):
        g = p.part('Glass', 2600)
        g.lathe([(0, 0), (R - .014, 0)] + turned([(R - .003, .008), (R, .024), (R, H * .66), (R - .010, H * .76), (N + .004, H * .85), (N, H * .90)]) + [(N, H * .95), (N + .007, H * .965), (N + .007, H * .99), (N + .002, H), (N - t, H * .99), (N - t, H * .87)]
                + turned([(R - .018, H * .75), (R - t, H * .65), (R - t, .028), (R - .018, .013)]) + [(0, .011)], GLASS, r=.0016)
        c = p.part('Dress', 1500, .0011); z = H * .885; r = N + .0035
        for k in range(3): c.torus((0, 0, z - .0042 + k * .0042), r, .0027, TWINE)
        for s in (-1, 1): c.line([(0, -r - .002, z), (s * .016, -r - .008, z + .010), (s * .024, -r - .007, z + .001), (s * .012, -r - .006, z - .005), (0, -r - .003, z)], .0021, TWINE, n=7)
        w, h = .037 + .005 * i, .024 + .0035 * i; cz = H * .44; px = w * 2 * .78 / WORD.shape[1]; word = lettered(0, cz, px)
        for s in (-1, 1): c.line([(s * .004, -r - .003, z - .004), (s * w * .6, -(R + N) / 2 - .008, H * .74), (s * w * .72, -R - .004, cz + h * .8)], .0016, TWINE)
        bend = lambda x: np.sqrt(np.maximum(0, (R + .0036) ** 2 - x * x))   # the tag lies on the glass
        def tag(x, y, z): return smax(smax(np.abs(y + bend(x)) - .0017, np.abs(x) + np.maximum(0, z - cz - h + .010) * .8 - w, .003), np.abs(z - cz) - h, .003)
        def ink(x, y, z):
            q = mix(lumpy(0xEBD6A6, 0xCFB27A, .5, 60)(x, y, z), 0x8A6236, .8 * ss(np.maximum(np.abs(x) - w, np.abs(z - cz) - h) + .0042, 0, .0012) * ss(-(np.maximum(np.abs(x) - w, np.abs(z - cz) - h) + .0024), 0, .0012))
            return mix(q, 0x5A2E1C, .95 * (word(x, z) > 0) * (y < 0))
        c.P(tag, ink, (-w - .003, w + .003, -R - .008, -R + .016, cz - h - .003, cz + h + .003), .001)
for i in range(4): jar(i)

@prop('payoffs', 'Payoff_coin', .0009)
def coin(p):   # hundreds of them at once: as few faces as still look round
    c = p.part('Coin', 76); c.cyl((0, 0, 0), .0165, .0052, 0xE0AC42, .0012, .0006); c.cyl((0, 0, .0042), .0108, .0016, 0xF6D67C, .0006, .0004)

@prop('payoffs', 'Payoff_hammer', .0013)
def hammer(p):   # its handle along z from 0, the face to -Y, the claw to +Y
    c = p.part('Hammer', 2200); ash = grain(0xC08A50, 0x86562C, 2)
    c.P(lambda x, y, z: smax(np.hypot(x / .80, y) - .0155 - .0030 * np.cos((z - .05) * 26) * (z < .17) + .0025 * ss(z, .15, .24), np.abs(z - .150) - .150, .006), ash, (-.022, .022, -.026, .026, -.003, .303), .002)
    for k in range(4): c.torus((0, 0, .022 + k * .007), .0135, .0016, 0xA83A2C)
    steel = lumpy(0x8D9297, 0x5E6469, .5, 70)
    c.P(lambda x, y, z: smin(smin(smax(np.hypot(x, z - .290) - .0195, np.abs(y + .050) - .012, .004), smax(np.hypot(x, z - .290) - .0125, np.abs(y + .024) - .024, .003), .008), rbox(x, y, z, (0, 0, .290), (.0175, .018, .021), .005), .008),
        lambda x, y, z: mix(steel(x, y, z), 0xD5D9DB, .8 * ss(-y, .058, .0615)), (-.024, .024, -.066, .022, .264, .316), .002)
    for s in (-1, 1): c.line([(s * .007, .012, .293), (s * .009, .036, .296), (s * .0125, .058, .286), (s * .0155, .074, .266)], .0078, steel, .0034, .004, n=7)

for k, pts in enumerate((((-.030, -.016), (.026, -.022), (.008, .034)), ((-.018, -.020), (.022, -.012), (.012, .020), (-.014, .016)), ((-.036, -.006), (.034, -.012), (.020, .010)))):
    def shard(pts=pts, k=k):
        @prop('payoffs', 'Payoff_shard_%d' % k, .0010)
        def _(p):   # a splinter of the jar, a little bent, lying flat
            c = p.part('Glass', 260)
            def d(x, y, z):
                e = np.full(x.shape, -1e9)
                for a, b in zip(pts, pts[1:] + pts[:1]): n = np.array([b[1] - a[1], a[0] - b[0]]); n /= np.hypot(*n); e = np.maximum(e, (x - a[0]) * n[0] + (y - a[1]) * n[1])
                return smax(e, np.abs(z - .0035 - 3.2 * x * x) - .0026, .0012)
            c.P(d, GLASS, (-.040, .040, -.028, .040, -.001, .014), .001)
    shard()

@prop('payoffs', 'Payoff_purse', .0017)
def purse(p):   # fat red leather, drawn shut with a gold cord, a few coins at its mouth
    c = p.part('Purse', 2600); hide = lumpy(0x9C3B2C, 0x66221A, .6, 40)
    an = lambda x, y: np.arctan2(y, x)
    def d(x, y, z):
        r = np.hypot(x, y); body = ell(x, y, z, (0, 0, .052), (.072, .066, .055)) + .0016 * np.sin(an(x, y) * 11) * ss(z, .050, .095); neck = smax(r - .024 - .55 * np.maximum(0, z - .108) - .0035 * np.sin(an(x, y) * 11), np.abs(z - .112) - .022, .004)
        return smax(smin(body, neck, .018), -z, .006)
    c.P(d, lambda x, y, z: mix(hide(x, y, z), 0x4C1812, .55 * ss(np.sin(an(x, y) * 11), .3, 1) * ss(z, .060, .100)), (-.078, .078, -.074, .074, 0, .138), .002)
    gold = lumpy(0xE6B54A, 0xB07C22, .5, 120)
    for k in range(2): c.torus((0, 0, .103 + k * .0045), .0265, .0029, gold)
    for s in (-1, 1): c.line([(0, -.027, .104), (s * .022, -.044, .098), (s * .030, -.064, .072), (s * .034, -.070, .048)], .0026, gold, n=7); c.ball((s * .035, -.071, .043), (.0062, .0062, .0078), gold)
    for a in range(5): c.cyl((.034 * math.cos(a * 1.26 + .5), .034 * math.sin(a * 1.26 + .5), .128 + .003 * (a % 2)), .0150, .0046, 0xE2B450 if a % 2 else 0xF0CC70, .0012)

for k, (a, b, cap_) in enumerate(((0xC23A2E, 0xF1E4C6, 0xE8B23F), (0x2F6F9E, 0xF1E4C6, 0xC23A2E), (0x3F8A5A, 0xF0CC70, 0x8C3B7A))):
    def rocket(k=k, a=a, b=b, cap_=cap_):
        @prop('payoffs', 'Payoff_rocket_%d' % k, .0016)
        def _(p):   # a paper rocket on its stick: the stick's foot at 0, the tube from .30, its point at .52
            c = p.part('Rocket', 2000); c.box((0, .020, 0), (.0085, .0085, .44), grain(0xCDA468, 0x93693A, 2), .002)
            def wrap_(x, y, z): return mix(mix(lumpy(a, a, 0, 50)(x, y, z), b, (np.sin((z - .30) * 105 + np.arctan2(y, x)) > .25) * 1.0), 0x3A2418, .25 * ss(noise(x, y, z, 50), .2, 1))
            c.cyl((0, 0, .30), .0185, .150, wrap_, .003)
            for z in (.305, .440): c.torus((0, 0, z), .0188, .0026, cap_)
            c.P(lambda x, y, z: smax(np.hypot(x, y) - (.525 - z) * .345, .449 - z, .003) - .0008, lumpy(cap_, cap_, 0, 60), (-.030, .030, -.030, .030, .444, .530), .002)
            for z in (.325, .415): c.torus((0, .010, z), .0215, .0017, TWINE, flat=1.0)
            c.line([(0, -.003, .302), (.003, -.012, .288), (-.004, -.020, .272), (.002, -.026, .258)], .0022, 0x6B6157, n=7)
    rocket()

@prop('payoffs', 'Payoff_rocketbox', .0022)
def rocketbox(p):   # a little red crate on the porch that the rockets stand in: open at the top, straw in the bottom
    c = p.part('Box', 1500); w, d, h = .36, .22, .20; red = grain(0xB23A2C, 0x86281E, 2)
    c.box((0, 0, 0), (w - .01, d - .01, .014), grain(0x9A6C3E, 0x6E4A28, 2), .002)
    for j in range(3):
        z = .010 + j * .066
        for s in (-1, 1):
            c.box((0, s * (d / 2 - .007), z), (w, .013, .058), grain(0xF0E2C2, 0xCDB88E, 2) if j == 1 else red, .0035)
            c.box((s * (w / 2 - .007), 0, z), (.013, d - .024, .058), grain(0xF0E2C2, 0xCDB88E, 2) if j == 1 else red, .0035)
    for sx in (-1, 1):
        for sy in (-1, 1): c.box((sx * (w / 2 - .020), sy * (d / 2 - .020), .006), (.022, .022, h - .004), grain(0x9A6C3E, 0x6E4A28, 2), .003)
    c.box((0, 0, .012), (w - .03, d - .03, .05), lumpy(0xD9B766, 0xA8823C, .8, 120), .012)

if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: build(k)
