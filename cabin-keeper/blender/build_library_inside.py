"""
The library's inside in clay: the coffered reading room, books up the walls, the two long tables with their green lamps, the
circulation desk. The same layout the plain one had (town_map.py's library_bld keeps the glass, the ceiling's collider and the
walls); see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_library_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

IX, Y0, Y1, FL, CH = 5.78, .22, 8.78, .35, 4.85
Z0, Z1, T, DW = FL + .9, FL + 3.6, .22, 1.7
SIDES = tuple((g, a, b, Z0, Z1) for g in (-1, 1) for a, b in ((1.6, 2.9), (5.4, 6.7)))
SHOP = Shop('LibraryIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-5.1, -3.7, Z0, Z1), (-DW / 2, DW / 2, FL - .3, FL + 3.3), (3.7, 5.1, Z0, Z1)], SIDES)
D1, D2, M1, M2, RED, RED2, GOLD, LEATHER, LEATHER2 = 0x5E3C26, 0x3C2416, 0x8A5C38, 0x5E3A22, 0x8E2F2A, 0x64201D, 0xC9A050, 0x3F6144, 0x27402C
BOOKC = (0x8A302A, 0x2F4F78, 0x44663F, 0x94713C, 0x643F66, 0xC9A86A, 0x36302E, 0xA5532F, 0xD8CDB2, 0x4A7080)
dark, oak, brass = lambda ax=0: grain(D1, D2, ax, 26, .5), lambda ax=0: grain(M1, M2, ax, 28, .5), wood(BRASS, 0x96692A, 14, .5)
STOP, BTOP = FL + 2.62, FL + 3.02; UNITS = [(g, a, b) for g in (-1, 1) for a, b in ((.45, 1.45), (3.05, 5.25), (6.85, 8.36))]
def behind(x, y, z): return (y > Y1 - .12) & (z < BTOP) | (np.abs(x) > IX - .12) & (z < STOP - .05) & np.any([(y > a + .05) & (y < b - .05) for g, a, b in UNITS[:3]], 0)

# ---------------------------------------------------------------- the room
R.bead(D1, D2, .95, w=.24, tris=7000, hide=behind); R.skin('plaster', FL + .93, CH, lambda u, z: .032 + .005 * noise(u, z * 0, z, 3), lambda u, z: mix(paint(len(u), 0xF0E6CE), 0xDCCBA4, .45 * ss(noise(u, z * 0, z, 2.4), -.1, 1)), 6000, hide=behind)   # thick: the room is big, and a thinner skin came out with holes
R.rails((FL + .95, .035, .065, dark()), (FL + .08, .08, .05, dark()), (CH - .30, .035, .05, oak()), hide=behind)
R.casings(oak(2), t=.12); R.planks((0x9A6E46, 0x8C6040, 0xA87C54), 0x5A3A22, n=4)
@piece('ceiling', 11, 700, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c): c.box((0, (Y0 + Y1) / 2, CH - .02), (2 * IX, Y1 - Y0, .06), shade(0xEFE4C8, 0xD8C8A2, 1.6, .4), .01)
BX, BY = (-3.85, -1.9, 0, 1.9, 3.85), tuple(np.arange(Y0 + 1.45, Y1 - .3, 1.45))
@piece('coffer_x', 9, 700, *[(0, y, CH - .20, 0) for y in BY], vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .6)
def _(c): c.box((0, 0, 0), (2 * IX, .19, .20), oak(0), .035, .008, .002)
@piece('coffer_y', 7, 600, *[(x, (Y0 + Y1) / 2, CH - .19, 0) for x in BX], vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .6)
def _(c): c.box((0, 0, 0), (.19, Y1 - Y0, .19), oak(1), .035, .008, .002)
@piece('cornice', 10, 2200, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: (R.inn(x, y) < .004) | (n[:, 2] > .6))
def _(c): R.band(c, CH - .13, .12, .15, oak(0)); R.band(c, CH - .25, .04, .09, dark(0))
@piece('boss', 1.2, 240, *[(x, y, CH - .20, 0) for x in BX for y in BY])
def _(c): c.lathe([(0, -.05), (.03, -.04), (.075, .0), (0, .0)], wood(GOLD, 0x8A6420, 20, .5), r=.008)
@piece('runner', 4, 700, (0, 3.3, FL + .003, 0), vox=.0024, hide=lambda x, y, z, n: n[:, 2] < -.5)
def _(c):
    e = lambda x, y: np.minimum(.70 - np.abs(x), 2.8 - np.abs(y))
    c.box((0, 0, 0), (1.4, 5.6, .022), lambda x, y, z: mix(mix(paint(len(x), RED), RED2, .5 * ss(np.sin(x * 14) * np.sin(y * 14), .3, .6)), 0xD0AE6C, ((e(x, y) > .06) & (e(x, y) < .12)).astype(float) + ((np.abs(x) + np.abs((y + .7) % 1.4 - .7) < .16) & (np.abs(x) + np.abs((y + .7) % 1.4 - .7) > .10)).astype(float)), .01)
LAMPS = [(x, y, CH, 0) for x, y in ((-2.9, 2.6), (2.9, 2.6), (-2.9, 4.6), (2.9, 4.6), (0, 6.3), (0, 1.8))]
@piece('pendant', 1.6, 600, *LAMPS)
def _(c): c.lathe([(0, -.24), (.07, -.24), (.09, -.19), (0, -.19)], brass, r=.008); c.rod((0, 0, -.2), (0, 0, -1.0), .012, brass); c.lathe([(0, -1.07), (.085, -1.07), (.065, -1.0), (.03, -.96), (0, -.96)], brass, r=.008); c.torus((0, 0, -1.19), .175, .011, brass); c.ball((0, 0, -1.365), (.022, .022, .03), brass)
@glows('LibraryGlobe', 0xFFEBC4, 1.7, 1.6, 200, *LAMPS)
def _(c): c.ball((0, 0, -1.2), (.165, .165, .155), 0)

# ---------------------------------------------------------------- books: a few runs, stood again and again along the shelves
def run_(seed, L, room=.34):
    """A run of books L metres long: (x, width, height, depth, colour, lean)."""
    rng = np.random.default_rng(seed); x, out = .004, []
    while x < L - .035:
        if rng.random() < .05: x += rng.uniform(.03, .07); continue
        w = min(rng.uniform(.034, .064), L - x - .003); out.append((x + w / 2, w - .003, rng.uniform(.21, room - .02), rng.uniform(.17, .22), BOOKC[int(rng.integers(len(BOOKC)))], rng.random())); x += w
    return out
def stand(c, books, dep=.25):
    for x, w, h, d, q, t in books:
        c.box((x, dep / 2 - d / 2 - .03, 0), (w, d, h), q, .012); g = GOLD if t < .6 else 0xE8DEC4
        for z in ((h * .80, h * .16) if t < .5 else (h * .62,)): c.box((x, dep / 2 - d - .031, z), (w * .84, .006, .014 if t < .5 else .055), g, .002)
RL, NR = .44, 6; SPOTS = {k: [] for k in range(NR)}; rng = np.random.default_rng(5)
SHZ = [FL + .1 + k * .42 for k in range(6)]; BZS = [FL + .1 + k * .42 for k in range(7)]
def lay(at, along, L, z, yaw):   # as many runs as fit in L metres, the slack left as gaps
    n = int(L / RL); gap = (L - n * RL) / max(n, 1); last = -1
    for i in range(n):
        k = int(rng.integers(NR)); k = (k + 1) % NR if k == last else k; last = k; t = i * (RL + gap); SPOTS[k].append((at[0] + along[0] * t, at[1] + along[1] * t, z, yaw))
for g, a0, b0 in UNITS:
    for a, b in ((a0, (a0 + b0) / 2), ((a0 + b0) / 2, b0)) if b0 - a0 > 2 else ((a0, b0),):   # the long case has a post in its middle
        for z in SHZ: lay((g * (IX - .175), b - .03 if g > 0 else a + .03), (0, -g), b - a - .06, z, -90 * g)
BPOST = np.linspace(-IX + .02, IX - .02, 7)
for a, b in zip(BPOST[:-1], BPOST[1:]):
    for z in BZS: lay((a + .03, Y1 - .19), (1, 0), b - a - .06, z, 0)
for k, v in SPOTS.items():
    piece('books%d' % k, 1.5, 420, *v, vox=.0030, hide=lambda x, y, z, n: (n[:, 2] < -.5) | (y > .06))(lambda c, k=k: stand(c, run_(k + 1, RL)))
def case(c, L, top, dep, zs, posts):
    with c.at((0, 0, FL)): shelves(c, L, dep, [z - FL for z in zs], top - FL, posts, M1, M2, back=wood(D1, D2, 5)); c.box((0, -.01, top - FL), (L + .12, dep + .10, .075), oak(0), .025); c.box((0, -dep / 2 + .02, 0), (L - .04, .03, .09), dark(0), .01)
for i, (a, b) in enumerate(((.45, 1.45), (3.05, 5.25), (6.85, 8.36))):
    piece('case%d' % i, 3.6, 1500, *[(g * (IX - .18), (a + b) / 2, 0, -90 * g) for g in (-1, 1)], hide=lambda x, y, z, n: y > .165)(lambda c, L=b - a, i=i: case(c, L, STOP, .36, SHZ, 3 if i == 1 else 2))
@piece('case_back', 9, 4200, (0, Y1 - .19, 0, 0), vox=.0024, hide=lambda x, y, z, n: y > .175)
def _(c): case(c, 2 * IX - .04, BTOP, .38, BZS, 7)

# ---------------------------------------------------------------- the rolling ladder
@piece('ladder', 3.6, 2200, (3.6, Y1 - .38, FL, 0))
def _(c):
    lean = lambda z: -.45 + (z - 1.42) * math.tan(.16)
    for g in (-1, 1): c.rod((g * .22, lean(.05), .05), (g * .22, lean(2.88), 2.88), .030, dark(2)); c.torus((g * .22, lean(.04), .055), .040, .017, IRON, axis=0); c.line([(g * .22, lean(2.84), 2.84), (g * .22, lean(2.9) + .02, 2.94), (g * .22, -.06, 2.93)], .014, brass)
    for k in range(9): z = .2 + k * .30; c.box((0, lean(z), z - .02), (.42, .085, .032), oak(0), .012)
@piece('ladder_rail', 9, 500, (0, Y1 - .44, FL + 2.90, 0), vox=.0022)
def _(c): c.rod((-IX + .2, 0, 0), (IX - .2, 0, 0), .024, brass); [c.rod((x, 0, 0), (x, .08, 0), .022, brass) for x in BPOST[1:-1]]

# ---------------------------------------------------------------- the two reading tables
TY, TZ = 3.45, .76
@piece('table', 3.4, 2600, *[(x, TY, FL, 0) for x in (-2.9, 2.9)])
def _(c):
    c.box((0, 0, TZ - .045), (1.08, 2.92, .055), oak(1), .022); c.box((0, 0, TZ - .15), (.90, 2.74, .11), dark(1), .015); c.box((0, 0, .16), (.07, 2.5, .07), dark(1), .02)
    for x in (-.40, .40):
        for y in (-1.33, 1.33): c.lathe([(0, 0), (.055, 0), (.06, .06), (.04, .10), (.05, .30), (.035, .46), (.055, .52), (.055, .62), (0, .62)], dark(2), (x, y, 0), .01)
    for y in (-1.33, 1.33): c.box((0, y, .16), (.80, .07, .07), dark(0), .02)
CHAIRS = [(tx + g * .78, y, FL, 90 * -g) for tx in (-2.9, 2.9) for g in (-1, 1) for y in (2.55, 3.45, 4.35)]
@piece('chair', 1.8, 1300, *[(x, y, z, a) for x, y, z, a in CHAIRS])
def _(c):   # its back at +Y, turned to face the table
    c.box((0, 0, .43), (.44, .43, .05), oak(1), .022); c.ball((0, -.01, .475), (.18, .175, .028), wood(LEATHER, LEATHER2, 12, .4), .01)
    for x in (-.18, .18): c.rod((x, -.17, 0), (x * .95, -.16, .44), .024, dark(2)); c.rod((x, .20, 0), (x * .97, .18, .46), .024, dark(2)); c.rod((x * .97, .185, .45), (x, .235, 1.02), .022, dark(2)); c.rod((x, -.165, .17), (x, .19, .17), .015, dark(1))
    c.box((0, .222, .93), (.44, .042, .15), oak(0), .02); c.box((0, .205, .74), (.36, .030, .07), oak(0), .012); [c.rod((x, .19, .47), (x, .22, .94), .011, dark(2)) for x in (-.09, 0, .09)]; c.rod((-.18, 0, .17), (.18, 0, .17), .015, dark(0))
BANK = [(x, y, FL + TZ + .008, 0) for x in (-2.9, 2.9) for y in (2.85, 4.05)]
@piece('banker', 1.2, 900, *BANK)
def _(c):   # a brass foot, stem and pull chain; its green shade is a glow
    c.lathe([(0, 0), (.095, 0), (.09, .018), (.03, .032), (.018, .06), (0, .06)], brass, r=.006); c.rod((0, 0, .04), (0, 0, .34), .012, brass); c.torus((0, 0, .20), .016, .009, brass); c.rod((0, -.16, .34), (0, .16, .34), .010, brass); [c.ball((0, g * .185, .315), (.018, .014, .018), brass) for g in (-1, 1)]; c.line([(.05, .06, .28), (.05, .06, .18)], .004, brass); c.ball((.05, .06, .172), .009, brass)
@glows('LibraryLampShade', 0x5FB07E, 1.1, 1.2, 260, *BANK)
def _(c): c.P(lambda x, y, z: smax(np.maximum(np.hypot(x, (z - .275) * 1.1) - .082, .272 - z), np.abs(y) - .175, .02), 0, (-.1, .1, -.19, .19, .26, .37), .004)
def open_book(c, at, yaw, q):
    with c.at(at, az=yaw):
        c.box((0, 0, 0), (.33, .235, .010), q, .004)
        for g in (-1, 1): c.P(lambda x, y, z, g=g: np.maximum(np.maximum(np.abs(x - g * .078) - .076, np.abs(y) - .108), np.abs(z - .017 - .012 * np.sin(np.clip(np.abs(x) / .154, 0, 1) * pi)) - .009), 0xF6EFDC, (-.16, .16, -.115, .115, 0, .045), .003); [c.box((g * .078, y, .034 - .003 * abs(y) * 10), (.10, .008, .004), 0xA89F8C, .001) for y in (-.07, -.045, -.02, .005, .03, .055)]
@piece('reading', 1.4, 3000, *[(x, TY, FL + TZ + .009, 0 if x < 0 else 180) for x in (-2.9, 2.9)])
def _(c):   # what the readers left: open books, a stack, spectacles, a mug
    open_book(c, (-.26, -.42, 0), 78, BOOKC[0]); open_book(c, (.22, .96, 0), -84, BOOKC[1])
    for k, (q, a) in enumerate(((BOOKC[2], 6), (BOOKC[5], -9), (BOOKC[7], 14))):
        with c.at((.24, -.02, k * .042), az=a): c.box((0, 0, 0), (.17, .24, .040), q, .008); c.box((.008, 0, .006), (.165, .225, .028), 0xF2EAD6, .004)
    c.lathe([(0, 0), (.036, 0), (.040, .09), (.034, .09), (.030, .02), (0, .02)], 0xC9563C, (-.30, .30, 0), .005); c.torus((-.342, .30, .046), .026, .008, 0xC9563C, axis=1); c.ball((-.30, .30, .072), (.030, .030, .006), 0x4A2C1A)
    [c.torus((-.18 + g * .034, -.80, .012), .027, .0045, brass) for g in (-1, 1)]; c.rod((-.186, -.80, .012), (-.174, -.80, .012), .004, brass); [c.rod((-.18 + g * .061, -.80, .012), (-.18 + g * .052, -.70, .010), .004, brass) for g in (-1, 1)]

# ---------------------------------------------------------------- the wing chair by the window
@piece('wing', 2, 3200, (4.55, 1.32, FL, 0))
def _(c):
    l = wood(LEATHER, LEATHER2, 9, .4); c.box((0, 0, .13), (.76, .70, .20), l, .06); c.box((0, -.05, .31), (.54, .60, .15), wood(0x4A7250, LEATHER2, 9, .4), .06); c.box((0, .28, .22), (.70, .19, .92), l, .08)
    for g in (-1, 1): c.box((g * .33, -.03, .2), (.16, .64, .34), l, .07); c.rod((g * .33, -.33, .53), (g * .33, .22, .53), .085, l, k=.03); c.box((g * .325, .16, .62), (.10, .26, .44), l, .05, .02); [c.lathe([(0, 0), (.022, 0), (.036, .13), (0, .13)], dark(2), (g * .30, y, 0), .008) for y in (-.27, .27)]
    for x in (-.19, 0, .19): [c.ball((x, .183, z), (.018, .012, .018), GOLD) for z in (.62, .82)]
    c.ball((.03, .08, .52), (.19, .09, .15), wood(0xA8433A, 0x7A2A24, 14, .4), .03)
@piece('sidetable', 1.4, 1900, (3.80, 1.0, FL, 0))
def _(c):
    c.lathe([(0, .56), (.23, .56), (.24, .585), (.23, .60), (0, .60)], oak(0), r=.008); c.lathe([(0, .02), (.05, .06), (.03, .14), (.045, .30), (.028, .44), (.06, .56), (0, .56)], dark(2), r=.01); [c.line([(0, 0, .10), (.10 * math.cos(a), .10 * math.sin(a), .06), (.19 * math.cos(a), .19 * math.sin(a), .015)], .022, dark(0)) for a in np.arange(3) * tau / 3 + .4]
    for k, a in enumerate((8, -10, 20)):
        with c.at((-.05, .02, .60 + k * .038), az=a): c.box((0, 0, 0), (.21, .155, .036), BOOKC[k], .007)
    c.lathe([(0, .60), (.034, .60), (.040, .68), (.034, .68), (.03, .62), (0, .62)], CREAM, (.13, -.06, 0), .004)
def cat(c):   # new: the library's cat, asleep: a ginger loaf
    f = lambda x, y, z: mix(paint(len(x), 0xD08A48), 0x9C5A24, .7 * ss(np.sin(x * 60 + 3 * np.sin(y * 20)), .3, .9)); c.ball((0, 0, .075), (.17, .12, .085), f, .03); c.ball((-.13, -.045, .085), (.072, .068, .060), f, .02)
    for g in (-1, 1): c.rod((-.145 + g * .035, -.04, .125), (-.152 + g * .045, -.038, .165), .022, f, .006); c.box((-.158 + g * .03, -.108, .088), (.026, .006, .006), 0x4A2C1A, .002)
    c.ball((-.155, -.113, .073), (.010, .008, .007), 0xD8848A); c.line([(.15, .03, .05), (.15, -.09, .035), (.03, -.135, .03), (-.05, -.13, .03)], .024, f, k=.02)
piece('cat', 1, 1300, (1.35, 6.67, FL + 1.05, 20))(cat)

# ---------------------------------------------------------------- the desk
@piece('desk', 3.8, 4200, (0, 6.65, 0, 0), vox=.0026)
def _(c):
    c.box((0, 0, FL), (3.36, .56, .98), dark(2), .03); c.box((0, 0, FL), (3.44, .64, .12), dark(0), .025); c.box((0, 0, FL + .985), (3.56, .76, .065), oak(0), .025)
    panels(c, -1.66, 1.66, 5, -.285, FL + .17, .72, M1, M2)
    for k in range(6): x = -1.66 + k * 3.32 / 5; c.box((x, -.30, FL + .10), (.075, .06, .88), dark(2), .02); c.ball((x, -.33, FL + .90), .026, GOLD)
@piece('desk_things', 2, 5200, (0, 6.65, FL + 1.05, 0))
def _(c):
    c.lathe([(0, 0), (.055, 0), (.052, .014), (0, .014)], dark(), (.78, -.18, 0), .004); c.lathe([(0, .014), (.050, .014), (.042, .048), (0, .064)], BRASS, (.78, -.18, 0), .004); c.ball((.78, -.18, .070), .010, BRASS)
    for k, a in enumerate((3, -8, 12, -4)):
        with c.at((-1.15, -.05, k * .043), az=a): c.box((0, 0, 0), (.24, .17, .041), BOOKC[k + 3], .008); c.box((0, -.006, .006), (.226, .166, .029), 0xF2EAD6, .004)
    c.box((-.48, -.10, 0), (.34, .22, .075), oak(), .01); [c.box((-.62 + k * .031, -.10, .03), (.006, .17, .075), CREAM if k % 4 else 0xC9563C, .001) for k in range(10)]
    c.box((.16, -.13, 0), (.15, .10, .024), 0x3A3468, .006); c.lathe([(0, 0), (.026, 0), (.026, .025), (.012, .04), (.02, .09), (0, .105)], oak(2), (.34, -.13, 0), .004)
    c.box((-.12, .12, 0), (.36, .26, .018), 0xF4ECD8, .004); c.box((-.20, .12, .012), (.17, .22, .012), 0xE6DAC0, .003); c.rod((.02, .05, .025), (.13, .17, .05), .006, 0x2E4F7A)
    c.lathe([(0, 0), (.05, 0), (.06, .11), (.05, .11), (.04, .02), (0, .02)], 0x4F7FA8, (.50, .14, 0), .005); [c.rod((.50 + .02 * math.cos(a), .14 + .02 * math.sin(a), .03), (.50 + .045 * math.cos(a), .14 + .045 * math.sin(a), .19), .006, q) for a, q in ((0, 0xE0B040), (2, 0xC0392B), (4, 0x4E8A5E))]
    c.box((-.05, -.30, 0), (.52, .03, .10), dark(), .008); c.text('LIBRARIAN', (-.05, -.319, .05), .050, GOLD, .008)
@piece('catalogue', 2.6, 3600, (-3.7, 6.65, FL, 0), vox=.0026)
def _(c):   # the card catalogue
    c.box((0, 0, .20), (1.12, .50, 1.13), dark(2), .02); c.box((0, 0, 1.32), (1.20, .58, .05), oak(0), .02); [c.lathe([(0, 0), (.028, 0), (.04, .20), (0, .20)], dark(2), (x, y, 0), .008) for x in (-.48, .48) for y in (-.19, .19)]
    for i in range(4):
        for j in range(6): x, z = -.39 + i * .26, .245 + j * .178; c.box((x, -.245, z), (.232, .035, .152), oak(0), .014); c.box((x, -.266, z + .085), (.10, .010, .040), CREAM, .003); c.torus((x, -.272, z + .052), .020, .006, BRASS, axis=1)
@piece('ship', 1.4, 3000, (-3.7, 6.65, FL + 1.37, 0))
def _(c):   # new: a model ship on the catalogue
    c.box((0, 0, 0), (.40, .12, .022), dark(), .008); [c.box((x, 0, .02), (.02, .08, .05), dark(), .006) for x in (-.10, .10)]
    c.P(lambda x, y, z: np.maximum(np.sqrt((y / .055) ** 2 + ((z - .15 - .10 * (x / .24) ** 4) / .10) ** 2) - np.sqrt(np.maximum(1 - (x / .25) ** 2, 0)), (z - .15 - .10 * (x / .24) ** 4) * 12) * .05, lambda x, y, z: mix(paint(len(x), 0x7A3A26), CREAM, (np.abs(z - .125 - .10 * (x / .24) ** 4) < .008).astype(float)), (-.26, .26, -.06, .06, .03, .26), .004)
    for x, h in ((-.09, .30), (.03, .36), (.14, .28)):
        c.rod((x, 0, .14), (x, 0, .16 + h), .006, dark(2))
        for z, w in ((.22, .15), (.22 + h * .38, .11)): c.P(lambda X, Y, Z, x=x, z=z, w=w: np.maximum(np.maximum(np.abs(Y) - w / 2 - .01, np.abs(Z - z - h * .13) - h * .15), np.abs(X - x + .035 * np.cos(np.clip(Y / w, -.5, .5) * pi) * .8) - .005), CREAM, (x - .05, x + .02, -w / 2 - .02, w / 2 + .02, z - .04, z + h * .32), .003)
    c.rod((.22, 0, .22), (.33, 0, .28), .006, dark(0)); c.box((-.09, .0, .47), (.055, .004, .03), RED, .002)
@piece('globe', 1.8, 2600, (3.7, 6.65, FL, 0))
def _(c):
    for k in range(3): a = k * tau / 3 + .5; c.line([(.24 * math.cos(a), .24 * math.sin(a), 0), (.15 * math.cos(a), .15 * math.sin(a), .35), (.255 * math.cos(a), .255 * math.sin(a), .66)], .026, dark(2))
    c.torus((0, 0, .66), .275, .030, oak(), k=.01); c.torus((0, 0, .30), .14, .016, dark())
    land = lambda x, y, z: noise(x * 1.0 + 3, y * 1.0, (z - .70) * 1.0, 6) + .5 * noise(x, y, z, 14)
    c.P(lambda x, y, z: np.sqrt(x ** 2 + y ** 2 + (z - .70) ** 2) - .235 - .006 * ss(land(x, y, z), .05, .15), lambda x, y, z: mix(mix(paint(len(x), 0x4F86A2), 0xB9A25E, ss(land(x, y, z), .05, .12)), 0x5E8A52, ss(land(x, y, z), .3, .5)), (-.26, .26, -.26, .26, .45, .95), .003)
    c.torus((0, 0, .70), .262, .012, brass, axis=1); c.ball((0, 0, .965), .022, brass)

# ---------------------------------------------------------------- the walls over the books
@piece('quiet', 3, 2200, (0, Y1 - .034, FL + 3.62, 0), vox=.0022)
def _(c): frame(c, 2.1, .50, wood(D2, 0x2A180E, 6), M1, M2); c.text('QUIET PLEASE', (0, -.036, .0), .20, GOLD, .022, 'slab')
def land(q1, q2, q3, sky=0xAFC6D4):   # a little mountain painting
    return lambda x, y, z: (lambda a: mix(mix(mix(paint(len(x), sky), q1, ss(a[0] - z, 0, .008)), q2, ss(a[1] - z, 0, .008)), q3, ss(a[2] - z, 0, .008)))((.10 + .07 * np.sin(x * 9 + 1) + .03 * np.sin(x * 23), .0 + .05 * np.sin(x * 7 + 2), -.12 + .02 * np.sin(x * 11)))
def picture(c, w, h, art): frame(c, w, h, art, GOLD, 0x8A6420)
PICS = [((g, y), w, h, a) for g, y, w, h, a in ((-1, 4.15, 1.25, .72, land(0x7E8FA0, 0x4E6B5A, 0xEEF2F6)), (1, 4.15, 1.25, .72, land(0xB0805E, 0x6A5A7A, 0x3E5E74, 0xF0C48A)), (-1, 7.6, .62, .74, land(0x6E8A9A, 0x385848, 0xE6ECF2)), (1, 7.6, .62, .74, land(0x8A6A5A, 0x4A6A4A, 0xC8D8E0, 0xF2D8A8)))]
for i, ((g, y), w, h, a) in enumerate(PICS): piece('pic%d' % i, 1.8, 700, (g * (IX - .034), y, FL + 3.28, -90 * g))(lambda c, w=w, h=h, a=a: picture(c, w, h, a))
piece('clock', 1.5, 1300, (0, Y0 + .034, FL + 3.80, 180))(lambda c: clock(c, .25, brass, at=(3, 10)))
@piece('fern', 1.6, 2600, (-5.42, .62, FL, 0), (1.42, .58, FL, 70))
def _(c):   # new: ferns in brass pots by the windows
    c.lathe([(0, 0), (.13, 0), (.17, .26), (.185, .27), (.185, .30), (.155, .30), (.14, .26), (0, .26)], brass, r=.010); c.ball((0, 0, .27), (.15, .15, .03), SOIL)
    for i in range(22): a, l = i * 2.4, .26 + .10 * ((i * 7) % 5) / 5; C, S_ = math.cos(a), math.sin(a); c.line([(.03 * C, .03 * S_, .28), (l * .45 * C, l * .45 * S_, .28 + l * 1.0), (l * .95 * C, l * .95 * S_, .28 + l * .75)], .020, (0x4E8450, 0x3A6A40, 0x669A5A)[i % 3], n=4, k=.006)
@piece('cart', 2, 4200, (-1.75, 1.02, FL, 0))
def _(c):   # new: the cart of books to put back
    for z in (.20, .58): c.box((0, 0, z), (.80, .36, .035), oak(0), .012); c.box((0, .165, z + .03), (.80, .02, .06), oak(0), .008)
    for x in (-.39, .39): c.box((x, 0, .12), (.035, .38, .82), dark(2), .014); [c.torus((x * .92, y, .06), .042, .020, IRON, axis=0) for y in (-.14, .14)]
    for z, s in ((.235, 11), (.615, 12)):
        with c.at((-.35, -.04, z)): stand(c, run_(s, .66, .29))
@piece('stool', 1.4, 700, (2.55, 8.05, FL, 15))
def _(c): c.lathe([(0, .34), (.17, .34), (.18, .37), (.17, .39), (0, .39)], oak(0), r=.008); [c.rod((.17 * math.cos(a), .17 * math.sin(a), 0), (.10 * math.cos(a), .10 * math.sin(a), .35), .022, dark(2)) for a in np.arange(4) * tau / 4]

def solids():
    B = [R.floor(), (0, 6.65, FL, 3.5, .72, 1.05), (0, Y1 - .19, FL, 2 * IX, .40, 3.0), (-3.7, 6.65, FL, 1.16, .54, 1.4), (3.7, 6.65, FL, .60, .60, 1.0), (4.55, 1.32, FL, .82, .76, 1.1), (3.80, 1.0, FL, .46, .46, .62), (3.6, Y1 - .85, FL, .50, .70, 2.2)]
    B += [(x, TY, FL, 1.08, 2.92, TZ) for x in (-2.9, 2.9)] + [(x, y, FL, .44, .44, .95) for x, y, *_ in CHAIRS] + [(g * (IX - .18), (a + b) / 2, FL, .38, b - a, 2.6) for g, a, b in UNITS]
    B += [(-5.42, .62, FL, .36, .36, .6), (1.42, .58, FL, .36, .36, .6), (-1.75, 1.02, FL, .84, .40, .95)]
    return boxes('LibraryInside-colonly', B)
VIEWS = {'in': ((.3, .7, 2.1), (0, 8, 2.0)), 'desk': ((.5, 4.6, 2.0), (0, 6.8, 1.6)), 'left': ((-.6, 2.0, 2.0), (-5.6, 5.2, 1.9)), 'right': ((.5, 5.8, 2.1), (5.6, 1.6, 1.4)), 'door': ((-1.2, 6.0, 2.0), (.4, .3, 1.9)), 'table': ((-1.6, 2.2, 1.7), (-2.9, 3.5, 1.1)), 'back': ((2.2, 5.6, 1.9), (3.8, 8.6, 1.8)), 'top': ((-3, 1.2, 1.8), (2, 6, 4.8))}
if __name__ == '__main__': SHOP.build('clay_library_in', None, solids, views=VIEWS)
