# Agnes Vale, the postmistress (data/town_folk.gd): silver hair in a neat bun, a blue uniform coat with brass buttons, a
# post cap, half-moon glasses, a satchel of letters.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xF3CFB4, 0xE07A6C
BLUE, BDARK, CREAM, SHADE, BRASS, LEATHER, LDARK, WINE = 0x46688C, 0x2B4562, 0xF4E9D4, 0xD8C7A8, 0xD6A548, 0x94603A, 0x623A1F, 0x8E3440
def lines(c, x, y, z):
    u = np.abs(x); return mix(c, WARM, .38 * (y < 0) * (bump(np.hypot(u - .058, z - .834), .0280, .0015) * (u > .072) * (z < .848) + bump(np.hypot(u - .012, z - .800), .0250, .0014) * (u > .030) * (z < .802)))
H = Head(SKIN, WARM, 0x9C9A98, jaw=(.0930, .0870, .0770), nose=(.0130, .0155, .0120), mouth=(.7770, .0230, 14), bw=.0052, brows=((.0190, .8800), (.0370, .8845), (.0550, .8775)), lip=0x86302C, tint=lines)
G = Hair(0xCFCDC8, 0x9A9896, 0xF0EEEA, seed=11); on = H.on
KN = np.array([0, .93, .30]); KNOT = HC + KN * .1060
updo(H, G, KNOT); bun(G, KNOT, KN, 1.12, tie=lumpy(WINE, 0x5E2029, .3, 60))
for s in (1, -1):   # smooth waves off a side parting
    G.lock([on(14, 42, -.008), on(12 + s * 20, 33, -.003), on(8 + s * 42, 23, .004), on(s * 64, 12, .006), on(s * 78, 5, .001)], [.0110, .0170, .0205, .0175, .0085], .52, groove=.16, n=3)
glasses(H, 0xB88A3C, r=.0345)
# the cap: a soft flat crown, a band with a brass post horn, a short peak
CZ = .9250
cloth = lumpy(BLUE, BDARK, .35, 50)
P(lambda x, y, z: smax(ell(x, y, z, (0, .004 + 0, CZ + .0270), (.0960, .0940, .0270)), CZ - z, .006) + .0018 * bump(np.hypot(x, y - .004), .062, .0025) * (z > CZ + .03), cloth, (-.12, .12, -.12, .12, .90, .99), .002)
P(lambda x, y, z: smax(np.abs((np.hypot(x / .0860, (y - .002) / .0850) - 1) * .0850) - .0070, np.abs(z - CZ + .0020 + .17 * y - .125 * np.maximum(y, 0)) - .0135 - .125 * np.maximum(y, 0), .004), lumpy(BDARK, 0x1C2E42, .3, 60), (-.11, .11, -.11, .11, .89, .96), .001)
P(lambda x, y, z: smax(smax(np.abs(z - CZ + .0060 - .45 * (y + .085) + 3.2 * x * x) - .0050, np.hypot(x / .0700, (y + .070) / .0760) * .070 - .070, .003), y + .070, .004), lumpy(0x2B2A30, 0x17161A, .3, 60), (-.085, .085, -.16, -.05, .86, .94), .001)
P(lambda x, y, z: np.hypot(np.hypot(x + .002, z - CZ - .0090) - .0085, y + .0925) - .0032, BRASS, (-.02, .02, -.11, -.08, .91, .95), .001); rod((.0050, -.0930, CZ + .0020), (.0170, -.0900, CZ + .0070), .0026, BRASS, .0055, k=.001)

# ---- the uniform: a belted coat over a long skirt, a cream collar, a wine cravat
BODY = [(.380, .1410, .1130, 0), (.430, .1330, .1070, 0), (.500, .1190, .0960, 0), (.580, .1210, .0980, -.001), (.635, .1170, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
C = coat(BODY, cloth, neck=.045, hem=.385, folds=.0025, flap=.0170)
SK = [(.170, .1500, .1280, .004), (.300, .1430, .1200, .003), (.400, .1330, .1080, 0), (.440, .1250, .1000, 0)]
P(lambda x, y, z: smax(smax(loft(x, y, z, SK) - ss(z, .42, .22) * .0048 * np.sin(np.arctan2(x, -y) * 12), .180 - z, .008), z - .430, .008) - .0026 * bump(z, .1920, .006), lumpy(0x4A4A58, 0x30303C, .40, 45), (-.18, .18, -.16, .16, .16, .45), .002)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0090, np.abs(z - .4930) - .0120, .005), lumpy(BDARK, 0x1C2E42, .3, 60), (-.16, .16, -.13, .13, .47, .52), .001)
box((0, front(C, 0, .493) - .0100, .4930), (.0150, .0040, .0130), 0, BRASS, r=.003)
lapels(C, cloth, z0=.6350, w=.0215); buttons(C, (.6050, .5700, .5350, .4500, .4150), BRASS, r=.0070)
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0060, .630 - z, .008), CREAM, (-.10, .10, -.10, .08, .61, .76), .002)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0500, (z - .7280 + .16 * (y + .05)) / 1.6) - .0105, lumpy(CREAM, SHADE, .3, 60), (-.08, .08, -.08, .08, .68, .77), .002)
bow((0, -.0850, .7000), .0290, .0300, lumpy(WINE, 0x5E2029, .3, 60), -1, .024)
ring(.3440, .0490, .0120, lumpy(BDARK, 0x1C2E42, .3, 60), long=1.8, rib=0)
hands(lumpy(WINE, 0x5E2029, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(WINE, 0x5E2029, .35, 60), long=1.3, rib=13)
# the satchel: its strap from the left shoulder, letters sticking out
path = [(.0700, -.0560, .7050), (.0520, front(C, .052, .655) - .004, .6550), (.0100, front(C, .010, .585) - .005, .5850), (-.0350, front(C, -.035, .515) - .006, .5150), (-.0800, front(C, -.080, .450) - .006, .4500), (-.0960, front(C, -.096, .415) - .005, .4150)]
strip(path, [.0095] * 6, .40, lumpy(LEATHER, LDARK, .35, 60), lambda p: (p[0] * .5, p[1], .05), k=.001)
strip([(.0700, -.0560, .7050), (.0760, -.0100, .7300), (.0600, .0480, .7300), (.0200, .0880, .6700), (-.0500, .1000, .5600), (-.1180, .0560, .4600), (-.1360, -.0200, .4200)], [.0095] * 7, .40, lumpy(LEATHER, LDARK, .35, 60), lambda p: (p[0], p[1], .3 * (p[2] > .7)), k=.001)
S = np.array([-.0860, -.1370, .3780]); yaw = -.42
for i, (dx, dz, t, h) in enumerate(((-.016, .036, .10, CREAM), (.006, .042, -.07, 0xE8D3B4), (.020, .034, .14, 0xF8F1E2))): box(S + (dx, .004 * i - .002, dz), (.0200, .0022, .0180), yaw, h, r=.0015, tilt=t)
box(S, (.0430, .0190, .0340), yaw, lumpy(LEATHER, LDARK, .40, 50), r=.010, puff=.004)
box(S + (-.0020, -.0100, .0110), (.0440, .0130, .0230), yaw, lumpy(0x7E4E2C, LDARK, .35, 50), r=.008, puff=.004); box(S + (-.0065, -.0245, -.0080), (.0060, .0030, .0080), yaw, BRASS, r=.002)
tights(lumpy(0x5A5560, 0x3E3A44, .35, 50)); boots(lumpy(0x6B4630, 0x47291A, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x3E2618, lace=0x2E2018)
build()
