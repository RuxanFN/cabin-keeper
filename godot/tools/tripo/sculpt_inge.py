# Inge Falk, the landscape painter (data/story_data.gd): pale curls under a plum beret, big glasses, an ochre smock coat splashed
# with paint, a teal scarf, brushes in her top pocket, a dab of blue on her cheek.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0xF1C7A5, 0xE0705C, 0xD9CFBC
OCHRE, ODARK, PLUM, PDARK, TEAL, TDARK, CREAM = 0xCB9140, 0x8F5E1E, 0x7E4A6C, 0x4F2A42, 0x4A9494, 0x2C6263, 0xF0E5D0
PAINTS = (0xC8402E, 0x3E78A8, 0xF4EACF, 0x5E8A4E, 0x7E4A6C)
def dab(c, x, y, z): return mix(c, 0x4A86B4, .85 * (y < 0) * (1 - ss(np.hypot((x + .068) / .0105, (z - .806 - .25 * (x + .068)) / .0042), .75, 1.05)))
H = Head(SKIN, WARM, 0xB09C7E, jaw=(.0930, .0870, .0780), nose=(.0125, .0170, .0120), mouth=(.7780, .0240, 14), bw=.0054, brows=((.0190, .8820), (.0370, .8870), (.0550, .8795)), lip=0x9A3836, tint=dab)
on = H.on; rs = np.random.default_rng(9); G = Hair(HAIR, 0xA89A80, 0xF2EBDC, seed=69)
P(lambda x, y, z: smax(H.skull(x, y, z) - .0100, np.interp(y, [-.10, -.055, -.02, .01, .035], [.912, .900, .876, .868, .765]) - z, .010), HAIR, (-.13, .13, -.13, .13, .75, .97))
pts, rad = [], []
for i in range(420):   # a short cloud of curls
    v = 1 - 2 * (i + .5) / 420; t = i * pi * (3 - 5 ** .5); r = math.sqrt(1 - v * v)
    q = np.array([0, .018, .862]) + np.array([r * math.sin(t), -r * math.cos(t), v]) * (.1250, .1120, .0960) + rs.uniform(-.004, .004, 3)
    if q[1] < -.030 or q[2] < .778 or q[2] > .925 or (q[1] < .026 and q[2] < .874): continue
    pts.append(q); rad.append(rs.uniform(.0160, .0205))
curls(pts, rad, lambda x, y, z: mix(paint(len(x), HAIR), 0xA89A80, .45 * ss(noise(x, y, z, 70), 0, .9)), (-.17, .17, -.12, .17, .74, .96), .0034)
for a0, r in ((-52, .0150), (-34, .0165), (-15, .0170), (5, .0165), (24, .0170), (43, .0165), (60, .0145)):
    c = [on(a0, 33, .004), on(a0 + 7, 25, .004)]; curls(c, [r, r * .8], lambda x, y, z: mix(paint(len(x), HAIR), 0xA89A80, .40 * ss(noise(x, y, z, 70), 0, .9)), tuple(f(v[i] for v in c) + d for i in range(3) for f, d in ((min, -.03), (max, .03))), .0030)
glasses(H, 0x2F6E70, r=.0345)
wool = lumpy(PLUM, PDARK, .40, 55)
B = lambda x, y, z: (x * math.cos(-.18) + (z - .935) * math.sin(-.18), y - .012, (z - .935) * math.cos(-.18) - x * math.sin(-.18) + .12 * (y - .01))   # the beret
P(lambda x, y, z: smax(smin(ell(*B(x, y, z), (0, 0, .0120), (.1270, .1230, .0370)), ell(*B(x, y, z), (0, 0, .0300), (.0750, .0750, .0280)), .02), -.0100 - B(x, y, z)[2], .008) - fuzz(x, y, z, .0012), wool, (-.17, .17, -.15, .17, .87, 1.02), .002)
P(lambda x, y, z: smax(np.abs((np.hypot(B(x, y, z)[0] / .1010, B(x, y, z)[1] / .0985) - 1) * .099) - .0060, np.abs(B(x, y, z)[2] + .0110) - .0080, .004), lumpy(PDARK, 0x331A2A, .3, 60), (-.14, .14, -.14, .14, .87, .98), .001)
rod((.0060, .0090, .9850), (.0110, .0070, 1.0010), .0045, PDARK, .0055, k=.003)

BODY = [(.290, .1580, .1310, .003), (.330, .1540, .1270, .002), (.430, .1400, .1130, 0), (.500, .1300, .1040, 0), (.580, .1260, .0995, -.001), (.635, .1180, .0925, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
cloth = lumpy(OCHRE, ODARK, .40, 50); rs = np.random.default_rng(3)
SPOTS = [(rs.uniform(-.12, .12), rs.uniform(.31, .50), rs.uniform(.0040, .0095), PAINTS[i % 5]) for i in range(22)] + [(rs.uniform(-.09, .09), rs.uniform(.50, .62), rs.uniform(.0030, .0055), PAINTS[i % 5]) for i in range(7)]
def smock(x, y, z):   # paint down the front of it
    c = cloth(x, y, z)
    for sx, sz, r, h in SPOTS: c = mix(c, h, .92 * (y < 0) * (1 - ss(np.hypot(x - sx, z - sz) * (1 + .22 * np.sin(np.arctan2(z - sz, x - sx) * 5 + sx * 90)), r * .9, r * 1.05)))
    return c
C = coat(BODY, smock, hem=.2850, folds=.0050, flap=.0170)
lapels(C, lumpy(ODARK, 0x5E3C10, .3, 60), z0=.6350, w=.0225); buttons(C, (.5850, .5150, .4450, .3750), CREAM, r=.0090)
K = pouch(C, .0640, .5650, .0270, .0270, cloth); yy = front(C, .064, .58) - .0110
for dx, h, col, tip in ((-.0130, .040, 0xD2A068, PAINTS[0]), (.0000, .048, 0x5A3A26, PAINTS[1]), (.0130, .038, 0xD2A068, PAINTS[3])):   # her brushes
    a_ = np.array([.0640 + dx, yy, .5820]); b = a_ + (dx * .35, -.001, h); rod(a_, b, .0032, col, k=.001); rod(b, b + (0, 0, .0070), .0044, 0xB8BEC2, k=.001); rod(b + (0, 0, .0070), b + (dx * .05, 0, .0180), .0050, tip, .0014, k=.001)
for s in (1, -1): pouch(C, s * .0880, .4050, .0350, .0350, cloth)
ring(.3420, .0500, .0125, lumpy(ODARK, 0x5E3C10, .3, 60), long=1.7, rib=0)
yarn = lumpy(TEAL, TDARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(C, -.0330, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs((z / .0260) % 1 - .5) < .13)), z1=.5150, w=.0250, sway=-.010)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, yarn, long=1.3, rib=13)
trousers(lumpy(0x5A4A3E, 0x382C24, .45, 42), rs=(.0520, .0510, .0500, .0530, .0560), w=.88)
socks(lumpy(PLUM, PDARK, .35, 60)); boots(lumpy(0x5E4030, 0x3A2419, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x33211A, lace=0x4A9494)
build()
