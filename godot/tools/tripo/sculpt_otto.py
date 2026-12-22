# Otto Brun, the retired miller (data/town_folk.gd): stout and gruff, an enormous grey beard under a navy cap, a shearling
# coat open over his waistcoat and watch chain.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xE2AF8A, 0xD2604C
BROWN, BDARK, FLEECE, FDARK, NAVY, NDARK, CREAM, WINE, BRASS = 0x73563A, 0x483322, 0xE6D8B6, 0xB8A57C, 0x3F526A, 0x263448, 0xF0E4CC, 0x7E3A34, 0xD6A548
def lines(c, x, y, z):
    u = np.abs(x); c = mix(c, WARM, .40 * np.exp(-((x / .020) ** 2 + ((z - .818) / .014) ** 2)) * (y < -.09))   # a ruddy nose
    return mix(c, 0xB06A4E, .45 * (y < 0) * (bump(z, .8960 - 1.2 * x * x, .0014) * (u < .035) + bump(u, .0040 + .2 * np.abs(z - .872), .0014) * (np.abs(z - .872) < .010)))
H = Head(SKIN, WARM, 0x8C8984, jaw=(.1020, .0910, .0800), nose=(.0225, .0230, .0175), mouth=(.7800, .0180, 3), bw=.0100, brows=((.0170, .8735), (.0360, .8785), (.0590, .8705)), tint=lines)
G = Hair(0xB2AFA9, 0x7C7975, 0xDEDBD5, seed=41); combed(H, G, thick=.0105)
beard(H, G, chin=(.0760, .0540, .0640), cz=.7200, full=.0090, tache=1.45, n=12, gap=.80)
for s in (1, -1): G.lock([H.on(s * 70, 22, .000), H.on(s * 73, 6, .004), H.on(s * 74, -10, .004), H.on(s * 71, -22, .000)], [.0120, .0150, .0140, .0090], .6)
beanie(lumpy(NAVY, NDARK, .40, 60), lumpy(NAVY, NDARK, .55, 60), top=.0900, h=.0230, slouch=.5)

BODY = [(.270, .1660, .1420, .002), (.330, .1640, .1400, .000), (.430, .1600, .1360, -.004), (.500, .1550, .1310, -.007), (.580, .1470, .1210, -.005), (.635, .1330, .1040, .000), (.685, .1040, .0800, .004), (.720, .0670, .0620, .006), (.750, .0440, .0460, .008)]
hide = lumpy(BROWN, BDARK, .45, 42); fur = lumpy(FLEECE, FDARK, .55, 170)
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0060 - .0018 * np.sin(z * 90) * bump(x, 0, .05), .395 - z, .010), lambda x, y, z: mix(lumpy(WINE, 0x54231F, .35, 45)(x, y, z), 0xB87A4A, .35 * (np.abs((x / .0180) % 1 - .5) < .07)), (-.14, .14, -.16, .05, .37, .74), .002)   # the waistcoat
vest = lambda x, y, z: loft(x, y, z, BODY) + .0060
buttons(vest, (.6050, .5550, .5050, .4550), BRASS, r=.0072)
strip([(.0040, front(vest, .004, .505) - .003, .5030), (.0220, front(vest, .022, .485) - .004, .4840), (.0420, front(vest, .042, .488) - .004, .4880), (.0560, front(vest, .056, .505) - .003, .5050)], [.0034] * 4, 1.0, BRASS, fwd, rib=.0050, k=.001)
gap_ = lambda z: np.interp(z, [.28, .42, .60, .70], [.0600, .0560, .0600, .0560])
def coat_(x, y, z):
    u = np.abs(x); f = .0030 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10) + .0030 * ss(z, .44, .29) * np.sin(np.arctan2(x, -y) * 9)
    e = smin(loft(x, y, z, BODY) - .0060 - f, arm(x, y, z, [.06, .12, .18, .235, .29, .335], [.0700, .0660, .0630, .0620, .0650, .0630], .338), .045)
    return smax(smax(smax(e, .285 - z, .010), z - .742, .010), np.where(y < 0, gap_(z) - u, -.05), .008)
P(coat_, hide, (-.35, .35, -.19, .19, .26, .76), .002)
P(lambda x, y, z: smax(smax(loft(x, y, z, BODY) - .0135 - fuzz(x, y, z, .0042), np.abs(z - .2920) - .0180, .012), np.where(y < 0, gap_(z) - np.abs(x), -.05), .008), fur, (-.20, .20, -.19, .19, .26, .33), .002)
for s in (1, -1):   # fleece down each edge, and up into a big collar
    strip([(s * (gap_(z) + .004), front(coat_, s * (gap_(z) + .014), z) + .002, z) for z in (.300, .370, .440, .510, .580, .630)] + [(s * .0760, -.0780, .6800), (s * .0850, -.0350, .7220), (s * .0760, .0300, .7560), (0, .0780, .7720)], [.0150] * 5 + [.0190, .0260, .0290, .0285, .0280], .62, lambda x, y, z: fur(x, y, z), lambda p: (p[0], p[1], .25 if p[2] > .66 else 0), rib=.0130, k=.002)
    pouch(coat_, s * .1130, .4000, .0300, .0350, hide)
ring(.3400, .0530, .0180, fur, long=1.2, rib=0, amp=0)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.04, y - .004) - .0540, (z - .7150 + .16 * (y + .05)) / 1.6) - .0100, CREAM, (-.08, .08, -.08, .08, .67, .76), .002)
hands(lumpy(NAVY, NDARK, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3720, .0400, .0080, lumpy(NAVY, NDARK, .35, 60), long=1.2, rib=13)
trousers(lumpy(0x4C4A56, 0x2F2E3A, .45, 42), rs=(.0580, .0575, .0565, .0600, .0630), w=1.08)
boots(lumpy(0x5E4632, 0x3C2A1C, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x33231A, lace=0x2A201A)
build()
