"""
The little things Biscuit brings you (2026-12-29), and the dish they are kept in, for
build_cabin_clay.py -- --set gifts (clay_gifts.glb). Sculpted large, so their detail holds, and set down small: K is
how much smaller. As clay_inside.py: front facing -Y, z 0 what it stands on; each lies as it would on the floor, long along X.
"""
from build_cabin_clay import *
from build_cabin_clay import PIECES as _ALL
import clay_inside
from clay_inside import many, cloth, knit, CREAM_, CLAY_RED, GOLD_
_before = set(_ALL)
def slot_colours(): return clay_inside.slot_colours()
def gift(name, K, tris=1500, S=.8, vox=.0030): return piece('gifts', name.lower(), tris, [('Gift_' + name, Matrix.Scale(K, 4), None)], S=S, vox=vox)
def ang(x, y): return np.arctan2(y, x)

@gift('coin', .13)
def _(c):   # worn at the edge, a pine pressed into it
    pine = lambda x, y: np.minimum.reduce([np.maximum(np.abs(x) * 1.25 - (t - y) * .72, np.maximum(y - t, b - y)) for t, b in ((.085, .025), (.048, -.022), (.005, -.068))] + [np.maximum(np.abs(x) - .011, np.maximum(y + .066, -.092 - y))])
    def d(x, y, z): r = np.hypot(x, y); return smax(r - .150, np.abs(z - .017) - .015 + .006 * ss(.128 - r, 0, .010) - .008 * ss(-pine(x, y), -.004, .006), .006) - .0012 * noise(x, y, z, 30)
    c.P(d, ('Brass', lambda x, y, z: tone(len(x), (.52, .40, .26), .75 * ss(.130 - np.hypot(x, y), 0, .008) * (1 - ss(-pine(x, y), -.004, .006)) + .20 * ss(noise(x, y, z, 16), 0, 1))), (-.152, .152, -.152, .152, 0, .034), .002)

@gift('button', .155)
def _(c):   # a big blue coat button, a bit of red thread still in it
    holes = [(s * .036, t * .036) for s in (-1, 1) for t in (-1, 1)]
    def d(x, y, z):
        r = np.hypot(x, y); e = smax(r - .148, np.abs(z - .026) - .025 + .013 * ss(.112 - r, 0, .016), .014)
        for a, b in holes: e = smax(e, .0155 - np.hypot(x - a, y - b), .004)
        return e
    c.P(d, many(lambda x, y, z: mix(mix(paint(len(x), 0x3F739C), 0x7FB0CC, .55 * ss(np.hypot(x, y), .118, .136)), 0x28506F, .6 * ss(.112 - np.hypot(x, y), 0, .010) * ss(noise(x, y, z, 13), -.6, .7))), (-.15, .15, -.15, .15, 0, .053), .002)
    red = many(lambda x, y, z: mix(paint(len(x), 0xB23A30), 0x742019, .6 * ss(np.sin((x + y) * 420), 0, 1)))
    c.line([(-.036, -.036, .012), (-.018, -.018, .050), (.018, .018, .050), (.036, .036, .012)], .0085, red); c.line([(.036, .036, .030), (.070, .060, .052), (.120, .050, .056), (.165, .088, .020), (.215, .070, .010)], .0080, red, .006)

@gift('bell', .125, 1900)
def _(c):   # a round sleigh bell on a loop
    def d(x, y, z):
        q = np.hypot(np.hypot(x, y), z - .135); slot_ = np.maximum(np.minimum(np.abs(x), np.abs(y)) - .010, z - .105); e = np.abs(q - .122) - .010
        e = np.minimum(e, np.hypot(q - .131, (z - .140) * .9) - .012); holes = np.minimum.reduce([np.hypot(np.hypot(x - a, y - b), z - .092) - .022 for a, b in ((.108, 0), (-.108, 0), (0, .108), (0, -.108))]); return smax(smax(e, -slot_, .004), -holes, .004)
    c.P(d, ('Brass', lambda x, y, z: tone(len(x), (.50, .38, .24), .30 * ss(noise(x, y, z, 14), 0, 1) + .8 * ss(.120 - np.hypot(np.hypot(x, y), z - .135), 0, .006))), (-.15, .15, -.15, .15, 0, .28), .002)
    c.ball((0, 0, .070), .040, many(lambda x, y, z: paint(len(x), 0x4A3A30))); c.torus((0, 0, .284), .030, .0095, 'Brass', axis=1)
    c.line([(.0, -.004, .306), (.05, -.05, .318), (.13, -.06, .20), (.19, -.03, .06), (.27, -.05, .012)], .0125, cloth('red:Cushion', .4, 60), .010); c.line([(.0, .006, .306), (-.02, .07, .30), (.08, .14, .13), (.20, .11, .013)], .0125, cloth('red:Cushion', .4, 60), .010)

@gift('marble', .10, 900)
def _(c):   # a glass marble, a ribbon of colour twisted through it
    def col(x, y, z): a = ang(x, y) + (z - .15) * 13; q = mix(paint(len(x), 0xBFDAD8), 0x4E8D93, ss(np.sin(a * 2), .10, .45)); q = mix(q, 0xE9A23C, ss(np.sin(a * 2 + 1.7), .72, .88)); return mix(q, 0xFFFFFF, .85 * ss(-np.hypot(np.hypot(x + .055, y + .075), z - .252), -.034, -.020))
    c.ball((0, 0, .15), .15, many(col), k=.001)

@gift('feather', .30, 1700, vox=.0026)
def _(c):   # a jay's: blue, barred with black, white at the tip and down at the root
    mid = lambda x: .034 * np.sin(x * 6.0); W_ = lambda x: .074 * np.sqrt(np.clip((x + .155) / .10, 0, 1)) * np.sqrt(np.clip((.235 - x) / .13, 0, 1)); lift = lambda x: .010 + .17 * x * x
    def d(x, y, z):
        v = y - mid(x); w = W_(x)
        for at, s in ((-.06, 1), (.075, -1), (.13, 1)): w = np.where((v * s > 0), w - .030 * np.exp(-((x - np.abs(v) * .9 - at) / .006) ** 2), w)
        return smax(np.abs(v) - w, np.abs(z - lift(x) - .16 * np.abs(v) - .0010 * np.sin((x - np.abs(v) * .9) * 330)) - .0062, .004)
    def col(x, y, z):
        v = y - mid(x); u = x - np.abs(v) * .9; q = mix(paint(len(x), 0x3E7FC0), 0x7DB7E4, ss(v, -.02, .04)); q = mix(q, 0x1E2A3C, .85 * ss(np.sin(u * 175), .45, .75) * ss(v, -.06, -.005)); q = mix(q, 0xF4F1E8, ss(x, .172, .190)); return mix(q, 0xD9DDE2, ss(-x, .085, .125))
    c.P(d, many(col), (-.16, .24, -.10, .11, 0, .05), .001)
    c.line([(x, mid(x), lift(x) + .008) for x in (-.27, -.20, -.12, 0, .10, .20)], .0095, many(lambda x, y, z: paint(len(x), 0xF0E9D8)), .0045)
    for x, s in ((-.150, 1), (-.166, -1), (-.182, 1)): c.line([(x, mid(x), .014), (x - .012, mid(x) + s * .028, .020), (x + .010, mid(x) + s * .052, .012)], .0075, many(lambda x, y, z: paint(len(x), 0xE4E6EA)), .004)

@gift('scale', .10, 800)
def _(c):   # one shiny scale: a fan of growth rings
    r_ = lambda x, y: np.hypot(x, y + .125)
    edge = lambda x, y: smax(ell(x, y, 0 * x, (0, .010, 0), (.138, .150, 1)), np.abs(x) - .052 - .62 * (y + .140), .05)   # round, drawn in to the root it grew from
    def d(x, y, z): e = edge(x, y); return smax(e, np.abs(z - .012 - 1.5 * x * x - .9 * (y - .01) ** 2) - .0095 - .0026 * np.sin(r_(x, y) * 210) * ss(-e, .004, .02), .007)
    def col(x, y, z):
        q = mix(paint(len(x), 0xD6E6EA), 0x7FB3C4, .75 * ss(np.sin(r_(x, y) * 210), .1, .9)); q = mix(q, 0xF3BFA6, .70 * ss(r_(x, y), .12, .02)); q = mix(q, 0xE8C7E2, .45 * ss(x + y * .5, .02, .12)); return mix(q, 0xFFFFFF, .7 * ss(edge(x, y), -.020, -.006))
    c.P(d, many(col), (-.15, .15, -.145, .165, 0, .07), .002)

@gift('flower', .29, 1900, vox=.0026)
def _(c):   # a dried daisy, a little curled, one leaf left on it
    stem = many(lambda x, y, z: mix(paint(len(x), 0x8E8A4C), 0x6A6234, .5 * ss(noise(x, y, z, 60), 0, 1)))
    c.line([(-.27, .012, .011), (-.16, -.016, .012), (-.04, .012, .018), (.075, .0, .040)], .0100, stem, .0085)
    with c.at((.105, 0, .066), ay=52):
        for ring, n, L, tilt in ((0, 11, .088, 20), (1, 8, .070, 40)):
            for i in range(n):
                with c.at((0, 0, .002 + ring * .006), az=i * 360 / n + ring * 17):
                    with c.at((.018, 0, 0), ay=-tilt - 9 * math.sin(i * 2.4)):
                        c.P(lambda x, y, z, L=L: smax(np.abs(y) - .0225 * np.sqrt(np.clip(np.sin(np.clip(x / L, .02, 1) ** .85 * pi), 0, 1)) , np.abs(z - 1.6 * x * x - 5 * y * y) - .0048, .004), many(lambda x, y, z, L=L: mix(paint(len(x), 0xF2DFB4), 0xC98C4A, .75 * ss(x / L, .62, 1.0) + .35 * ss(-x / L, -.25, 0))), (-.002, L + .002, -.026, .026, -.010, .040), .0008)
        c.ball((0, 0, .014), (.033, .033, .023), many(lambda x, y, z: mix(paint(len(x), 0xB87424), 0x6E3D14, ss(noise(x, y, z, 150), -.1, .7))), lump=.0045, f=150)
    with c.at((-.135, -.012, .016), az=-38): c.P(lambda x, y, z: smax(np.abs(y) - .024 * np.sin(np.clip(x / .095, 0, 1) * pi), np.abs(z - 2.2 * y * y * 6 - .5 * x * x) - .0048, .003), stem, (0, .096, -.03, .03, -.010, .03), .002)

@gift('thyme', .30, 2100, vox=.0026)
def _(c):   # a sprig of wild thyme: woody stems, small paired leaves, a few pink flowers
    leaf = many(lambda x, y, z: mix(paint(len(x), 0x7E9A62), 0x54703F, ss(noise(x, y, z, 45), -.4, .6))); wood = many(lambda x, y, z: paint(len(x), 0x7A5638)); pink = many(lambda x, y, z: mix(paint(len(x), 0xC98BB4), 0xEBC3DA, ss(noise(x, y, z, 90), -.2, .6)))
    for a, L, z0, s in ((-13, .40, .016, 0), (6, .47, .030, 1), (24, .36, .018, 2)):
        with c.at((-.24, 0, z0), az=a):
            f = lambda t: (t * L, .016 * math.sin(t * 5 + s), .010 * math.sin(t * 3)); c.line([f(t) for t in (0, .25, .5, .75, 1)], .0085, wood, .0045)
            for i in range(9):
                t = .20 + i * .088; x, y, z = f(t); r = 1.12 - .5 * t
                for g in (-1, 1):
                    with c.at((x, y, z), az=g * (52 - 14 * t), ax=g * 20): c.ball((.024 * r, 0, .004), (.024 * r, .0118 * r, .0075), leaf)
            for i in range(4): x, y, z = f(.94 + .018 * i); c.ball((x, y + .011 * math.sin(i * 2.2), z + .004 + .008 * math.cos(i * 2.2)), .0125, pink)
    c.torus((-.175, .006, .024), .026, .0075, 'Jute', axis=0)

def woolen(a, b, band): return many(lambda x, y, z: mix(paint(len(x), a), b, band(x, y, z)))
@gift('mitten', .27, 2200)
def _(c):   # a small red mitten, a cream cuff and a snowflake
    def body(x, y, z):
        hand = ell(x, y, z, (.055, 0, .052), (.168, .098, .050)); wrist = cap(x, y, z, (-.14, 0, .046), (.02, 0, .050), .050, .050); thumb = cap(x, y, z, (-.025, .060, .046), (.060, .132, .046), .034, .030)
        return smin(smin(hand, wrist, .06), thumb, .025) - .0042 * knit(y, x, .030, .024)
    flake = lambda x, y: np.minimum.reduce([np.maximum(np.abs((x - .075) * math.cos(a) + y * math.sin(a)) - .0058, np.abs(-(x - .075) * math.sin(a) + y * math.cos(a)) - .044) for a in (0, pi / 3, 2 * pi / 3)])
    c.P(body, woolen(CLAY_RED, CREAM_, lambda x, y, z: ss(-flake(x, y), -.004, .001) * (z > .05)), (-.20, .235, -.105, .175, 0, .108), .003)
    c.P(lambda x, y, z: smax(np.hypot(y / 1.20, z - .056) - .054, np.abs(x + .175) - .044, .018) - .0065 * np.sin(ang(y, z - .056) * 18), cloth('cream:Cushion', .3, 40), (-.24, -.11, -.085, .085, -.006, .125), .003)

@gift('sock', .27, 2200)
def _(c):   # one grey sock, striped, darned at the heel
    P = [(-.20, .100), (-.06, .094), (.040, .062), (.085, -.030), (.088, -.140)]; R_ = [.056, .058, .066, .058, .050]
    L = curve([(a, b, .050) for a, b in P], 6); rs = np.interp(np.linspace(0, 1, len(L)), np.linspace(0, 1, 5), R_); run = np.linspace(0, .40, len(L))
    def near(x, y, z):
        e, s = np.full(x.shape, 1e9), np.zeros(x.shape)
        for i in range(len(L) - 1): q = cap(x, y, (z - .044) * 1.32 + .050, L[i], L[i + 1], rs[i], rs[i + 1]); s = np.where(q < e, run[i], s); e = np.minimum(e, q)
        return e, s
    def col(x, y, z): e, s = near(x, y, z); q = mix(paint(len(x), 0x8C9298), 0x6C7278, .5 * ss(noise(x, y, z, 50), -.2, .8)); q = mix(q, GOLD_, ((x < -.095) & (x > -.125)) | ((x < -.045) & (x > -.075))); q = mix(q, 0xB4483C, ss(-y, .098, .104)); return mix(q, 0xB4483C, (np.hypot(x - .098, y - .070) < .040) * .9)
    c.P(lambda x, y, z: near(x, y, z)[0] / 1.15 - .0035 * knit(x + y, x - y, .030, .024), many(col), (-.262, .155, -.20, .162, 0, .096), .003)
    c.P(lambda x, y, z: smax(np.hypot((y - .100) / 1.18, z - .048) - .052, np.abs(x + .235) - .030, .014) - .005 * np.sin(ang(y - .100, z - .048) * 18), cloth('gold:RugD', .3, 40), (-.27, -.20, .025, .175, -.006, .115), .003)

@gift('dish', 1.0, 2600, S=.4, vox=.0016)
def _(c):   # a shallow blue-rimmed dish with paw prints round it, for the ones worth keeping. 23 cm across, its floor at .012
    paw = lambda a, z: np.minimum.reduce([np.hypot(a, (z - .0185) * 1.1) - .0052] + [np.hypot(a - g * .0045 * k, z - h) - .0021 for g in (-1, 1) for k, h in ((.55, .0275), (1.55, .0245))])
    def col(x, y, z):
        r = np.hypot(x, y); t = ang(x, y); a = ((t / (2 * pi / 10)) % 1 - .5) * (2 * pi / 10) * .105; q = mix(paint(len(x), 0xF1E8D8), 0xDCCDB4, .5 * ss(noise(x, y, z, 30), 0, 1)); q = mix(q, 0x3F6F92, ss(z, .0345, .0360)); return mix(q, 0x3F6F92, ss(-paw(a, z), -.0004, .0004) * (r > .088))
    c.lathe([(0, 0), (.078, 0), (.098, .012), (.113, .036), (.108, .040), (.092, .017), (.076, .012), (0, .011)], many(col), (0, 0, 0), .0022, .001)

def pieces_of(room): return {k: v for k, v in _ALL.items() if k not in _before and v[0] == 'gifts'}
sheet = clay_inside.sheet
