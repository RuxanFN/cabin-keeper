# Mara Lind, the retired teacher (data/town_folk.gd): a plum coat and beret, a long mustard scarf, round glasses, a book in
# her pocket and an apple pin on her lapel.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, PLUM, PDARK, CREAM, SHADE, MUST, MDARK = 0xF0CBAE, 0xE0705E, 0x84496F, 0x552B47, 0xF2E6D0, 0xD2C0A0, 0xDCAE42, 0xA87C22
def lines(c, x, y, z):
    u = np.abs(x); return mix(c, WARM, .38 * (y < 0) * (bump(np.hypot(u - .058, z - .834), .0280, .0015) * (u > .072) * (z < .848) + bump(np.hypot(u - .012, z - .800), .0250, .0014) * (u > .030) * (z < .802)))
H = Head(SKIN, WARM, 0xA6A4A2, jaw=(.0910, .0860, .0780), nose=(.0125, .0150, .0118), mouth=(.7770, .0265, 15), bw=.0054, brows=((.0190, .8815), (.0370, .8870), (.0550, .8790)), lip=0x92333A, tint=lines)
G = Hair(0xD6D3CE, 0xA3A09E, 0xF4F2EE, seed=21); on = H.on
KN = np.array([0, .96, -.10]); KNOT = HC + KN * .1020 + (0, 0, -.004)
updo(H, G, KNOT, curl=False); bun(G, KNOT, KN, 1.0)
for s in (1, -1):   # a soft fringe, and curls by the cheeks
    G.lock([on(-10, 47, -.002), on(-8 + s * 20, 39, .004), on(-4 + s * 42, 26, .008), on(s * 62, 12, .007), on(s * 74, 3, .003)], [.0110, .0180, .0210, .0180, .0100], .56, groove=.16, n=3)
    G.lock([on(s * 70, 8, .002), on(s * 73, -6, .007), on(s * 72, -18, .008), on(s * 63, -24, .006), on(s * 60, -17, .005)], [.0080, .0115, .0115, .0085, .0040], .7)
glasses(H, 0x7A3B2E, r=.0345)
wool = lumpy(PLUM, PDARK, .40, 55)
B = lambda x, y, z: (x * math.cos(.16) + (z - .93) * math.sin(.16), y - .010, (z - .93) * math.cos(.16) - x * math.sin(.16) + .10 * (y - .01))   # the beret, tipped over one ear
P(lambda x, y, z: smax(smin(ell(*B(x, y, z), (0, 0, .0120), (.1220, .1190, .0370)), ell(*B(x, y, z), (0, 0, .0300), (.0750, .0750, .0280)), .02), -.0100 - B(x, y, z)[2], .008) - fuzz(x, y, z, .0012), wool, (-.16, .16, -.15, .16, .87, 1.01), .002)
P(lambda x, y, z: smax(np.abs((np.hypot(B(x, y, z)[0] / .0985, B(x, y, z)[1] / .0965) - 1) * .097) - .0060, np.abs(B(x, y, z)[2] + .0110) - .0080, .004), lumpy(PDARK, 0x38192E, .3, 60), (-.13, .13, -.13, .13, .87, .97), .001)
rod(tuple(np.array([-.0060, .0070, .9790])), tuple(np.array([-.0110, .0050, .9960])), .0045, PDARK, .0055, k=.003)

# ---- the coat
BODY = [(.270, .1600, .1330, .004), (.330, .1520, .1240, .003), (.430, .1370, .1100, 0), (.500, .1280, .1020, 0), (.580, .1250, .1000, -.001), (.635, .1190, .0930, .001), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
C = coat(BODY, wool, hem=.2700, folds=.0045, flap=.0200)
lapels(C, lumpy(PDARK, 0x38192E, .3, 60), z0=.6200, w=.0250); buttons(C, (.5700, .5050, .4400, .3750), MUST, r=.0105)
ring(.3420, .0500, .0135, lumpy(PDARK, 0x38192E, .3, 60), long=1.7, rib=0)
hands(lumpy(MUST, MDARK, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(MUST, MDARK, .35, 60), long=1.3, rib=13)
yarn = lumpy(MUST, MDARK, .35, 60)
scarf(yarn); scarf_tail(C, .0330, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * ((np.abs(z - .545) < .0060) | (np.abs(z - .520) < .0060))), z1=.5050, w=.0270)
ax, az = -.0620, .6420; ay = front(C, ax, az) - .0060   # the apple pin
P(lambda x, y, z: smin(ell(np.abs(x - ax), y, z, (.0050, ay, az), (.0090, .0060, .0105)), ell(np.abs(x - ax), y, z, (.0040, ay, az - .004), (.0070, .0055, .0080)), .004), 0xC8362A, (ax - .02, ax + .02, ay - .015, ay + .015, az - .02, az + .02), .001)
rod((ax, ay, az + .0080), (ax + .0020, ay, az + .0160), .0016, 0x5A3A22, k=.001); blob((ax + .0070, ay - .001, az + .0140), (.0060, .0022, .0032), 0x5E8A3E, .001)
for s in (1, -1): pouch(C, s * .0860, .4000, .0330, .0330, wool)
BK = np.array([.0860, front(C, .086, .43) - .0040, .4340]); box(BK, (.0220, .0090, .0300), .42, lambda u, v, w: mix(mix(paint(len(u), 0x2F6E70), CREAM, 1.0 * ((np.abs(v) < .0060) & ((w > .0270) | (u > .0195)))), MUST, 1.0 * ((v < -.006) & (np.abs(np.abs(w - .012) - .0070) < .0010) & (np.abs(u) < .0130))), r=.0025, tilt=.10)   # her book
tights(lumpy(0x4A4250, 0x322C38, .35, 50)); socks(yarn); boots(lumpy(0x6B4630, 0x47291A, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x3E2618, lace=CREAM)
build()
