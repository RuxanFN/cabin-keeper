"""
The post office's outside in clay: cream clapboard with navy trim and red sashes, parapets that follow the roof and curl at the
front, the porch on its square columns, the navy sign in the gable, the drop box and the sled of parcels. The glass and the
colliders are post_office.py's, on the same measurements; clay_shop.py explains how a shop in clay is built.
    blender -b --factory-startup --python blender/build_post.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

CLAP, CLAP2, NAVY, NAVY2, RED, RED2, PARA, PARA2 = 0xF1ECDF, 0xD8D0BE, 0x34507F, 0x22365A, 0xAC3B34, 0x7E2722, 0x96503A, 0x6C3424
CONC, CONC2, KRAFT, KRAFT2, OAK, OAK2 = 0xB9B5AE, 0x98938A, 0xC39A66, 0x94703F, 0x9A6238, 0x6A3E20
GREY = (0x848B95, 0x767D87, 0x8F959E, 0x6B727C)
X2, D, T = 3.5, 6.0, .18
EY, EZ, RY, RZ = -2.2, 2.95, 2.6, 5.4                      # the porch roof's eave and the ridge: y, top of the roof there
SL = (RZ - EZ) / (RY - EY); AD = math.degrees(math.atan(SL)); CA, SA = math.cos(math.atan(SL)), math.sin(math.atan(SL))
def rz(y): return RZ - np.abs(y - RY) * SL
def zp(y): return rz(y) + .42                              # the side parapets' top
DX, DW, DH = -1.75, 1.05, 2.3
WX, WW, WZ0, WZ1 = 1.3, 2.7, .95, 2.45
SIDE = {1: (1.2, 1.0, 1.0, 2.3), -1: (4.9, 1.0, 1.0, 2.3)}   # side windows: middle y, width, z0, z1
WALL = Walls(X2, D, [(DX - DW / 2 - .03, DX + DW / 2 + .03, -.3, DH + .57), (WX - WW / 2, WX + WW / 2, WZ0, WZ1)], [(g, y - w / 2, y + w / 2, a, b) for g, (y, w, a, b) in SIDE.items()])
OUTSIDE = Shop('PostOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
white, navy, red, para = wood(CLAP, CLAP2, 6, .4), wood(NAVY, NAVY2, 6, .45), wood(RED, RED2, 7, .45), stony(PARA, PARA2, 6, .5)

# ---------------------------------------------------------------- walls
def lapped(u, z, z0=.28, bh=.2, seam=3.1):   # the clapboards' relief and colour, as Walls.boards
    r = (z - z0) / bh; t = r % 1; j = np.abs((u / seam + .37 * np.floor(r) + .5) % 1 - .5) * seam; return .044 - .030 * t - .02 * ss(t, .9, 1) - .02 * (1 - ss(t, 0, .1)) - .008 * (1 - ss(j, .004, .02))
def lapcol(u, z, z0=.28, bh=.2, seam=3.1): r = np.floor((z - z0) / bh); return mix(mix(paint(len(u), CLAP), CLAP2, .5 * hash2(r, np.floor(u / seam + .37 * r))), 0xE4D3AE, .25 * ss(noise(u * .25, z * 0, z * 3, 9), .1, .9))
LAPC = lapcol
def lapcol(u, z, z0=.28): return rows(lambda a, b: LAPC(a, b, z0), z0, .2)(u, z)
@piece('front', 5.4, 6500, (0, 0, 0, 0), vox=.0027, hide=WALL.hidden(3.4))
def _(c):
    f = lambda x, y, z: np.where(y < D / 2, y, D - y)   # how far in from the front or the back wall
    c.P(lambda x, y, z: np.maximum(smax(np.maximum(-f(x, y, z) - lapped(x, z), f(x, y, z) - .06), np.maximum(np.abs(x) - X2 + .05, np.maximum(.28 - z, z - np.where(y < D / 2, 3.12, 3.62))), .01), WALL.cut(x, y, z)), lambda x, y, z: lapcol(x, z), (-X2, X2, -.06, D + .06, .26, 3.64), .004)
@piece('sides', 6.4, 10500, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (np.abs(x) < X2 - .03) & (y > .06) & (y < D - .04) & (z < rz(y) - .12))
def _(c):   # up past the roof, and forward over the porch as a deep rake, all one outline
    P = [(0, .28), (D, .28), (D, zp(D)), (RY, zp(RY)), (EY, zp(EY)), (EY, 2.80), (0, 2.80)]
    c.P(lambda x, y, z: np.maximum(smax(np.abs(np.abs(x) - 3.41) - .09 - lapped(y, z), poly2(y, z, np.asarray(P)), .015), WALL.cut(x, y, z)), lambda x, y, z: lapcol(y, z), (-X2 - .06, X2 + .06, EY - .02, D + .02, .26, zp(RY) + .02), .004)
@piece('footing', 5.4, 6000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, .30)
@piece('corners', 4.6, 2600, (0, 0, 0, 0))
def _(c):
    for g in (-1, 1): c.box((g * (X2 - .04), -.04, .0), (.22, .16, 2.86), navy, .03); c.box((g * (X2 - .02), D, .0), (.20, .20, float(zp(D)) - .35), navy, .03)
@piece('caps', 5.6, 5600, (0, 0, 0, 0), vox=.0026)
def _(c):   # red-brown on a cream band, a curl at the front, snow along the top
    for g in (-1, 1):
        for y0, y1 in ((EY, RY), (RY, D)):
            z0, z1 = float(zp(y0)), float(zp(y1)); L = math.hypot(y1 - y0, z1 - z0); a = math.degrees(math.atan2(z1 - z0, y1 - y0))
            with c.at((g * X2, (y0 + y1) / 2, (z0 + z1) / 2), ax=a):
                c.box((0, 0, -.13), (.30, L + .04, .13), CREAM, .035); c.box((0, 0, .0), (.38, L + .10, .11), para, .045)
                c.P(lambda x, y, z, L=L: rbox(x, y, z, (0, 0, .135), (.15, L / 2 + .02, .045), .045) - .018 * noise(x, y, z * 0, 3), snowy, (-.2, .2, -L / 2 - .06, L / 2 + .06, .07, .22), .02)
        c.box((g * X2, D + .03, float(zp(D)) - .62), (.34, .11, .64), para, .035); c.box((g * X2, EY - .03, 2.78), (.32, .09, .36), CREAM, .03)
        c.line([(g * X2, EY - .02 + .19 * (1 - .085 * i) * math.cos(-1.2 + i * .62) * .9, 2.70 + .19 * (1 - .085 * i) * math.sin(-1.2 + i * .62 + pi)) for i in range(11)], .062, para, .040, n=3); c.ball((g * X2, EY - .02, 2.70), (.16, .07, .07), CREAM, .01)

# ---------------------------------------------------------------- the roof and its gable
XR = X2 - .10; FL_, BL = (RY - EY) / CA, (D + .35 - RY) / CA
@piece('roof', 6.2, 9500, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (y > .1) & (y < D - .05))
def _(c):
    with c.at((0, (EY + RY) / 2 + SA * .04, (EZ + RZ) / 2 - CA * .04), ax=AD): slope(c, XR, FL_, 1.25, GREY, .26, .32)
    y = D + .35
    with c.at((0, (y + RY) / 2 - SA * .04, (float(rz(y)) + RZ) / 2 - CA * .04), az=180):
        with c.at((0, 0, 0), ax=AD): slope(c, XR, BL, .75, GREY, .26, .32)
    c.rod((-XR + .1, RY, RZ + .07), (XR - .1, RY, RZ + .07), .12, snowy, k=.12)
    c.box((0, EY - .03, EZ - .25), (2 * XR, .09, .23), white, .03); c.box((0, D + .38, float(rz(y)) - .25), (2 * XR, .09, .23), white, .03)
    icicles(c, -XR + .1, XR, EY - .05, EZ - .22, .29, .10, .36, .034, 3); icicles(c, -XR + .1, XR, D + .40, float(rz(y)) - .22, .37, .10, .30, .034, 4)
@piece('chimney', 2.4, 1300, (2.85, 2.65, float(rz(2.65)) - .3, 0))
def _(c): bricks(c, (0, 0, 0), (.50, .50, .85), STONES, MORTAR, .25, .14); c.box((0, 0, .83), (.63, .63, .10), STONES[1], .03); snowcap(c, -.28, .28, -.28, .28, .92, .12, .05, .015, 8); c.torus((0, 0, .38), .29, .07, snowy, k=.05)
YD, H2, ZE, ZP = -.9, 1.7, 4.55, 5.35; ZB = float(rz(YD)) - .06; A2 = math.degrees(math.atan((ZP - ZE) / H2)); YR = RY - (RZ - ZP) / SL
@piece('gable', 4.4, 6800, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (y > YD + .25) & (n[:, 2] < -.3))
def _(c):
    F = np.asarray([(-H2, ZB - .1), (H2, ZB - .1), (H2, ZE), (0, ZP), (-H2, ZE)]); c.P(lambda x, y, z: smax(np.abs(y - YD - .08) - .06 - lapped(x, z, ZB), poly2(x, z, F), .015), lambda x, y, z: lapcol(x, z, ZB), (-H2, H2, YD - .05, YD + .22, ZB - .1, ZP), .004)
    yE = RY - (RZ - ZE) / SL; Q = np.asarray([(YD, ZB - .1), (YD, ZE), (yE + .1, ZE)]); c.P(lambda x, y, z: smax(np.abs(np.abs(x) - H2 + .06) - .05 - lapped(y, z, ZB), poly2(y, z, Q), .015), lambda x, y, z: lapcol(y, z, ZB), (-H2 - .06, H2 + .06, YD, yE + .1, ZB - .1, ZE), .004)
    L = (H2 + .3) / math.cos(math.radians(A2)); Y0 = YD - .3; DL = YR - Y0
    for g in (-1, 1):
        with c.at((g * (H2 + .3) / 2, (Y0 + YR) / 2, ZP - (ZP - ZE) / H2 * (H2 + .3) / 2 + .03), az=g * 90):
            with c.at((0, 0, 0), ax=A2): slope(c, DL / 2, L, .20, GREY, .26, .32)
        with c.at((g * (H2 + .15) / 2, YD - .33, ZP - (H2 + .15) / 2 * (ZP - ZE) / H2 - .02), ay=g * A2): c.box((0, 0, -.12), (L + .02, .09, .23), white, .03)
        with c.at((g * (H2 - .22), YD - .05, ZE - .22), ay=g * -40): c.box((0, 0, -.22), (.09, .09, .44), white, .025)
    c.rod((0, Y0 + .1, ZP + .11), (0, YR, ZP + .11), .09, snowy, k=.1); c.box((0, YD - .05, ZE - .05), (H2 * 2 + .06, .10, .10), white, .025); c.box((0, YD - .06, ZP - .58), (.10, .09, .52), white, .025); c.box((0, YD - .06, ZP - .60), (.95, .09, .08), white, .025)
SZ = (ZB + ZE) / 2 + .02
@piece('sign', 3.2, 4600, (0, YD - .04, SZ, 0))
def _(c):
    c.box((0, 0, -.49), (3.10, .10, .98), CREAM, .04); c.box((0, -.045, -.42), (2.96, .09, .84), navy, .03); c.text('POST OFFICE', (0, -.095, .14), .245, CREAM, .028, 'slab'); c.text('MAPLEWOOD FALLS', (0, -.095, -.25), .115, CREAM, .018)
    c.rod((-.95, -.092, -.08), (.95, -.092, -.08), .012, CREAM); snowcap(c, -1.48, 1.48, -.08, .05, .485, .08, .035, .014, 6)
@piece('horn', 1.8, 1700, (0, YD - .10, ZP - .30, 0))
def _(c):   # new: a brass post horn in the gable's peak, on a red ribbon
    b = wood(0xD0A04C, 0x9C6E2C, 14, .5); c.torus((0, -.03, -.01), .105, .021, b, axis=1); c.line([(-.10, -.055, -.05), (-.21, -.055, -.085), (-.27, -.055, -.09)], .015, b, .013); c.line([(.08, -.055, .07), (.18, -.055, .115), (.27, -.055, .15)], .021, b, .040); c.ball((.285, -.055, .157), (.030, .058, .070), b, .02); c.ball((0, -.055, .115), (.05, .025, .03), RED, .006)

# ---------------------------------------------------------------- the porch
@piece('porch', 4.8, 3400, (0, 0, 0, 0), vox=.0026)
def _(c):   # its concrete floor is the shell's (boots leave tracks on it); columns, beams, ceiling
    c.box((0, -1.75, 2.77), (2 * X2 - .12, .32, .26), white, .035)
    for k in range(23): c.box((0, -2.04 + k * .0886, 3.005), (2 * X2 - .36, .082, .035), wood(CLAP, CLAP2, 5, .3 + .3 * (k % 2)), .012)
    for g in (-1, 1):
        x = g * (X2 - .3); c.box((x, -.90, 2.78), (.23, 1.75, .24), white, .03)
        c.box((x, -1.75, .05), (.42, .42, 2.62), white, .03); c.box((x, -1.75, .05), (.60, .60, .12), white, .03)
        for k in range(5): c.box((x, -1.75, .16 + k * .185), (.55 + .012 * (k % 2), .55, .17), wood(CLAP, CLAP2, 5, .3 + .15 * (k % 3)), .028)
        c.box((x, -1.75, 1.08), (.64, .64, .09), white, .035); c.box((x, -1.75, 2.58), (.52, .52, .09), white, .03); c.box((x, -1.75, 2.68), (.62, .62, .08), white, .03)
        for a in (.14, -.14): c.box((x + a, -1.97, 1.26), (.05, .03, 1.24), white, .012)
        c.ball((x, -1.92, 1.175), (.26, .12, .035), snowy, .03); c.ball((x - g * .1, -2.10, .07), (.36, .17, .05), snowy, .04)
@piece('garland', 3.4, 5200, (0, -1.93, 2.86, 0), vox=.0024)
def _(c):   # swagged along the porch beam, a bow where it is hung
    rng = np.random.default_rng(11); A_ = [-3.0 + k * 2.0 for k in range(4)]; at = lambda x: -.26 * math.sin(pi * ((x + 3.0) / 2.0 % 1)); n = 60
    for i in range(n): a, b = -3 + 6 * i / n, -3 + 6 * (i + 1) / n; c.rod((a, -.03, at(a + 1e-4)), (b, -.03, at(b - 1e-4)), .050, GREEN2, k=.02)
    for i in range(330): x = rng.uniform(-3, 2.99); t = rng.uniform(-2.6, 2.6) ; c.rod((x, -.03, at(x)), (x + rng.uniform(-.09, .09), -.03 - .115 * abs(math.cos(t / 2)), at(x) + .10 * math.sin(t)), .020, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.005)
    for i in range(46): x = -2.93 + i * .13; c.ball((x, -.115, at(x) + .035 * math.sin(i * 2.4)), .021, (BERRY, BERRY, 0xE8B84A)[i % 3], .003)
    for x in (-2, 0, 2):
        for g in (-1, 1): c.ball((x + g * .035, -.11, at(x - .001) - .045), (.032, .032, .055), 0x7A4E2C, .004, .006, 40)
    for x in A_:
        for g in (-1, 1): c.ball((x + g * .075, -.10, .045), (.075, .035, .048), RED, .010); c.rod((x + g * .02, -.10, .02), (x + g * .075, -.115, -.17), .022, RED, .030)
        c.ball((x, -.125, .040), .032, RED)

# ---------------------------------------------------------------- the door and the windows
@piece('doorcase', 3, 2100, (DX, 0, 0, 0))
def _(c):
    for g in (-1, 1): c.box((g * (DW / 2 + .075), -.02, 0), (.16, .13, DH + .62), navy, .03); c.box((g * (DW / 2 - .005), T / 2, .0), (.055, T + .02, DH + .60), red, .015); c.box((g * DW / 6, .01, DH + .06), (.045, .05, .50), red, .014)
    c.box((0, -.02, DH + .55), (DW + .31, .13, .15), navy, .03); c.box((0, -.05, DH + .69), (DW + .46, .22, .07), CREAM, .025); c.box((0, T / 2 - .02, DH), (DW, T + .04, .08), red, .018); c.box((0, T / 2 - .02, DH + .52), (DW, T + .04, .06), red, .018)
    c.box((0, .05, -.02), (DW, .30, .085), stony(CONC, CONC2), .02); doormat(c, -.32, .055, .8, 0x8A6A46, NAVY)
@piece('door', 2.2, 2700, (DX, T / 2, .04, 0), vox=.0026)
def _(c):   # shut; build() hangs it on its hinge
    w, h = DW - .06, 2.22; q = wood(0xF1ECDF, 0xD6CDBA, 7, .4)
    for g in (-1, 1): c.box((g * (w / 2 - .058), 0, .005), (.117, .060, h - .005), red, .02)
    for z, t in ((.005, .26), (.92, .17), (h - .15, .15)): c.box((0, 0, z), (w - .02, .058, t), red, .02)
    c.box((0, 0, .2), (w - .2, .030, .75), RED2, .01); c.box((0, 0, .32), (w - .34, .066, .54), red, .026); c.box((0, -.031, .045), (w - .14, .014, .15), wood(BRASS, 0x9C6E2C, 20), .006)
    for y in (-1, 1): c.box((0, y * .032, .965), (.34, .014, .085), BRASS, .010); c.box((0, y * .040, .990), (.25, .010, .030), 0x4A3416, .006); c.box((w / 2 - .075, y * .034, .78), (.06, .014, .24), BRASS, .006); c.rod((w / 2 - .075, y * .03, .89), (w / 2 - .075, y * .078, .89), .012, BRASS); c.ball((w / 2 - .075, y * .088, .89), (.034, .026, .034), BRASS)
@piece('window', 3.2, 3000, (WX, 0, WZ0, 0))
def _(c):
    w, h = WW, WZ1 - WZ0; sash(c, w, h, 3, T / 2, T + .06, red); c.box((0, T / 2, h - .42), (w, T + .02, .065), red, .02)
    for k in range(1, 6):
        if k % 2: c.box((w * (k / 6 - .5), T / 2, h - .40), (.040, T - .02, .34), red, .012)
    casing(c, w, h, navy); c.box((0, -.09, h + .185), (w + .44, .20, .055), CREAM, .02); c.box((0, -.095, -.055), (w + .36, .24, .035), CREAM, .015)
@piece('side_window', 2.6, 1500, *[(g * X2, y, a, g * 90) for g, (y, w, a, b) in SIDE.items()])
def _(c): sash(c, 1.0, 1.3, 2, T / 2, T + .05, red); c.box((0, T / 2, .86), (1.0, T, .055), red, .018); casing(c, 1.0, 1.3, navy)
LAMPS = [(DX + g * .82, -.04, 2.05, 0) for g in (-1, 1)]
@piece('lamp', 1.4, 700, *LAMPS)
def _(c): lantern(c)
@glows('PostLamp', 0xFFD79A, 2.4, 1.4, 60, *LAMPS)
def _(c): lantern_flame(c)
@piece('hours', 1.5, 700, (-2.95, -.04, 1.45, 0))
def _(c): c.box((0, -.02, -.25), (.40, .05, .50), navy, .02); c.text('HOURS', (0, -.048, .165), .060, CREAM, .006); [c.box((0, -.048, .085 - k * .075), (.27 - .06 * (k % 2), .010, .024), CREAM, .005) for k in range(4)]

# ---------------------------------------------------------------- on the porch
@piece('dropbox', 1.8, 2100, (-.63, -.38, .05, 0), block=True)
def _(c):
    for x in (-.15, .15): [c.box((x, y, 0), (.055, .055, .32), IRON, .015) for y in (-.13, .13)]
    b = wood(0x3C62A0, 0x27426F, 8, .5); c.box((0, 0, .28), (.44, .40, .58), b, .035); c.P(lambda x, y, z: smax(np.hypot(x, z - .84) - .215, np.maximum(np.abs(y) - .195, .80 - z), .02), b, (-.24, .24, -.21, .21, .78, 1.07), .01)
    c.box((0, -.205, .73), (.30, .05, .13), b, .018); c.rod((-.08, -.245, .775), (.08, -.245, .775), .014, BRASS); c.text('MAIL', (0, -.202, .56), .100, CREAM, .010); c.slab([(-.055, .36), (.055, .36), (.055, .435), (-.055, .435)], .014, CREAM, (0, -.202, 0), .004); c.line([(-.05, -.212, .435), (0, -.214, .395), (.05, -.212, .435)], .005, RED)
    c.torus((0, 0, .30), .02, .01, b); c.box((0, 0, .27), (.47, .43, .035), b, .015); c.ball((0, 0, 1.065), (.19, .19, .055), snowy, .04)
@piece('planter', 1.8, 3100, (-2.85, -.44, .05, 0), block=True)
def _(c):   # a dwarf spruce in a half barrel, a red bow on it
    r, h = .26, .44; q = lambda x, y, z: mix(mix(paint(len(x), 0xA8743F), 0x6E4726, .5 * hash2(np.floor(np.arctan2(y, x) * 16 / tau + 20), 2)), 0x4A2E18, 1 - ss(np.abs(np.sin(np.arctan2(y, x) * 8)), .03, .22))
    c.lathe([(0, 0), (r * .88, 0), (r, h * .55), (r * .97, h), (r * .86, h), (r * .86, h * .88), (0, h * .88)], q, r=.010); c.torus((0, 0, .09), r * .93, .014, IRON, flat=1.7); c.torus((0, 0, .34), r * 1.0, .014, IRON, flat=1.7); c.ball((0, 0, .39), (.22, .22, .04), SOIL)
    rng = np.random.default_rng(5); c.lathe([(0, .42), (.23, .46), (0, 1.12)], GREEN2, r=.01)
    for i in range(210): f = rng.uniform(0, 1) ** 1.3; a = rng.uniform(0, tau); R = .25 * (1 - f) + .012; z = .48 + .70 * f; c.rod((R * .7 * math.cos(a), R * .7 * math.sin(a), z + .02), ((R + .055) * math.cos(a), (R + .055) * math.sin(a), z - .03), .021, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
    for a, z in ((-1.2, .60), (-2.2, .72), (.4, .66), (2.0, .60), (-1.6, .92)): R = .25 * (1 - (z - .48) / .7) + .02; c.ball((R * math.cos(a), R * math.sin(a), z), (.095, .095, .032), snowy, .03)
    c.ball((0, 0, 1.17), (.045, .045, .04), snowy, .02)
    for g in (-1, 1): c.ball((g * .065, -.275, .26), (.065, .028, .042), RED, .008); c.rod((g * .015, -.27, .24), (g * .06, -.275, .10), .018, RED, .025)
    c.ball((0, -.295, .26), .028, RED)
@piece('bench', 2.2, 1800, (WX, -.62, .05, 0), block=True)
def _(c): bench(c, 1.5, OAK, OAK2)
def parcel(c, at, s, az=0, seed=0):   # brown paper, string, a label and a stamp
    with c.at(at, az=az):
        w, d, h = s; c.box((0, 0, 0), s, wood((KRAFT, 0xB98C56, 0xCFA873)[seed % 3], KRAFT2, 11, .5), .018, .003, .005); c.box((0, 0, -.004), (w + .012, .016, h + .010), CREAM, .004); c.box((0, 0, -.004), (.016, d + .012, h + .010), CREAM, .004)
        for g in (-1, 1): c.torus((g * .030, 0, h + .012), .026, .006, CREAM)
        c.box((-w * .24, -d / 2 - .002, h * .30), (w * .34, .010, h * .36), 0xFBF7EE, .003); c.box((w * .30, -d / 2 - .002, h * .55), (w * .16, .010, h * .26), RED, .003)
@piece('sled', 2, 3300, (2.72, -1.12, .05, 0), block=True)
def _(c):   # parcels waiting on a sled
    q = grain(0xB47C48, 0x7E5230, 1, 40, .5)
    for k in range(4): c.box((-.195 + k * .13, .02, .155), (.115, .98, .035), q, .012, .003, .003)
    for g in (-1, 1): c.line([(g * .22, .46, .03), (g * .22, -.30, .03), (g * .22, -.50, .07), (g * .22, -.60, .19), (g * .22, -.54, .27)], .018, IRON); [c.rod((g * .22, y, .03), (g * .22, y, .16), .015, IRON) for y in (-.28, .06, .38)]
    c.rod((-.23, -.54, .27), (.23, -.54, .27), .018, q); rope(c, [(-.18, -.55, .27), (-.12, -.72, .10), (.05, -.74, .02), (.17, -.66, .03)], .012)
    parcel(c, (0, -.20, .19), (.40, .32, .25), 3, 0); parcel(c, (.01, .22, .19), (.34, .38, .21), -4, 1); parcel(c, (.03, .02, .445), (.30, .25, .17), 9, 2); c.ball((-.12, -.24, .455), (.10, .10, .025), snowy, .02)
@piece('mailbag', 1.6, 1500, (.25, -.33, .05, 4), block=True)
def _(c):   # new: the morning's mail in a canvas sack, letters poking out
    q = wood(0xD9CBA8, 0xAE9C72, 12, .55); c.lathe([(0, 0), (.15, 0), (.19, .10), (.18, .30), (.13, .43), (.15, .50), (.12, .50), (.10, .43), (0, .40)], q, r=.012); c.torus((0, 0, .43), .138, .014, NAVY); c.text('MAIL', (0, -.185, .21), .085, NAVY, .045)
    for x, y, a, h, s in ((-.05, .0, -14, .10, CREAM), (.02, -.03, 6, .13, 0xF6EFE2), (.07, .02, 18, .09, 0xBFD0E6)):
        with c.at((x, y, .42), ay=a): c.box((0, 0, 0), (.13, .012, h + .06), s, .003); c.box((.042, -.007, h), (.026, .006, .032), RED, .002)
FX, FY = X2 + .95, -1.3
@piece('flag', 5, 2900, (FX, FY, 0, 0), vox=.0024)
def _(c):   # the town's: a red maple leaf on green
    c.rod((0, 0, 0), (0, 0, 6.2), .046, wood(0xC9CDD2, 0x949CA4, 3), .032); c.ball((0, 0, 6.26), .080, wood(BRASS, 0x9C6E2C, 9)); c.lathe([(0, 0), (.32, 0), (.24, .24), (0, .26)], stony(STONES[0], STONES[1], 7), r=.02); c.ball((0, 0, .27), (.24, .24, .06), snowy, .04)
    wave = lambda x: .07 * np.sin(x * 3.6) * ss(x, 0, .4); g = wood(0x3F7A52, 0x2C5A3A, 4, .5)
    LEAF = np.asarray([(0, .30), (.06, .17), (.13, .20), (.11, .08), (.22, .13), (.20, .05), (.29, .01), (.17, -.08), (.18, -.14), (.03, -.12), (.02, -.27), (-.02, -.27), (-.03, -.12), (-.18, -.14), (-.17, -.08), (-.29, .01), (-.20, .05), (-.22, .13), (-.11, .08), (-.13, .20), (-.06, .17)])
    c.P(lambda x, y, z: soft([np.abs(x - .70) - .66, np.abs(y - wave(x)) - .022, np.abs(z - 5.7 + .05 * x) - .40], .02), lambda x, y, z: np.where((poly2(x - .72, z - 5.68, LEAF) < 0)[:, None], paint(len(x), 0xCC4030), g(x, y, z)), (.02, 1.38, -.12, .12, 5.2, 6.12), .003)
DRIFTS = [(-X2 - .3, 1.4, 0, -90), (-X2 - .3, 3.9, 0, -90), (X2 + .3, 2.6, 0, 90), (X2 + .3, 4.6, 0, 90), (-1.6, D + .3, 0, 180), (1.7, D + .3, 0, 180)]
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
def solids(): return drift_solids('PostDrifts-colonly', DRIFTS)
VIEWS = {'front': ((.3, -9.0, 2.6), (.3, 0, 2.7)), 'left': ((-7.0, -6.4, 3.2), (-.3, 0, 2.5)), 'right': ((7.6, -6.4, 3.2), (.8, 0, 2.5)), 'porch': ((-1.7, -3.6, 1.7), (-1.7, 0, 1.3)),
    'porch2': ((1.6, -3.6, 1.6), (1.7, 0, 1.1)), 'name': ((0, -5.4, 4.6), (0, 0, 4.3)), 'curl': ((-5.2, -3.6, 3.0), (-3.4, -1.8, 2.8)), 'side': ((8, 1.4, 2.6), (3.4, 1.8, 2.4)), 'back': ((-7, 13, 6), (0, 3, 2.4))}
if __name__ == '__main__':
    h = DX - DW / 2 + .03; OUTSIDE.build('clay_post', solids=solids, door=((h - .03, T / 2, 0), (h + .11, T / 2 - .008, 1.12), (h + DW - .17, T / 2 + .008, 2.12), (h, T / 2 - .04, .04), (h + DW - .06, T / 2 + .04, 2.26)), views=VIEWS)
