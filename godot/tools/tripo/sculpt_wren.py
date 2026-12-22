# Wren, the mail courier (data/guests_data.gd): quick and bright, a dark ponytail and freckles, a navy post cap, a red
# jacket piped in cream, an amber scarf.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xCC8E68, 0xC4523C
RED, RDARK, NAVY, NDARK, AMBER, ADARK, CREAM, BRASS = 0xBE3B30, 0x7E211A, 0x35507A, 0x1E304C, 0xEDAE54, 0xB87A28, 0xF3E8D0, 0xD6A548
def freckles(c, x, y, z):
    for fx, fz in ((.047, .826), (.057, .821), (.068, .825), (.053, .813), (.066, .811), (.010, .829)): c = mix(c, 0x8E4E2E, .55 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0012, .0025)) * (y < 0))
    return c
H = Head(SKIN, WARM, 0x2C1C16, jaw=(.0930, .0870, .0760), nose=(.0120, .0145, .0112), mouth=(.7780, .0240, 15), bw=.0056, brows=((.0190, .8760), (.0370, .8820), (.0550, .8750)), lip=0x7A2A22, tint=freckles)
G = Hair(0x3A2720, 0x1F130F, 0x75503C, seed=62); on = H.on; KN = np.array([0, .92, .10]); KNOT = HC + KN * .1100
updo(H, G, KNOT)
for a, b, c, d in ((8, 26, 48, 68), (4, -14, -34, -58)): G.lock([on(a, 40, .000), on(b, 34, .006), on(c, 23, .008), on(d, 11, .003)], [.0120, .0200, .0180, .0080], .56, groove=.16, n=3)
P(lambda x, y, z: np.hypot(np.hypot(x, z - KNOT[2] - .001) - .0170, y - KNOT[1] - .012) - .0075, AMBER, (-.03, .03, KNOT[1] - .01, KNOT[1] + .03, KNOT[2] - .03, KNOT[2] + .03), .001)
for dx, r, zb, fl in ((-.014, .0190, .738, .010), (.015, .0190, .730, .016), (0, .0230, .712, .004), (.002, .0170, .760, .034)):
    G.lock([KNOT + (dx * .3, .006, .002), KNOT + (dx * .8, .036, .004), (dx * 1.2, .1560 + fl * .5, .830), (dx * 1.3, .1540 + fl * .8, .785), (dx * .7, .1500 + fl, zb)], [.0130, r * .95, r, r * .85, .0045], .85, out=lambda p: (p[0] * .6, 1, .1), groove=.18, n=3)
CZ = .9250; cloth = lumpy(NAVY, NDARK, .35, 50)
P(lambda x, y, z: smax(ell(x, y, z, (0, .002, CZ + .0250), (.1040, .1020, .0330)), CZ - z, .008), cloth, (-.12, .12, -.12, .12, .90, .99), .002)
P(lambda x, y, z: smax(np.abs((np.hypot(x / .0880, (y - .002) / .0870) - 1) * .0870) - .0070, np.abs(z - CZ + .0020 + .17 * y - .125 * np.maximum(y, 0)) - .0135 - .125 * np.maximum(y, 0), .004), lumpy(RED, RDARK, .3, 60), (-.11, .11, -.11, .11, .89, .96), .001)
P(lambda x, y, z: smax(smax(np.abs(z - CZ + .0060 - .45 * (y + .085) + 3.2 * x * x) - .0050, np.hypot(x / .0720, (y + .070) / .0780) * .070 - .070, .003), y + .070, .004), lumpy(NDARK, 0x121C2C, .3, 60), (-.085, .085, -.16, -.05, .86, .94), .001)
ey = -.0965; box((0, ey, CZ + .0090), (.0140, .0030, .0095), 0, BRASS, r=.002)   # an envelope badge
for s in (1, -1): rod((s * .0120, ey - .0038, CZ + .0165), (0, ey - .0042, CZ + .0070), .0011, 0x8A6220, k=.0005)

BODY = [(.400, .1300, .1040, 0), (.430, .1280, .1030, 0), (.500, .1210, .0970, 0), (.580, .1230, .0980, -.001), (.635, .1170, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
base = lumpy(RED, RDARK, .38, 50); yoke = lambda x, y, z: np.abs(z - .6080 - .9 * np.maximum(np.abs(x) - .02, 0) * .25)
C = coat(BODY, lambda x, y, z: mix(base(x, y, z), CREAM, 1 - ss(yoke(x, y, z), .0026, .0036) * 1.0 - 1.0 * (np.abs(x) > .125)), hem=.4000, folds=.0020, flap=.0160)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0125 - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 30))), np.abs(z - .4060) - .0150, .010), lumpy(NAVY, NDARK, .3, 60), (-.17, .17, -.15, .15, .37, .44), .002)
buttons(C, (.5900, .5450, .5000, .4550), BRASS, r=.0078)
for s in (1, -1): pouch(C, s * .0720, .4700, .0280, .0260, base)
ring(.3420, .0490, .0120, lumpy(NAVY, NDARK, .3, 60), long=1.7, rib=0)
yarn = lumpy(AMBER, ADARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(C, -.0320, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs(z - .5650) < .0075)), z1=.5450, w=.0250, sway=-.010)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, yarn, long=1.3, rib=13)
trousers(lumpy(0x3C4A5E, 0x232E3E, .45, 42), rs=(.0520, .0510, .0500, .0530, .0560), w=.90)
socks(lumpy(CREAM, 0xD0BE9C, .4, 60)); boots(lumpy(0x5E3F2C, 0x3A2418, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x33211A, lace=RED)
build()
