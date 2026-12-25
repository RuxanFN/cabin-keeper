# Frankie Doyle, who runs Loose Strings (data/town_folk.gd): a slouchy plum beanie over shaggy dark hair, an open flannel over a
# LOUD tee, a guitar pick on a cord, jeans out at one knee.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xD9A07C, 0xC25C44
PLUM, PLDARK, RED, RDARK, INK, TEE, GOLD, CREAM, TEAL = 0x6E4474, 0x432848, 0xB23A32, 0x5C1C1E, 0x26222A, 0x3A3842, 0xE8B040, 0xF0E6D0, 0x3A9292
def freckles(c, x, y, z):
    for fx, fz in ((.050, .822), (.061, .818), (.070, .824), (.057, .810)): c = mix(c, 0x96583A, .45 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0011, .0023)) * (y < 0))
    return c
H = Head(SKIN, WARM, 0x2A1A16, jaw=(.0960, .0885, .0785), nose=(.0150, .0165, .0130), mouth=(.7780, .0240, 14), bw=.0066, brows=((.0190, .8770), (.0370, .8800), (.0550, .8720)), lip=0x5A221E, tint=freckles)
G = Hair(0x33221E, 0x1C1210, 0x6A4636, seed=41); on = H.on
combed(H, G, line=(.905, .893, .872, .860, .765), n=13, thick=.0105)
for s in (1, -1):   # shaggy, to the jaw, tucked behind nothing
    for a, zb, w in ((60, .770, .0200), (78, .754, .0270), (100, .744, .0310), (124, .738, .0320), (148, .734, .0320), (172, .732, .0320)):
        p = on(s * a, 12, .006); q = on(s * a, -14, .010); e = np.array([q[0] * 1.03, q[1] * 1.03 + .004, zb]); G.lock([on(s * a, 30, .002), p, q, e], [w * .8, w, w, w * .55], .42, groove=.16, n=4)
for a, b, z in ((-34, -44, .862), (-16, -24, .872), (14, 26, .868)): G.lock([on(a, 38, .001), on(b, 20, .006), (*on(b * 1.12, 8, .009)[:2], z)], [.0110, .0125, .0040], .55, groove=.18, n=3)   # what falls out from under the beanie
beanie(lumpy(PLUM, PLDARK, .40, 60), lumpy(PLUM, PLDARK, .60, 60), top=.1040, h=.0240, slouch=.62)
box((.0330, -.1095, .8990), (.0135, .0030, .0090), .30, lumpy(CREAM, 0xCDBB98, .3, 90), r=.002)   # its stitched label
ear = np.array([-.1240, -.012, .8080]); P(lambda x, y, z: np.hypot(np.hypot(x - ear[0], z - ear[2]) - .0085, y - ear[1]) - .0018, GOLD, (-.14, -.11, -.02, .0, .79, .825), .0006)

BODY = [(.390, .1370, .1070, 0), (.430, .1350, .1060, 0), (.500, .1240, .0985, 0), (.580, .1240, .0985, -.001), (.635, .1180, .0925, .001), (.685, .0965, .0775, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
flannel = on_cloth(plaid(RED, RDARK, 0xD9C6A0, .044)); tee = lumpy(TEE, 0x26242C, .35, 60)
gap = lambda z: .0400 + .030 * ss(z, .43, .40) + .010 * np.sin(z * 30)
C = coat(BODY, lambda x, y, z: np.where((np.abs(x) > .062)[:, None], flannel(x, y, z), tee(x, y, z)), rs=(.0610, .0575, .0545, .0540, .0565, .0555), hem=.4050)
S = lambda x, y, z: smax(smax(loft(x, y, z, BODY) - .0140, np.maximum(.3880 - z - .010 * np.cos(x * 18), z - .7150), .008), np.maximum(np.where(np.abs(x) > .07, .0720 - np.hypot(y - .002, z - AZ - .004), -.05), np.where(y < 0, gap(z) - np.abs(x), -.05)), .008)
P(S, flannel, (-.17, .17, -.15, .15, .36, .73), .002)
d0 = lambda x, y, z: np.minimum(C(x, y, z), S(x, y, z)); lapels(d0, flannel, z0=.6550, w=.0205, x0=.048)
for s, zc in ((1, .5900), (-1, .5900)): pouch(S, s * .0800, zc, .0230, .0230, flannel)
Y = lambda x, z: front(C, x, z)
P(lambda x, y, z: smax((np.hypot(x / .0370, (z - .5650) / .0370) - 1) * .037, np.abs(y - front(C, 0, .565) - .9 * x * x / .12) - .0030, .002), lambda x, y, z: mix(mix(paint(len(x), GOLD), RED, 1.0 * (np.abs(z - .5650) < .0125)), CREAM, 1.0 * letters('LOUD', x, z, 0, .5650, .0030)), (-.040, .040, -.15, -.05, .52, .61), .001)
for s in (1, -1): rod((s * .0300, Y(s * .030, .690) - .003, .6900), (0, Y(0, .632) - .005, .6350), .0016, INK, k=.0005)   # the pick on its cord
P(lambda x, y, z: smax(np.maximum(np.abs(x) + .55 * (z - .628) * -1 - .0100, np.abs(z - .6240) - .0110), np.abs(y - Y(0, .624) + .0045) - .0022, .003), TEAL, (-.015, .015, -.15, -.05, .605, .640), .001)
hands(lambda x, y, z: mix(mix(paint(len(x), SKIN), 0xE6B892, .4 * ss(-y, .010, .030)), WARM, .20 * ss(np.abs(x), .435, .48)))
ring(.3460, .0480, .0100, flannel, long=1.7, rib=0)
for u, q in ((.3720, TEAL), (.3800, GOLD), (.3870, INK)): P(lambda x, y, z, u=u: np.hypot(np.hypot(y - .002, z - AZ) - .0400, x - u) - .0034, q, (u - .01, u + .01, -.06, .06, .60, .73), .0006)
jean = lumpy(0x52698C, 0x34465F, .50, 42)
trousers(lambda x, y, z: mix(mix(jean(x, y, z), 0x9FB3CC, .45 * bump(z, .270, .030) * (y < 0)), SKIN, 1.0 * ((np.hypot((x - .076) / .0200, (z - .272) / .0110) + .22 * np.sin(x * 420) < 1) & (y < 0))), rs=(.0515, .0510, .0505, .0535, .0565), w=.93)
socks(lumpy(CREAM, 0xD0BE9C, .4, 60)); boots(lumpy(0x3A3036, 0x221A20, .45, 40), lumpy(0xD9C49C, 0xB59C6E, .4, 60), 0x1C1618, lace=GOLD)
build()
