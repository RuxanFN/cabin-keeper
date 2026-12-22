# The grandson, one of the two keepers you play (KeeperBody): dark brown hair out from under a charcoal trapper hat, a red wool
# coat with ribbed maroon cuffs, a navy scarf, leather mittens: the sleeves and mittens of his first-person arms (keeper_arms.py).
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from keeper_kit import *

SKIN, WARM, HAIR, HDARK, HLIGHT = 0xE7B690, 0xDE745C, 0x50341F, 0x301D10, 0x7E5838
RED, RDARK, INK, INKD, NAVY, NDARK, LEATHER, LDARK = 0x9E3A2E, 0x6C221A, 0x4B4A4C, 0x2E2D30, 0x3A5276, 0x22334E, 0x7A4A2A, 0x522E18
FLEECE, FDARK = 0xEBDDC2, 0xC2AC86
H = Head(SKIN, WARM, 0x3E2716, jaw=(.0965, .0885, .0780), nose=(.0150, .0175, .0132), mouth=(.7780, .0250, 14), bw=.0074, brows=((.0180, .8765), (.0370, .8815), (.0565, .8735)))
G = Hair(HAIR, HDARK, HLIGHT, seed=23); on = H.on; combed(H, G, thick=.0115)
for a0, a1, a2, z2, r in ((-20, 2, 26, 22, .0185), (2, 24, 48, 17, .0175), (-8, -28, -50, 18, .0170), (20, 42, 62, 12, .0140)):   # a swept fringe under the brim
    G.lock([on(a0, 44, .000), on(a1, 34, .008), on(a2, z2, .003)], [.0130, r, .0060], .58, groove=.14, n=3)
for s in (1, -1): G.lock([on(s * 62, 24, -.001), on(s * 68, 8, .003), on(s * 71, -8, .000)], [.0110, .0125, .0050], .5)
for a in (-150, -120, 180, 120, 150): G.lock([on(a, 4, .000), on(a, -16, .008), on(a + 6, -34, .010)], [.0130, .0170, .0060], .6)   # and at the nape

# ---- the trapper hat: charcoal wool, a fleece brim turned up, its flaps tied up out of the way of a day's work
wool = lambda x, y, z: .0030 * noise(x, y, z, 190) + .0016 * noise(x, y, z, 330)
fleece, felt = lumpy(FLEECE, FDARK, .50, 170), lumpy(INK, INKD, .45, 55)
P(lambda x, y, z: smax(ell(x, y, z, (0, .008, .893), (.1130, .1110, .1010)), .890 - z, .006) + .0028 * bump(np.abs(x), .052, .0024) - .0006 * noise(x, y, z, 260), felt, (-.14, .14, -.13, .15, .87, 1.01), .002)
def turnup(x, y, z):
    t = np.arctan2(np.abs(x), -y); hi = np.interp(t, [0, .75, 1.15, pi], [.9620, .9560, .9140, .9080]); lo = np.interp(t, [0, 1.1, pi], [.9010, .8820, .8540])
    return smax(np.abs((np.hypot(x / .1170, (y - .006) / .1140) - 1) * .115) - .0110 - .0120 * bump(t, 1.62, .40), np.maximum(z - hi, lo - z), .012) - wool(x, y, z)
P(turnup, fleece, (-.15, .15, -.15, .15, .84, .98), .002)
def flap(x, y, z):
    u = np.abs(x); q = np.hypot((y - .004) / np.interp(z, [.76, .82, .89], [.030, .043, .052]), np.maximum(.822 - z, 0) / .050)
    return smax(smax(np.abs(u - .1290 - .10 * (z - .84)) - .0160, (q - 1) * .040, .014), z - .892, .016), q
P(lambda x, y, z: flap(x, y, z)[0] - np.where(flap(x, y, z)[1] > .78, wool(x, y, z), 0), lambda x, y, z: np.where(((flap(x, y, z)[1] > .80) | (np.abs(x) < .134))[:, None], fleece(x, y, z), felt(x, y, z)), (-.17, .17, -.07, .08, .75, .91), .003)
bx = np.array([0, -.1270, .9330]); box(bx, (.0135, .0030, .0100), 0, LEATHER, r=.0025)   # a leather tab stitched on the brim
for i in range(-1, 2): rod(bx + (i * .0075, -.0034, -.0060), bx + (i * .0075, -.0034, .0060), .0009, BRASS, k=.0004)

# ---- the red wool coat
BODY = [(.385, .1450, .1130, .001), (.430, .1410, .1100, 0), (.500, .1310, .1030, 0), (.580, .1275, .1005, 0), (.635, .1205, .0935, .001), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
twill = lumpy(RED, RDARK, .40, 50); rib = lumpy(INK, INKD, .35, 60)
C = coat(BODY, twill, hem=HEM, folds=.0018, flap=.0190)
lapels(C, rib, z0=.6300, w=.0250)
for z in (.5800, .5250, .4700, .4150): blob((0, front(C, 0, z) - .0015, z), (.0100, .0055, .0100), 0x5A3820, .001); blob((0, front(C, 0, z) - .0062, z), (.0045, .0022, .0045), LDARK, .0005)
for s in (1, -1): pouch(C, s * .0800, .4480, .0310, .0300, twill)
P(lambda x, y, z: smax(smax(C(x, y, z) - .0050, np.abs(np.abs(x) - .0760) - .0280, .006), smax(np.abs(z - .5680 - .10 * (np.abs(x) - .076)) - .0070, y + .02, .003), .003), lumpy(RED, RDARK, .55, 60), (-.12, .12, -.16, 0, .54, .59), .001)   # chest welts
pine_pin(C, .0720, .5880)
ring(.3440, .0480, .0125, lumpy(0x5E2620, 0x3C1612, .35, 60), long=1.8, rib=17)   # as on his first-person arms
yarn = lumpy(NAVY, NDARK, .38, 60); scarf(yarn, fold=.0225)
strip([(-.0800, -.0200, .7300), (-.0790, .0320, .7400), (-.0480, .0760, .7450), (0, .0900, .7460), (.0480, .0760, .7450), (.0790, .0320, .7400), (.0800, -.0200, .7300)], [.0100, .0165, .0190, .0200, .0190, .0165, .0100], .8, yarn, lambda p: (p[0], p[1], .3), rib=.0100, k=.004)   # its second turn, up against the collar at his nape
scarf_tail(C, -.0340, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * ((np.abs(z - .5650) < .0055) | (np.abs(z - .5840) < .0028))), z1=.5400, w=.0250, sway=-.008, fringe=CREAM)
hide = lumpy(LEATHER, LDARK, .45, 55); hands(hide); ring(.3700, .0395, .0075, lumpy(LDARK, 0x3A1F10, .3, 60), long=1.2, rib=0)
jeans(); workboots(0xC24A3A)
build()
