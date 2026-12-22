# Teodor, the traveling fiddler (data/guests_data.gd): tall and easy, a short dark beard, a wide felt hat with a feather, a
# long blue coat and an amber neckerchief.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0x966748, 0xA8432E
NAVY, NDARK, FELT, FDARK, AMBER, ADARK, CREAM, BRASS, WINE = 0x3C5880, 0x223655, 0x4A3A33, 0x2C211D, 0xEBAA4E, 0xB5742A, 0xEFE3CA, 0xD6A548, 0x8A3B34
H = Head(SKIN, WARM, 0x241814, jaw=(.0970, .0890, .0800), nose=(.0165, .0190, .0140), mouth=(.7800, .0215, 13), bw=.0080, brows=((.0180, .8750), (.0365, .8805), (.0565, .8720)), lip=0x3A1A14)
G = Hair(0x33241E, 0x1B120E, 0x6B4A38, seed=64); combed(H, G, thick=.0120); beard(H, G, chin=(.0540, .0430, .0330), cz=.7510, full=-.0010, n=15, gap=.92)
for s in (1, -1): G.lock([H.on(s * 66, 26, .002), H.on(s * 71, 10, .005), H.on(s * 74, -6, .004), H.on(s * 72, -20, .000)], [.0120, .0145, .0130, .0070], .55)
# the hat: a wide brim, a pinched crown, a wine band with a feather in it
felt = lumpy(FELT, FDARK, .40, 50); T = lambda x, y, z: (x, y - .004, z - .9020 + .10 * y + .03 * x)
def brim(x, y, z):
    x, y, z = T(x, y, z); r = np.hypot(x / 1.02, y / 1.06); return smax(np.abs(z - .010 * ss(r, .11, .18) - .55 * np.maximum(np.abs(x) - .115, 0) + .10 * np.maximum(-y - .11, 0)) - .0065, r - .1720, .008)
P(brim, felt, (-.20, .20, -.21, .21, .84, .97), .002)
def crown(x, y, z):
    x, y, z = T(x, y, z); w = 1 - .16 * ss(z, .02, .10); return smax(smax((np.hypot(x / (.1150 * w), y / (.1120 * w)) - 1) * .112, z - .0960 + .0200 * bump(x, 0, .030), .022), -z, .004)
P(crown, felt, (-.14, .14, -.14, .14, .88, 1.03), .010)
P(lambda x, y, z: smax(crown(x, y, z) - .0050, np.abs(T(x, y, z)[2] - .0210) - .0140, .004), lumpy(WINE, 0x5A211D, .3, 60), (-.14, .14, -.14, .14, .88, .96), .001)
f0 = np.array([.1130, -.0180, .9230]); strip([f0, f0 + (.012, .008, .030), f0 + (.014, .026, .062), f0 + (.006, .050, .090)], [.0070, .0150, .0140, .0040], .36, lumpy(AMBER, ADARK, .4, 60), lambda p: (1, -.1, 0), groove=.10, n=2.2, k=.001)

BODY = [(.255, .1560, .1300, .004), (.330, .1500, .1230, .003), (.430, .1390, .1110, 0), (.500, .1270, .0990, 0), (.580, .1260, .0990, 0), (.635, .1210, .0930, .001), (.685, .0980, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(NAVY, NDARK, .40, 50); C = coat(BODY, wool, hem=.2600, folds=.0050, flap=.0210)
lapels(C, lumpy(NDARK, 0x14223A, .3, 60), z0=.6150, w=.0250)
for s in (1, -1): buttons(C, (.5800, .5250, .4700), BRASS, x=s * .0290 , r=.0078)
P(lambda x, y, z: smax(smax(loft(x, y, z, BODY) - .0120, np.abs(z - .4300) - .0110, .004), .02 - y, .01), lumpy(NDARK, 0x14223A, .3, 60), (-.16, .16, 0, .15, .41, .45), .001)   # a half belt at the back
for s in (1, -1): pouch(C, s * .0860, .3900, .0330, .0320, wool); blob((s * .0520, behind(C, s * .052, .430) + .0115, .4300), (.0070, .0040, .0070), BRASS, .001)
ring(.3420, .0500, .0135, lumpy(NDARK, 0x14223A, .3, 60), long=1.7, rib=0)
yarn = lumpy(AMBER, ADARK, .35, 60); P(lambda x, y, z: np.hypot(np.hypot(x / 1.06, y - .003) - .0560, (z - .7270 + .30 * np.maximum(-y, 0) - .16 * np.maximum(y, 0)) / 1.35) - .0165 - .0016 * np.sin(np.arctan2(x, -y) * 9 + z * 160), yarn, (-.11, .11, -.11, .10, .66, .78), .003)
bow((0, -.0900, .6860), .0230, .0230, yarn, -1, .046)
hands(lumpy(0x6B4630, 0x43291A, .40, 60)); ring(.3700, .0385, .0075, lumpy(0x5A3A26, 0x38231A, .35, 60), long=1.3, rib=0)
trousers(lumpy(0x4A3E3A, 0x2C2422, .45, 42), rs=(.0540, .0530, .0520, .0550, .0580), w=.86)
boots(lumpy(0x4A3428, 0x2B1D16, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x241812, lace=0x1E1613)
build()
