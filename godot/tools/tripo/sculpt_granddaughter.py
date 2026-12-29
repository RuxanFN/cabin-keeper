# The granddaughter, one of the two keepers you play (KeeperBody): long auburn hair and freckles, a red bobble hat, a green
# parka edged in cream fleece, a red scarf and mittens: the sleeves and mittens of her first-person arms (keeper_arms.py).
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from keeper_kit import *

SKIN, WARM, HAIR, HDARK, HLIGHT = 0xF0C6A6, 0xE46E5A, 0xA4522A, 0x6E3016, 0xCE8048
GREEN, GDARK, RED, RDARK, FLEECE, FDARK = 0x3E6B4A, 0x26452E, 0xC0392B, 0x86241C, 0xF0E4CC, 0xC8B48E
def freckles(c, x, y, z):
    for fx, fz in ((.047, .826), (.057, .821), (.068, .825), (.053, .813), (.066, .811), (.077, .818), (.010, .829)): c = mix(c, 0xB05E38, .58 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0012, .0025)) * (y < 0))
    return c
H = Head(SKIN, WARM, 0x7E3A1C, jaw=(.0925, .0865, .0760), nose=(.0118, .0142, .0110), mouth=(.7780, .0240, 15), bw=.0054, brows=((.0190, .8775), (.0370, .8830), (.0550, .8765)), lip=0x96352E, tint=freckles)
G = Hair(HAIR, HDARK, HLIGHT, seed=37); on = H.on; combed(H, G, thick=.0120)
flow = lambda x, y, z: np.arctan2(x, y - .012) * 13 + 1.2 * np.sin(z * 34 + 2 * np.arctan2(x, y - .012))
def mane(x, y, z):   # loose down her back, over the hood
    e = np.hypot(x / 1.06, (y - .012) / 1.00) - np.interp(z, [.640, .670, .715, .760, .820, .860, .885, .910, .930], [.0980, .1190, .1300, .1300, .1260, .1190, .1080, .0890, .0700]) + .0042 * np.sin(flow(x, y, z) * .5) ** 6 - .0018 * np.sin(flow(x, y, z) * .31 + 1)
    return smax(smax(e, .6560 + .0080 * np.cos(flow(x, y, z)) + .0160 * bump(np.abs(x), .115, .03) - z, .010), -.0060 - y, .012)
if HAT != 'bare': P(mane, lambda x, y, z: mix(mix(paint(len(x), HAIR), HDARK, .38 * np.sin(flow(x, y, z) * .5) ** 6), HLIGHT, .28 * ss(noise(x, y, z, 40), 0, 1)), (-.15, .15, -.05, .16, .63, .94), .008)
for s, a0, a1, a2 in ((1, 14, 40, 64), (-1, 4, -34, -62)):   # parted, swept off her brow to either side from under the hat
    G.lock([on(a0, 34, .001), on((a0 + a1) / 2, 26, .008), on(a1, 19, .010), on(a2, 6, .009), on(a2 + s * 9, -8, .004)], [.0120, .0165, .0170, .0140, .0050], .58, groove=.14, n=3)
for s in (1, -1) if HAT != 'bare' else ():   # and long in front of the shoulders, over the ears
    G.lock([on(s * 66, 26, .002), on(s * 76, 10, .012), on(s * 84, -6, .021), (s * .1200, -.0300, .7760), (s * .1160, -.0560, .7240), (s * .1040, -.0830, .6640), (s * .0960, -.0980, .6060)], [.0150, .0225, .0245, .0240, .0230, .0190, .0050], .60, groove=.15, n=4)
    G.lock([on(s * 84, 14, .008), on(s * 94, -2, .024), (s * .1330, .0080, .7680), (s * .1290, -.0140, .7080), (s * .1200, -.0420, .6480)], [.0160, .0230, .0235, .0210, .0050], .62, groove=.15, n=4)
knitc = lumpy(RED, RDARK, .38, 60); fleece = lumpy(FLEECE, FDARK, .50, 170)
if HAT in ('own', 'bare'): beanie(knitc, lumpy(CREAM, SHADE, .40, 60), top=.0960, h=.0245); pompom((0, .0100, 1.0050), .0320, fleece)
else: hat(H, .0200)

# ---- the green parka
BODY = [(.385, .1460, .1160, .002), (.430, .1400, .1110, 0), (.500, .1290, .1030, 0), (.580, .1245, .0990, 0), (.635, .1175, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
cloth = lumpy(GREEN, GDARK, .40, 50)
C = coat(BODY, cloth, hem=HEM + .004, folds=.0022, flap=.0170); hood(cloth, fleece, w=.0150)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0090 - fuzz(x, y, z, .0035), np.abs(z - HEM - .0100) - .0125, .010), fleece, (-.19, .19, -.16, .16, .36, .43), .002)   # the fleece at its hem
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0075, np.abs(z - .5000) - .0075, .004), lumpy(GDARK, 0x182E1E, .3, 60), (-.17, .17, -.14, .14, .48, .52), .001)   # drawn in at the waist
for z in (.6100, .5550, .4600): y0 = front(C, 0, z) - .0030; rod((-.0220, y0 + .001, z), (.0220, y0 + .001, z), .0030, CREAM, k=.001); rod((-.0140, y0 - .0045, z - .001), (.0140, y0 - .0045, z + .001), .0064, 0xB8804A, k=.001)
for s in (1, -1): pouch(C, s * .0820, .4530, .0300, .0280, cloth)
pine_pin(C, -.0700, .5780)
cuff = lumpy(CREAM, SHADE, .35, 60)   # ribbed, with two red stripes, as on her first-person arms
ring(.3440, .0480, .0130, lambda x, y, z: mix(cuff(x, y, z), RED, 1.0 * (np.abs(np.abs(np.abs(x) - .3440) - .0058) < .0024)), long=1.8, rib=17)
yarn = lumpy(RED, RDARK, .36, 60); scarf(yarn, fold=.0220)
scarf_tail(C, .0330, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * ((np.abs(z - .5600) < .0055) | (np.abs(z - .5790) < .0028))), z1=.5350, w=.0245, sway=.008, fringe=CREAM)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(CREAM, SHADE, .35, 60), long=1.3, rib=13)
jeans(.88); workboots(CREAM)
build()
