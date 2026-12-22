# Bram Holt, who drives the snowplough (data/town_folk.gd): tired eyes and a heavy moustache, an amber work jacket with
# reflective bands, a navy beanie, a flask at his belt.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0x9F6E4D, 0xA84A34, 0x241A15
AMBER, ADARK, COAL, CDARK, SILVER, NAVY, NDARK = 0xDE912A, 0xA25F12, 0x45434A, 0x28272D, 0xE6E8E2, 0x35456A, 0x1F2A45
def tired(c, x, y, z):   # shadows under the eyes
    u = np.abs(x); return mix(c, 0x5A3428, .42 * (y < 0) * np.exp(-(((u - .0365) / .0150) ** 2 + ((z - .8180) / .0050) ** 2)) + .35 * (y < 0) * bump(np.hypot(u - .0365, z - .842), .0290, .0014) * (z < .826))
H = Head(SKIN, WARM, 0x1C130F, jaw=(.1000, .0900, .0800), nose=(.0195, .0195, .0150), mouth=(.7745, .0210, 8), bw=.0080, brows=((.0180, .8790), (.0370, .8790), (.0570, .8690)), tint=tired)
G = Hair(HAIR, 0x120C09, 0x4E3A2E, seed=61); combed(H, G, thick=.0105)
for s in (1, -1):
    strip([(s * .0020, -.1090, .8000), (s * .0190, -.1090, .7950), (s * .0360, -.1000, .7860), (s * .0460, -.0910, .7740)], [.0105, .0150, .0125, .0055], .70, lambda x, y, z: mix(paint(len(x), HAIR), 0x4E3A2E, .5 * ss(noise(x, y, z, 80), -.1, .9)), fwd, groove=.22, n=3, k=.003)
    G.lock([H.on(s * 70, 20, .000), H.on(s * 73, 6, .003), H.on(s * 74, -8, .001)], [.0110, .0120, .0055], .5)
beanie(lumpy(NAVY, NDARK, .40, 60), lumpy(NAVY, NDARK, .55, 60), top=.0940, h=.0240)
box((.0, -.1185, .9100), (.0190, .0050, .0125), 0, lambda u, v, w: mix(paint(len(u), AMBER), CDARK, 1.0 * ((np.abs(w + .55 * np.abs(u) - .001) < .0022))), r=.003, tilt=0)   # the plough depot's badge

BODY = [(.350, .1540, .1260, 0), (.430, .1530, .1240, -.001), (.500, .1470, .1180, -.001), (.580, .1410, .1110, 0), (.635, .1310, .1010, .001), (.685, .1030, .0800, .004), (.720, .0660, .0610, .006), (.750, .0440, .0460, .008)]
cloth = lumpy(AMBER, ADARK, .40, 45)
def bands(x, y, z):   # coal yoke and cuffs, silver bands round the chest and arms
    u = np.abs(x); c = cloth(x, y, z); body = u < .125
    c = mix(c, COAL, 1.0 * np.where(body, z > .652, u > .300))
    for hw, col in ((.0150, 0xF4DE5A), (.0095, SILVER)): c = mix(c, col, 1.0 * np.where(z < .5975, (np.abs(z - .5400) < hw) | (np.abs(z - .4200) < hw), (np.abs(u - .2350) < hw) & ~body))
    return c
C = coat(BODY, bands, rs=(.0690, .0650, .0620, .0610, .0640, .0620), hem=.3550)
zy = lambda z: front(C, 0, z) - .0015
strip([(0, zy(z), z) for z in (.372, .420, .480, .540, .600, .655)], [.0072] * 6, .55, lambda x, y, z: mix(paint(len(x), 0xB9BBC0), CDARK, .8 * (np.abs(np.sin(z * 560)) < .45)), fwd, rib=.0056, k=.001); blob((0, zy(.640) - .006, .6320), (.0050, .0036, .0120), 0xB9BBC0, .001)
for s in (1, -1):
    strip([(s * .0100, front(C, s * .01, .664) - .002, .6640), (s * .0440, front(C, s * .044, .684) - .004, .6840), (s * .0760, -.0560, .7120), (s * .0790, .0000, .7400), (s * .0580, .0520, .7600), (0, .0740, .7660)], [.0170, .0250, .0265, .0265, .0260, .0260], .55, lumpy(COAL, CDARK, .4, 170), lambda p: (p[0], p[1], .3), rib=.0110, k=.002)
    pouch(C, s * .0880, .4700, .0350, .0270, cloth)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0100 - .0024 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 34))), np.abs(z - .3620) - .0160, .010), lumpy(COAL, CDARK, .3, 60), (-.19, .19, -.16, .16, .33, .39), .002)
ring(.3440, .0535, .0125, lumpy(COAL, CDARK, .3, 60), long=1.6, rib=17)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0520, (z - .7200 + .16 * (y + .05)) / 1.6) - .0100 - .0014 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), lumpy(NAVY, NDARK, .3, 60), (-.08, .08, -.08, .08, .67, .77), .003)
hands(lumpy(COAL, CDARK, .5, 60)); ring(.3730, .0410, .0080, lumpy(AMBER, ADARK, .3, 60), long=1.3, rib=0)
fx, fy = -.1060, front(C, -.106, .37) - .0190   # his flask, in a loop under the hem
rod((fx, fy, .3080), (fx, fy, .3700), .0170, lambda x, y, z: mix(paint(len(x), 0x3E6E66), SILVER, 1.0 * (np.abs(z - .3450) < .0030)), k=.001); rod((fx, fy, .3860), (fx, fy, .3980), .0135, 0xC6C8CC, k=.001)
P(lambda x, y, z: smax(np.abs(np.hypot(x - fx, y - fy) - .0190) - .0024, np.abs(z - .3620) - .0075, .002), CDARK, (fx - .03, fx + .03, fy - .03, fy + .03, .34, .38), .001)
navy = lumpy(0x3E3E4C, 0x262632, .45, 42)
trousers(lambda x, y, z: mix(navy(x, y, z), SILVER, 1.0 * (np.abs(z - .2150) < .0095)), rs=(.0585, .0580, .0565, .0585, .0610), w=1.03)
boots(lumpy(0x3A3230, 0x221D1C, .45, 40), lumpy(0x6A625A, 0x48423C, .4, 60), 0x1C1716, lace=AMBER)
build()
