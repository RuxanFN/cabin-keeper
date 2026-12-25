"""
Instruments in clay, for the music store (build_music.py, build_music_inside.py) and the keeper's own guitar (build_guitar.py).
A guitar stands on z 0, its strings toward -Y, the low E at -X. Metres; frets sit where a real one's do.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
CHROME, BLACK, EBONY, MAPLE, MAPLE2, NECK, NECK2 = 0xD5DBDE, 0x26242A, 0x35231B, 0xE4BE82, 0xBE9150, 0x8A5636, 0x5C3520
def fret_z(n, saddle, nut): return saddle + (nut - saddle) * 2 ** (-n / 12)
def body2(blobs, k=.06):   # a guitar's outline as a signed distance: circles (x, z, r) and arms (x, z, x1, z1, r, r1) melted together
    def f(x, z):
        d = np.full(np.shape(x), 9.0)
        for b in blobs:
            if len(b) == 3: e = np.hypot(x - b[0], z - b[1]) - b[2]
            else: X0, Z0, X1, Z1, r, r1 = b; dx, dz = X1 - X0, Z1 - Z0; t = np.clip(((x - X0) * dx + (z - Z0) * dz) / (dx * dx + dz * dz), 0, 1); e = np.hypot(x - X0 - t * dx, z - Z0 - t * dz) - r - (r1 - r) * t
            d = smin(d, e, k)
        return d
    return f
ACOUSTIC = body2([(0, .185, .185), (0, .405, .134), (0, .30, .098)], .07)
STRAT = body2([(0, .150, .148), (-.035, .085, .115), (0, .27, .112), (-.08, .30, -.135, .415, .058, .026), (.08, .29, .122, .365, .055, .024)], .05)
SINGLE = body2([(0, .155, .160), (-.045, .345, .108), (0, .26, .095), (.06, .32, .105, .355, .055, .024)], .05)
BASS = body2([(0, .150, .142), (-.02, .27, .105), (-.08, .30, -.145, .46, .058, .026), (.075, .27, .125, .36, .055, .024)], .05)
def vee(x, z): return np.minimum(capsule2(x, z, 0, .34, -.165, .035, .070, .052), capsule2(x, z, 0, .34, .165, .035, .070, .052))
def capsule2(x, z, X0, Z0, X1, Z1, r, r1): dx, dz = X1 - X0, Z1 - Z0; t = np.clip(((x - X0) * dx + (z - Z0) * dz) / (dx * dx + dz * dz), 0, 1); return np.hypot(x - X0 - t * dx, z - Z0 - t * dz) - r - (r1 - r) * t
def plank(c, f, th, top, side, edge, box, r=.012, bind=None):   # a body: outline f, th thick; top's colour fades to edge's round the rim
    def col(x, y, z):
        e = f(x, z); face = y < -th / 2 + .007; q = mix(top(x, y, z) if callable(top) else paint(len(x), top), edge, .85 * ss(e, -.050, -.004)); q = np.where(face[:, None], q, side(x, y, z) if callable(side) else rgb(side))
        return q if bind is None else np.where(((np.abs(y + th / 2 - .004) < .0065) & (e > -.012))[:, None], rgb(bind), q)
    c.P(lambda x, y, z: smax(f(x, z), np.abs(y) - th / 2, r), col, (-.22, .22, -th / 2, th / 2, -.02, .56), .002)
def neck(c, y, z0, nut, saddle, w0, w1, frets, n=6, head='six', hc=NECK, board=EBONY, strings=True, foot=None, gauge=.0022, spread=None):
    """The fretboard's face at y: from z0 up to the nut, w0 wide there and w1 at the nut, its head above. n strings from the saddle to the pegs."""
    w = lambda z: w1 + (w0 - w1) * (nut - z) / (nut - z0); g = grain(hc, mixhex(hc, .68), 2, 60, .6)
    c.P(lambda x, yy, z: smax(np.maximum(np.abs(x) - w(z) / 2, np.abs(z - (z0 + nut) / 2) - (nut - z0) / 2), np.abs(yy - y - .006) - .006, .003), wood(board, mixhex(board, .7), 60, .4), (-w0, w0, y, y + .012, z0, nut), .001)
    b = foot or z0; c.P(lambda x, yy, z: smax(smax(np.hypot(x / (w(z) / 2), (yy - y - .010) / .026) - 1, y + .010 - yy, .1) * .022, np.abs(z - (b + nut + .02) / 2) - (nut + .02 - b) / 2, .004), g, (-w0, w0, y + .008, y + .040, b, nut + .02), .003)
    for k in range(1, frets + 1): z = fret_z(k, saddle, nut); c.box((0, y - .0008, z - .0016), (w(z) - .002, .004, .0032), BRASS, .001, k=.0004)
    for k in (3, 5, 7, 9, 12, 15):
        if k <= frets: z = (fret_z(k, saddle, nut) + fret_z(k - 1, saddle, nut)) / 2; [c.ball((dx, y + .0004, z), (.0058, .0016, .0058), CREAM, .0004) for dx in ((-.013, .013) if k == 12 else (0,))]
    c.box((0, y - .002, nut), (w1 + .002, .012, .0065), CREAM, .0015, k=.0006)
    side = lambda i: -1 if (head == 'six' or i < n / 2) else 1; pegs = []
    if head == 'six':   # one side: a paddle, the pegs along its low edge
        c.P(lambda x, yy, z: smax(np.minimum(capsule2(x, z, .000, nut + .02, -.012, nut + .16, w1 * .52, .030), np.hypot(x - .012, z - nut - .172) - .026), np.abs(yy - y - .014) - .009, .004), g, (-.07, .07, y + .004, y + .024, nut, nut + .21), .003)
        pegs = [(-.030 - .0015 * i, nut + .040 + i * .132 / max(1, n - 1)) for i in range(n)]
    else:
        c.P(lambda x, yy, z: smax(np.maximum(np.abs(x) - w1 / 2 - .010 - .006 * ss(z, nut + .03, nut + .14), np.abs(z - nut - .08) - .078 + .006 * np.cos(x * 90)), np.abs(yy - y - .014) - .009, .005), g, (-.07, .07, y + .004, y + .024, nut, nut + .165), .003)
        h = n // 2; pegs = [(-.021, nut + .040 + i * .045 * 3 / h) for i in range(h)] + [(.021, nut + .040 + (h - 1 - i) * .045 * 3 / h) for i in range(h)]
    for i, (px, pz) in enumerate(pegs):
        s = side(i); c.cyl_y((px, y + .004, pz), .0052, .012, CHROME); c.rod((px + s * .010, y + .016, pz), (px + s * .036, y + .016, pz), .0034, CHROME, k=.001); c.ball((px + s * .043, y + .016, pz), (.0085, .0055, .0100), CREAM if head != 'six' else CHROME, .001)
    s0, s1 = spread or (w0 * .82, w1 * .78)
    if strings:
        for i in range(n): t = i / (n - 1) - .5; c.rod((t * s0, y - .0075, saddle), (t * s1, y - .0050, nut + .003), gauge * (1.25 - .5 * i / n), 0xEADFC4 if i > 2 else 0xCFA766, k=.0004); c.rod((t * s1, y - .0050, nut + .003), (pegs[i][0], y - .002, pegs[i][1]), gauge * .9, 0xE0D4B8, k=.0004)
    return pegs
def _cyl_y(s, c, r, h, col):   # a button facing -Y, h tall, its back at c
    with s.at(c, ax=90): s.cyl((0, 0, 0), r, h, col, min(.003, h * .3), k=.0008)
Clay.cyl_y = _cyl_y
def acoustic(c, top=0xE3AE66, side=0x8A4A24, edge=0xB06A2C, guard=0x5A2A1C, strings=True, th=.10):   # a dreadnought, 1.03 m
    y = -th / 2; plank(c, ACOUSTIC, th, grain(top, mixhex(top, .80), 2, 120, .5), grain(side, mixhex(side, .68), 2, 40, .6), edge, None, .014, CREAM)
    c.P(lambda x, yy, z: smax(np.hypot(x, z - .345) - .052, np.abs(yy - y) - .004, .001), 0x1C120D, (-.06, .06, y - .004, y + .004, .29, .40), .0005)
    for r, q in ((.056, 0x5A2A1C), (.063, 0xD9B25E), (.069, 0x5A2A1C)): c.torus((0, y - .0004, .345), r, .0030, q, axis=1, k=.0006)
    c.P(lambda x, yy, z: smax(np.maximum(np.hypot(x - .050, z - .275) - .062, .073 - np.hypot(x, z - .345)), np.abs(yy - y) - .003, .002), lumpy(guard, mixhex(guard, .55), .7, 60), (-.02, .12, y - .003, y + .002, .20, .35), .0008)
    c.P(lambda x, yy, z: smax(np.abs(z - .148 - .10 * x * x / .09) - .015 - .004 * np.cos(x * 40), np.maximum(np.abs(x) - .092, np.abs(yy - y) - .010), .004), wood(EBONY, 0x20140E, 50, .4), (-.10, .10, y - .011, y + .002, .12, .18), .001)
    c.box((0, y - .012, .152), (.080, .008, .006), CREAM, .0015, k=.0006); [c.ball((-.032 + i * .0128, y - .010, .137), .0042, CREAM, .0006) for i in range(6)]
    neck(c, y - .010, .398, .86, .155, .066, .054, 14, head='pair', strings=strings, foot=.515)
def electric(c, kind='strat', col=0xC8322A, guard=CREAM, board=MAPLE, hc=MAPLE, th=.045, strings=True):
    f = {'strat': STRAT, 'single': SINGLE, 'bass': BASS, 'vee': vee}[kind]; y = -th / 2; bass = kind == 'bass'; n = 4 if bass else 6; nut = 1.04 if bass else .80; sd = .115 if kind != 'vee' else .175
    burst = col if isinstance(col, tuple) else (col, mixhex(col, .72)); plank(c, f, th, wood(burst[0], mixhex(burst[0], .9), 6, .2), wood(burst[1], mixhex(burst[1], .8), 6, .3), burst[1], None, .016, CREAM if kind == 'single' else None)
    if guard is not None and kind != 'vee': g = body2([(.02, .16, .075), (0, .27, .062), (.055, .25, .045)], .05); c.P(lambda x, yy, z: smax(np.maximum(g(x, z), f(x, z) + .022), np.abs(yy - y) - .004, .002), guard, (-.10, .12, y - .004, y + .002, .06, .36), .0008)
    for z in ((.17, .235, .30) if kind == 'strat' else (.185, .275) if kind != 'bass' else (.21,)): z += sd - .115; c.box((0, y - .007, z - .010), (.076, .014, .020 if kind == 'strat' else .034), BLACK if guard == CREAM or kind == 'vee' else CREAM, .004, k=.0008)
    c.box((0, y - .008, sd - .016), (.082, .016, .034), CHROME, .004); [c.cyl_y((x + (.02 if kind == 'vee' else 0), y - .003, z), .0105, .012, BLACK if guard == CREAM else CREAM) for x, z in ((.085, .115), (.098, .080))]
    neck(c, y - .008, .325 if kind != 'vee' else .36, nut, sd, .058, .048, 14, n, 'six' if kind in ('strat', 'bass') else 'pair', hc, board, strings, foot=.36, gauge=.0034 if bass else .0022)
def stand(c):   # an A-frame floor stand; the guitar's foot at (0, -.03, .14), leaning back 9 degrees
    for s in (1, -1): c.line([(s * .03, .10, .46), (s * .12, .05, .15), (s * .18, .07, .02)], .011, BLACK); c.line([(s * .12, .045, .13), (s * .12, -.07, .115), (s * .12, -.11, .15)], .012, BLACK); c.ball((s * .18, .07, .016), .018, BLACK)
    c.rod((0, .10, .46), (0, .27, .015), .011, BLACK); c.ball((0, .27, .016), .018, BLACK); c.rod((-.03, .10, .46), (.03, .10, .46), .013, BLACK); c.rod((-.12, .045, .13), (.12, .045, .13), .010, BLACK)
def on_stand(c, f): stand(c); a = c.at((0, -.035, .135), ax=-9); a.__enter__(); f(c); a.__exit__()
def amp(c, w=.52, d=.27, h=.46, body=0x3A3234, cloth=0xB89E6C, panel=0xD8CDB4, n=5):   # stands on z 0, facing -Y
    c.box((0, 0, .02), (w, d, h), lumpy(body, mixhex(body, .7), .4, 90), .024); g = 260
    c.P(lambda x, y, z: rbox(x, y, z, (0, -d / 2, .02 + (h - .09) / 2), (w / 2 - .035, .010, (h - .09) / 2 - .02), .008) - .0018 * np.sin(x * g) * np.sin(z * g), lambda x, y, z: mix(paint(len(x), cloth), mixhex(cloth, .66), .6 * ss(np.sin(x * g) * np.sin(z * g), -.2, -1)), (-w / 2, w / 2, -d / 2 - .02, -d / 2 + .02, .02, h), .002)
    c.box((0, -d / 2 - .002, h - .052), (w - .06, .014, .052), panel, .005); [c.cyl_y((-w / 2 + .07 + i * (w - .2) / max(1, n - 1), -d / 2 - .008, h - .026), .0155, .018, BLACK) for i in range(n)]; c.ball((w / 2 - .055, -d / 2 - .010, h - .026), .011, 0xE2402E)
    [c.cyl((x * (w / 2 - .06), y * (d / 2 - .05), 0), .022, .026, BLACK) for x in (-1, 1) for y in (-1, 1)]; c.line([(-.10, 0, h + .02), (-.08, 0, h + .046), (.08, 0, h + .046), (.10, 0, h + .02)], .012, BLACK)
def cymbal(c, at, r, tilt=8, foot=None):   # on a tripod to z 0
    x, y, z = at; [c.rod((x, y, .22), (x + .22 * math.cos(a), y + .22 * math.sin(a), .015), .010, CHROME) for a in (.4, 2.5, 4.6)]; c.rod((x, y, .15), (x, y, z), .010, CHROME)
    with c.at((x, y, z), ax=tilt): c.lathe([(0, -.004), (r, -.018), (r, -.012), (.045, .010), (.03, .028), (0, .032)], lambda X, Y, Z: mix(paint(len(X), 0xE0B04A), 0xA97A28, .5 * ss(np.sin(np.hypot(X, Y) * 260), -.1, 1)), r=.003); c.ball((0, 0, .040), .014, BLACK)
def drum(c, at, r, h, col, ax=0, head=CREAM, lugs=6, az=0):   # its middle on `at`; ax 90 lays it on its side, facing -Y
    with c.at(at, ax=ax, az=az):
        c.lathe([(0, -h / 2), (r, -h / 2), (r, h / 2), (0, h / 2)], wood(col, mixhex(col, .7), 7, .5), r=.004)
        for s in (-1, 1): c.cyl((0, 0, s * h / 2 - .004), r - .008, .010, head, .003); c.torus((0, 0, s * h / 2), r + .002, .011, CHROME)
        for k in range(lugs): a = k * tau / lugs + .3; c.rod((math.cos(a) * (r + .012), math.sin(a) * (r + .012), -h / 2 + .01), (math.cos(a) * (r + .012), math.sin(a) * (r + .012), h / 2 - .01), .0062, CHROME)
def drumkit(c, col=0xB9372F, name='HOWLERS'):   # 1.7 m wide, facing -Y, the stool behind
    drum(c, (0, -.18, .29), .27, .40, col, 90, lugs=8); c.text(name, (0, -.392, .30), .070, BLACK, .008)
    [c.rod((g * .24, -.25, .24), (g * .36, -.36, .015), .012, CHROME) for g in (-1, 1)]; [drum(c, (g * .20, -.06, .76), .15, .19, col, -14) for g in (-1, 1)]; c.rod((0, -.12, .52), (0, -.06, .74), .018, CHROME); [c.rod((0, -.06, .70), (g * .12, -.06, .74), .012, CHROME) for g in (-1, 1)]
    drum(c, (.48, .32, .42), .19, .34, col); [c.rod((.48 + .17 * math.cos(a), .32 + .17 * math.sin(a), .35), (.48 + .21 * math.cos(a), .32 + .21 * math.sin(a), .015), .010, CHROME) for a in (.5, 2.6, 4.7)]
    drum(c, (-.42, .30, .60), .175, .13, CHROME); c.rod((-.42, .30, .20), (-.42, .30, .53), .014, CHROME); [c.rod((-.42, .30, .20), (-.42 + .2 * math.cos(a), .30 + .2 * math.sin(a), .015), .011, CHROME) for a in (.5, 2.6, 4.7)]
    cymbal(c, (-.70, .10, .88), .18, 0); cymbal(c, (-.60, -.22, 1.20), .22, 14); cymbal(c, (.66, -.12, 1.16), .25, 14)
    c.lathe([(0, .46), (.16, .46), (.17, .53), (0, .54)], 0x2C2A30, (0, .66, 0), .012); c.rod((0, .66, .10), (0, .66, .47), .020, CHROME); [c.rod((0, .66, .16), (.2 * math.cos(a), .66 + .2 * math.sin(a), .015), .012, CHROME) for a in (.2, 2.3, 4.4)]
    [c.rod((-.46 + i * .05, .20, .678), (-.34 + i * .05, .47, .682), .008, MAPLE, .005) for i in range(2)]
def keyboard(c, L=1.05, d=.30, body=0x2E2C32, name=None):   # its underside on z 0, played from -Y
    c.box((0, 0, 0), (L, d, .075), body, .016); c.box((0, .075, .074), (L - .06, d * .38, .010), mixhex(body, 1.5), .004); n = round((L - .12) / .034); w = (L - .12) / n
    for i in range(n): c.box((-L / 2 + .06 + (i + .5) * w, -.075, .066), (w - .0035, .13, .018), 0xF6F1E4, .003, k=.0006)
    for i in range(n - 1):
        if i % 7 in (0, 1, 3, 4, 5): c.box((-L / 2 + .06 + (i + 1) * w, -.050, .080), (w * .56, .082, .015), BLACK, .003, k=.0006)
    [c.box((-L / 2 + .14 + i * .045, .09, .083), (.030, .022, .007), (0xD9534F, 0xE8AE44, 0x4FA3A5, CREAM)[i % 4], .002) for i in range(8)]; c.box((L / 2 - .24, .085, .083), (.20, .07, .006), 0x9FD0A0, .002); [c.cyl((L / 2 - .08 + i * .035 - .02, .085, .083), .012, .014, CREAM) for i in range(2)]
def xstand(c, w=.8, h=.80): [(c.rod((g * w / 2, -.24, .02), (g * w / 2, .20, h), .014, BLACK), c.rod((g * w / 2 * .92, .24, .02), (g * w / 2 * .92, -.20, h), .014, BLACK)) for g in (-1, 1)]; [c.rod((-w / 2 - .05, y, z), (w / 2 + .05, y, z), .016, BLACK) for y, z in ((-.24, .02), (.24, .02), (.20, h - .012), (-.20, h - .012))]
VIOL = body2([(0, .075, .075), (0, .215, .060), (0, .145, .040)], .03)
def violin(c, s=1.0, col=0xA8542A):   # hung by its scroll, its foot on z 0, 0.6 m at s 1
    f = lambda x, z: VIOL(x / s, z / s) * s; plank(c, f, .040 * s, grain(col, mixhex(col, .7), 2, 90, .6), mixhex(col, .72), mixhex(col, .62), None, .008); y = -.020 * s
    c.box((0, y - .008 * s, .17 * s), (.026 * s, .012 * s, .33 * s), EBONY, .004); c.box((0, y - .007 * s, .015 * s), (.030 * s, .012 * s, .09 * s), EBONY, .005); c.box((0, y - .010 * s, .128 * s), (.044 * s, .020 * s, .008 * s), MAPLE, .002); [c.line([(g * .030 * s, y - .001, .115 * s), (g * .026 * s, y - .001, .14 * s), (g * .034 * s, y - .001, .168 * s)], .0035 * s, 0x2A1610) for g in (-1, 1)]
    [c.rod((-.0095 * s + i * .0063 * s, y - .019 * s, .10 * s), (-.0095 * s + i * .0063 * s, y - .017 * s, .50 * s), .0014, CREAM, k=.0004) for i in range(4)]; c.rod((0, y, .49 * s), (0, y, .555 * s), .013 * s, col); c.ball((0, y - .002, .570 * s), (.016 * s, .020 * s, .020 * s), mixhex(col, .8)); [c.rod((g * .008, y, z * s), (g * .036 * s, y, z * s), .005 * s, EBONY) for g, z in ((-1, .51), (1, .525), (-1, .54), (1, .55))]
def trumpet(c, at=(0, 0, 0), az=0):   # lying level, its bell at -X
    g = wood(0xE6B84E, 0xA97A28, 14, .5)
    with c.at(at, az=az):
        with c.at((-.10, 0, 0), ay=-90): c.lathe([(0, 0), (.010, 0), (.012, .08), (.022, .14), (.060, .19), (.054, .19), (.016, .145), (0, .14)], g, r=.003)
        c.rod((-.12, 0, 0), (.16, 0, 0), .010, g); c.line([(.15, 0, 0), (.20, 0, -.03), (.15, 0, -.07), (-.06, 0, -.07), (-.10, 0, -.04), (-.06, 0, 0)], .010, g, n=6); c.rod((-.02, .02, 0), (.27, .02, 0), .008, g); c.lathe([(0, 0), (.007, 0), (.014, .03), (0, .03)], CHROME, (.27, .02, -.012), .002)
        for i in range(3): c.rod((-.005 + i * .032, 0, -.085), (-.005 + i * .032, 0, .035), .013, g); c.rod((-.005 + i * .032, 0, .03), (-.005 + i * .032, 0, .055), .005, CHROME); c.ball((-.005 + i * .032, 0, .058), (.010, .010, .004), CREAM)
def sax(c):   # upright on z 0, 0.68 m
    g = wood(0xE0AE44, 0xA07024, 12, .5); c.line([(.02, 0, .62), (.01, 0, .40), (0, 0, .16), (-.03, 0, .065), (-.09, 0, .055), (-.13, 0, .12), (-.145, 0, .22)], .017, g, .034, n=8)
    with c.at((-.148, 0, .20), ay=-10): c.lathe([(0, 0), (.036, 0), (.044, .06), (.078, .125), (.070, .125), (.038, .065), (0, .06)], g, r=.004)
    c.line([(.02, 0, .61), (.03, 0, .665), (.075, 0, .67), (.12, 0, .645)], .010, g, n=6); c.rod((.12, 0, .645), (.165, 0, .620), .012, BLACK); [c.ball((.004 + i * .0025, -.026, .20 + i * .048), (.017, .010, .017), CREAM if i % 2 else CHROME, .001) for i in range(8)]; c.rod((.030, -.012, .15), (.046, -.012, .56), .005, CHROME)
def micstand(c, h=1.45): c.lathe([(0, 0), (.15, 0), (.14, .025), (.02, .035), (0, .035)], BLACK, r=.006); c.rod((0, 0, .02), (0, 0, h), .012, CHROME); c.rod((0, .02, h), (0, -.10, h + .06), .020, BLACK, .024); c.ball((0, -.13, h + .075), .036, lumpy(CHROME, 0x8E969A, .7, 200))
