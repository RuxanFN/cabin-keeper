# June Okafor, the barista (data/town_folk.gd): a cloud of curls behind a mustard headband, gold hoops, a cinnamon jumper
# and a coffee-cup apron.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0x8F5D3E, 0xA8452F, 0x2A1D18
CINN, CINND, SLATE, SLATED, CREAM, GOLD, MUST = 0xB4673C, 0x81421F, 0x35545A, 0x223A40, 0xF2E6CE, 0xD9A43C, 0xDDA22E
H = Head(SKIN, WARM, 0x1E1410, jaw=(.0940, .0870, .0780), nose=(.0165, .0160, .0125), mouth=(.7770, .0255, 15), bw=.0060, brows=((.0195, .8760), (.0370, .8815), (.0545, .8740)), lip=0x5A1E1C)
on = H.on; rs = np.random.default_rng(3)
P(lambda x, y, z: smax(H.skull(x, y, z) - .0100, np.interp(y, [-.10, -.055, -.02, .01, .035], [.912, .900, .880, .872, .768]) - z, .010), HAIR, (-.13, .13, -.13, .13, .75, .97))
BAND = [on(104, -4, .004), on(96, 14, .016), on(80, 34, .020), on(48, 48, .016), on(0, 53, .012), on(-48, 48, .016), on(-80, 34, .020), on(-96, 14, .016), on(-104, -4, .004)]; bc = curve(BAND)
pts, rad = [], []
for i in range(520):   # curls spread evenly over a big round head of hair, open at the face and ears
    v = 1 - 2 * (i + .5) / 520; t = i * pi * (3 - 5 ** .5); p = np.array([math.sqrt(1 - v * v) * math.sin(t), -math.sqrt(1 - v * v) * math.cos(t), v])
    q = np.array([0, .030, .895]) + p * (.1340, .1300, .1150); q = q + rs.uniform(-.005, .005, 3)
    face = q[1] < -.030 + .55 * max(q[2] - .925, 0) and q[2] < .952; ear = q[1] < .045 and q[2] < .884
    if np.linalg.norm(bc - q, axis=1).min() < .034 or face or ear or q[2] < .790 or q[1] < -.085: continue
    pts.append(q); rad.append(rs.uniform(.0185, .0245))
curls(pts, rad, lambda x, y, z: mix(paint(len(x), HAIR), 0x5A3C2C, .45 * ss(noise(x, y, z, 70), 0, .9)), (-.18, .18, -.13, .20, .74, 1.05))
P(lambda x, y, z: smax(ell(x, y, z, (0, .030, .895), (.1330, .1290, .1140)), np.maximum(-.020 + .4 * (z - .92) - y, np.where(y < .045, .880, .780) - z), .010), HAIR, (-.15, .15, -.10, .18, .76, 1.02), .004)   # filled in behind the curls
strip(BAND, [.0110, .0170, .0215, .0240, .0245, .0240, .0215, .0170, .0110], .42, lumpy(MUST, 0xA87414, .35, 60), away, groove=.16, n=3, k=.001)
for a_ in (-52, -34, -16, 4, 22, 40, 56):   # a few springing out under the band
    c = on(a_, 34 + .08 * (30 - abs(a_)), .008); curls([c, c + rs.uniform(-.008, .008, 3)], [.0125, .0105], HAIR, tuple(v for i in range(3) for v in (c[i] - .03, c[i] + .03)), .0024)
for s in (1, -1): P(lambda x, y, z, s=s: np.hypot(np.hypot(y + .010, z - .7880) - .0150, (x - s * .1230)) - .0032, GOLD, (min(s * .11, s * .136), max(s * .11, s * .136), -.04, .02, .76, .82), .001)   # hoops

BODY = [(.380, .1400, .1090, 0), (.430, .1385, .1090, 0), (.500, .1250, .0990, 0), (.580, .1210, .0970, -.001), (.635, .1170, .0910, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(CINN, CINND, .40, 50)
jumper(BODY, wool, lumpy(CINND, 0x5E2E14, .3, 60), rs=(.0600, .0560, .0530, .0530, .0570, .0560))
canvas = lumpy(SLATE, SLATED, .35, 45)
def cup(x, z):   # a steaming cup, in paint
    v = z - .5650; w = .0190 - .10 * np.maximum(-v, 0); body = (np.abs(x) < w) & (np.abs(v) < .0120); handle = (np.abs(np.hypot(x - .0200, v - .001) - .0080) < .0020) & (x > .017)
    saucer = (np.abs(v + .0165) < .0018) & (np.abs(x) < .0250); steam = np.zeros(np.shape(x), bool)
    for c in (-.0085, .0, .0085): steam |= (np.abs(x - c - .0022 * np.sin(v * 380)) < .0015) & (v > .0165) & (v < .0330)
    return body | handle | saucer | steam
A = apron(BODY, lambda x, y, z: mix(canvas(x, y, z), CREAM, 1.0 * cup(x, z)), lumpy(0x8A5630, 0x5E381C, .4, 60), hem=.2500, half=.1000, bib=.0620, top=.6250)
for s in (1, -1): blob((s * .0540, front(A, s * .054, .612) - .0010, .6120), (.0052, .0032, .0052), GOLD, .001)
pouch(A, .0000, .3850, .0560, .0340, canvas)
yc = front(A, -.03, .42) - .0020; rod((-.0280, yc, .3900), (-.0310, yc - .003, .4380), .0050, 0xB9BBC0, k=.001); blob((-.0325, yc - .004, .4500), (.0105, .0050, .0150), 0xC6C8CC, .001)   # a spoon
P(lambda x, y, z: smax(np.abs(y - yc + .30 * (z - .42)) - .0042, smax(np.abs(x - .0250 - .1 * (z - .42)) - .0190, np.abs(z - .4100) - .0260 - .003 * np.sin(x * 160), .006), .002), CREAM, (0, .05, -.18, -.08, .37, .45), .001)   # a cloth
hands(lambda x, y, z: mix(mix(paint(len(x), SKIN), 0xC08A66, .45 * ss(-y, .010, .030)), WARM, .20 * ss(np.abs(x), .435, .48)))
trousers(lumpy(0x3A3A48, 0x24242F, .45, 42), rs=(.0500, .0500, .0500, .0530, .0560), w=.93)
boots(lumpy(0x4A3428, 0x2F2018, .45, 40), lumpy(0xD9C49C, 0xB59C6E, .4, 60), 0x2A1C14, lace=MUST)
socks(lumpy(MUST, 0xA87414, .35, 60))
build()
