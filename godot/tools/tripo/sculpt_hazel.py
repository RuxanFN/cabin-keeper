# Hazel Moss, the knitter (data/town_folk.gd): dark curls and cream earmuffs, a patterned jumper of her own making, a long
# blue scarf, a bag of wool with the needles in it.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0xC98C67, 0xC4533F, 0x33211A
RUST, RDARK, CREAM, SHADE, BLUE, BDARK, GREEN = 0xB8623A, 0x7E3B1D, 0xF2E6CE, 0xD0BE9C, 0x5D82A6, 0x3A5876, 0x5E7F5A
H = Head(SKIN, WARM, 0x2C1A13, jaw=(.0960, .0880, .0780), nose=(.0145, .0150, .0120), mouth=(.7770, .0250, 14), bw=.0058, brows=((.0195, .8755), (.0370, .8800), (.0545, .8725)), lip=0x7A2A22)
on = H.on; rs = np.random.default_rng(8); G = Hair(HAIR, 0x1C110C, 0x6B4632, seed=8)
P(lambda x, y, z: smax(H.skull(x, y, z) - .0100, np.interp(y, [-.10, -.055, -.02, .01, .035], [.912, .900, .876, .868, .765]) - z, .010), HAIR, (-.13, .13, -.13, .13, .75, .97))
pts, rad = [], []
for i in range(420):   # shoulder-length curls, off the face
    v = 1 - 2 * (i + .5) / 420; t = i * pi * (3 - 5 ** .5); r = math.sqrt(1 - v * v)
    q = np.array([0, .024, .868]) + np.array([r * math.sin(t), -r * math.cos(t), v]) * (.1260, .1130, .1080) + rs.uniform(-.005, .005, 3)
    if (q[1] < -.028 + .5 * max(q[2] - .92, 0) and q[2] < .944) or q[1] < -.080 or q[2] < .772 or (q[1] < .030 and q[2] < .880): continue
    pts.append(q); rad.append(rs.uniform(.0165, .0215))
curls(pts, rad, lambda x, y, z: mix(paint(len(x), HAIR), 0x6B4632, .50 * ss(noise(x, y, z, 70), 0, .9)), (-.17, .17, -.12, .17, .73, 1.01), .0034)
for s in (1, -1):
    G.lock([on(s * 3, 52), on(s * 22, 42, .008), on(s * 44, 28, .011), on(s * 62, 14, .008), on(s * 72, 4, .002)], [.0120, .0205, .0215, .0180, .0090], .62, groove=.20, n=3)
    c = [on(s * (70 + 3 * (j % 2)), 2 - 9 * j, .004) for j in range(4)]; curls(c, [.0110, .0120, .0110, .0090], HAIR, (min(v[0] for v in c) - .02, max(v[0] for v in c) + .02, min(v[1] for v in c) - .02, max(v[1] for v in c) + .02, .78, .88), .0026)
muffs(H, lumpy(CREAM, SHADE, .55, 170), 0xA8743C)

BODY = [(.380, .1440, .1130, 0), (.430, .1430, .1130, 0), (.500, .1320, .1050, 0), (.580, .1290, .1020, -.001), (.635, .1200, .0940, .001), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(RUST, RDARK, .40, 50)
pat = fairisle(wool, CREAM, .6400, ((-.012, CREAM, 'line'), (.004, CREAM, 'diamond'), (.018, BLUE, 'line'), (.031, CREAM, 'zig'), (.046, BLUE, 'line'), (.060, CREAM, 'diamond'), (.074, CREAM, 'line')))
J = jumper(BODY, pat, lumpy(RDARK, 0x5A2812, .3, 60), rs=(.0620, .0590, .0560, .0550, .0585, .0570))
SK = [(.160, .1560, .1320, .004), (.300, .1500, .1240, .003), (.400, .1400, .1120, 0), (.440, .1290, .1020, 0)]
P(lambda x, y, z: smax(smax(loft(x, y, z, SK) - ss(z, .42, .20) * .0058 * np.sin(np.arctan2(x, -y) * 11), .172 - z, .008), z - .430, .008) - .0026 * bump(z, .1840, .006), lambda x, y, z: mix(lumpy(0x4E4460, 0x342C42, .40, 45)(x, y, z), CREAM, .9 * ((np.abs(z - .2100) < .0022) | (np.abs(z - .2020) < .0012))), (-.18, .18, -.16, .16, .15, .45), .002)
yarn = lumpy(BLUE, BDARK, .35, 60); scarf(yarn, fold=.0225); scarf_tail(J, -.0360, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs((z / .0300) % 1 - .5) < .14)), z1=.4900, w=.0290, sway=-.012, fringe=CREAM)
mitt = lambda x, y, z: mix(lumpy(CREAM, SHADE, .35, 60)(x, y, z), RUST, 1.0 * (np.abs(np.abs(((np.abs(x) - .425) / .0240) % 1 - .5) + np.abs((z / .0240) % 1 - .5) - .30) < .08))
hands(mitt, bumps=lambda u, y, z: .40 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(RUST, RDARK, .35, 60), long=1.3, rib=13)
# the wool bag, on a strap across her
hide = lumpy(0xA97A48, 0x75502A, .40, 55)
strip([(-.0720, -.0560, .7000), (-.0480, front(J, -.048, .640) - .003, .6400), (.0000, front(J, 0, .560) - .004, .5600), (.0500, front(J, .050, .480) - .005, .4800), (.0880, front(J, .088, .425) - .006, .4250)], [.0085] * 5, .40, hide, lambda p: (p[0] * .5, p[1], .05), k=.001)
strip([(-.0720, -.0560, .7000), (-.0780, -.0100, .7270), (-.0600, .0480, .7270), (-.0200, .0900, .6700), (.0500, .1010, .5600), (.1220, .0600, .4600), (.1390, -.0200, .4180)], [.0085] * 7, .40, hide, lambda p: (p[0], p[1], .3 * (p[2] > .7)), k=.001)
S = np.array([.0900, -.1400, .3780])
def ball(c, r, col, dark): P(lambda x, y, z: ell(x, y, z, c, (r, r, r)) - .0014 * np.sin((x - c[0]) * 420 + 60 * (z - c[2]) + 3 * np.sin((y - c[1]) * 90 + (z - c[2]) * 110)), lumpy(col, dark, .4, 120), tuple(v for i in range(3) for v in (c[i] - r - .006, c[i] + r + .006)), .001)
ball(S + (-.0150, .0020, .0400), .0200, RUST, RDARK); ball(S + (.0170, .0060, .0380), .0185, 0xD9A83E, 0xA87A20); ball(S + (.0020, -.0060, .0330), .0170, GREEN, 0x3D5A3B)
for dx, t in ((-.004, -.022), (.006, .026)): p = S + (dx, -.004, .0400); q = p + np.array([t, -.006, .0560]); rod(p, q, .0027, 0xD9B47A, k=.001); blob(q, (.0056,) * 3, 0xC24A3A, .001)
box(S, (.0440, .0230, .0350), .42, lambda u, v, w: mix(lumpy(0xB98A56, 0x7E5830, .4, 60)(u, v, w), CREAM, .9 * (np.abs(np.abs(w) - .0170) < .0022)), r=.014, puff=.006)
tights(lumpy(0x4A4250, 0x322C38, .35, 50)); boots(lumpy(0x7F4A2C, 0x57301A, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x4F2C18, lace=CREAM)
build()
