"""
The grocery's inside in clay (Christian, 2026-12-21): the room, shelves, counter and everything for sale, each thing where
town_map.py's grocery had it (same shelf, counter and aisle heights: props_grocery.glb stands on them), plus a few new ones:
aisle signs, hams and herbs over the counter, a basket of bread by the door, crocks and baskets along the shelf tops.

  blender.exe -b --factory-startup --python build_grocery_inside.py -- [--only tin,box,...] [--preview <path prefix>] [--views in,...] [--out <dir>]

Writes godot/assets/models/clay_grocery_in.glb: NoColGroceryIn (one baked material), NoColGroceryInGlow, NoColGroceryInGlass,
and GroceryInside-colonly (plain boxes to walk into). A thing used more than once is sculpted once; stock() fills the shelves.
Metres, Blender's axes, the store's own space; a piece is built round its own origin, facing -Y. See clay_shop.py.
"""
import bpy, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_shop import *
from build_diner_inside import ROOM as DINER, tuft, bow   # its register, garland and wreath are used here too
from build_grocery import apple, cabbage, plank_box, soft, holed, FL, LW, RW, DOOR, TR1, WOOD2, STRAW, STRAW2, BRASS, INK, RED, RED2, IRON, APPLE, ORANGE
ROOM = Shop('GroceryIn'); piece, glows = ROOM.piece, ROOM.glows; Clay.PRINTED = True   # every label is flat (Christian, 2026-12-27)
GREEN, GREEN2, CREAM = 0x4A7A55, 0x2F5840, 0xEFE6CF
OAK, OAK2, SAGE, SAGE2, STEEL = 0xA87648, 0x74502F, 0xC6CFAE, 0xAAB690, 0xAEB6BC
IX, Y0, Y1, CH = 3.84, .16, 7.84, FL + 3.0
wall = lambda x, y: np.minimum(np.minimum(IX - np.abs(x), y - Y0), Y1 - y)          # how far into the room from the nearest wall
side = lambda x, y: np.where(IX - np.abs(x) < np.minimum(y - Y0, Y1 - y), y, x)      # along that wall
front = lambda x, y, z, g=0.0: np.where(y < 1, holed(x, z, g), -1.0)                 # + where the windows and the door are
oak = lambda axis=0, f=34: grain(OAK, OAK2, axis, f, .5)
def covered(x, y, z):   # wall nobody sees: behind the shelves and the cooler
    return (y > Y1 - .2) & (x > -3.2) & (x < 3.5) & (z < FL + 2.12) | (x < -IX + .2) & (y > 1.1) & (y < 4.7) & (z < FL + 2.05) | (x > IX - .2) & (y > 1.2) & (y < 4.4) & (z < FL + 1.85)

# ---------------------------------------------------------------- the room
@piece('wains', 6, 9000, (0, 0, 0, 0), vox=.0022, hide=lambda x, y, z, n: covered(x, y, z) | (wall(x, y) < .006))
def _(c):   # fat cream beadboard, a rail, a skirting
    c.P(lambda x, y, z: smax(np.abs(wall(x, y) - .012) - .012 - .012 * np.abs(np.cos(side(x, y) / .13 * pi)) ** .6, np.maximum(np.abs(z - FL - .5) - .5, front(x, y, z, .05)), .008), shade(CREAM, 0xD9CCAE, 4, .4), (-IX, IX, Y0, Y1, FL, FL + 1.0), .006)
    for z, r, off in ((FL + 1.02, .034, .022), (FL + .06, .055, .012)): c.P(lambda x, y, z_, z=z, r=r, off=off: smax(np.hypot(wall(x, y) - off, z_ - z) - r, front(x, y, z_, .05), .01), shade(CREAM, 0xD9CCAE, 4, .4), (-IX, IX, Y0, Y1, z - r, z + r), .008)
@piece('plaster', 8, 6000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: covered(x, y, z) | (wall(x, y) < .006))
def _(c): c.P(lambda x, y, z: smax(np.abs(wall(x, y) - .008) - .014 - .004 * noise(x, y, z, 2.6), np.maximum(np.abs(z - FL - 2.0) - 1.02, front(x, y, z, .05)), .01), shade(SAGE, SAGE2, 1.7, .55), (-IX, IX, Y0, Y1, FL + .98, CH + .02), .01)
@piece('casing', 3.4, 4200, (0, 0, 0, 0), hide=lambda x, y, z, n: n[:, 1] < -.7)
def _(c):   # round the windows and the door
    col = shade(CREAM, 0xD9CCAE, 4, .4)
    for x0, x1, z0, z1 in (LW, RW, (-DOOR, DOOR, FL, TR1)):
        d = x1 == DOOR
        for x in (x0 - .035, x1 + .035): c.box((x, Y0 + .02, z0 - (0 if d else .04)), (.12, .07, z1 - z0 + .10), col, .028, .01)
        c.box(((x0 + x1) / 2, Y0 + .02, z1 - .005), (x1 - x0 + .24, .08, .13), col, .03, .01)
        if not d: c.box(((x0 + x1) / 2, Y0 + .045, z0 - .07), (x1 - x0 + .28, .15, .075), col, .032, .01)
    c.box((0, Y0 + .01, FL + 2.155), (2 * DOOR + .02, .05, .06), col, .02, .008)
@piece('ceiling', 9, 1800, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - IX, np.abs(y - 4) - 3.84), np.abs(z - CH + .004) - .014 - .010 * ss(np.abs((x / .32) % 1 - .5), .46, .40)), shade(CREAM, 0xDCCFB2, 1.6, .5), (-IX, IX, Y0, Y1, CH - .04, CH + .02), .006)
@piece('beam', 5, 900, *[(0, y, CH - .16, 0) for y in np.arange(Y0 + .8, Y1 - .3, 1.3)], vox=.0028, hide=lambda x, y, z, n: n[:, 2] > .6)
def _(c): c.box((0, 0, 0), (2 * IX, .16, .17), grain(0x7A5234, 0x4E3320, 0, 22, .6), .035, .01, .002)
TIL = 2 * IX / 20
def floor_tiles():   # green and cream, tile by tile, each turned and picked at random
    rng = np.random.default_rng(4); out = {k: [] for k in ('green0', 'green1', 'cream0', 'cream1')}
    for i in range(20):
        for j in range(20): out[('green' if (i + j) % 2 else 'cream') + str(rng.integers(2))].append((-IX + (i + .5) * TIL, Y0 + (j + .5) * TIL, FL + .002, 90 * int(rng.integers(4))))
    return out
for k_, pl_ in floor_tiles().items():
    def tile(c, h={'g': 0x4C7458, 'c': 0xEBE1C8}[k_[0]], e=3 * int(k_[-1])): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (TIL / 2 - .004, TIL / 2 - .004, .016), .012) + .0016 * noise(x + e, y, z, 9), lambda x, y, z: mix(paint(len(x), h), 0x6E6A56, .08 + .12 * ss(noise(x + e, y, z, 7), 0, 1)), (-.2, .2, -.2, .2, -.02, .02))
    piece('tile_' + k_, 2.4, 30, *pl_, hide=lambda x, y, z, n: n[:, 2] < .1)(tile)

# ---------------------------------------------------------------- shelves (a bay is built lying along X, its goods facing -Y)
LX, LYS, LZ = -IX, (1.0, 4.8), (.14, .56, .98, 1.40, 1.82)     # up the left wall
GX, GYS, GZ, GW = (-1.32, 1.08), (1.6, 3.8), (.14, .48, .82, 1.16), .6   # two sets of shelves, slim, 1.8 m to walk on every side: at .9 deep they left no room to turn round (Christian, 2026-12-28). glb_holes.py and shop_basket.gd know where the flour and oats stand
SODA = (-3.50, 5.10)
BXS, BZ = (-IX + .55, IX - .25), (.14, .58, 1.02, 1.46, 1.90)   # the back wall
def bay(c, L, dep, zs, H, posts):
    c.box((0, dep / 2 - .02, 0), (L - .02, .035, H), grain(0x8E6240, 0x65452B, 0, 20, .55), .012)
    for z in zs: c.box((0, 0, z - .038), (L - .03, dep, .038), oak(), .014, .006)
    for x in np.linspace(-L / 2 + .025, L / 2 - .025, posts): c.box((x, 0, 0), (.055, dep + .01, H), oak(2), .018, .008)
    c.box((0, .01, 0), (L - .06, dep - .04, zs[0] - .03), oak(), .014); c.box((0, -.012, H - .012), (L + .07, dep + .045, .05), oak(), .022, .008)
@piece('shelf_left', 4, 2600, (LX + .21, sum(LYS) / 2, FL, 90), vox=.0028)
def _(c): bay(c, LYS[1] - LYS[0], .40, LZ, 2.10, 3)
@piece('sign_can', 2, 900, (LX + .42, sum(LYS) / 2, FL + 2.06, 90))
def _(c): c.box((0, 0, -.065), (1.30, .035, .13), shade(GREEN, GREEN2, 4, .4), .016, .006); c.text('CANNED GOODS', (0, -.020, 0), .078, CREAM, th=.012, k=.003)
@piece('shelf_back', 5, 3600, (sum(BXS) / 2, Y1 - .20, FL, 0), vox=.0026)
def _(c): bay(c, BXS[1] - BXS[0], .38, BZ, 2.185, 5)
@piece('gondola', 3.2, 2600, *[(x, sum(GYS) / 2, FL, 90) for x in GX], vox=.0029)
def _(c):
    L = GYS[1] - GYS[0]; c.box((0, 0, 0), (L - .08, GW - .08, .11), OAK2, .02); c.box((0, 0, .1), (L - .03, .045, 1.32), grain(0x8E6240, 0x65452B, 0, 20, .55), .012)
    for z in GZ: c.box((0, 0, z - .038), (L - .04, GW - .03, .038), oak(), .014, .006)
    for s in (-1, 1):
        c.box((s * (L / 2 - .02), 0, 0), (.05, GW, 1.44), oak(2, 26), .02, .008); c.box((s * (L / 2 + .008), 0, .22), (.022, GW - .24, 1.02), shade(GREEN, GREEN2, 4, .45), .010, .005)
    c.box((0, 0, 1.415), (L + .05, GW + .05, .05), oak(), .022, .008)

# ---------------------------------------------------------------- what is for sale: chunky, one sculpt each
STOCK = {}   # name: (width, height)
def good(name, w, h, tris, S=1.0, vox=.0023):
    def reg(f): STOCK[name] = (w, h); f.args = (name, S, tris, vox); GOODF.append(f); return f
    return reg
GOODF = []
def tin(c, lab, ink, word_, icon, r=.050, h=.130):
    c.lathe([(0, 0), (r, 0), (r, h), (0, h)], STEEL, (0, 0, 0), .003); c.lathe([(0, .016), (r + .002, .016), (r + .002, h - .016), (0, h - .016)], shade(lab, 0x6A4A3A, 20, .18), (0, 0, 0), .003)
    for z in (.003, h - .001): c.torus((0, 0, z), r + .001, .0052, 0xC6CDD2)
    c.lathe([(0, h - .003), (r * .7, h - .003), (r * .7, h - .0005), (0, h - .0005)], 0x98A0A8, (0, 0, 0), .001)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, -r, h * .64), (.030, .012, .028)), 0 * x - 1, .001), CREAM, (-.031, .031, -r - .013, -r + .013, h * .64 - .029, h * .64 + .029), .002)
    icon(c, (0, -r - .010, h * .64)); c.text(word_, (0, -r + .004, h * .285), .0205 if len(word_) < 5 else .0165, ink, th=.0105, k=.0012)
def dot(col, r=.0155): return lambda c, p: (c.ball(p, (r, .008, r), col), c.ball((p[0] + .004, p[1], p[2] + r), (.007, .004, .004), 0x5E8A3E))
def peas(c, p): [c.ball((p[0] + a * .0115, p[1], p[2] + b * .010), (.0085, .007, .0085), 0x5E9A44) for a, b in ((-1, 0), (0, .5), (1, 0), (-.5, -1), (.5, -1))]
def corn(c, p): c.ball((p[0], p[1], p[2] + .003), (.010, .008, .019), 0xF0C23C); [c.ball((p[0] + s * .009, p[1], p[2] - .008), (.006, .005, .014), 0x6A9A44) for s in (-1, 1)]
def fish(c, p): c.ball(p, (.018, .007, .0095), 0x6F97B8); c.ball((p[0] + .019, p[1], p[2]), (.006, .005, .010), 0x5A82A4)
for nm, lab, ink, wd, ic in (('tomato', 0xC8342C, CREAM, 'SOUP', dot(0xD8402E)), ('peas', 0x4C8A4C, CREAM, 'PEAS', peas), ('corn', 0xE4B23A, 0x7A3A1C, 'CORN', corn), ('peach', 0xE58A44, CREAM, 'PEACH', dot(0xF0A050)), ('sardine', 0x3E6E9E, CREAM, 'FISH', fish), ('plum', 0x7A4A78, CREAM, 'PLUM', dot(0x6A3A6C))):
    good('tin_' + nm, .112, .135, 220)(lambda c, a=(lab, ink, wd, ic): tin(c, *a))
def carton(c, w, d, h, col, col2, word_, size, icon, ink=CREAM):
    c.box((0, 0, 0), (w, d, h), shade(col, col2, 14, .4), .012, .002, .001); c.box((0, 0, h - .030), (w + .003, d + .003, .012), col2, .004); c.box((0, -d / 2, h * .36), (w - .030, .010, h * .40), CREAM, .008); icon(c, (0, -d / 2 - .006, h * .56)); c.text(word_, (0, -d / 2 + .001, h * .20), size, ink, th=.0065, k=.0012)
def sun(c, p): c.ball(p, (.022, .009, .022), 0xF0B83C); [c.ball((p[0] + .033 * math.cos(a), p[1] + .002, p[2] + .033 * math.sin(a)), (.007, .006, .007), 0xF0B83C) for a in np.linspace(0, tau, 9)[:-1]]
def bowl(c, p): c.slab([(-.030, .012), (-.022, -.014), (.022, -.014), (.030, .012)], .012, 0x3E6E9E, p, .003); c.ball((p[0], p[1], p[2] + .014), (.026, .007, .010), 0xE9C98A)
def cup(c, p): c.slab([(-.018, .016), (-.014, -.016), (.014, -.016), (.018, .016)], .012, 0x7A4A2C, p, .003); c.torus((p[0] + .019, p[1], p[2]), .009, .003, 0x7A4A2C, axis=1); c.ball((p[0], p[1], p[2] + .018), (.016, .006, .006), 0xFBF6EA)
def leaf_(c, p): [c.ball((p[0] + a * .010, p[1], p[2] + b), (.008, .006, .017), 0x5E8A44) for a, b in ((-1, -.002), (0, .006), (1, -.002))]
def bubbles(c, p): [c.ball((p[0] + a, p[1], p[2] + b), (r, .007, r), 0x9FD0DC) for a, b, r in ((-.014, -.006, .013), (.012, -.010, .010), (.004, .012, .011))]
def cracker(c, p): c.box((p[0], p[1], p[2] - .020), (.042, .010, .042), 0xE0B06A, .005); [c.ball((p[0] + a * .011, p[1] - .005, p[2] + b * .011), .0026, 0x9A6A34) for a in (-1, 0, 1) for b in (-1, 0, 1)]
for nm, w, d, h, a, b, wd, sz, ic, ik, tr in (('flakes', .150, .070, .225, 0xE8B83E, 0xC8902A, 'FLAKES', .025, sun, 0xA8322A, 90), ('oats', .130, .080, .205, 0x3E6E9E, 0x2C5278, 'OATS', .030, bowl, CREAM, 90), ('cocoa', .110, .075, .155, 0x7A4A2E, 0x56321E, 'COCOA', .023, cup, 0xF0C860, 90), ('tea', .105, .070, .125, 0x3F7050, 0x2B5038, 'TEA', .027, leaf_, 0xF0C860, 90), ('soap', .135, .070, .185, 0x4FA0A0, 0x36787C, 'SUDS', .029, bubbles, CREAM, 90), ('cracker', .160, .070, .165, 0xC8442E, 0x96301F, 'CRACKERS', .021, cracker, CREAM, 90)):
    good('box_' + nm, w, h, tr)(lambda c, q=(w, d, h, a, b, wd, sz, ic, ik): carton(c, *q))
def jar(c, col, col2, cloth, lab):
    c.lathe([(0, 0), (.040, 0), (.046, .010), (.046, .085), (.036, .100), (0, .100)], shade(col, col2, 26, .7), (0, 0, 0), .005); c.lathe([(0, .100), (.042, .100), (.044, .112), (.030, .122), (0, .124)], check(CREAM, cloth, .018), (0, 0, 0), .004, ribs=10, rib=.004); c.torus((0, 0, .101), .040, .0035, 0xD9C7A0)
    c.P(lambda x, y, z: ell(x, y, z, (0, -.045, .050), (.030, .010, .023)), CREAM, (-.03, .03, -.056, -.034, .026, .074), .002); c.ball((0, -.055, .050), (.012, .005, .011), lab)
for nm, a in (('jam', (0xA8283A, 0x6E1626, 0xC8342C, 0xC8342C)), ('honey', (0xE0A030, 0xB87418, 0xE0AE3E, 0xE0A030)), ('pickle', (0x7E9A44, 0x55702C, 0x4C8A4C, 0x6E8E3A)), ('beet', (0x7A2A52, 0x521838, 0x7A4A78, 0x8E3060))): good('jar_' + nm, .112, .130, 220)(lambda c, a=a: jar(c, *a))
def sack(c, word_, col, col2, ink, icon):   # a paper bag, its top rolled down
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .100), (.066, .042, .100), .020) - .0035 * noise(x, y, z, 48), shade(col, col2, 12, .45), (-.072, .072, -.048, .048, 0, .205), .004); c.rod((-.052, 0, .204), (.052, 0, .204), .017, shade(col, col2, 12, .6), k=.008); icon(c, (0, -.044, .118)); c.text(word_, (0, -.042, .058), .022 if len(word_) < 6 else .019, ink, th=.0065, k=.0012)
def wheat(c, p): [c.ball((p[0] + s * .008, p[1], p[2] + k * .013), (.0065, .005, .010), 0xD9A23C) for s in (-1, 1) for k in (-1, 0, 1)]; c.rod((p[0], p[1], p[2] - .03), (p[0], p[1], p[2] + .024), .003, 0xB07C2A)
def bean(c, p): [c.ball((p[0] + a, p[1], p[2] + b), (.009, .006, .012), 0x5A321C) for a, b in ((-.010, .0), (.010, .006), (.001, -.016))]
good('bag_flour', .148, .222, 120)(lambda c: sack(c, 'FLOUR', 0xF1EAD8, 0xD2C6A8, 0x3E6E9E, wheat)); good('bag_coffee', .148, .222, 120)(lambda c: sack(c, 'COFFEE', 0xB88A58, 0x8A6238, 0x4A2A18, bean)); good('bag_sugar', .148, .222, 120)(lambda c: sack(c, 'SUGAR', 0xE9C2C0, 0xC89494, 0x9A2E3A, lambda c, p: [c.box((p[0] + a, p[1], p[2] + b), (.018, .012, .018), 0xFBF8F0, .003) for a, b in ((-.011, -.014), (.011, -.014), (0, .008))]))
@good('bottle_syrup', .092, .215, 140)
def _(c): c.lathe([(0, 0), (.037, 0), (.039, .095), (.015, .150), (.014, .185), (0, .185)], shade(0x9A4A1C, 0x6A2C10, 20, .5), (0, 0, 0), .005); c.cyl((0, 0, .188), .018, .024, 0xD9A93E, .005); c.P(lambda x, y, z: ell(x, y, z, (0, -.037, .056), (.027, .012, .030)), CREAM, (-.028, .028, -.05, -.02, .025, .09), .002); c.ball((0, -.049, .056), (.012, .005, .013), 0xD0481E)
@good('bottle_soda', .078, .205, 130)
def _(c): c.lathe([(0, 0), (.030, 0), (.030, .100), (.012, .150), (.012, .180), (0, .180)], shade(0x4E9E8A, 0x2F7466, 20, .5), (0, 0, 0), .004); c.cyl((0, 0, .180), .016, .014, RED, .004); c.lathe([(0, .040), (.032, .040), (.032, .080), (0, .080)], CREAM, (0, 0, 0), .002)
def stock():
    """Every shelf filled: runs of one thing side by side, some tins two high, each nudged a little. name: places."""
    rng = np.random.default_rng(21); out = {n: [] for n in STOCK}; N = list(STOCK)
    def run(at, along, L, yaw, room, like):
        t, last = .05, None
        while t < L - .10:
            n = [m for m in N if m != last and STOCK[m][1] < room - .02 and m.startswith(like)]; n = n[rng.integers(len(n))]; last = n; w, h = STOCK[n]; k = 0; many = rng.integers(2, 6)
            while k < many and t + w < L - .04:
                p = (at[0] + along[0] * (t + w / 2) + rng.uniform(-.006, .006), at[1] + along[1] * (t + w / 2), at[2]); out[n].append((*p, yaw + rng.uniform(-6, 6)))
                if n.startswith('tin') and 2 * h < room - .02 and rng.random() < .45: out[n].append((p[0], p[1], p[2] + h - .001, yaw + rng.uniform(-14, 14)))
                t += w + .010; k += 1
            if k == 0: break
            t += rng.uniform(.02, .07)
    ALL = ('tin', 'box', 'jar', 'bag', 'bottle')
    for i, z in enumerate(LZ):   # the left wall: mostly tins, in two bays
        for y in (LYS[0], sum(LYS) / 2): run((LX + .30, y + .02, FL + z), (0, 1), 1.86, 90, (LZ[i + 1] - z - .04) if i < 4 else .24, ('tin', 'jar') if i % 2 else ('tin',))
    for g, x in enumerate(GX):
        for s in (-1, 1):
            for i, z in enumerate(GZ): run((x + s * (GW / 2 - .11), GYS[0] + .01, FL + z), (0, 1), GYS[1] - GYS[0] - .02, 90 * s, .30 if i < 3 else .25, (('box', 'bag'), ('jar', 'bottle'), ('box',), ('tin', 'jar'))[(i + g * 2 + (s > 0)) % 4])
    w = (BXS[1] - BXS[0]) / 4
    for i, z in enumerate(BZ):
        for k in range(4): run((BXS[0] + k * w + .02, Y1 - .28, FL + z), (1, 0), w - .04, 0, .40 if i < 4 else .25, ALL if (i + k) % 3 else ('jar', 'bottle'))
    return out
PLACED = stock()
for f_ in GOODF: n_, S_, t_, v_ = f_.args; piece(n_, S_, t_, *PLACED[n_], vox=v_)(f_)
@piece('tag', 1.2, 24, *[(LX + .424, LYS[0] + .3 + k * .65, FL + z - .019, 90) for z in LZ for k in range(6)], *[(x + s * (GW / 2 - .012), GYS[0] + .32 + k * .52, FL + z - .019, 90 * s) for x in GX for s in (-1, 1) for z in GZ for k in range(4)], *[(BXS[0] + .4 + k * .76, Y1 - .398, FL + z - .019, 0) for z in BZ for k in range(9)])
def _(c): c.box((0, -.002, -.020), (.075, .014, .040), 0xF6EEDA, .005); c.box((0, -.008, -.004), (.045, .006, .010), RED, .002)   # a price on the shelf's edge
# along the front wall, so both ways in from the door are open (Christian, 2027-01-01)
@piece('pyramid', 1.6, 1500, (-2.36, .40, FL + .012, 180))
def _(c):   # cocoa, stacked by somebody proud of it
    for a, b in ((-1.5, 0), (-.5, 0), (.5, 0), (1.5, 0), (-1, 1), (0, 1), (1, 1), (-.5, 2), (.5, 2), (0, 3)):
        x, z = a * .116, b * .113; c.lathe([(0, 0), (.053, 0), (.053, .110), (0, .110)], shade(0x7A4A2E, 0x56321E, 16, .4), (x, 0, z), .003); c.torus((x, 0, z + .107), .053, .005, 0xE0AE3E); c.torus((x, 0, z + .006), .053, .005, 0xE0AE3E); c.ball((x, -.052, z + .058), (.030, .008, .024), CREAM); c.ball((x, -.059, z + .058), (.013, .005, .012), RED)
@piece('sodas', 1.6, 2000, (*SODA, FL + .012, 90))
def _(c):   # a crate of bottles
    plank_box(c, .52, .38, .26, 2); c.box((0, -.200, .080), (.30, .018, .11), CREAM, .012, .003); c.text('SODA', (0, -.212, .135), .062, RED, th=.008, k=.002)
    for i in range(4):
        for j in range(3):
            if (i, j) != (3, 0): x, y = (i - 1.5) * .115, (j - 1) * .110; c.lathe([(0, .03), (.040, .03), (.040, .20), (.016, .27), (.016, .315), (0, .315)], (0x4E9E8A, 0x9A4A1C, 0xC8604A)[j], (x, y, 0), .004); c.cyl((x, y, .315), .021, .016, (RED, 0xE0AE3E, CREAM)[j], .005)

# ---------------------------------------------------------------- the cooler
KX, KYS, KH = (IX - .65, IX), (1.1, 4.5), 1.95
@piece('cooler', 4, 4200, (IX - .325, sum(KYS) / 2, FL, -90), vox=.0028)
def _(c):   # enamel, three doors, its front on -Y
    en = shade(0xF1EEE4, 0xD3D2C4, 4, .4); L = KYS[1] - KYS[0]
    c.box((0, 0, 0), (L, .65, .30), en, .05, .01); c.box((0, 0, KH - .30), (L, .65, .30), en, .06, .01); c.box((0, .29, .2), (L - .1, .05, 1.5), en, .02)
    c.box((0, -.325, .06), (L - .20, .03, .15), shade(GREEN, GREEN2, 4, .4), .014, .006); c.box((0, -.330, KH - .25), (L - .24, .035, .20), shade(GREEN, GREEN2, 4, .4), .016, .006); pass
    for x in (-L / 2 + .035, L / 2 - .035): c.box((x, 0, .2), (.075, .65, KH - .4), en, .03, .01)
    for x in (-L / 6, L / 6): c.box((x, -.285, .25), (.075, .075, KH - .5), en, .028, .01)
    for x in (-L / 6 - .10, L / 6 - .10, L / 2 - .15): c.rod((x, -.375, .92), (x, -.375, 1.32), .021, BRASS); [c.rod((x, -.375, z), (x, -.30, z), .016, BRASS) for z in (.95, 1.29)]
    for z in (.80, 1.30): c.box((0, .02, z), (L - .08, .52, .022), 0xC6D2D8, .008)
@piece('sign_milk', 2, 1100, (IX - .325 - .348, sum(KYS) / 2, FL + KH - .15, -90))
def _(c): c.box((0, 0, -.085), (3.0, .008, .17), GREEN, .003); [c.text(t, (x, 0, 0), .115, CREAM, th=.016, k=.003) for t, x in (('MILK', -1.0), ('BUTTER', 0), ('CHEESE', 1.03))]
@piece('milk', 1.2, 150, *[(KX[0] + .20 + .13 * (k % 2), y, FL + z, k * 40) for z in (.30, .824) for k, y in enumerate(np.arange(KYS[0] + .17, KYS[1] - .12, .132)) if not (z > .5 and k % 7 == 5) and min(abs(y - KYS[0] - q * (KYS[1] - KYS[0]) / 3) for q in (1, 2)) > .02])
def _(c): c.lathe([(0, 0), (.048, 0), (.050, .150), (.024, .215), (.028, .250), (0, .250)], 0xF6F2E8, (0, 0, 0), .006); c.cyl((0, 0, .252), .032, .020, 0x3E6E9E, .006); c.box((0, -.050, .06), (.050, .012, .050), 0x3E6E9E, .006)
CHZ = [(KX[0] + .28, KYS[0] + .28 + k * .40, FL + 1.323, -90) for k in range(8)]
@piece('cheese', 1.4, 420, *CHZ[0::2])
def _(c):   # a wheel with a wedge out of it
    c.P(lambda x, y, z: smax(smax(np.hypot(x, y) - .125, np.abs(z - .055) - .055, .012), -np.maximum(np.abs(x + .3 * y) - .001 + .5 * y, y + .01), .004) , lambda x, y, z: np.where((np.hypot(x, y) > .112)[:, None], rgb(0xC8442E), rgb(0xF0C45A)), (-.13, .13, -.13, .13, 0, .11)); c.flat([(0, .02), (-.045, -.10), (.045, -.10)], .10, 0xF0C45A, (.02, -.06, 0), .006); [c.ball((.02 + a, -.158, b), (.013, .008, .013), 0xC8963A) for a, b in ((-.015, .035), (.018, .068))]
@piece('butter', 1.4, 420, *CHZ[1::2])
def _(c):   # butter in paper, a crock of cream
    for k in range(3): c.box((-.07 + .004 * k, .01 - .006 * k, k * .052), (.150, .095, .050), 0xF6E8B0, .010); c.box((-.07 + .004 * k, .01 - .006 * k, k * .052 + .001), (.052, .099, .050), 0x4C8A4C, .008)
    c.lathe([(0, 0), (.050, 0), (.058, .080), (.050, .098), (0, .098)], 0xE9DFC8, (.085, 0, 0), .006); c.torus((.085, 0, .050), .058, .005, 0x3E6E9E); c.lathe([(0, .100), (.054, .100), (.030, .118), (0, .120)], 0x3E6E9E, (.085, 0, 0), .005)

# ---------------------------------------------------------------- produce under the right window, what stands under the left one
PX0, PX1 = RW[0] + .55, RW[1] - .55
@piece('bin', 2.2, 7000, ((PX0 + PX1) / 2, .51, FL, 180))
def _(c):   # three crates tipped toward the shop
    rng = np.random.default_rng(9); W = PX1 - PX0; wd = oak(2)
    for x in (-W / 2 + .07, W / 2 - .07):
        for y, h in ((-.24, .46), (.24, .62)): c.box((x, y, 0), (.065, .065, h), wd, .018)
    c.rod((-W / 2 + .07, -.24, .20), (W / 2 - .07, -.24, .20), .022, OAK2)
    with c.at((0, 0, .54), ax=17):
        c.box((0, 0, -.03), (W, .66, .045), oak(), .016)
        for j, kind in enumerate(('cabbage', 'apple', 'orange')):
            with c.at(((j - 1) * W / 3, 0, .018)):
                plank_box(c, W / 3 - .03, .56, .16, 2); c.box((0, 0, .02), (W / 3 - .08, .50, .06), STRAW2, .01); r = .100 if kind == 'cabbage' else .058; nx, ny = (2, 2) if kind == 'cabbage' else (4, 4)
                for lay in range(1 if kind == 'cabbage' else 2):
                    for ix in range(nx - lay):
                        for iy in range(ny - lay):
                            p = ((ix - (nx - lay - 1) / 2) * (W / 3 - .09) / nx + rng.uniform(-.006, .006), (iy - (ny - lay - 1) / 2) * .48 / ny + rng.uniform(-.006, .006), .085 + r * .6 + lay * r * 1.25)
                            if kind == 'apple': apple(c, p, r, APPLE if rng.random() < .7 else 0xA9B843, ix * 3 + iy)
                            elif kind == 'orange': c.ball(p, r, shade(ORANGE, 0xC96A18, 34, .5), .002, .0012, 120)
                            else: cabbage(c, p, r, ix + iy * 2.3)
def bushel(c, h=.32):
    n = 20
    def shell(x, y, z): t = np.arctan2(y, x); q = np.hypot(x, y) - (.195 + .06 * z / h); return smax(np.abs(q + .012) - .013 - .004 * np.abs(np.cos(t * n / 2)), np.abs(z - h / 2) - h / 2, .008)
    c.P(shell, lambda x, y, z: mix(paint(len(x), STRAW), STRAW2, .6 * ss(np.abs(np.cos(np.arctan2(y, x) * n / 2)), .35, .05)), (-.28, .28, -.28, .28, 0, h), .004); c.cyl((0, 0, 0), .18, h * .72, STRAW2, .01)
    for z, r in ((.05, .212), (h * .53, .232), (h - .015, .262)): c.torus((0, 0, z), r, .016, shade(OAK, OAK2, 20, .5), flat=1.5)
@piece('potatoes', 1.8, 1500, (-3.40, .72, FL + .012, 0), (-2.85, .62, FL + .012, 130))
def _(c):
    bushel(c); rng = np.random.default_rng(3)
    for r, z, m in ((.165, .30, 8), (.085, .355, 5), (.0, .395, 1)):
        for i in range(m): a = i * tau / m + r * 9; c.ball((r * math.cos(a), r * math.sin(a), z), (.074, .056, .050) if i % 2 else (.058, .070, .052), shade(0xC49A66, 0x94693C, 30, .6), .004, .003, 40)
@piece('barrel', 2.4, 3600, (-1.50, .46, FL + .012, 180))
def _(c):   # pickles, one coin each, tongs on the rim
    c.lathe([(0, 0), (.225, 0), (.268, .18), (.275, .31), (.268, .44), (.225, .62), (.200, .62), (.205, .55), (0, .55)], grain(0xA06C40, 0x6A4526, 2, 40, .5), (0, 0, 0), .010, ribs=16, rib=.010)
    for z, r in ((.07, .252), (.21, .284), (.41, .284), (.55, .252)): c.torus((0, 0, z), r, .013, IRON, flat=1.7)
    c.cyl((0, 0, .53), .205, .035, 0x9AA648, .004); rng = np.random.default_rng(5)   # the brine
    skin = lambda x, y, z: mix(mix(paint(len(x), 0x5E8A32), 0x3E6420, .6 * ss(noise(x, y, z, 40), -.1, .8)), 0xA9BE62, .55 * ss(np.cos(np.arctan2(y, x) * 7), .55, .95))   # dark, with pale stripes down it
    def pickle(q, a, lean, L, r):   # a fat gherkin standing in it, bent, warty, a stalk end up
        with c.at((q * math.cos(a), q * math.sin(a), .52), az=math.degrees(a), ay=lean):
            bend = lambda x, z: x + 1.6 * (z - L * .5) ** 2
            c.P(lambda x, y, z: ell(bend(x, z), y, z, (0, 0, L * .5), (r, r, L * .5)) - .0040 * ss(noise(x, y, z, 95), .25, .9), skin, (-r - .03, r + .02, -r - .008, r + .008, 0, L + .008), .002)
            c.ball((-1.6 * (L * .5) ** 2, 0, L), (.007, .007, .006), 0xC9B878)
    for i in range(7): pickle(.135, i * tau / 7 + rng.uniform(-.1, .1), 16 + rng.uniform(-5, 6), rng.uniform(.17, .21), rng.uniform(.030, .035))
    for i in range(3): pickle(.050, i * tau / 3 + .4, 5, rng.uniform(.20, .23), .032)
    for a in (.9, 3.6): c.line([(.09 * math.cos(a), .09 * math.sin(a), .55), (.15 * math.cos(a), .15 * math.sin(a), .72), (.20 * math.cos(a), .20 * math.sin(a), .77)], .005, 0x7E9A44, .003); [c.ball((.20 * math.cos(a) + .022 * math.cos(t), .20 * math.sin(a) + .022 * math.sin(t), .775), .008, 0xB6C25A) for t in np.linspace(0, tau, 7)[:-1]]   # dill
    c.box((0, -.272, .26), (.27, .030, .13), CREAM, .014, .003); c.text('PICKLES', (0, -.288, .325), .042, GREEN2, th=.010, k=.002)
@piece('bread', 1.7, 1700, (-1.97, .40, FL + .012, 200))
def _(c):   # new: long loaves by the door
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .135 - .03 * z / .34) - .010 - .005 * np.sin(np.arctan2(y, x) * 20) * np.sign(np.sin(z * 78)), np.abs(z - .17) - .17, .008), lambda x, y, z: mix(paint(len(x), STRAW), STRAW2, .6 * ss(np.sin(np.arctan2(y, x) * 20) * np.sign(np.sin(z * 78)), .3, -.6)), (-.19, .19, -.19, .19, 0, .34), .004); c.torus((0, 0, .34), .166, .015, STRAW); c.cyl((0, 0, 0), .13, .03, STRAW2)
    for x, y, a, b, h in ((-.07, -.03, -9, 5, .70), (.05, -.06, 8, 9, .66), (.0, .05, 2, -7, .76), (.08, .04, 13, -4, .69), (-.05, .07, -6, -10, .64)):
        with c.at((x, y, .04), ay=a, ax=b): c.ball((0, 0, h / 2), (.046, .044, h / 2), shade(0xDDA85E, 0xB4743A, 14, .6), .004); [c.box((0, -.040, h * .55 + k * .075), (.050, .020, .018), 0xF0D29A, .007) for k in range(4)]
@piece('sack', 1.9, 700, (-IX + .30, Y1 - .35, FL + .012, 70), (-IX + .30, Y1 - .90, FL + .012, 95), (-IX + .32, Y1 - 1.45, FL + .012, 110))
def _(c):   # flour and sugar by the hundredweight
    cl = shade(0xDDD0AE, 0xB6A67E, 9, .5); c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .20), (.215, .170, .20), .12) - .012 * noise(x, y, z, 12), cl, (-.24, .24, -.20, .20, -.01, .43), .03); c.lathe([(0, .36), (.09, .36), (.040, .43), (.075, .52), (0, .51)], cl, (0, 0, 0), .010, ribs=9, rib=.014, k=.03); c.torus((0, 0, .435), .050, .012, 0x8E6A3E)
    c.text('FLOUR', (0, -.172, .225), .075, 0x3E6E9E, th=.022, k=.003)

# ---------------------------------------------------------------- the counter and what is on it
CX0, CX1, CY0, CY1, CT = -1.5, 2.9, 4.9, 5.5, FL + .99
CM = (CY0 + CY1) / 2
@piece('counter', 4.6, 5200, ((CX0 + CX1) / 2, CM, FL, 0), vox=.0027)
def _(c):
    L, H = CX1 - CX0, .95; c.box((0, 0, 0), (L, .58, H), oak(0, 26), .03, .01); c.box((0, 0, H - .01), (L + .10, .70, .05), grain(0xB98450, 0x855A34, 0, 26, .5), .022, .008); c.box((0, -.295, 0), (L + .02, .05, .13), oak(), .02, .008); c.box((0, -.300, H - .13), (L + .02, .05, .07), oak(), .022, .008)
    n = 7; w = L / n
    for i in range(n):
        x = (i - 3) * w; c.box((x, -.298, .18), (w - .13, .035, .60), shade(GREEN, GREEN2, 5, .45), .016, .008); c.box((x, -.314, .25), (w - .27, .030, .46), shade(0x5E9068, GREEN, 5, .5), .014, .006)
        c.box((x, .298, .50), (w - .09, .04, .34), grain(0x9A6A42, 0x6E4A2C, 0, 26, .5), .018, .006); c.rod((x - .07, .332, .68), (x + .07, .332, .68), .016, BRASS)
@piece('swag', 2.4, 2200, *[(CX0 + .10 + i * 1.05, CY0 - .075, CT - .045, 0, .84) for i in range(4)])
def _(c): DINER.pieces['swag'][0](c)
@piece('register', 1.7, 2200, (CX1 - .45, CM, CT, 180))
def _(c): DINER.pieces['register'][0](c)
@piece('scale', 1.5, 1500, (.30, CM, CT, 0))
def _(c):   # brass, three apples in the pan
    br = shade(BRASS, 0x9C6E2C, 14, .5); c.box((0, 0, 0), (.32, .24, .05), br, .020); c.box((0, .01, .04), (.13, .12, .15), br, .035, .01); c.P(lambda x, y, z: smax(np.hypot(x, z - .185) - .105, np.abs(y + .035) - .035, .012), br, (-.11, .11, -.07, .0, .08, .29), .004)
    c.P(lambda x, y, z: smax(np.hypot(x, z - .185) - .084, np.abs(y + .070) - .008, .003), 0xF8F1DE, (-.09, .09, -.08, -.06, .10, .27), .001); [c.ball((.068 * math.sin(a), -.079, .185 + .068 * math.cos(a)), .0055, INK) for a in np.linspace(-2.4, 2.4, 9)]; c.rod((0, -.080, .185), (.035, -.080, .235), .005, RED); c.ball((0, -.080, .185), .010, br)
    c.rod((0, .02, .22), (0, .02, .31), .022, br); c.lathe([(0, .30), (.09, .305), (.165, .345), (.155, .350), (.085, .318), (0, .314)], br, (0, .02, 0), .006); [apple(c, (a * .056, .02 + b * .056, .372), .053, h, k) for k, (a, b, h) in enumerate(((-1, -.5, APPLE), (1, -.5, 0xA9B843), (0, .8, APPLE)))]
JARS = ((-1.25, 0xD9534F, 0xF6EEDA), (-.95, 0xE8A83A, 0xD9702E), (-.65, 0x4FA3A5, 0xF0A9BC))
for i_, (x_, a_, b_) in enumerate(JARS):
    def sweets(c, a=a_, b=b_, i=i_):   # the jar itself is in glass()
        rng = np.random.default_rng(i); c.lathe([(0, .252), (.082, .252), (.086, .275), (.045, .300), (0, .302)], shade(BRASS, 0x9C6E2C, 14, .5), (0, 0, 0), .006); c.ball((0, 0, .322), .022, BRASS)
        for k in range(5):
            for q in range(8 - (k == 4) * 3): t = q * tau / 8 + k * .4; r = .052 if q % 3 else .022; c.ball((r * math.cos(t), r * math.sin(t), .030 + k * .036), .0235, (a, b)[(q + k) % 2], .0015)
    piece('sweets%d' % i_, 1.3, 1100, (x_, CM - .05, CT, 0))(sweets)
@piece('paper', 1.7, 1100, (1.22, CM + .08, CT, 0))
def _(c):   # brown paper and string
    for s in (-1, 1): c.box((s * .315, 0, 0), (.035, .20, .035), IRON, .012); c.box((s * .315, 0, 0), (.030, .055, .22), IRON, .012); c.ball((s * .335, 0, .165), (.018, .03, .03), IRON)
    pa = shade(0xCBA878, 0xA8845A, 9, .4); c.rod((-.275, 0, .165), (.275, 0, .165), .078, pa, k=.004); c.box((0, -.115, .004), (.52, .16, .010), pa, .005, .003, .002); c.line([(-.26, -.075, .15), (-.26, -.085, .08), (-.26, -.09, .012)], .006, pa)
    c.ball((.12, .0, .285), (.055, .055, .050), shade(0xE6D8B4, 0xB8A070, 90, .6), .003); c.line([(.17, -.01, .29), (.21, -.07, .20), (.19, -.12, .03)], .0055, 0xE6D8B4)
@piece('bags', 1.5, 700, (1.80, CM + .03, CT, -8))
def _(c):
    pa = shade(0xC9A06A, 0x9C7442, 12, .5)
    for k in range(6): c.box((.004 * (k % 3), .003 * k, k * .016), (.22, .155, .017), pa, .006, .002, .001)
    with c.at((-.02, .06, .092), az=12): c.box((0, 0, 0), (.135, .095, .20), pa, .014, .003, .003); c.text('PRUITT\'S', (0, -.049, .11), .019, RED, th=.006, k=.0015)
@piece('bell', 1.1, 800, (.76, CY0 + .13, CT, 0))
def _(c):   # new: ring for Walt, and a tray of chocolate bars
    c.cyl((-.09, 0, 0), .046, .014, 0x5C3A20, .005); c.lathe([(0, .016), (.042, .016), (.036, .042), (.018, .056), (0, .057)], BRASS, (-.09, 0, 0), .004); c.ball((-.09, 0, .068), .010, BRASS)
    c.box((.07, .01, 0), (.17, .13, .045), CREAM, .010); c.text('CHOCOLATE', (.07, -.056, .023), .016, RED, th=.006, k=.001)
    for k in range(4):
        with c.at((.01 + k * .040, .015, .030), ax=-14): c.box((0, 0, 0), (.036, .022, .095), (0x7A3A5A, 0x3E6E9E, 0xC8342C, 0x4C8A4C)[k], .005); c.box((0, -.002, .066), (.037, .022, .012), 0xE0C060, .003)

# ---------------------------------------------------------------- on the walls, overhead, on top of the shelves
@piece('prices', 1.9, 4200, (0, Y1 - .02, FL + 2.62, 0))
def _(c):
    c.box((0, -.015, -.35), (2.04, .06, .70), oak(), .025, .008); c.box((0, -.035, -.29), (1.90, .045, .58), shade(0x2B3130, 0x3B4442, 4, .7), .012); y = -.060
    c.text("TODAY'S PRICES", (0, y, .19), .095, 0xF0C25A, th=.010); c.line([(-.75, y, .115), (0, y, .105), (.75, y, .115)], .007, 0xF6EEDC)
    for k, (a, b) in enumerate((('PANTRY BASKET', '6'), ('CRATE OF GROCERIES', '25'), ('TIN OF COCOA', '8'))): z = .035 - k * .125; c.text(a, (-.17, y, z), .064, 0xF6EEDC, th=.010); c.text(b, (.72, y, z), .070, 0xF0C25A, th=.010)
def hanger(c, txt, size, w):
    c.box((0, 0, -.30), (w, .055, .22), shade(GREEN, GREEN2, 4, .4), .022, .006); [(c.box((0, s * .022, -.275), (w - .06, .030, .17), CREAM, .014, .005), c.rod((s * (w / 2 - .10), 0, -.10), (s * (w / 2 - .10), 0, .01), .010, IRON), c.torus((s * (w / 2 - .10), 0, -.085), .016, .006, IRON, axis=1)) for s in (-1, 1)]; c.text(txt, (0, -.037, -.190), size, RED2, th=.010, k=.003)
    with c.at((0, 0, 0), az=180): c.text(txt, (0, -.037, -.190), size, RED2, th=.010, k=.003)   # read from the counter too
for t_, x_ in (('DRY GOODS', GX[0]), ('PANTRY', GX[1])): piece('sign_' + t_[:3], 2, 1100, (x_, 2.26 - .02, CH - .15, 0))(lambda c, t=t_: hanger(c, t, .092 if len(t) > 7 else .110, .98))   # new: what is down each aisle, hung from a beam
@piece('hams', 2, 2600, (2.02, 4.86, CH - .15, 0))
def _(c):   # new: a rail of hams, sausage and a cheese, over the counter
    c.rod((-.62, 0, -.16), (.62, 0, -.16), .016, IRON); [c.rod((x, 0, -.16), (x, 0, .01), .011, IRON) for x in (-.5, .5)]
    for x, s in ((-.42, 1.0), (.40, .88)): c.line([(x, 0, -.145), (x + .02, 0, -.19), (x, 0, -.24)], .008, 0xD9C7A0); c.ball((x, 0, -.24 - .17 * s), (.095 * s, .085 * s, .125 * s), shade(0xB4583E, 0x7E3222, 14, .6), .02); c.rod((x, 0, -.30), (x, 0, -.235), .024, 0xE9DCC2, .020); [c.torus((x, 0, -.24 - z * s), r * s, .005, 0xE6D8B4) for z, r in ((.12, .083), (.20, .094))]
    for i, x in enumerate((-.16, -.05)):
        for k in range(4): z = -.215 - k * .098; c.line([(x + .016 * (-1) ** k, 0, z), (x + .024 * (-1) ** k, 0, z - .045), (x + .010 * (-1) ** k, 0, z - .088)], .027, shade(0x9A3A2A if i else 0xB0563A, 0x6E2418, 26, .6), n=3); c.ball((x, 0, z + .006), .010, 0xD9C7A0)
    c.line([(.15, 0, -.145), (.15, 0, -.25)], .007, 0xD9C7A0); c.lathe([(0, 0), (.055, -.03), (.070, -.12), (.050, -.18), (0, -.20)][::-1], 0xF0C86A, (.15, 0, -.24), .012); c.torus((.15, 0, -.272), .052, .007, 0xC8442E)
@piece('herbs', 2, 2000, (-1.02, 4.86, CH - .15, 0))
def _(c):   # new: bunches drying
    c.rod((-.42, 0, -.12), (.42, 0, -.12), .014, OAK2); [c.rod((x, 0, -.12), (x, 0, .01), .010, 0xD9C7A0) for x in (-.36, .36)]; rng = np.random.default_rng(12)
    for x, col, tip in ((-.26, 0x6E8E4E, 0x8EAE62), (-.02, 0x7A8A5E, 0x9A7ABC), (.24, 0x5E8248, 0xB6C27A)):
        c.torus((x, 0, -.215), .022, .008, 0xD9C7A0); c.rod((x, 0, -.13), (x, 0, -.21), .010, 0xD9C7A0)
        for i in range(13): a, r = i * 2.4, .018 * math.sqrt(i); p = (x + r * 1.5 * math.cos(a), r * 1.3 * math.sin(a), -.42 - rng.uniform(0, .06)); c.line([(x + .1 * r * math.cos(a), .1 * r * math.sin(a), -.16), (x + r * .5 * math.cos(a), r * .5 * math.sin(a), -.25), p], .010, col, .013); c.ball(p, (.020, .020, .032), tip, .006)
TOPB, TOPL, TOPK = FL + 2.223, FL + 2.138, FL + KH
@piece('crock', 1.8, 480, (-2.95, Y1 - .20, TOPB, 0), (2.55, Y1 - .20, TOPB, 40, .85), (LX + .22, 4.35, TOPL, 90, .9))
def _(c): c.lathe([(0, 0), (.115, 0), (.135, .05), (.135, .24), (.105, .29), (.115, .32), (0, .32)], lambda x, y, z: np.where((z > .22)[:, None], rgb(0x8A5A38), rgb(0xE6DAC0)), (0, 0, 0), .010); [c.line([(s * .12, 0, .25), (s * .175, 0, .235), (s * .125, 0, .17)], .015, 0x8A5A38) for s in (-1, 1)]; c.torus((0, 0, .06), .137, .006, 0x3E6E9E); c.ball((0, -.136, .14), (.045, .010, .045), 0x3E6E9E)
@piece('hamper', 1.9, 900, (-2.35, Y1 - .20, TOPB, 8), (3.05, Y1 - .20, TOPB, -12, .9), (LX + .22, 1.62, TOPL, 82))
def _(c):   # a lidded picnic basket
    wv = lambda x, y, z: mix(paint(len(x), STRAW), STRAW2, .6 * ss(np.sin(x * 95) * np.sign(np.sin(z * 100)) + np.sin(y * 95) * .4, .3, -.6)); c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .115), (.235, .150, .115), .03) - .004 * np.sin(x * 95) * np.sign(np.sin(z * 100)), wv, (-.25, .25, -.165, .165, 0, .24), .004); c.box((0, 0, .222), (.49, .325, .032), shade(STRAW, STRAW2, 30, .6), .014); c.line([(-.20, 0, .235), (-.17, 0, .36), (0, 0, .41), (.17, 0, .36), (.20, 0, .235)], .014, STRAW2); c.box((-.09, -.158, .10), (.16, .022, .13), check(CREAM, RED, .045, (0, 2)), .010)
@piece('tall_tin', 1.8, 420, (-1.75, Y1 - .20, TOPB, 0), (1.45, Y1 - .20, TOPB, 20), (LX + .22, 2.35, TOPL, 90), (LX + .22, 3.62, TOPL, 75))
def _(c): c.lathe([(0, 0), (.130, 0), (.130, .30), (0, .30)], shade(RED, RED2, 8, .4), (0, 0, 0), .010); [c.torus((0, 0, z), .137, .009, 0xE0AE3E) for z in (.02, .285)]; c.lathe([(0, .31), (.120, .31), (.050, .35), (0, .352)], shade(RED, RED2, 8, .4), (0, 0, 0), .008); c.ball((0, 0, .37), .020, 0xE0AE3E); c.ball((0, -.135, .155), (.085, .016, .085), CREAM); c.text('TEA', (0, -.146, .155), .062, GREEN2, th=.012, k=.002)
@piece('rooster', 1.7, 1100, (2.02, Y1 - .20, TOPB, 20))
def _(c):   # new: Walt's painted rooster keeps an eye on the till
    c.cyl((0, 0, 0), .10, .035, GREEN, .010); c.rod((0, 0, .03), (0, 0, .12), .022, 0xE0AE3E); b = shade(0xF1E6CC, 0xD2B88A, 14, .5); c.ball((.01, 0, .20), (.125, .085, .10), b, .02); c.rod((-.07, 0, .23), (-.11, 0, .35), .060, b, .044, k=.03); c.ball((-.115, 0, .37), (.048, .042, .046), b, .02); c.rod((-.155, 0, .37), (-.195, 0, .36), .015, 0xE0A030, .004)
    [c.ball((-.145 + k * .028, 0, .425 - .006 * k), (.018, .012, .026), RED, .008) for k in range(4)]; c.ball((-.145, 0, .325), (.014, .012, .026), RED); [c.ball((-.130, s * .038, .378), .008, INK) for s in (-1, 1)]; [c.ball((.03, s * .078, .205), (.070, .020, .050), 0xC06A34, .008) for s in (-1, 1)]
    for k, (a, col) in enumerate(((20, 0x2F6B66), (38, 0xC8342C), (56, 0x3E6E9E), (74, 0x2F6B66))): t = math.radians(a); c.line([(.09, 0, .22), (.13 + .08 * math.cos(t), 0, .24 + .12 * math.sin(t)), (.19 + .08 * math.cos(t), 0, .20 + .17 * math.sin(t))], .020, col, .014, k=.006)
@piece('churn', 1.9, 500, (IX - .30, 1.55, TOPK, 0), (IX - .30, 4.05, TOPK, 60, .85))
def _(c): st = shade(0x9FB0BE, 0x71879B, 10, .5); c.lathe([(0, 0), (.115, 0), (.120, .24), (.068, .33), (.072, .38), (0, .38)], st, (0, 0, 0), .010); c.lathe([(0, .38), (.082, .38), (.066, .42), (0, .425)], st, (0, 0, 0), .008); [c.torus((0, 0, z), r, .010, 0x71879B) for z, r in ((.02, .122), (.24, .126))]; [c.line([(s * .085, 0, .31), (s * .145, 0, .30), (s * .125, 0, .22)], .010, 0x71879B) for s in (-1, 1)]
@piece('eggs', 1.7, 1200, (IX - .32, 2.80, TOPK, -90))
def _(c):   # new: eggs in a wire basket's worth of straw
    c.lathe([(0, 0), (.14, 0), (.20, .13), (.185, .13), (.13, .02), (0, .02)], shade(STRAW, STRAW2, 40, .7), (0, 0, 0), .010); c.cyl((0, 0, .03), .165, .07, 0xD9BE72, .02); [c.ball((r * math.cos(a), r * math.sin(a), z), (.040, .034, .036), shade(h, 0xB98A60, 60, .3)) for r, a, z, h in [(.115, i * tau / 7, .125, (0xE8D2B4, 0xD8B28C, 0xF0E4CE)[i % 3]) for i in range(7)] + [(.045, i * tau / 3, .160, 0xE8D2B4) for i in range(3)]]; c.text('EGGS', (0, -.176, .070), .045, RED2, th=.022, k=.002)
@piece('wreath', 1.8, 2000, (0, Y0 + .06, TR1 + .33, 180, .8))
def _(c): DINER.pieces['wreath'][0](c)
@piece('clock', 1.7, 900, (IX - .02, 5.05, FL + 2.25, -90))
def _(c):   # new: an oak wall clock, always a little slow
    c.torus((0, -.03, 0), .185, .038, oak(), axis=1); c.P(lambda x, y, z: smax(np.hypot(x, z) - .175, np.abs(y + .02) - .025, .01), 0xFBF6EA, (-.18, .18, -.05, .01, -.18, .18), .004); [c.ball((.138 * math.sin(i * pi / 6), -.046, .138 * math.cos(i * pi / 6)), .013 if i % 3 == 0 else .008, INK) for i in range(12)]; c.rod((0, -.054, 0), (.050, -.054, .055), .010, INK); c.rod((0, -.058, 0), (-.02, -.058, .115), .008, INK); c.ball((0, -.06, 0), .016, RED)
    c.box((0, -.03, -.42), (.20, .07, .25), oak(), .03, .01); c.box((0, -.062, -.39), (.13, .02, .18), 0xF6E6BC, .01); c.rod((.02, -.070, -.23), (.035, -.070, -.33), .006, BRASS); c.ball((.036, -.072, -.335), (.026, .010, .026), BRASS)
@piece('photo', 1.5, 700, (-IX + .02, .62, FL + 1.62, 90))
def _(c):   # new: opening day, and the first coin
    c.box((0, -.015, -.21), (.50, .05, .42), oak(), .018); c.box((0, -.035, -.17), (.42, .02, .34), 0xEFE2C2, .006); c.box((0, -.044, -.08), (.32, .014, .20), 0xC9A878, .004); c.slab([(-.12, 0), (.12, 0), (.12, .11), (0, .14), (-.12, .11)], .014, 0x8A6A42, (0, -.052, -.08)); c.box((0, -.060, -.08), (.045, .012, .075), 0x4A3422, .003); [c.box((s * .065, -.060, -.05), (.05, .012, .045), 0xF0E0B0, .003) for s in (-1, 1)]; c.ball((0, -.048, -.125), (.024, .009, .024), 0xE0AE3E)
@piece('mat', 2.2, 900, (0, .74, FL + .012, 180))
def _(c): c.box((0, 0, 0), (.96, .58, .020), 0x3A3634, .009); c.box((0, 0, .005), (.87, .49, .019), shade(GREEN, GREEN2, 18, .6), .008); c.text('COME IN', (0, 0, .025), .125, CREAM, th=.006, up=True)

LAMPS = [(x, y, CH - .02, 0) for x, y in ((-1.6, 1.4), (1.6, 1.4), (-1.6, 3.4), (1.6, 3.4), (.4, 5.6))]
@piece('lamp', 1.6, 420, *LAMPS)
def _(c): c.lathe([(0, -.03), (.065, -.03), (.055, .0), (0, .0)], BRASS, (0, 0, 0), .008); c.rod((0, 0, 0), (0, 0, -.42), .011, BRASS); c.lathe([(0, -.475), (.078, -.475), (.070, -.44), (.030, -.40), (0, -.40)], shade(BRASS, 0x9C6E2C, 14, .5), (0, 0, 0), .008)

# ---------------------------------------------------------------- what glows
@glows('GroGlobe', 0xFFC672, 1.05, 1.6, 800, *LAMPS)
def _(c): c.lathe([(0, -.70), (.060, -.70), (.130, -.655), (.158, -.59), (.130, -.52), (.070, -.482), (0, -.482)], 0, (0, 0, 0), .012)
@glows('GroCoolerLight', 0xD0AC78, .17, 4, 60, (IX - .325, sum(KYS) / 2, FL, -90))
def _(c): c.box((0, .245, .31), (3.22, .03, 1.33), 0, .012)
@glows('GroCoolerTube', 0xFFDCA0, 1.1, 3, 80, (IX - .325, sum(KYS) / 2, FL, -90))
def _(c): c.rod((-1.58, -.20, 1.635), (1.58, -.20, 1.635), .020, 0)

# ---------------------------------------------------------------- build
def solids():   # what you walk into; never bigger than the clay, props_grocery stands on it
    B = [(LX + .21, sum(LYS) / 2, FL, .39, 3.78, 2.12), (sum(BXS) / 2, Y1 - .20, FL, 6.86, .37, 2.21), ((CX0 + CX1) / 2, CM, FL, 4.40, .60, .985), (IX - .325, sum(KYS) / 2, FL, .64, 3.38, 1.94),
         ((PX0 + PX1) / 2, .51, FL, 1.44, .58, .62), (-3.40, .72, FL, .42, .42, .32), (-2.85, .62, FL, .42, .42, .32), (-1.50, .46, FL, .46, .46, .60), (-1.97, .40, FL, .26, .26, .60), (-2.36, .40, FL, .42, .10, .30), (CX1 - .45, CM, CT, .40, .36, .45)]
    for x in GX: B += [(x, sum(GYS) / 2, FL, GW - .02, 2.18, 1.455)]
    return boxes('GroceryInside-colonly', B + [(*SODA, FL, .36, .50, .27)] + [(-IX + .30, y, FL, .33, .38, .45) for y in (Y1 - .35, Y1 - .90, Y1 - 1.45)])
def glass():
    out = [boxes('cooler_glass', [(KX[0] + .035, sum(KYS) / 2, FL + .29, .016, KYS[1] - KYS[0] - .10, 1.38)])]
    for x, *_ in JARS:
        prof = [(.060, .004), (.088, .012), (.092, .10), (.092, .215), (.080, .252)]; n = 20; V = [(x + r * math.cos(i * tau / n), CM - .05 + r * math.sin(i * tau / n), CT + z) for r, z in prof for i in range(n)]
        out.append(mesh_of('jar', V, [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(prof) - 1) for i in range(n)]))
    for o in out[1:]: only(o); bpy.ops.object.shade_smooth()
    return out
VIEWS = {'in': ((0, .9, 2.05), (.2, 5.5, 1.5)), 'left': ((-.1, 2.7, 2.05), (-3.6, 3.2, 1.3)), 'wall': ((-2.3, 1.3, 2.05), (-3.7, 3.6, 1.4)), 'cool': ((1.95, 1.2, 2.05), (3.7, 3.4, 1.3)), 'counter': ((.4, 3.9, 2.1), (.6, 5.4, 1.35)),
         'behind': ((-2.6, 6.4, 2.1), (1.5, 6.2, 1.3)), 'back': ((.6, 4.6, 2.2), (.2, 7.8, 2.0)), 'door': ((.4, 4.4, 2.1), (0, 0, 1.5)), 'bin': ((.4, 2.0, 2.0), (1.8, .5, .9)), 'corner': ((-2.3, 2.1, 2.0), (-2.6, .5, .8)), 'top1': ((-.9, 4.2, 1.9), (-.8, 5.2, 1.4)), 'top2': ((1.7, 4.2, 1.9), (1.8, 5.2, 1.4)), 'goods': ((-.6, 2.7, 1.6), (-1.6, 2.7, 1.15))}
if __name__ == '__main__': ROOM.build('clay_grocery_in', glass, solids, views=VIEWS)
