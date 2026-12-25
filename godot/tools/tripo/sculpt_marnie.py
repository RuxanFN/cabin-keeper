# Marnie Fields, the clothier (data/town_folk.gd): a copper braid over her shoulder, round glasses, a pine plaid shirt under a
# mustard knitted waistcoat, her tape measure round her neck and a pincushion on her wrist.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xE6B48E, 0xCB5A40
PINE, PDARK, MUST, MDARK, CREAM, RED, BRASS = 0x4E7A5C, 0x2A4836, 0xD39A38, 0x9A6820, 0xF2E6CE, 0xB8382E, 0xC99A48
def freckles(c, x, y, z):
    for fx, fz in ((.046, .824), (.056, .819), (.067, .823), (.062, .811), (.009, .827)): c = mix(c, 0xA8603C, .5 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0011, .0023)) * (y < 0))
    return c
H = Head(SKIN, WARM, 0x7A3A1E, jaw=(.0960, .0880, .0775), nose=(.0145, .0160, .0125), mouth=(.7785, .0240, 15), bw=.0060, brows=((.0195, .8800), (.0370, .8850), (.0550, .8780)), lip=0x7E3024, tint=freckles)
G = Hair(0xA4522A, 0x6E3018, 0xD08A4E, seed=17); on = H.on
KN = np.array([0, .93, -.30]); KNOT = HC + KN * .1080
updo(H, G, KNOT)
for a, b, c, d in ((10, 30, 52, 72), (2, -18, -38, -62)): G.lock([on(a, 42, .000), on(b, 35, .007), on(c, 23, .009), on(d, 9, .003)], [.0130, .0215, .0190, .0085], .56, groove=.16, n=3)   # a side parting, swept back
BR = np.array(curve([(0, .1080, .8250), (.0420, .1020, .7860), (.0840, .0560, .7640), (.0980, -.0100, .7480), (.0880, -.0820, .7000), (.0800, -.1130, .6400), (.0760, -.1240, .5850)], 6))
L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(BR, axis=0), axis=1))]); N = 15
for i in range(N):   # a fat plait: a lump to the left, a lump to the right
    t = L[-1] * (i + .5) / N; p = np.array([np.interp(t, L, BR[:, k]) for k in range(3)]); q = np.array([np.interp(min(t + .012, L[-1]), L, BR[:, k]) for k in range(3)]); f = q - np.array([np.interp(max(t - .012, 0), L, BR[:, k]) for k in range(3)]); f /= np.linalg.norm(f)
    o = away(p); s = np.cross(f, o); s /= np.linalg.norm(s) + 1e-9; g = 1 if i % 2 else -1; r = .0205 * (1 - .28 * i / N)
    G.lock([p + s * g * r * .95 - f * r * .9, p + s * g * r * .30 + f * r * .3, p - s * g * r * .55 + f * r * 1.3], [r * .72, r * .98, r * .55], .80, groove=.18, n=2)
e = BR[-1]; blob(tuple(e + (0, .001, -.004)), (.0150, .0145, .0085), RED); G.lock([e + (0, 0, -.006), e + (-.002, -.002, -.026), e + (-.004, .002, -.050)], [.0110, .0155, .0040], .85, groove=.22, n=3)
glasses(H, 0x6A3A22, r=.0335)
c0 = on(-78, 16, .010); rod(tuple(c0 + (0, -.040, .004)), tuple(c0 + (.004, .034, .020)), .0046, 0xE0A92E); rod(tuple(c0 + (0, -.050, .002)), tuple(c0 + (0, -.040, .004)), .0010, 0x3A2A22, .0044)   # a pencil behind her ear

BODY = [(.390, .1370, .1070, 0), (.430, .1350, .1060, 0), (.500, .1230, .0980, 0), (.580, .1230, .0980, -.001), (.635, .1170, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
shirt = on_cloth(plaid(PINE, PDARK, CREAM, .036))
C = coat(BODY, shirt, rs=(.0600, .0560, .0535, .0535, .0565, .0555), hem=.3950)
lapels(C, shirt, z0=.6700, w=.0190)
V = lambda x, y, z: smax(smax(loft(x, y, z, BODY) - .0135, np.maximum(.4080 - z, z - .7050), .008), np.maximum(np.where(np.abs(x) > .07, .0730 - np.hypot(y - .002, z - AZ - .004), -.05), np.where(y < .02, z - .5750 - 1.75 * np.abs(x), -.05)), .008)
def ribbed(x, y, z): return V(x, y, z) - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 26))) * (z > .432)
P(ribbed, lambda x, y, z: mix(lumpy(MUST, MDARK, .40, 50)(x, y, z), MDARK, .55 * (z < .430) + .45 * bump(x, .0, .0020) * (y < 0)), (-.16, .16, -.15, .15, .39, .72), .002)
for z in (.5500, .5050, .4600): blob((.0120, front(V, .012, z) - .0020, z), (.0085, .0050, .0085), 0x7A4A28, .001)
for s in (1, -1): pouch(V, s * .0660, .4650, .0270, .0230, lumpy(MUST, MDARK, .35, 50))
tape = lambda x, y, z: mix(mix(paint(len(x), 0xF0CB4C), 0x3A2E22, 1.0 * (np.abs((z / .0130) % 1 - .5) < .10) * (y < -.05)), CREAM, 0)
for s, zb in ((1, .5000), (-1, .4550)):   # the tape measure round her neck
    fr = lambda x, z: front(lambda a, b, c: np.minimum(C(a, b, c), V(a, b, c)), x, z) - .0045
    strip([(0, .0830, .7600), (s * .0560, .0580, .7620), (s * .0850, .0000, .7440), (s * .0740, -.0640, .7080), (s * .0580, fr(s * .058, .660) - .004, .6600), (s * .0500, fr(s * .050, .610), .6100), (s * .0440, fr(s * .044, .540), .5400), (s * .0400, fr(s * .040, zb), zb)], [.0095] * 8, .32, tape, lambda p: (p[0] * .7, p[1], .25), k=.001)
    blob((s * .0400, fr(s * .040, zb) - .001, zb - .004), (.0110, .0040, .0050), BRASS, .001)
hands(lambda x, y, z: mix(mix(paint(len(x), SKIN), 0xF0C6A4, .4 * ss(-y, .010, .030)), WARM, .20 * ss(np.abs(x), .435, .48)))
ring(.3480, .0470, .0095, lumpy(PDARK, 0x1C3226, .3, 60), long=1.7, rib=0)
P(lambda x, y, z: np.hypot(np.hypot(y - .002, z - AZ) - .0400, (x - .3780) / 1.8) - .0040, 0x5E3A24, (.355, .40, -.06, .06, .60, .73), .001)   # the pincushion's strap, and its pins
blob((.3780, -.0100, AZ + .0510), (.0210, .0210, .0160), lumpy(RED, 0x7E211A, .4, 90))
for dx, dy, q in ((-.008, -.006, CREAM), (.007, -.010, 0xF0CB4C), (.002, .008, 0x4A7AA0), (.011, .004, CREAM)): rod((.3780 + dx, -.0100 + dy, AZ + .060), (.3780 + dx * 1.9, -.0100 + dy * 1.9, AZ + .080), .0012, 0xB9BBC0, k=.0005); blob((.3780 + dx * 1.9, -.0100 + dy * 1.9, AZ + .082), (.0040, .0040, .0040), q, .0005)
trousers(lumpy(0x4A5A78, 0x2C3850, .45, 42), rs=(.0510, .0505, .0500, .0530, .0560), w=.93)
boots(lumpy(0x7A4A2C, 0x4E2C1A, .45, 40), lumpy(0xD9C49C, 0xB59C6E, .4, 60), 0x33211A, lace=CREAM)
socks(lumpy(RED, 0x7E211A, .35, 60))
build()
