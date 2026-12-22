# Pip Pruitt, the student (data/town_folk.gd): ginger plaits and freckles, a cream bobble hat with stars on it, a blue
# duffle coat, a red scarf, a sketchbook in the pocket.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xF3D0B4, 0xE66E5C
BLUE, BDARK, CREAM, SHADE, RED, RDARK, GOLD = 0x4E82AC, 0x2F5678, 0xF3E8D0, 0xD2C09C, 0xC23C2E, 0x86241C, 0xE2B040
def freckles(c, x, y, z):
    for fx, fz in ((.048, .827), (.058, .822), (.069, .826), (.054, .814), (.066, .812), (.078, .819), (.010, .829)): c = mix(c, 0xBC6A42, .60 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0012, .0025)) * (y < 0))
    return c
H = Head(SKIN, WARM, 0x9A5426, jaw=(.0930, .0870, .0750), nose=(.0110, .0130, .0105), mouth=(.7790, .0210, 15), bw=.0050, brows=((.0200, .8770), (.0370, .8825), (.0540, .8765)), lip=0x9A3A30, tint=freckles)
G = Hair(0xC4763A, 0x8A4A1E, 0xE8A562, seed=51); on = H.on; combed(H, G, thick=.0105)
for a0, a1, a2, z2 in ((-6, 16, 40, 20), (-6, -26, -48, 19), (14, 36, 58, 14), (-22, -42, -62, 13)): G.lock([on(a0, 46, .000), on(a1, 34, .007), on(a2, z2, .003)], [.0130, .0165, .0055], .55)   # a fringe under the hat
for s in (1, -1):   # two plaits over the shoulders
    G.lock([on(s * 78, 24, .000), on(s * 92, 6, .012), on(s * 100, -12, .014), (s * .1040, -.0080, .7760)], [.0120, .0170, .0180, .0150], .7)
    L = curve([(s * .1040, -.0060, .7820), (s * .1060, -.0400, .7480), (s * .0980, -.0820, .7060), (s * .0920, -.1080, .6500), (s * .0900, -.1160, .5950)], 4)
    for i, p in enumerate(L[:-1]):
        t = L[min(i + 1, len(L) - 1)] - L[max(i - 1, 0)]; t /= np.linalg.norm(t); n = np.cross(t, (0, 0, 1)); n /= np.linalg.norm(n); m = np.cross(n, t); r = .0170 * (1 - .22 * i / len(L)); sd = 1 if i % 2 else -1
        G.lock([p - m * .0 + n * sd * r * .75 - t * r * .7, p + n * sd * r * .25, p - n * sd * r * .45 + t * r * .9], [r * .55, r * .80, r * .45], .8, out=lambda q: (q[0] * .3, -1, .3), groove=.14)
    e = L[-1]; P(lambda x, y, z, e=e: np.hypot(np.hypot(x - e[0], y - e[1]) - .0095, (z - e[2]) / 1.3) - .0050, RED, tuple(v for i in range(3) for v in (e[i] - .02, e[i] + .02)), .001)
    G.lock([e, e + (s * .002, -.004, -.018), e + (s * .006, -.002, -.040)], [.0090, .0135, .0035], .75, out=fwd)
knitc = lumpy(CREAM, SHADE, .40, 60); beanie(knitc, lambda x, y, z: mix(knitc(x, y, z), BLUE, 1.0 * (np.abs(z - .8950 + .13 * y) < .0055)), top=.0960, h=.0240)
pompom((0, .0100, 1.0050), .0330, lumpy(RED, RDARK, .5, 150))
def star(c, n, r, col):   # a felt star, facing n
    n = np.array(n, float) / np.linalg.norm(n); u = np.cross((0, 0, 1), n); u /= np.linalg.norm(u); w = np.cross(n, u)
    def d(x, y, z):
        v = (x - c[0], y - c[1], z - c[2]); a, b, h = (v[0] * e[0] + v[1] * e[1] + v[2] * e[2] for e in (u, w, n)); t = np.abs((np.arctan2(a, b) / (2 * pi / 5) + .5) % 1 - .5) * 2
        return smax(np.hypot(a, b) - r * (1 - .50 * t ** .8), np.abs(h) - .0032, .002)
    P(d, col, tuple(v for i in range(3) for v in (c[i] - r - .006, c[i] + r + .006)), .001)
for a_, z_, r in ((-20, 48, .0125), (16, 52, .0100), (44, 44, .0115), (-52, 46, .0095)):
    q = np.linspace(.02, .20, 700); o = on(a_, z_) - HC; o /= np.linalg.norm(o); pts = HC[:, None] + o[:, None] * q; dd = ell(pts[0], pts[1], pts[2], (0, .006, .893), (.1120, .1080, .0960)); star(pts[:, np.argmax(dd > 0)], o, r, GOLD)

# ---- the duffle coat
BODY = [(.310, .1500, .1230, .002), (.430, .1380, .1110, 0), (.500, .1300, .1040, 0), (.580, .1250, .0990, 0), (.635, .1180, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(BLUE, BDARK, .40, 50)
C = coat(BODY, wool, hem=.3150, folds=.0030, flap=.0160)
hood(wool, wool)
for z in (.6050, .5350, .4650, .3950):
    y0 = front(C, 0, z) - .0030; rod((-.0230, y0 + .001, z), (.0230, y0 + .001, z), .0030, CREAM, k=.001); rod((-.0140, y0 - .0045, z - .0010), (.0140, y0 - .0045, z + .0010), .0064, 0xB8804A, k=.001)
for s in (1, -1): pouch(C, s * .0820, .4000, .0310, .0330, wool)
BK = np.array([-.0820, front(C, -.082, .43) - .0040, .4360]); box(BK, (.0230, .0075, .0280), -.42, lambda u, v, w: mix(mix(paint(len(u), 0x3A3036), CREAM, 1.0 * ((np.abs(v) < .0048) & (w > .0250))), GOLD, 1.0 * ((v < -.0045) & (np.hypot(u, w - .010) < .0075) & (np.hypot(u - .0035, w - .012) > .0060))), r=.0025, tilt=-.10)   # a sketchbook, a moon on its cover
pn = BK + (.0170, -.0060, .0220); rod(pn, pn + np.array([.0060, -.002, .0280]), .0038, GOLD, k=.001); rod(pn + np.array([.0060, -.002, .0280]), pn + np.array([.0075, -.0025, .0350]), .0036, 0x2A2422, .0012, k=.001)
ring(.3420, .0490, .0125, lumpy(BDARK, 0x1F3C56, .3, 60), long=1.7, rib=0)
yarn = lumpy(RED, RDARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(C, .0260, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs(z - .5450) < .0075)), z1=.5250, w=.0250, sway=.008)
hands(lumpy(RED, RDARK, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(CREAM, SHADE, .35, 60), long=1.3, rib=13)
trousers(lumpy(0x3C3C4A, 0x262632, .45, 42), rs=(.0510, .0505, .0500, .0530, .0560), w=.86)
socks(lumpy(CREAM, SHADE, .4, 60)); boots(lumpy(0x8A4A34, 0x5C2C1C, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x4F2418, lace=GOLD)
build()
