# Dot Kessler, the diner's cook (data/town_folk.gd): a coral diner uniform and frilled apron, a paper cap, a blonde ponytail
# and a pencil behind her ear.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xEFC3A2, 0xE0705C
CORAL, CDARK, CREAM, SHADE, TIGHTS = 0xC4463A, 0x96302A, 0xF6EBD6, 0xDCCBAE, 0x54424A
H = Head(SKIN, WARM, 0x94682F, jaw=(.0930, .0870, .0770), nose=(.0125, .0140, .0110), mouth=(.7780, .0230, 15), bw=.0052, brows=((.0200, .8740), (.0370, .8790), (.0540, .8715)), lip=0x8E2A26)
blob((.0400, front(H.skull, .0400, .7900) - .0004, .7900), (.0026, .0018, .0026), 0x5A3322, .001)   # a beauty spot: she is a Dot after all
for s in (1, -1): blob((s * .1190, -.0100, .8030), (.0075, .0075, .0075), CORAL, .001)   # earrings

# ---- hair: swept off the face and up into a ponytail, a rolled fringe in front of the cap
G = Hair(0xDDB266, 0xA87634, 0xF3D79A); on = H.on; KNOT = HC + np.array([0, .84, .54]) * .1080
updo(H, G, KNOT)
G.lock([on(26, 50, .0), on(4, 45, .010), on(-20, 38, .016), on(-44, 27, .013), on(-68, 14, .005)], [.0140, .0260, .0300, .0245, .0110], .66, groove=.16, n=3.4)
G.lock([on(22, 54, .0), on(38, 42, .005), on(56, 27, .006), on(74, 13, .002)], [.0130, .0250, .0235, .0110], .64, groove=.16, n=3.0)
# the tail: up out of its band, over and down, its end flicked out
back = lambda p: (p[0] * 1.2, .8, .25)
for dx, r, zb, fl, yo in ((0, .0290, .742, .030, .004), (.0225, .0240, .752, .026, .0), (-.0225, .0240, .748, .028, .0), (.0130, .0240, .762, .024, .020), (-.0130, .0240, .757, .026, .019), (.0110, .0220, .766, .016, -.016), (-.0110, .0220, .762, .016, -.016)):
    G.lock([KNOT + (dx * .3, .004, .002), KNOT + (dx * .8, .040, .012), (dx * 1.25, .1620 + yo, .880), (dx * 1.45, .1640 + yo, .826), (dx * 1.25, .1520 + yo, .778), (dx * .8, .1520 + yo + fl, zb)], [.0130, r * .9, r, r * .98, r * .74, .0045], .85, out=back, groove=.18, n=3)
KN = np.array([0, .93, .37])
def band(x, y, z):
    v = (x - KNOT[0], y - KNOT[1] - .014, z - KNOT[2] - .006); h = v[1] * KN[1] + v[2] * KN[2]; w = v[1] * KN[2] - v[2] * KN[1]
    return np.hypot(np.hypot(x, w) - .0225, h / 1.2) - .0085 - .0016 * np.sin(np.arctan2(x, w) * 11)
P(band, lumpy(CORAL, CDARK, .3, 60), (-.05, .05, .06, .17, .85, .96), .001)

# ---- the paper cap: a low boat across the crown, a coral stripe round it
TILT = math.radians(7)
def capspace(x, y, z): v = z - .915; return x * math.cos(TILT) + v * math.sin(TILT), y + .012 + .10 * v, v * math.cos(TILT) - x * math.sin(TILT)
def papercap(x, y, z):
    u, w, v = capspace(x, y, z)
    d = loft(u, w, v, [(-.02, .0830, .0830, 0), (.028, .0840, .0850, 0), (.078, .0730, .0800, 0)])
    top = .0780 - .0150 * bump(u, 0, .020) + .10 * np.maximum(np.abs(w) - .05, 0)   # creased along the middle, its ends standing
    return smax(smax(d, v - top, .006), -.004 - v, .004) - .0024 * bump(v, .0325, .0020) + .0016 * bump(np.abs(w), .034, .0022) * (v > .034)
P(papercap, lambda x, y, z: mix(lumpy(CREAM, SHADE, .3, 40)(x, y, z), CORAL, 1.0 * (np.abs(capspace(x, y, z)[2] - .0170) < .0085)), (-.11, .11, -.13, .11, .88, 1.03), .001)
# the pencil
px = lambda t: (-.1270 - .0130 * math.sin(pi * min(t * 1.15, 1)), -.0860 + .1450 * t, .8800 - .012 * t)
rod(px(.10), px(.86), .0056, 0xE3A02C, k=.001); rod(px(.0), px(.10), .0014, 0xE8C79A, .0056, k=.001); blob(px(.0), (.0022,) * 3, 0x2A2422, .001)
rod(px(.86), px(.92), .0060, 0xB9BBC0, k=.001); rod(px(.92), px(1.0), .0054, 0xD9776E, k=.001)

# ---- the uniform: a fitted top, puffed short sleeves over a knitted jumper, a full skirt
BODY = [(.225, .1740, .1430, .004), (.300, .1640, .1340, .004), (.380, .1460, .1180, .002), (.455, .1180, .0960, 0), (.500, .1170, .0950, 0), (.580, .1235, .1000, -.002), (.635, .1180, .0930, 0), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
def dress(x, y, z):
    t = np.arctan2(x, -y); u = np.abs(x)
    f = ss(z, .455, .250) * (.0062 * np.sin(t * 11 + .6) + .0022 * np.sin(t * 23)) + .0024 * bump(z - .5 * (u - .09), .545, .010) * ss(u, .05, .10) + .0026 * bump(z + .05 * np.sin(x * 20), .487, .009)
    d = loft(x, y, z, BODY) - f
    puff = np.hypot(y - .002, (z - AZ) / 1.03) - np.interp(u, [.06, .10, .14, .170, .184], [.0600, .0640, .0680, .0610, .0500]) - .0022 * np.sin(ang(y, z) * 13) * ss(u, .120, .165)
    d = smin(d, np.maximum(puff, np.maximum(.03 - u, u - .186)), .040)
    d = d - .0035 * bump(z, .2440, .0060) + .0022 * bump(z, .2540, .0020)   # the hem
    return smax(smax(d, .2300 - z, .008), z - .728 + .034 * ss(-y, .0, .05), .008)
coral = lumpy(CORAL, CDARK, .30, 45)
P(dress, coral, (-.20, .20, -.17, .17, .215, .74), .002)
ring(.1830, .0555, .0085, lumpy(CREAM, SHADE, .3, 50), long=1.5, rib=0)
knitted = lambda x, y, z: knit(ang(y, z) * .048, np.abs(x), .0150, .0120, .0022)
P(lambda x, y, z: arm(x, y, z, [.17, .235, .29, .345], [.0480, .0465, .0490, .0465], .348) - knitted(x, y, z), lumpy(CREAM, SHADE, .35, 55), (-.36, .36, -.08, .08, .58, .74), .002)
ring(.3520, .0390, .0105, lumpy(CREAM, SHADE, .35, 55), long=1.5, rib=15)
hands(lambda x, y, z: mix(paint(len(x), SKIN), WARM, .35 * ss(np.abs(x), .435, .48)))
# round collar, buttons, a bow at the neck
for s in (1, -1):
    strip([(s * .0150, front(dress, s * .015, .690) + .001, .6900), (s * .0440, front(dress, s * .044, .690) + .001, .6930), (s * .0720, -.0480, .7070), (s * .0700, .0080, .7300), (s * .0420, .0480, .7430), (0, .0600, .7460)], [.0165, .0230, .0225, .0200, .0190, .0190], .34, lumpy(CREAM, SHADE, .3, 50), lambda p: (p[0], p[1], .55 * np.hypot(p[0], p[1])), k=.001)
for z in (.6420, .6040, .5660, .5280): blob((0, front(dress, 0, z) - .0010, z), (.0080, .0050, .0080), CREAM, .001)
bow((0, front(dress, 0, .6860) - .0060, .6860), .0340, .0260, lumpy(0x2F7F7C, 0x1F5A59, .3, 60), -1, .034)
# her name on a tag
TX, TZ = .0610, .6130; TY = front(dress, TX, TZ)
def tag(x, y, z): return smax(smax(np.abs(x - TX) - .0310, np.abs(z - TZ) - .0165, .007), np.abs(y - TY + .0010 - .34 * (x - TX)) - .0040, .002)
P(tag, lambda x, y, z: mix(paint(len(x), CREAM), 0x2A2A30, 1.0 * letters('DOT', x, z, TX, TZ, .0043)), (TX - .045, TX + .045, -.13, -.03, .585, .645), .0005)

# ---- the apron: a half round of cream cotton, frilled, tied behind, an order pad in its pocket
white = lumpy(CREAM, SHADE, .30, 45)
def hemline(x): return .2860 + .1000 * np.maximum(1 - np.sqrt(np.maximum(1 - (x / .1050) ** 2, 0)), 0)
P(lambda x, y, z: smax(dress(x, y, z) - .0065, smax(smax(hemline(x) - z, np.abs(x) - .1000, .010), smax(z - .470, y + .02, .004), .006), .004), white, (-.12, .12, -.17, 0, .26, .48), .001)
edge = [(-.0880, .4520), (-.0990, .3950), (-.0960, .3400), (-.0700, .3040), (-.0350, .2900), (0, .2860)]
edge = [(x, front(dress, x, z) - .0080, z) for x, z in edge + [(-x, z) for x, z in edge[-2::-1]]]
strip(edge, [.0110] + [.0150] * (len(edge) - 2) + [.0110], .50, white, lambda p: (p[0] * 1.1, p[1], 0), rib=.0085, k=.001)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0100 - .0010 * np.sin(z * 700), np.abs(z - .4640) - .0140, .005), white, (-.15, .15, -.13, .13, .44, .49), .001)
bow((0, .1080, .4640), .0560, .0420, white, 1, .100)
KX, KZ = .0480, .4000
P(lambda x, y, z: smax(dress(x, y, z) - .0120 - .0050 * np.clip(1 - ((x - KX) / .030) ** 2, 0, 1) - .0022 * bump(z, KZ + .0225, .0040), smax(smax(np.abs(x - KX) - .0290, np.abs(z - KZ) - .0290, .010), y + .02, .003), .005), white, (KX - .04, KX + .04, -.17, -.02, .36, .44), .001)
PY = front(dress, KX, KZ + .034)
P(lambda x, y, z: smax(smax(np.abs(x - KX + .12 * (z - KZ)) - .0190, np.abs(z - KZ - .0260) - .0300, .003), np.abs(y - PY + .0110 - .45 * (x - KX) + .10 * (z - KZ - .03)) - .0045, .002),
  lambda x, y, z: mix(mix(paint(len(x), 0xDDEBD8), 0x2F7F7C, 1.0 * (z > KZ + .0470)), 0x6E8F86, .8 * (np.abs(z - KZ - .0400) < .0012)), (KX - .035, KX + .035, -.17, -.05, .37, .47), .0005)

# ---- tights and snug boots with a fleecy top
P(lambda x, y, z: np.maximum(np.hypot(np.abs(x) - LX, (y - .010) / 1.12) - np.interp(z, [.13, .20, .33], [.0470, .0465, .0560]) - .0011 * np.sqrt(np.abs(np.sin(np.arctan2(y - .010, np.abs(x) - LX) * 14))), np.maximum(.120 - z, z - .330)), lumpy(TIGHTS, 0x3A2C34, .35, 50), (-.15, .15, -.08, .10, .11, .34))
boots(lumpy(0x9A5A34, 0x71391F, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x6A3A20, lace=CREAM)
P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - FX + .006, (y - .016) / 1.04) - .0500, (z - .1500) / 1.45) - .0150 - .0030 * noise(x, y, z, 210), lumpy(CREAM, SHADE, .5, 160), (-.17, .17, -.07, .10, .11, .19), .001)
build()
