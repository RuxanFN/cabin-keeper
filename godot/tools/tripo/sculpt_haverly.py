# Dot Haverly, the parcel post (data/story_data.gd): cheerful, a chestnut plait over her shoulder, a navy cap and a short navy
# double-breasted coat, a brick scarf.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xDDA882, 0xD25E48
NAVY, NDARK, BRICK, BDARK, CREAM, SHADE, BRASS, KRAFT = 0x34497A, 0x1C2A4C, 0xBB4B3E, 0x7A281E, 0xF0E5D0, 0xCFBE9E, 0xD6A548, 0xC79C66
H = Head(SKIN, WARM, 0x6E3C20, jaw=(.0960, .0890, .0770), nose=(.0135, .0150, .0120), mouth=(.7770, .0270, 14), bw=.0058, brows=((.0190, .8770), (.0370, .8830), (.0550, .8760)), lip=0x8A2E28)
G = Hair(0x94532F, 0x5C2F17, 0xC07E50, seed=70); on = H.on; combed(H, G, thick=.0120)
for a, b, c, d in ((-8, 14, 38, 64), (-6, -26, -46, -66)): G.lock([on(a, 42, .000), on(b, 34, .006), on(c, 23, .008), on(d, 9, .003)], [.0120, .0200, .0190, .0085], .56, groove=.16, n=3)
G.lock([on(-70, 22, .001), on(-75, 6, .005), on(-77, -10, .004), on(-72, -22, .000)], [.0110, .0140, .0130, .0070], .55)
G.lock([on(64, 26, .002), on(84, 8, .012), on(98, -10, .016), (.0980, -.0040, .7760)], [.0130, .0190, .0200, .0165], .7, groove=.16, n=3)
L = curve([(.0960, -.0020, .7820), (.1010, -.0400, .7500), (.0920, -.0860, .7080), (.0840, -.1120, .6500), (.0820, -.1180, .5900), (.0820, -.1170, .5500)], 4)   # one thick plait
for i, p in enumerate(L[:-1]):
    t = L[min(i + 1, len(L) - 1)] - L[max(i - 1, 0)]; t /= np.linalg.norm(t); n = np.cross(t, (0, 0, 1)); n /= np.linalg.norm(n); m = np.cross(n, t); r = .0205 * (1 - .22 * i / len(L)); sd = 1 if i % 2 else -1
    G.lock([p + n * sd * r * .75 - t * r * .7, p + n * sd * r * .25, p - n * sd * r * .45 + t * r * .9], [r * .55, r * .80, r * .45], .8, out=lambda q: (q[0] * .3, -1, .3), groove=.10, n=2)
e = L[-1]; P(lambda x, y, z: np.hypot(np.hypot(x - e[0], y - e[1]) - .0105, (z - e[2]) / 1.3) - .0052, BRICK, tuple(v for i in range(3) for v in (e[i] - .02, e[i] + .02)), .001)
G.lock([e, e + (.002, -.004, -.018), e + (.005, -.002, -.040)], [.0100, .0150, .0040], .75, out=fwd)
CZ = .9250; cloth = lumpy(NAVY, NDARK, .35, 50)
P(lambda x, y, z: smax(ell(x, y, z, (0, .002, CZ + .0240), (.1080, .1060, .0310)), CZ - z, .008), cloth, (-.13, .13, -.13, .13, .90, .99), .002)
P(lambda x, y, z: smax(np.abs((np.hypot(x / .0890, (y - .002) / .0880) - 1) * .0880) - .0070, np.abs(z - CZ + .0020 + .17 * y - .125 * np.maximum(y, 0)) - .0135 - .125 * np.maximum(y, 0), .004), lumpy(NDARK, 0x101A30, .3, 60), (-.11, .11, -.11, .11, .89, .96), .001)
P(lambda x, y, z: smax(smax(np.abs(z - CZ + .0060 - .45 * (y + .085) + 3.2 * x * x) - .0050, np.hypot(x / .0740, (y + .070) / .0790) * .070 - .070, .003), y + .070, .004), lumpy(0x2B2A30, 0x17161A, .3, 60), (-.085, .085, -.16, -.05, .86, .94), .001)
box((0, -.0975, CZ + .0070), (.0105, .0045, .0095), 0, KRAFT, r=.002); box((0, -.0980, CZ + .0070), (.0016, .0048, .0100), 0, BRICK, r=.001); box((0, -.0980, CZ + .0070), (.0110, .0048, .0016), 0, BRICK, r=.001)   # a little parcel for a badge

BODY = [(.350, .1450, .1180, .001), (.430, .1370, .1100, 0), (.500, .1290, .1030, 0), (.580, .1260, .1000, -.001), (.635, .1190, .0935, .001), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
C = coat(BODY, cloth, hem=.3500, folds=.0028, flap=-.0230)
lapels(C, lumpy(NDARK, 0x101A30, .3, 60), z0=.6250, w=.0245)
for s in (1, -1): buttons(C, (.5800, .5300, .4800), BRASS, x=s * .0280, r=.0078)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0120, np.abs(z - .4380) - .0110, .005), lumpy(0x6B4630, 0x43291A, .35, 60), (-.17, .17, -.15, .15, .42, .46), .001); box((0, front(C, 0, .438) - .0130, .4380), (.0145, .0040, .0135), 0, BRASS, r=.003)
for s in (1, -1): pouch(C, s * .0860, .3900, .0310, .0260, cloth)
ring(.3420, .0500, .0125, lumpy(NDARK, 0x101A30, .3, 60), long=1.7, rib=0); ring(.3200, .0590, .0032, BRASS, long=1.2, rib=0, amp=0)
yarn = lumpy(BRICK, BDARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(C, -.0320, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs(z - .5650) < .0070)), z1=.5450, w=.0245, sway=-.008)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, yarn, long=1.3, rib=13)
trousers(lumpy(0x3E4048, 0x24262D, .45, 42), rs=(.0530, .0520, .0510, .0540, .0570), w=.90)
socks(lumpy(CREAM, SHADE, .4, 60)); boots(lumpy(0x4E3A30, 0x2D1F18, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x241812, lace=BRICK)
build()
