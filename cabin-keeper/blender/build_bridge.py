"""
The covered bridge on Maple Lane in clay: fat barn-red planks with window slots, a timber frame you drive through, a shingled
roof under snow, stone abutments and string lights. The road, the plank walks, the colliders and the lamps are town_map.py's
(frame CoveredBridge), on the same measurements. Here x runs along the road, y across it, z 0 is the road.
    blender -b --factory-startup --python blender/build_bridge.py -- [--out dir] [--preview prefix --only a,b --views front,in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

RED, RED2, WHITE, WHITE2, TIMB, TIMB2 = 0xA8443A, 0x7C2E26, 0xF2E8D2, 0xD2C5A8, 0x7E5638, 0x523420
L, HW, WH, RS, P = 6.5, 4.6, 3.8, 1.9, 2.6                  # half length, half width, wall height, the roof's rise, the posts' pitch
PLANKS = (RED, 0x9A3C32, 0xB24E42, 0x8E362C, 0xA24036)
OUTSIDE = Shop('Bridge'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
white, timb, red = wood(WHITE, WHITE2, 6, .4), wood(TIMB, TIMB2, 5, .55), wood(RED, RED2, 5, .5)
BAY = [(-L + P * (k + .5), g * HW, 0, 0 if g < 0 else 180) for g in (-1, 1) for k in range(5)]
B = P / 9
@piece('planks', 4, 3000, *BAY, vox=.0026)
def _(c):   # a bay of upright boards round a window slot, the same either side
    hole = lambda x, z: np.minimum(.43 - np.abs(x), .90 - np.abs(z - 2.0))
    def d(x, y, z): u = (x + P / 2) / B; h = hash2(np.floor(u), 5); return np.maximum(soft([np.abs(u % 1 - .5) * B - B / 2 + .030, np.abs(y - .012 * (h - .5)) - .035, np.abs(z - WH / 2 - .03 * h) - WH / 2 + .03], .022), hole(x, z))
    c.P(d, lambda x, y, z: (lambda q: mix(q, RED2, .55 * ss(noise(x * 7, y, z * .5, 6), -.1, .9)))(pick(PLANKS, hash2(np.floor((x + P / 2) / B), 5))), (-P / 2, P / 2, -.07, .07, 0, WH + .02), .004)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(y) - .012, hole(x, z)), np.maximum(np.abs(x) - P / 2, np.abs(z - 1.9) - 1.88)), 0x4A2018, (-P / 2, P / 2, -.02, .02, 0, WH), .003)
    for g in (-1, 1): c.box((g * .47, 0, 1.02), (.11, .20, 1.96), white, .025)
    c.box((0, 0, 2.88), (1.10, .24, .13), white, .03); c.box((0, -.02, 1.00), (1.16, .30, .11), white, .03); snowcap(c, -.50, .50, -.15, -.03, 1.10, .07, .03, .012, 7)
    for x in (np.arange(9) + .5) * B - P / 2:
        for z in (.30, 3.45): c.ball((x, -.048, z), (.018, .012, .018), IRON)
@piece('box', 2.4, 2600, *[p for k, p in enumerate(BAY) if k % 5 in (0, 2, 4)])
def _(c):   # new: boxes of evergreen under the slots, outside
    q = wood(WHITE, WHITE2, 8, .5); c.box((0, -.22, .72), (1.00, .27, .24), q, .03); [c.rod((g * .34, -.06, .52), (g * .34, -.30, .74), .028, q) for g in (-1, 1)]; rng = np.random.default_rng(9)
    for i in range(120): x = rng.uniform(-.44, .44); y = rng.uniform(-.09, .09); c.rod((x, -.22 + y, .92), (x + rng.uniform(-.07, .07), -.22 + y * 1.5, 1.01 + rng.uniform(0, .11)), .021, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
    for i in range(8): c.ball((-.40 + .115 * i, -.33 - .02 * (i % 2), .98 + .03 * (i % 3)), .022, BERRY)
    for x in (-.28, .10, .36): c.ball((x, -.21, 1.065), (.16, .10, .040), snowy, .03)
POSTS = [-L + P * k for k in range(6)]
@piece('post', 4, 1700, *[(x, g * HW, 0, 0 if g > 0 else 180) for g in (-1, 1) for x in POSTS])
def _(c):   # built for the left wall: the inside is towards -Y
    c.box((0, -.15, .0), (.26, .26, WH), timb, .035); c.box((0, -.17, .0), (.36, .34, .22), stony(STONES[0], STONES[1], 6), .04)
    c.rod((0, -.20, 2.75), (0, -1.12, WH - .05), .085, timb, k=.02); c.ball((0, -.30, 3.05), (.05, .03, .05), IRON)
@piece('frame', 7, 6500, (0, 0, 0, 0), vox=.0027)
def _(c):
    for g in (-1, 1): c.box((0, g * (HW - .13), WH - .10), (2 * L + .1, .30, .26), timb, .04); c.box((0, g * (HW - .12), .02), (2 * L, .26, .22), timb, .035)
    for x in POSTS:
        c.box((x, 0, WH - .02), (.24, 2 * HW, .26), timb, .04); c.rod((x, 0, WH + .2), (x, 0, WH + RS - .10), .10, timb)
        for g in (-1, 1): c.rod((x, g * 1.5, WH + .2), (x, .12 * g, WH + 1.25), .075, timb)
    c.box((0, 0, WH + RS - .28), (2 * L + .8, .20, .22), timb, .03)
SL = math.degrees(math.atan2(RS, HW + .5)); HALF = HW + .9; SP = HALF / math.cos(math.radians(SL)); MIDZ = WH + RS - math.tan(math.radians(SL)) * HALF / 2
@piece('roof', 7.4, 7600, (0, 0, 0, 0), (0, 0, 0, 180), vox=.0027)
def _(c):   # one slope: shingles and snow above, boards and rafters below
    with c.at((0, -HALF / 2, MIDZ + .02), ax=SL):
        slope(c, L + .5, SP + .04, .60)
        for k in range(18): w = SP / 18; c.box((0, -SP / 2 + (k + .5) * w, -.085), (2 * L + .9, w - .014, .045), wood(TIMB, TIMB2, 4, .3 + .25 * (k % 3)), .012)
        for k in range(11): c.box((-L + 1.3 * k, 0, -.20), (.12, SP - .1, .13), timb, .025)
        for g in (-1, 1): c.box((g * (L + .5), 0, -.17), (.09, SP + .06, .24), white, .03)
    c.box((0, -HALF + .02, WH + RS - math.tan(math.radians(SL)) * HALF - .18), (2 * L + 1.0, .09, .22), white, .03)
    icicles(c, -L - .4, L + .5, -HALF - .02, WH + RS - math.tan(math.radians(SL)) * HALF - .12, .33, .10, .36, .034, 5)
@piece('ridge', 7.4, 900, (0, 0, WH + RS + .13, 0))
def _(c): c.rod((-L - .4, 0, 0), (L + .4, 0, 0), .15, snowy, k=.12)
@piece('portal', 5.4, 7200, (-L, 0, 0, -90), (L, 0, 0, 90), vox=.0026)
def _(c):   # facing -Y: the gable's boards, a white arch over the road, the name
    e = HW + .30; top = lambda x: WH + RS - .10 - np.abs(x) * math.tan(math.radians(SL)); arc = lambda x: 3.05 + .75 * np.sqrt(np.maximum(1 - (x / (HW - .02)) ** 2, 0)); bw = .30
    def d(x, y, z): u = x / bw + .5; h = hash2(np.floor(u), 9); return np.maximum(soft([np.abs(u % 1 - .5) * bw - bw / 2 + .030, np.abs(y + .012 * h) - .040], .022), np.maximum(np.maximum(z - top(x), arc(x) - z), np.abs(x) - e))
    c.P(d, lambda x, y, z: mix(pick(PLANKS, hash2(np.floor(x / bw + .5), 9)), RED2, .5 * ss(noise(x * 7, y, z * .5, 6), -.1, .9)), (-e, e, -.09, .07, 2.9, WH + RS), .004); c.P(lambda x, y, z: np.maximum(np.abs(y) - .015, np.maximum(np.maximum(z - top(x), arc(x) - z), np.abs(x) - e)), 0x4A2018, (-e, e, -.02, .02, 2.9, WH + RS), .003)
    c.line([(x, -.06, float(arc(x)) + .02) for x in np.linspace(-HW + .06, HW - .06, 25)], .095, white, n=2)
    for g in (-1, 1): c.box((g * (HW + .06), -.04, 0), (.34, .28, WH - .1), white, .04); c.box((g * (HW + .06), -.05, .0), (.46, .40, .30), stony(STONES[0], STONES[1], 6), .05); c.ball((g * (HW + .10), -.30, .02), (.40, .24, .11), snowy, .05)
    c.box((0, -.085, 4.02), (3.3, .09, .56), white, .035); c.box((0, -.115, 4.07), (3.14, .06, .46), wood(0x3F6B4A, 0x2A4A33), .025); c.text('MAPLE LANE', (0, -.145, 4.30), .255, WHITE, .025, 'slab'); snowcap(c, -1.6, 1.6, -.13, -.04, 4.57, .07, .03, .012, 6)
@piece('wreath', 3, 2600, *[(g * (L + .07), 0, 5.02, g * 90) for g in (-1, 1)])
def _(c): leaf_wreath(c, .27, 5)
LAMPS = [(g * (L + .16), s * (HW + .06), 2.55, g * 90, 1.35) for g in (-1, 1) for s in (-1, 1)]
@piece('lamp', 1.4, 700, *LAMPS)
def _(c): lantern(c)
@glows('BridgeLamp', 0xFFD79A, 2.4, 1.4, 60, *LAMPS)
def _(c): lantern_flame(c)
@piece('abutment', 5, 3600, (-L + .15, 0, 0, -90), (L - .15, 0, 0, 90), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] > .8) & (np.abs(x) < HW - .3))
def _(c):   # round fieldstones either side of the road's end, down into the bank
    for g in (-1, 1):
        X0 = g * (HW + .12); w = Walls(.62, 1.5)
        with c.at((X0, -.75, 0)): w.footing(c, .02, -1.65)
    c.box((0, -.02, -1.62), (2 * HW - .8, 1.4, 1.56), stony(STONES[0], STONES[1], 4, .6), .05, .01, .01)
# string lights: swagged post to post under each plate, and across at every other post
def swags():
    for g in (-1, 1):
        for a, b in zip(POSTS, POSTS[1:]): yield (a, g * (HW - .34), WH - .22), (b, g * (HW - .34), WH - .22), .30, 6
    for x in POSTS[1:-1:2]: yield (x + .15, -(HW - .34), WH - .22), (x + .15, HW - .34, WH - .22), .52, 14
def on(p, q, s, t): return tuple(a + (b - a) * t - (s * 4 * t * (1 - t) if i == 2 else 0) for i, (a, b) in enumerate(zip(p, q)))
@piece('wire', 7, 5200, (0, 0, 0, 0), vox=.0024)
def _(c):
    for p, q, s, n in swags(): c.line([on(p, q, s, t) for t in np.linspace(0, 1, 9)], .016, 0x2C3A30, n=2); [c.rod(on(p, q, s, (k + .5) / n), tuple(np.array(on(p, q, s, (k + .5) / n)) - (0, 0, .045)), .024, 0x2C3A30) for k in range(n)]
@glows('BridgeBulb', 0xFFCC8C, 3.0, 7, 6400, (0, 0, 0, 0))
def _(c):
    for p, q, s, n in swags(): [c.ball(tuple(np.array(on(p, q, s, (k + .5) / n)) - (0, 0, .085)), (.042, .042, .056), 0) for k in range(n)]
@piece('birds', 1.4, 1700, (POSTS[2], -1.9, WH + .24, 90), (POSTS[3], 2.4, WH + .24, -70))
def _(c):   # new: two robins and a nest up on a tie beam
    for i in range(46): a = i * 2.4; r = .115 + .018 * math.sin(i * 1.7); c.rod((r * math.cos(a), r * math.sin(a), .02 + .05 * (i % 4) / 3), (r * math.cos(a + .9), r * math.sin(a + .9), .035 + .05 * ((i + 2) % 4) / 3), .010, (0x8A6440, 0xA8804E, 0x6A4A2C)[i % 3])
    for x, k in ((.0, 1.0), (.24, .92)):
        with c.at((x, 0, .055 if x == 0 else 0), az=20 * (x > 0)): c.ball((0, 0, .075), (.062 * k, .085 * k, .066 * k), 0x7A6250); c.ball((0, -.040, .068), (.050 * k, .055 * k, .052 * k), 0xD0603A, .012); c.ball((0, -.050, .150), .044 * k, 0x5E4A3E, .012); c.rod((0, -.090, .150), (0, -.118, .147), .010, 0xE8B040, .003); c.rod((0, .075, .085), (0, .150, .110), .022, 0x5E4A3E, .014); [c.ball((g * .028, -.080, .160), .007, 0x1A1614) for g in (-1, 1)]
@piece('drift', 3, 260, *[(gx * (L - .2 - 2.5 * k), g * (HW + .32), 0, 0 if g < 0 else 180, .9) for gx in (-1, 1) for g in (-1, 1) for k in (0,)])
def _(c): drift(c)
VIEWS = {'front': ((-15, -2.0, 2.4), (-6, 0, 2.7)), 'quarter': ((-13, -11, 4.6), (-1, 0, 2.6)), 'side': ((0, -15, 3.0), (0, 0, 2.4)), 'in': ((-5.6, -1.4, 1.5), (6, .8, 2.6)), 'roof_in': ((-2.8, 1.0, 1.7), (.6, -1.4, 4.2)), 'name': ((-11.0, -1.0, 3.2), (-6.5, 0, 4.4)), 'slot': ((-1.6, -8.0, 1.9), (0, -4.6, 1.7)), 'post': ((-2.0, 1.5, 1.7), (.6, 4.6, 2.3))}
if __name__ == '__main__': OUTSIDE.build('clay_bridge', views=VIEWS)
