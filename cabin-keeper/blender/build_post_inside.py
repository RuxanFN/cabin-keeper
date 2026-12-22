"""
The post office's inside in clay: the brass grille and its two windows, the wall of boxes, the sorting case, the stove in the
corner. The same layout the plain one had (post_office.py keeps the glass, the ceiling's collider and the walls); see
clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_post_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

IX, Y0, Y1, FL, CH = 3.32, .18, 5.82, .05, 3.25
DX, DW, SIDE = -1.75, 1.05, ((1, .70, 1.70, 1.0, 2.3), (-1, 4.40, 5.40, 1.0, 2.3))
SHOP = Shop('PostIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-.05, 2.65, .95, 2.45), (DX - DW / 2, DX + DW / 2, FL - .3, 2.87)], SIDE)
SAGE, SAGE2, RED, RED2, NAVY, NAVY2, KRAFT, DARKW, DARKW2, STONE = 0x8FA58A, 0x6A8068, 0xB4342C, 0x842420, 0x34507F, 0x22365A, 0xC39A66, 0x6E452A, 0x462A18, 0x8F959E
CY0, CY1, CX1, CT = 3.55, 4.15, 2.45, 1.08
GY, GZ1, WINS = 3.85, 2.28, ((-1.2, .56), (.4, .56))
PB0, PB1, PZ0, PZ1 = .55, 3.25, .15, 2.3
STX, STY = IX - .42, 2.7
cream, dark, brass, oak = wood(CREAM, 0xDDCFB2, 6, .4), lambda ax=0: grain(DARKW, DARKW2, ax, 30, .5), wood(BRASS, 0x96692A, 14, .5), lambda ax=0: grain(OAK, OAK2, ax, 34, .5)
def behind(x, y, z): return (y > Y1 - .15) & (x < .1) & (x > -2.9) & (z < 2.3) | (x < -IX + .15) & (y > PB0 + .05) & (y < PB1 - .05) & (z < 2.2)

R.bead(SAGE, SAGE2, .92, hide=behind); R.plaster(FL + .90, 0xEFE4CA, 0xDAC9A0, hide=behind)
R.rails((.95, .032, .055, cream), (FL + .07, .07, .045, wood(SAGE2, 0x4E624E)), (CH - .07, .06, .09, cream), hide=behind)
R.casings(cream, t=.12); R.ceiling(0xEFE6D0, 0xCDBE9A, .24); R.planks((0x9A6A42, 0x8A5C38, 0xA87850), 0x5A3A22)

# ---------------------------------------------------------------- the counter, its grille and what stands on it
CM, CL = (CX1 - IX) / 2, CX1 + IX
@piece('counter', 4.6, 5200, (CM, (CY0 + CY1) / 2, 0, 0), vox=.0027)
def _(c):
    c.box((0, 0, FL), (CL, CY1 - CY0, CT - .1), dark(2), .03); c.box((0, 0, FL), (CL + .02, CY1 - CY0 + .06, .11), DARKW2, .025); c.box((0, -.03, CT - .065), (CL + .06, CY1 - CY0 + .16, .065), oak(), .028, .008)
    panels(c, -CL / 2 + .05, CL / 2 - .05, 7, -.302, FL + .16, .72, SAGE, SAGE2); [c.box((-CL / 2 + .05 + k * (CL - .1) / 7, -.30, FL + .10), (.055, .07, .84), dark(2), .02) for k in range(8)]
@piece('gate', 1.2, 700, ((CX1 + IX) / 2, (CY0 + CY1) / 2, 0, 0))
def _(c): c.box((0, 0, FL + .03), (IX - CX1 - .05, .06, .88), dark(2), .02); c.box((0, 0, FL + .90), (IX - CX1 - .05, .11, .05), oak(), .02); [c.box((0, g * .028, FL + .16), (.60, .03, .60), wood(SAGE, SAGE2, 7), .02) for g in (-1, 1)]; [c.ball((-.36, g * .05, .80), .022, BRASS) for g in (-1, 1)]
POSTS = (-IX + .05, -2.0, -.4, 1.2, CX1 - .05)
@piece('grille', 4.6, 9000, (0, GY, 0, 0), vox=.0021)
def _(c):
    c.box((CM, 0, GZ1 - .01), (CL, .15, .15), dark(), .03); c.box((CM, 0, GZ1 + .125), (CL + .05, .20, .04), dark(), .016)
    for px in POSTS: c.box((px, 0, CT - .01), (.11, .11, GZ1 - CT + .02), dark(2), .024); c.ball((px, 0, GZ1 + .20), (.055, .055, .060), BRASS)
    for x, w in WINS: c.box((x, -.005, 1.61), (w + .06, .055, .045), brass, .012); c.box((x, -.10, CT - .006), (w + .10, .22, .030), brass, .010); c.torus((x, 0, 1.655), .20, .013, brass, axis=1, arc=None)
    for a, b in zip(POSTS[:-1], POSTS[1:]):
        c.box(((a + b) / 2, 0, CT + .02), (b - a - .06, .035, .028), brass, .010)
        for x in np.linspace(a, b, round((b - a) / .098) + 1)[1:-1]:
            hole = any(abs(x - wx) < w / 2 + .02 for wx, w in WINS); c.rod((x, 0, 1.63 if hole else CT), (x, 0, GZ1), .0125, brass); c.ball((x, 0, 1.98), .021, brass)
            if not hole: c.ball((x, 0, 1.48), .021, brass)
for (x, w), t in zip(WINS, ('STAMPS', 'PARCELS')):
    piece('sign_' + t.lower(), 1.4, 900, (x, GY - .075, GZ1 + .30, 0))(lambda c, t=t: (c.box((0, .02, -.10), (.80, .05, .21), wood(NAVY, NAVY2, 8), .02), c.text(t, (0, -.006, .005), .115, CREAM, .014), [c.ball((g * .36, -.008, .005), (.016, .008, .016), BRASS) for g in (-1, 1)]))
@piece('garland', 2.2, 2600, *[(-IX + .10 + (k + .5) * 1.425, GY - .115, GZ1 + .09, 0) for k in range(4)])
def _(c):
    L = 1.425; pt = lambda u: (u * L, -.012, -.115 * (1 - (2 * u) ** 2)); rng = np.random.default_rng(5)
    for i, u in enumerate(np.linspace(-.5, .5, 25)): tuft(c, pt(u), .062, 6, i)
    for i, u in enumerate(np.linspace(-.42, .42, 9)): p = pt(u); c.ball((p[0], p[1] - .055, p[2] + rng.uniform(-.03, .03)), .017 if i % 2 else .013, RED if i % 2 else BRASS)
    bow(c, (-.5 * L + .04, -.075, .01), 1.0, RED)
@piece('scale', 1.4, 1100, (1.00, 3.70, CT, 0))
def _(c): c.box((0, 0, 0), (.29, .21, .05), wood(RED, RED2, 14), .016); c.lathe([(0, .05), (.055, .05), (.030, .10), (.028, .20), (0, .20)], brass, r=.006); c.lathe([(0, .205), (.09, .205), (.165, .232), (.160, .242), (0, .225)], brass, r=.004); c.P(lambda x, y, z: soft([np.hypot(x, z - .145) - .070, np.abs(y + .055) - .022], .008), CREAM, (-.08, .08, -.09, -.02, .06, .23), .003); c.torus((0, -.078, .145), .068, .009, BRASS, axis=1); c.rod((0, -.080, .145), (.030, -.080, .180), .005, RED); [c.ball((.050 * math.sin(a), -.078, .145 + .050 * math.cos(a)), .005, INK) for a in np.arange(0, tau, pi / 4)]
piece('bell', 1, 260, (-1.65, 3.68, CT, 0))(lambda c: (c.cyl((0, 0, 0), .050, .013, DARKW, .004), c.lathe([(0, .013), (.044, .013), (.037, .040), (0, .056)], BRASS, r=.004), c.ball((0, 0, .060), .008, BRASS)))
@piece('stamps', 1.2, 1300, (-.74, 3.72, CT, 0))
def _(c):
    c.box((0, 0, 0), (.32, .22, .025), dark(), .008)
    for i in range(4):
        for j in range(3): x, y = (i - 1.5) * .070, (j - 1) * .064; c.box((x, y, .024), (.056, .050, .008), CREAM, .002); c.box((x, y, .029), (.040, .034, .007), (RED, NAVY, 0x3E6B4A, 0xD9A24A, 0x6B4C6F)[(i + 2 * j) % 5], .002); c.ball((x, y, .037), .008, CREAM)
@piece('letters', 1.2, 900, (-2.68, 3.74, CT, 0))
def _(c):
    for k in range(6):
        with c.at((.006 * math.sin(k * 3), .006 * math.cos(k * 2), k * .014), az=11 * math.sin(k * 2)): c.box((0, 0, 0), (.25, .155, .014), (CREAM, 0xE4D8C0, 0xD6E2EE)[k % 3], .004)
    with c.at((.006 * math.sin(15), .006 * math.cos(10), .083), az=11 * math.sin(10)): c.box((.090, .045, 0), (.040, .046, .006), RED, .002); [c.box((-.02, -.01 - j * .025, 0), (.10 - .03 * j, .008, .004), INK, .001) for j in range(2)]; c.torus((.055, .045, .002), .022, .003, INK)
@piece('tree', 1.4, 1200, (2.15, 3.75, CT, 0))
def _(c): c.lathe([(0, 0), (.070, 0), (.090, .12), (.100, .12), (.100, .15), (0, .145)], wood(0xB4633E, 0x8E4A2C, 14), r=.006); [c.P(lambda x, y, z, z0=z0, r=r: smax(np.hypot(x, y) - (r * np.clip(1 - (z - z0) / .24, 0, 1) + .006) * (1 + .10 * np.sin(np.arctan2(y, x) * 9 + z0 * 30)), z0 - z, .01), wood(0x3E7049, 0x27492F, 30, .6), (-.2, .2, -.2, .2, z0 - .01, z0 + .26), .008) for z0, r in ((.15, .165), (.26, .130), (.37, .095))]; [c.ball((r * math.cos(a), r * math.sin(a), z), .014, q) for r, a, z, q in ((.14, -1.2, .20, RED), (.13, -2.2, .22, BRASS), (.10, -1.7, .31, BRASS), (.10, -.6, .33, RED), (.07, -1.3, .42, RED), (.13, 0, .21, BRASS))]; c.ball((0, 0, .61), .026, BRASS)
@piece('postmark', 1, 500, (-.05, 3.98, CT, 160))
def _(c): c.box((0, 0, 0), (.12, .085, .022), INK, .006); c.box((0, 0, .020), (.10, .065, .006), 0x5A3A52, .002); c.lathe([(0, 0), (.026, 0), (.022, .02), (.013, .035), (.022, .085), (0, .10)], DARKW, (.13, .01, 0), r=.004)

# ---------------------------------------------------------------- behind the counter
SX, SY = -1.4, Y1 - .19
@piece('sorting', 3.4, 9000, (SX, SY, 0, 0), vox=.0024, hide=lambda x, y, z, n: y > Y1 - .012)
def _(c):
    c.box((0, 0, FL), (3.2, .36, .90), dark(2), .02); c.box((0, -.03, .945), (3.28, .44, .05), oak(), .02); c.box((0, .16, .98), (3.2, .03, 1.42), DARKW2, .006); c.box((0, -.02, 2.40), (3.32, .40, .07), oak(), .025)
    for k in range(8):
        x = -1.4 + k * .4
        c.box((x, -.18, .64), (.35, .04, .20), wood(SAGE, SAGE2, 8), .015); c.box((x, -.18, .16), (.35, .04, .42), wood(SAGE, SAGE2, 8), .018); [c.torus((x, -.212, z), .022, .008, BRASS, axis=1) for z in (.74, .46)]
    for z in np.arange(1.17, 2.38, .2): c.box((0, 0, z), (3.18, .32, .024), oak(), .007)
    for k in range(13): c.box((-1.587 + k * .2645, 0, .98), (.026, .32, 1.44), oak(2), .008)
MAIL = {k: [] for k in range(5)}; rng = np.random.default_rng(3)
for r in range(6):
    for k in range(12):
        if rng.random() < .72: MAIL[int(rng.integers(5))].append((SX - 1.587 + (k + .5) * .2645, SY - .03, (.996 if r == 0 else 1.194 + (r - 1) * .2) + .001, 0))
for k, p in MAIL.items():
    @piece('mail%d' % k, 1, 220, *p)
    def _(c, k=k):
        rng = np.random.default_rng(k)
        for j in range(2 + k % 3):
            with c.at((rng.uniform(-.012, .012), .06 - j * .042, 0), ax=-9, ay=rng.uniform(-3, 3)): c.box((0, 0, 0), (.20, .010, .125), (CREAM, 0xD6E2EE, 0xEED6C6, 0xE8D49A)[(k + j) % 4], .003); (c.box((.070, -.006, .080), (.032, .006, .034), (RED, NAVY, 0x3E6B4A)[(j + k) % 3], .002), c.box((-.02, -.006, .045), (.08, .005, .010), INK, .001)) if j == 1 + k % 3 else None
SHX, SHZ = (.6, 3.24), (.27, .97, 1.67, 2.37)
@piece('parcelshelf', 2.8, 2600, (sum(SHX) / 2, Y1 - .235, 0, 0), vox=.0028, hide=lambda x, y, z, n: y > Y1 - .012)
def _(c): shelves(c, SHX[1] - SHX[0], .45, SHZ, 2.40, 3, DARKW, DARKW2, back=wood(0x8A6848, 0x5E4228, 6, .5), top=False)
PARC, rng = {k: [] for k in range(7)}, np.random.default_rng(6); DIM = ((.30, .26, .20), (.40, .30, .16), (.24, .24, .26), (.34, .28, .28), (.46, .16, .12), (.28, .26, .14), (.22, .20, .20))
for i, z in enumerate(SHZ):
    for a, b in ((SHX[0] + .06, sum(SHX) / 2 - .04), (sum(SHX) / 2 + .04, SHX[1] - .06)):
        t = a
        for k in rng.permutation(7):
            w, h = DIM[k][0], DIM[k][2]
            if t + w < b: PARC[k].append((t + w / 2, Y1 - .27, z, rng.uniform(-4, 4))); t += w + rng.uniform(.03, .08); (PARC[6].append((t - w / 2 - .05, Y1 - .27, z + h, 9)) if h < .17 and k != 4 and rng.random() < .8 and i < 3 else None)
PARC[3] += [(2.55, 5.10, FL, -14, 1.35)]; PARC[1] += [(2.57, 5.10, FL + .376, 8, 1.1)]; PARC[6] += [(2.52, 5.08, FL + .548, 30)]
def parcel(c, k):
    w, d, h = DIM[k]; q = (KRAFT, 0xB08A5A, 0xD0AE7C, KRAFT, 0xE6DAC0, 0xB08A5A, RED)[k]; t = 0xE8D9B4 if k != 6 else CREAM
    if k == 4: c.rod((-w / 2 + .06, 0, .06), (w / 2 - .06, 0, .06), .060, wood(q, 0xC9B890, 10)); [c.torus((x, 0, .06), .060, .007, RED, axis=0) for x in (-.12, .12)]; return
    c.box((0, 0, 0), (w, d, h), wood(q, 0x8A6638 if k != 6 else RED2, 9, .3), .014); c.rod((-w / 2, 0, h + .001), (w / 2, 0, h + .001), .006, t); c.rod((w * .05, -d / 2, h + .001), (w * .05, d / 2, h + .001), .006, t); [c.rod((g * (w / 2 + .001), 0, 0), (g * (w / 2 + .001), 0, h), .006, t) for g in (-1, 1)]; c.rod((w * .05, -d / 2 - .001, 0), (w * .05, -d / 2 - .001, h), .006, t); bow(c, (w * .05, 0, h + .012), .42, t)
    if k != 6: c.box((-w * .23, -d / 2, h * .28), (w * .34, .010, h * .40), CREAM, .003); c.box((-w * .23, -d / 2 - .004, h * .42), (w * .20, .008, h * .06), INK, .001); c.box((w * .33, -d / 2, h * .55), (.036, .010, .040), (RED, NAVY, 0x3E6B4A)[k % 3], .002)
for k, p in PARC.items(): piece('parcel%d' % k, 1.1, 460, *p)(lambda c, k=k: parcel(c, k))
@piece('sack', 1.6, 1500, (1.22, 4.95, FL, 0), (1.82, 5.05, FL, 70, .86))
def _(c):
    q = wood(0xD6C196, 0xA98E5C, 9, .5); c.P(lambda x, y, z: smin(ell(x, y, z, (0, 0, .25), (.27, .23, .29)), ell(x, y, z, (.02, 0, .52), (.13, .12, .16)), .10) - .008 * noise(x, y, z, 9) + np.maximum(0, .02 - z), q, (-.32, .32, -.28, .28, 0, .70), .01); c.P(lambda x, y, z: smax(np.abs(np.hypot(x - .02, y) - .055 - .35 * (z - .64)) - .014 - .010 * np.sin(np.arctan2(y, x - .02) * 7), np.abs(z - .70) - .065, .01), q, (-.12, .16, -.14, .14, .62, .78), .012); c.torus((.02, 0, .635), .082, .017, RED); c.text('MAIL', (0, -.225, .27), .125, NAVY, .014)
@piece('stool', 1.3, 900, (-1.2, 4.55, FL, 20))
def _(c): c.cyl((0, 0, .62), .185, .055, oak(), .02); [c.rod((.11 * math.cos(a), .11 * math.sin(a), .63), (.17 * math.cos(a), .17 * math.sin(a), 0), .020, dark(2), .016) for a in np.arange(.4, 6.4, pi / 2)]; c.torus((0, 0, .24), .150, .012, dark())
@piece('cap', 1.1, 800, (.38, Y1 - .07, 2.10, 0))
def _(c):   # new: the clerk's cap and bag on a peg between the case and the shelves
    c.rod((0, .07, 0), (0, -.05, .02), .014, DARKW); c.ball((0, -.05, .022), .024, BRASS); c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.09, .05), (.125, .105, .085)), -.02 - z, .01), wood(NAVY, NAVY2, 14), (-.15, .15, -.22, .03, -.03, .15), .005); c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.17, -.005), (.105, .080, .020)), y + .13, .01), INK, (-.12, .12, -.27, -.11, -.03, .02), .004); c.torus((0, -.09, .005), .112, .012, INK, flat=1.6); c.ball((0, -.192, .05), (.022, .010, .022), BRASS)
    c.line([(-.03, -.03, .0), (-.10, -.045, -.25), (-.13, -.05, -.45)], .012, 0x8A5232); c.line([(.03, -.03, .0), (.10, -.045, -.25), (.13, -.05, -.45)], .012, 0x8A5232); c.box((0, -.055, -.72), (.32, .12, .28), wood(0xA9683E, 0x7A4628, 12), .03); c.box((0, -.118, -.60), (.31, .025, .17), wood(0x9A5C36, 0x7A4628, 12), .02); c.ball((0, -.136, -.57), (.022, .010, .022), BRASS)

# ---------------------------------------------------------------- the customers' side
BN, BM = 12, 9; BW, BH = (PB1 - PB0) / BN, (PZ1 - PZ0) / BM
@piece('boxcase', 3.0, 3600, (-IX, (PB0 + PB1) / 2, 0, 90), vox=.0027, hide=lambda x, y, z, n: y > -.012)
def _(c):
    L = PB1 - PB0; c.box((0, -.16, FL), (L + .16, .32, PZ1), dark(2), .02); c.box((0, -.20, PZ1 + .035), (L + .28, .42, .11), dark(), .035); c.box((0, -.18, FL), (L + .22, .37, .12), DARKW2, .025); c.box((0, -.19, PZ1 + .14), (L * .5, .06, .16), wood(NAVY, NAVY2, 8), .02); c.text('MAPLEWOOD P.O.', (0, -.222, PZ1 + .215), .085, BRASS, .012)
PBX = {k: [] for k in range(3)}; rng = np.random.default_rng(8)
for i in range(BN):
    for j in range(BM): PBX[int(rng.choice(3, p=(.5, .35, .15)))].append((-IX + .315, PB0 + (i + .5) * BW, PZ0 + (j + .5) * BH, 90))
for k, p in PBX.items():
    @piece('pobox%d' % k, 1, 170, *p)
    def _(c, k=k):   # a little brass door: a window, a dial; some with mail waiting
        w, h = BW - .022, BH - .022; c.box((0, -.012, -h / 2), (w, .032, h), wood((BRASS, 0xBF8E3E, BRASS)[k], 0x96692A, 16, .5), .010); c.box((0, -.026, .012), (w * .62, .012, h * .34), 0x2A2420, .004); c.box((.008, -.029, .016), (w * .42, .010, h * .24), CREAM, .002) if k else None; c.box((.040, -.033, .038), (.018, .006, .020), RED, .001) if k == 2 else None; c.cyl((0, 0, 0), .001, .001, BRASS); c.ball((0, -.032, -.052), (.020, .012, .020), 0x6E4A20); c.ball((0, -.042, -.052), (.010, .008, .010), BRASS)
@piece('clock', 1.3, 800, (-IX, (PB0 + PB1) / 2, 2.85, 90))
def _(c): clock(c, .20, 0x8A5C3A)
DC = (DX + DW / 2 - .05) / 2
@piece('desk', 1.5, 1700, (DC, 0, 0, 0))
def _(c):
    with c.at((0, .48, 1.02), ax=-10): c.box((0, 0, -.02), (.86, .50, .045), oak(), .015); c.box((0, .240, .02), (.84, .025, .025), dark(), .008)
    c.box((0, .245, 1.085), (.86, .12, .045), oak(), .015)
    for g in (-1, 1): c.box((g * .37, .29, FL), (.055, .055, 1.05), dark(2), .015); c.box((g * .37, .66, FL), (.055, .055, .92), dark(2), .015); c.box((g * .37, .47, .22), (.04, .36, .05), dark(1), .012)
    c.box((0, .47, .23), (.72, .05, .045), dark(), .012); c.cyl((-.28, .245, 1.128), .038, .055, 0x2E3A5E, .010); c.cyl((-.28, .245, 1.18), .022, .014, INK, .004); c.rod((-.28, .245, 1.18), (-.21, .215, 1.34), .006, CREAM); c.ball((-.205, .212, 1.355), (.018, .010, .045), 0xF4F0E6)
    with c.at((.08, .47, 1.045), ax=-10):
        for k in range(4):
            with c.at((.012 * k, -.006 * k, k * .007), az=5 * k - 6): c.box((0, 0, 0), (.22, .29, .007), CREAM, .002)
        with c.at((.036, -.018, .029), az=9): [c.box((-.02, .08 - j * .04, 0), (.13, .008, .003), 0x8A8478, .001) for j in range(5)]
NX = (-IX + DX - DW / 2 - .12) / 2
@piece('notices', 1.3, 1800, (NX, Y0, 1.62, 180))
def _(c):
    frame(c, .84, .68, wood(0xC2935F, 0x9A6E40, 30, .6), DARKW, DARKW2)
    for x, z, w, h, a, q, t in ((-.24, .13, .20, .24, 5, CREAM, 'LOST'), (.02, .15, .22, .20, -4, 0xE8D49A, 'FOUND'), (.25, .12, .18, .25, 3, 0xD6E2EE, 0), (-.25, -.15, .19, .20, -6, 0xEED6C6, 0), (-.02, -.14, .20, .26, 2, CREAM, 'DANCE'), (.23, -.17, .21, .18, 7, 0xE8D49A, 0)):
        with c.at((x, -.026, z), ay=a): c.box((0, 0, -h / 2), (w, .009, h), q, .002); c.text(t, (0, -.004, h * .27), .046, RED, .005) if t else None; [c.box((0, -.005, h * .08 - j * .035), (w * (.7 - .15 * (j % 2)), .004, .008), 0x8A8478, .001) for j in range(4)]; c.ball((0, -.010, h / 2 - .016), .013, RED if q != 0xE8D49A else NAVY)
@piece('bench', 1.8, 2000, (IX - .02, 1.2, FL, -90))
def _(c):
    for y, z, h, t in ((-.13, .39, .045, .14), (-.29, .39, .045, .14), (-.03, .56, .11, .04), (-.03, .73, .11, .04)): c.box((0, y, z), (1.2, t, h), oak(), .014)
    for x in (-.52, .52): c.box((x, -.33, 0), (.06, .06, .40), dark(2), .016); c.box((x, -.035, 0), (.06, .06, .86), dark(2), .016); c.box((x, -.18, .34), (.055, .32, .05), dark(1), .014)
    for x, q, q2 in ((-.29, RED, RED2), (.30, 0x3E6B4A, 0x2A4C34)): c.box((x, -.20, .430), (.50, .33, .085), check(q, CREAM, .05, (0, 1)), .038, .008, .008); c.ball((x, -.20, .512), (.014, .014, .008), CREAM)
@piece('stove', 1.7, 3600, (STX, STY, FL, -90), vox=.0026)
def _(c):   # iron, bow legs, a glowing door facing the room
    irn = wood(0x3E3C40, 0x28262A, 12, .5); c.P(lambda x, y, z: soft([np.abs(x) - .23, np.abs(y) - .18, np.abs(z - .45) - .21], .06) + .018 * bump(np.abs(z - .47), .16, .02), irn, (-.32, .32, -.29, .29, .18, .76), .006); c.box((0, 0, .715), (.64, .58, .05), irn, .022); c.box((0, 0, .175), (.62, .56, .045), irn, .02)
    for g in (-1, 1): [c.line([(g * .25, h * .21, .20), (g * .29, h * .25, .12), (g * .26, h * .22, .01)], .030, irn, .024) for h in (-1, 1)]
    c.box((0, -.255, .27), (.44, .05, .36), irn, .03); c.box((0, -.275, .33), (.32, .035, .23), 0xE8762C, .02); [c.box((x, -.292, .32), (.020, .022, .25), irn, .008) for x in (-.08, 0, .08)]; c.box((0, -.292, .435), (.34, .020, .018), irn, .007); c.ball((.19, -.300, .45), .022, BRASS); [c.torus((x, 0, .765), .10, .010, irn) for x in (-.13, .13)]
    c.cyl((0, .10, .76), .098, .05, irn, .015); c.cyl((0, .10, .78), .072, CH - FL - .80, irn, .004); c.cyl((0, .10, CH - FL - .07), .115, .05, irn, .015); c.torus((0, .10, 1.55), .076, .014, irn)
@piece('kettle', 1.1, 900, (STX - .08, STY - .16, FL + .775, -35))
def _(c): q = wood(0xC63A30, 0x93261F, 14); c.lathe([(0, 0), (.105, 0), (.118, .05), (.085, .125), (.040, .145), (0, .148)], q, r=.008); c.line([(-.09, 0, .055), (-.15, 0, .085), (-.175, 0, .135)], .022, q, .013); c.ball((0, 0, .160), .016, INK); c.torus((0, 0, .150), .085, .010, INK, axis=1, arc=None)
@piece('hearth', 1.6, 1000, (IX - .48, STY, FL, 0))
def _(c): c.P(lambda x, y, z: soft([np.abs(x) - .47, np.abs(y) - .47, np.abs(z - .010) - .026], .012) + .014 * np.maximum(bump(np.abs((x / .235 + .5 * (np.floor(y / .235) % 2)) % 1 - .5), .5, .07), bump(np.abs((y / .235) % 1 - .5), .5, .07)), lambda x, y, z: mix(pick((0x8F959E, 0x7D848E, 0xA0A4A8), hash2(np.floor(x / .235 + .5 * (np.floor(y / .235) % 2)), np.floor(y / .235))), 0x5A5C60, .8 * np.maximum(bump(np.abs((x / .235 + .5 * (np.floor(y / .235) % 2)) % 1 - .5), .5, .07), bump(np.abs((y / .235) % 1 - .5), .5, .07))), (-.48, .48, -.48, .48, -.02, .04), .004)
@piece('logs', 1.3, 1500, (IX - .27, 2.00, FL, 0))
def _(c):
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .175 - .10 * z) - .014 - .008 * np.sin(np.arctan2(y, x) * 14) * np.sin(z * 90), np.abs(z - .13) - .13, .008), wood(0xC79A5C, 0x8E6632, 22, .6), (-.24, .24, -.24, .24, -.01, .28), .008); c.cyl((0, 0, 0), .17, .02, 0x8E6632); c.torus((0, 0, .26), .202, .018, 0xA87A42)
    for x, y, z, a in ((-.08, 0, .20, 8), (.08, .01, .20, -6), (0, -.01, .32, 3)):
        with c.at((x, y, z), az=a): c.rod((0, -.17, 0), (0, .17, 0), .062, wood(0x7A5638, 0x4A3220, 24, .7), .056, .012); [c.rod((0, g * .165, 0), (0, g * .180, 0), .046, 0xE0B97C) for g in (-1, 1)]
def picture(c, f): frame(c, .44, .52, 0x9FC0D6, DARKW, DARKW2); f(c)
def peak(c): c.slab([(-.17, -.20), (-.17, -.06), (-.05, .09), (.03, .0), (.09, .06), (.17, -.05), (.17, -.20)], .014, wood(0x4E6A80, 0x34506A, 14), (0, -.028, 0), .004); c.slab([(-.085, .045), (-.05, .09), (-.015, .045), (-.045, .06)], .010, 0xF4F2EC, (0, -.034, 0), .003); c.slab([(-.17, -.20), (.17, -.20), (.17, -.13), (-.17, -.11)], .014, 0xF4F2EC, (0, -.036, 0), .004); c.ball((.10, -.026, .15), (.030, .006, .030), 0xF4E8C0)
def plane(c): c.ball((0, -.034, .03), (.12, .016, .032), RED); c.box((-.01, -.040, .05), (.16, .014, .018), CREAM, .006); c.slab([(-.12, .03), (-.15, .09), (-.10, .05)], .012, RED, (0, -.034, 0), .003); c.ball((.125, -.036, .03), (.010, .010, .045), INK); [c.ball((x, -.030, z), (r, .008, r * .4), CREAM) for x, z, r in ((-.08, -.10, .07), (.08, -.14, .06), (.08, .14, .05))]; c.text('AIR MAIL', (0, -.024, -.175), .040, NAVY, .005)
piece('picture0', 1, 800, (IX, 3.22, 1.75, -90))(lambda c: picture(c, peak)); piece('picture1', 1, 800, (DC, Y0, 1.80, 180))(lambda c: picture(c, plane))
@piece('map', 1.7, 1800, (IX, 4.90, 1.72, -90))
def _(c):   # new: the valley's round, every stop with its pin
    frame(c, 1.10, .80, wood(0xE9D9AE, 0xC9B37C, 8, .5), DARKW, DARKW2); c.text('THE ROUND', (0, -.022, .295), .070, NAVY, .007); c.line([(-.46, -.026, .10), (-.25, -.026, .02), (-.05, -.026, .10), (.20, -.026, -.02), (.46, -.026, .04)], .014, 0x6FA3C0); c.ball((.22, -.024, -.16), (.13, .006, .07), 0x6FA3C0)
    for x, z in ((-.36, .19), (-.28, .22), (-.20, .18), (.34, .18), (.42, .15)): c.slab([(-.055, -.04), (.055, -.04), (0, .06)], .010, 0x7E8A78, (x, -.024, z), .003)
    P = [(-.40, -.22), (-.22, -.12), (-.08, -.20), (.02, -.04), (.12, .12), (.30, .06), (.42, -.06)]
    for a, b in zip(P[:-1], P[1:]): [c.box((a[0] + (b[0] - a[0]) * t, -.024, a[1] + (b[1] - a[1]) * t), (.018, .006, .008), RED, .001) for t in np.arange(.15, .95, .16)]
    for i, p in enumerate(P): c.ball((p[0], -.040, p[1]), .017, (RED, NAVY, BRASS)[i % 3])
@piece('santa', 1.4, 1500, (-.62, 3.20, FL, 0))
def _(c):   # new: letters to the North Pole
    q = wood(RED, RED2, 9); c.box((0, 0, .05), (.36, .30, .56), q, .03); c.P(lambda x, y, z: smax(np.hypot(x, z - .60) - .18, np.abs(y) - .15, .02), q, (-.19, .19, -.16, .16, .59, .80), .02); c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.01, .785), (.17, .14, .055)) - .004 * noise(x, y, z, 14), .755 - z, .01), 0xF4F2EC, (-.19, .19, -.17, .15, .74, .85), .01); c.box((0, -.152, .60), (.24, .02, .030), INK, .006); c.box((0, -.160, .635), (.26, .03, .022), BRASS, .008); c.box((0, -.152, .28), (.28, .014, .24), CREAM, .010); c.text('NORTH', (0, -.158, .45), .070, 0x3E6B4A, .008); c.text('POLE', (0, -.158, .35), .078, 0x3E6B4A, .008)
    [c.box((x, y, 0), (.05, .05, .07), DARKW2, .012) for x in (-.14, .14) for y in (-.11, .11)]
    with c.at((.03, -.165, .60), ax=20, ay=8): c.box((0, 0, .0), (.17, .008, .10), CREAM, .002); c.box((.05, -.005, .055), (.03, .005, .03), RED, .001)
@piece('spinner', 1.8, 2600, (2.25, .95, FL, 0))
def _(c):
    c.lathe([(0, 0), (.20, 0), (.19, .025), (.03, .05), (0, .05)], IRON, r=.008); c.rod((0, 0, .02), (0, 0, 1.58), .015, IRON); c.ball((0, 0, 1.60), .032, BRASS)
    for t in range(3):
        z = .66 + t * .30; [c.torus((0, 0, z + d), .115, .007, IRON) for d in (.0, .20)]
        for k in range(8):
            with c.at((0, 0, z), az=k * 45 + t * 12):
                with c.at((0, -.128, .008), ax=-7): h = (0x9FC0D6, 0xE0A23A, 0x7FA35A, 0xD9534F, 0x34507F, 0x8A6AA0)[(k * 5 + t) % 6]; c.box((0, 0, 0), (.092, .008, .185), CREAM, .002); c.box((0, -.004, .016), (.076, .006, .150), h, .002); (c.slab([(-.032, .022), (.032, .022), (0, .11)], .006, 0xF4F2EC, (0, -.008, 0), .002) if (k + t) % 3 == 0 else c.ball((.008, -.008, .11), (.020, .005, .020), 0xF4E8C0))
    with c.at((0, 0, 1.38), az=0): c.box((0, 0, .0), (.30, .018, .11), wood(NAVY, NAVY2, 10), .010); c.text('CARDS', (0, -.009, .056), .062, CREAM, .008)
@piece('rug', 2.2, 1500, (DX, 1.25, FL, 0))
def _(c):
    e = lambda x, y: np.hypot(x, y / 1.35); c.P(lambda x, y, z: smax(e(x, y) - .60, np.abs(z - .006) - .012 + .005 * bump(np.abs((e(x, y) / .10) % 1 - .5), .5, .08) - .002 * np.sin(np.arctan2(y, x) * 60 + 3 * np.floor(e(x, y) / .1)), .008), lambda x, y, z: mix(pick((0xE9DFC8, 0x3E6B4A, 0x9E3B33, 0xE9DFC8, 0x3E6B4A, 0x9E3B33, 0x9E3B33), (np.floor(e(x, y) / .10) + .5) / 7), 0x3A3028, .55 * bump(np.abs((e(x, y) / .10) % 1 - .5), .5, .07)), (-.63, .63, -.84, .84, -.015, .03), .004)
LAMPS = [(x, y, CH - .010, 0) for x, y in ((-1.0, 1.9), (1.4, 1.9), (-1.0, 4.95))]
piece('lamp', 1.4, 900, *LAMPS)(lambda c: pendant(c, .52, 0x2F6A50))
glows('PostBulb', 0xFFE0A8, 3.0, 1.4, 160, *LAMPS)(lambda c: c.ball((0, 0, -.63), (.055, .055, .062), 0))
glows('PostEmber', 0xFF7A2A, 1.6, 1.4, 60, (STX, STY, FL, -90))(lambda c: [c.box((x, -.290, .345), (.052, .010, .085), 0, .004) for x in (-.115, -.04, .04, .115)])

def solids():
    B = [R.floor(), (CM, (CY0 + CY1) / 2 - .02, FL, CL, .62, CT - FL), (CM, GY, CT, CL, .12, GZ1 + .1 - CT), ((CX1 + IX) / 2, (CY0 + CY1) / 2, FL, IX - CX1 - .05, .08, .95), (SX, SY, FL, 3.2, .36, 2.4), (sum(SHX) / 2, Y1 - .235, FL, SHX[1] - SHX[0], .45, 2.35)]
    B += [(-IX + .16, (PB0 + PB1) / 2, FL, .32, PB1 - PB0 + .14, 2.35), (DC, .46, FL, .84, .46, 1.0), (IX - .20, 1.2, FL, .38, 1.2, .47), (STX, STY, FL, .52, .58, .76), (IX - .27, 2.0, FL, .38, .38, .32), (2.25, .95, FL, .28, .28, 1.5), (-.62, 3.20, FL, .36, .30, .8), (1.22, 4.95, FL, .48, .42, .7), (1.82, 5.05, FL, .40, .42, .6), (2.55, 5.10, FL, .46, .38, .5), (-1.2, 4.55, FL, .34, .34, .67)]
    return boxes('PostInside-colonly', B)
VIEWS = {'in': ((-1.6, .6, 1.9), (.3, 4.2, 1.4)), 'left': ((.6, 2.2, 1.9), (-3.3, 1.9, 1.3)), 'right': ((-.6, 2.0, 1.9), (3.3, 1.9, 1.1)), 'counter': ((-.4, 2.5, 1.8), (-.2, 3.8, 1.35)), 'behind': ((2.0, 4.5, 2.0), (-1.6, 5.6, 1.4)), 'back2': ((-.6, 4.4, 1.9), (2.4, 5.6, 1.0)), 'front': ((.2, 3.3, 2.0), (-.6, 0, 1.4)), 'stove': ((1.5, 2.3, 1.6), (2.9, 2.6, .6)), 'cards': ((1.3, 2.0, 1.7), (2.4, .8, 1.0)), 'boxes': ((-2.2, 1.6, 1.6), (-3.3, 2.0, 1.4))}
if __name__ == '__main__': SHOP.build('clay_post_in', None, solids, views=VIEWS)
