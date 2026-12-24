"""
The Falls, the movie theater at the end of Mill Cross, in clay, outside: cream stucco between pale blue tiled pilasters, a stepped tower, and the
marquee: two lit boards of what's playing, each in a ring of running light bulbs (cinema.gd chases them), the name over them in lit letters.
Measurements: east_shops.py; clay_shop.py explains how a building in clay is built.
    blender -b --factory-startup --python blender/build_cinema.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from build_records_inside import moon, pines, cat, waves, heart, boot

E, SHOP, WALL = outside('cinema'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
STUC, STUC2, TILE, TILE2, SALM, SALM2, TEAL, TEAL2, YELL = 0xEFE4C6, 0xD9C9A2, 0x8FB0BE, 0x6E91A2, 0xDB8468, 0xB9634A, 0x4C93A6, 0x2F6C7E, 0xEFCB6A
salmon, teal, yell = wood(SALM, SALM2, 5, .4), wood(TEAL, TEAL2, 5, .4), wood(YELL, 0xCFA544, 5, .4)

# ---------------------------------------------------------------- the front
brick = coursed((0xA5604A, 0x8E4E3C, 0xB56E56, 0x96543F), 0xB8A790, .34, .13)
@piece('brick', 13, 11000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (WALL.off(x, y) < -.02) & (z < RF - .1) | (y < .05))
def _(c): WALL.skin(c, *brick, -.25, lambda x, y: RF + .15 + 0 * x, RF + .2)
@piece('stucco', 11, 7000, (0, 0, 0, 0), vox=.0026)
def _(c):
    c.P(lambda x, y, z: np.maximum(np.maximum(smax(np.maximum(np.abs(x) - X2, np.abs(y - .02) - .06 - .006 * noise(x, y * 0, z, 2.5)), np.maximum(z - FH, 2.5 - z), .03), WALL.cut(x, y, z)), -9), shade(STUC, STUC2, 1.6, .55), (-X2, X2, -.09, .10, 2.4, FH + .02), .006)
    c.box((0, .22, 6.3), (2 * X2 - .1, .30, FH - 6.36), STUC2, .03); snowcap(c, -X2 + .1, X2 - .1, -.03, .38, FH - .01, .12, .05, .02, 4)
dome = lambda r: (lambda x: r[1] + np.sqrt(np.maximum(r[2] ** 2 - (x - r[0]) ** 2, 0)))
@piece('pilasters', 10, 12000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: (y > .04) & (z < FH - .1))
def _(c):
    for g in (-1, 1):
        tiled(c, *sorted((g * (X2 - .62), g * (X2 + .04))), .0, FH + .32, .11, TILE, TILE2, .33); r = (g * 3.75, 7.55, .45); tiled(c, r[0] - .45, r[0] + .45, 2.97, 8.05, .14, TILE, TILE2, .30, dome(r))
        tiled(c, *sorted((g * 1.35, g * 1.95)), 2.97, 8.35, .18, TILE, TILE2, .30); c.ball((g * 3.75, -.05, 8.02), (.40, .16, .08), snowy, .03); snowcap(c, *sorted((g * (X2 - .60), g * (X2 + .02))), -.10, .05, FH + .30, .10, .04, .012, 7); snowcap(c, *sorted((g * 1.38, g * 1.92)), -.16, .05, 8.33, .10, .04, .012, 7)
    tiled(c, -1.40, 1.40, 2.97, 8.75, .24, TILE, TILE2, .35); tiled(c, -.42, .42, 2.97, 9.15, .32, 0xA6C2CE, TILE, .28); snowcap(c, -1.36, 1.36, -.20, .05, 8.73, .10, .04, .012, 6); snowcap(c, -.40, .40, -.30, .05, 9.13, .10, .04, .012, 7)
    for g in (-1, 1):   # the scrolls on the tower, and its fluting
        for z in (5.95, 6.55): c.torus((g * .88, -.25, z), .20, .040, TILE2, axis=1); c.torus((g * .88, -.25, z), .08, .030, TILE2, axis=1)
        for k in range(3): c.rod((g * (.60 + k * .22), -.255, 7.05), (g * (.60 + k * .22), -.255, 8.45 - k * .12), .034, TILE2)
@piece('tower_back', 6, 900, (0, 0, 0, 0))
def _(c): c.box((0, .35, 6.3), (3.8, .62, 2.0), TILE2, .04); c.box((0, .35, 8.2), (2.7, .62, .50), TILE2, .04); snowcap(c, -1.9, 1.9, .10, .66, 8.28, .10, .04, .012, 6)
flat_roof(SHOP, E, wood(STUC2, 0xB9A67C), .45)
BLIND = [(g * 2.70, 5.15) for g in (-1, 1)]
@piece('upstairs', 3, 900, *[(x, 0, z, 0) for x, z in BLIND])
def _(c): frames(c, [(-.42, .42, 0, .95)], wood(TILE2, TEAL2), .10, -.06, .12); [c.box((x, -.06, 0), (.05, .06, .95), TILE2, .01) for x in (-.14, .14)]
glows('CinemaUpstairs', 0xFFC878, .9, 2, 40, *[(x, -.045, z + .02, 0) for x, z in BLIND])(lambda c: c.box((0, 0, 0), (.80, .03, .90), 0, .01))

# ---------------------------------------------------------------- under the marquee: doors, the ticket window, what's on
@piece('base', 9, 7500, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: y > .05)
def _(c):
    tiled(c, .42, X2 - .62, -.05, 2.5, .07, TILE, TILE2, .33); tiled(c, -.95, .42, -.05, 1.04, .07, SALM, SALM2, .24); tiled(c, -X2 + .62, -5.18, -.05, 2.5, .07, SALM, SALM2, .24); tiled(c, -1.02, -.78, -.05, 2.5, .09, SALM, SALM2, .24); c.box((X2 / 2 + .1, -.03, -.08), (X2 - .9, .14, .22), stony(STONES[1], STONES[0]), .03)
piece('steel', 5, 3000, (0, 0, 0, 0))(lambda c: (frames(c, E.panes[:3] + [E.door], wood(0xD9D4C8, 0xB4AE9E, 8, .3), .085), frames(c, E.panes[3:], wood(SALM2, 0x8E4836), .10, .05, .26), [c.rod((x + g * .30, -.02, 1.0), (x + g * .30, -.02, 1.4), .016, CHROME) for x, g in ((-4.62, 1), (-3.62, 1), (-1.58, -1))]))
door(SHOP, E, wood(0xD9D4C8, 0xB4AE9E, 8, .3), 0xB4AE9E)
@piece('ticket', 2.2, 1500, (-.20, -.02, 0, 0))
def _(c): c.box((0, -.10, 1.00), (1.20, .30, .06), CHROME, .02); c.box((0, -.08, .10), (1.10, .10, .80), wood(0xD8D3C6, 0xB0AA98), .02); [c.rod((x, -.135, .14), (x, -.135, .86), .016, STEEL) for x in np.linspace(-.48, .48, 9)]
@piece('ticketsign', 1.6, 900, (-.20, -.04, 2.40, 0))
def _(c): label(c, .92, .17, RED, [('TICKETS', 0, 0, .095, CREAM)], CREAM)
CASES = [(1.18 + k * .74, -.09, 1.50, 0) for k in range(3)] + [(5.02, -.09, 1.50, 0)]
@piece('cases', 4.6, 3200, (0, 0, 0, 0))
def _(c):
    for x0, x1 in ((.78, 3.08), (4.55, 5.49)): c.box(((x0 + x1) / 2, -.07, .86), (x1 - x0, .10, 1.28), salmon, .03); c.box(((x0 + x1) / 2, -.095, .96), (x1 - x0 - .20, .09, 1.08), BLACK, .02)
FILMS = ((moon, 0x2E3A5E, 'SNOWED IN', 'A LOVE STORY'), (pines, 0x9CC4D8, 'LAST SLED HOME', 'BASED ON A TRUE HILL'), (cat, 0xE68038, 'TOMCAT', 'HE KNOWS'), (waves, 0x34587E, 'THE DEEP END', 'STARTS WEDNESDAY'))
for k, (art, bg, t, u) in enumerate(FILMS): piece('film%d' % k, 1.0, 900, (CASES[k][0], -.152, 1.50, 0, 2.05), hide=lambda x, y, z, n: n[:, 1] > .6)(lambda c, a=art, b=bg, t=t, u=u: poster(c, b, a, t, u))
@piece('glassblock', 3, 2600, (3.85, -.075, .86, 0))
def _(c):
    c.box((0, .02, -.04), (1.24, .10, 1.30), TILE2, .02)
    for i in range(5):
        for j in range(5): c.box(((i - 2) * .232, -.045, .02 + j * .236), (.215, .05, .218), lambda x, y, z: mix(paint(len(x), 0xCFE3E4), 0x8FB4B8, .5 * ss(noise(x, y * 0, z, 22), -.2, .9)), .03)
@piece('mat', 2.6, 500, (-3.1, -.60, .0, 0))
def _(c): c.box((0, 0, -.02), (3.9, 1.0, .035), checks(SALM2, 0x7E3A2C, .22, CREAM, .012), .012)
@piece('bin', 1.6, 900, (4.15, -.55, 0, 0), block=True)
def _(c): bin_(c); c.ball((0, 0, .82), (.16, .16, .05), snowy, .02)

# ---------------------------------------------------------------- the marquee
ANG = 13.4; CA, SA = math.cos(math.radians(ANG)), math.sin(math.radians(ANG)); BL = 5.5                      # the boards' turn and length
MID = [(g * 3.13, -1.62, 0, g * ANG) for g in (-1, 1)]                                                       # a board's middle
PLAN = lambda o: [(-X2 + .02 - o * .3, .0), (-X2 + .02 - o * .3, -.92 - o), (0, -2.42 - o), (X2 - .02 + o * .3, -.92 - o), (X2 - .02 + o * .3, .0)]
@piece('canopy', 11, 9000, (0, 0, 0, 0), vox=.0024)
def _(c):
    c.flat(PLAN(0), .06, wood(0xF4EBD2, 0xDCCDA6, 3, .3), (0, 0, 2.94), .02)
    for z, h, o, q in ((2.99, .11, .04, teal), (3.09, .09, .07, yell), (3.17, .14, .05, salmon), (4.54, .10, .05, yell), (4.63, .12, .03, teal)): c.flat(PLAN(o), h, q, (0, 0, z), .02)
    c.flat(PLAN(-.10), 1.28, salmon, (0, 0, 3.28), .02)
    c.P(lambda x, y, z: smax(np.abs(z - 4.80) - .05 - .02 * noise(x, y, z * 0, 5), np.maximum(np.maximum(np.abs(x) - 5.95, y - .02), -(y + 2.30 - np.abs(x) * .243) + .12 + .05 * np.sin(x * 3.1)), .05), snowy, (-6.1, 6.1, -2.4, .02, 4.7, 4.92), .02)
@piece('boardframe', 5.6, 2400, *MID)
def _(c):   # the lit panel is a glow; its frame, its rails for the letters
    for x in (-BL / 2 + .10, BL / 2 - .10): c.box((x, -.02, 3.31), (.24, .14, 1.23), wood(RED, RED2, 6, .4), .03)
    for z in (3.31, 4.35): c.box((0, -.02, z), (BL, .14, .19), wood(RED, RED2, 6, .4), .03)
    [c.box((0, -.045, z), (BL - .40, .020, .014), 0x8E8A80, .004) for z in (3.70, 4.03)]
glows('CinemaBoard', 0xFFF3D6, .62, 5.6, 60, *MID)(lambda c: c.box((0, -.01, 3.48), (BL - .34, .06, .90), 0, .01))
@piece('letters', 3.6, 5200, *MID)
def _(c):
    c.text('NOW PLAYING', (0, -.050, 4.195), .175, 0xB4242A, .014)
    for z, t, h in ((3.865, 'SNOWED IN', '7:00'), (3.590, 'LAST SLED HOME', '9:15')): f = .165; c.text(t, (-.62, -.050, z), f, BLACK, .014); c.text(h, (2.02, -.050, z), f, 0xB4242A, .014)
P0 = ring_of(BL - .20, 1.05, .215)
while len(P0) % 3: P0.pop()
BULBS = [q for x, y, _, a in MID for q in on_wall(P0, x + .115 * math.sin(math.radians(a)), y - .115 * math.cos(math.radians(a)), 3.93, a)]
CASEB = [q for x, w in ((1.93, 2.20), (5.02, .84)) for q in [(x + u, -.145, 1.50 + v, 0) for u, v in (lambda P: P[:len(P) - len(P) % 3])(ring_of(w, 1.18, .19))]]   # round the poster cases
SOFFIT = [(x, y, 2.925, 0) for y, X in ((-.45, 5.4), (-1.10, 4.2), (-1.75, 1.8)) for x in np.linspace(-X, X, 3 * round(X / .9))]                                  # under the canopy
for k in range(3): glows('CinemaBulb%d' % k, 0xFFD27A, 3.4, 1.1, 44, *[(*p, .92) for p in BULBS[k::3]], *[(*p, .62) for p in CASEB[k::3]])(bulb)
glows('CinemaSoffit', 0xFFDDA0, 1.6, 1.1, 44, *SOFFIT)(bulb)
@piece('sockets', 1.1, 60, *[(x + .040 * math.sin(math.radians(a)) * -1, y + .040 * math.cos(math.radians(a)), z, a) for x, y, z, a in BULBS])
def _(c): c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .038, np.abs(y) - .03), BRASS, (-.04, .04, -.03, .03, -.04, .04), .004)

@piece('name', 5.2, 6200, *[(x, y, 0, a) for x, y, _, a in MID])
def _(c): c.text('FALLS', (0, .02, 5.28), .92, wood(0xC23A2E, 0x8E241E, 5, .4), .115); [c.rod((x, .10, 4.72), (x, .10, 5.0), .03, IRON) for x in np.linspace(-2.0, 2.0, 7)]
glows('CinemaName', 0xFFE2B0, .95, 5.2, 900, *[(x, y, 0, a) for x, y, _, a in MID])(lambda c: c.text('FALLS', (0, -.10, 5.28), .92, 0, .020))
@piece('fin', 5, 5200, (0, 0, 0, 0), vox=.0024)
def _(c):   # the prow between the boards
    c.box((0, -2.02, 2.90), (.44, 1.05, 4.02), salmon, .08); c.rod((0, -2.36, 6.95), (0, -2.36, 7.62), .17, salmon); c.ball((0, -2.40, 7.66), (.20, .24, .18), wood(RED, RED2), .03)
    for g in (-1, 1): c.box((g * .30, -1.98, 2.96), (.13, .92, 3.40), teal, .04); c.box((g * .43, -1.92, 2.96), (.13, .78, 3.02), yell, .04)
    for k in range(3): c.rod((-.10 + k * .10, -2.555, 3.1), (-.10 + k * .10, -2.555, 6.75), .022, SALM2)
    c.ball((0, -2.38, 7.82), (.15, .18, .06), snowy, .02); [c.ball((g * .43, -1.95, 5.98), (.09, .36, .05), snowy, .02) for g in (-1, 1)]
glows('CinemaNeon', 0xFF6A4A, 2.6, 4.6, 500, (0, 0, 0, 0))(lambda c: [c.rod((g * .19, -2.565, 3.05), (g * .19, -2.565, 6.80), .022, 0) for g in (-1, 1)])
@piece('lower', 6.5, 3600, (0, 0, 0, 0))
def _(c): c.box((0, -.05, 2.50), (2 * X2 - 1.3, .14, .46), wood(RED, RED2, 6, .4), .03)
glows('CinemaBoard', 0xFFF3D6, .62, 6.5, 60, (0, 0, 0, 0))(lambda c: c.box((0, -.11, 2.56), (2 * X2 - 1.5, .05, .34), 0, .01))
@piece('lowerwords', 3.6, 2600, (0, 0, 0, 0))
def _(c): c.text('SHOWS 7 & 9 NIGHTLY', (-3.2, -.142, 2.73), .150, BLACK, .012); c.text('THE DEEP END STARTS WED', (2.75, -.142, 2.73), .150, 0xB4242A, .012)
DRIFTS = drifts_at(X2, D)
piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((0, -15, 3.0), (0, 0, 4.1)), 'left': ((-9, -10, 3.4), (-.5, 0, 3.6)), 'right': ((9, -10, 5.4), (.5, 0, 3.8)), 'board': ((-2.6, -6.2, 2.4), (-2.6, -1.6, 4.0)), 'door': ((-1.8, -5.0, 1.7), (-1.8, 0, 1.6)), 'cases': ((2.8, -3.9, 1.6), (2.8, 0, 1.5)), 'back': ((14, D + 12, 9), (0, D / 2, 3))}
if __name__ == '__main__': SHOP.build('clay_cinema', solids=lambda: drift_solids('CinemaDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
