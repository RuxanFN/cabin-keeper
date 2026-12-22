# Mags, the retired baker (data/guests_data.gd): small, round and beaming, grey hair in a bun under a sage kerchief, a brick-red
# dress, a cream apron with a rolling pin in its pocket, flour on her cheek.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xE4B28C, 0xDA604E
BRICK, BDARK, CREAM, SHADE, SAGE, SDARK, WOOD, WDARK = 0xB25A47, 0x76301F, 0xF4E9D6, 0xD6C6A8, 0x7C9868, 0x506A40, 0xD2A068, 0x9A6A3A
def flour(c, x, y, z):
    u = np.abs(x); c = mix(c, WARM, .36 * (y < 0) * (bump(np.hypot(u - .058, z - .834), .0280, .0015) * (u > .072) * (z < .848)))
    return mix(c, 0xFFFBF2, .75 * (y < 0) * ss(noise(x, y, z, 150), -.5, .2) * (1 - ss(np.hypot((x - .070) / .015, (z - .806) / .007), .5, 1)))
H = Head(SKIN, WARM, 0xA5A29E, jaw=(.1000, .0910, .0800), nose=(.0155, .0170, .0135), mouth=(.7770, .0275, 15), bw=.0056, brows=((.0190, .8790), (.0370, .8850), (.0555, .8780)), lip=0x8A302C, tint=flour)
G = Hair(0xD2CFCA, 0x9E9B97, 0xF0EEEA, seed=67); on = H.on; KN = np.array([0, .97, .22]); KNOT = HC + KN * .1080
updo(H, G, KNOT); bun(G, KNOT, KN, 1.15, tie=lumpy(SAGE, SDARK, .3, 60))
for s in (1, -1): G.lock([on(s * 2, 46, -.004), on(s * 20, 38, .003), on(s * 42, 25, .007), on(s * 62, 12, .006), on(s * 76, 3, .001)], [.0110, .0180, .0205, .0175, .0085], .54, groove=.16, n=3)
ker = dots(lumpy(SAGE, SDARK, .35, 50), CREAM, .0270, .15)
strip([on(100, 4, .010), on(94, 28, .011), on(88, 56, .012), on(0, 66, .013), on(-88, 56, .012), on(-94, 28, .011), on(-100, 4, .010)], [.0120, .0165, .0185, .0195, .0185, .0165, .0120], .34, ker, away, k=.002)
k0 = np.array(on(8, 66, .018)); bow(tuple(k0), .0250, .0240, ker, -1, .018)

BODY = [(.175, .1760, .1500, .004), (.300, .1660, .1410, .003), (.400, .1540, .1290, 0), (.450, .1500, .1270, -.002), (.500, .1460, .1230, -.004), (.580, .1390, .1130, -.004), (.635, .1250, .0990, 0), (.685, .0990, .0790, .004), (.720, .0650, .0610, .006), (.750, .0440, .0460, .008)]
base = lumpy(BRICK, BDARK, .40, 50); cloth = dots(base, 0xE9C9A6, .0300, .085)
def dress(x, y, z):
    f = .0055 * ss(z, .44, .22) * np.sin(np.arctan2(x, -y) * 12) + .0030 * bump(z - .55 * (np.abs(x) - .09), .560, .011) * ss(np.abs(x), .05, .10)
    return smax(smax(smin(loft(x, y, z, BODY) - f, arm(x, y, z, [.06, .12, .18, .235, .29, .335], [.0670, .0650, .0640, .0620, .0630, .0560], .338), .045), .180 - z, .010), z - .738, .010)
P(dress, lambda x, y, z: np.where((np.abs(x) > .125)[:, None], base(x, y, z), cloth(x, y, z)), (-.35, .35, -.20, .20, .16, .76), .002)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0055 * ss(z, .44, .22) * np.sin(np.arctan2(x, -y) * 12) - .0060, np.abs(z - .1960) - .0070, .004), CREAM, (-.20, .20, -.18, .18, .18, .22), .001)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0560, (z - .7190 + .18 * (y + .05)) / 1.1) - .0120 - .0020 * np.sin(np.arctan2(x, -y) * 22), CREAM, (-.09, .09, -.09, .08, .67, .77), .002)   # a frilled collar
ring(.3420, .0490, .0110, CREAM, long=1.7, rib=0)
D = [(z, a + .004, b + .006, c) for z, a, b, c in BODY]; linen = lumpy(CREAM, SHADE, .40, 45)
A = apron(D, linen, lumpy(SAGE, SDARK, .3, 50), hem=.2350, half=.1150, bib=.0700, top=.6200, back=True)
yp = front(A, -.030, .3950); box((-.0280, yp - .0050, .3950), (.0480, .0080, .0320), .06, linen, r=.007, puff=.003)
p = np.array([-.0560, yp - .0040, .3950]); q = p + np.array([.0360, -.0060, .0600]); rod(p, q, .0125, WOOD, k=.001); u = (q - p) / np.linalg.norm(q - p); rod(q, q + u * .0190, .0058, WDARK, .0068, k=.001)   # the rolling pin
mit = lumpy(SAGE, SDARK, .40, 60); hands(mit, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, mit, long=1.3, rib=13)
tights(lumpy(0x5A4A56, 0x3C303A, .35, 50)); socks(lumpy(CREAM, SHADE, .4, 60)); boots(lumpy(0x74482F, 0x4A2B1A, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x3E2618, lace=CREAM)
build()
