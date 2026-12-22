# Rosie Albrecht, the baker (data/town_folk.gd): round and rosy, a spotted bandana round auburn hair, a floury apron, oven mitts.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, OAT, OATD, CREAM, SHADE, ROSE, ROSED = 0xF1C6A6, 0xE0665A, 0xD6B98C, 0xAE8C5E, 0xF6EBD6, 0xDCCBAE, 0xB6483C, 0x86302A
def flour(c, x, y, z): return mix(c, 0xFFF8EC, .80 * (np.exp(-(((x + .066 + .4 * (z - .815)) / .013) ** 2 + ((z - .815) / .0065) ** 2)) + .6 * np.exp(-(((x + .058) / .008) ** 2 + ((z - .800) / .004) ** 2))) * (y < 0))
def freckles(c, x, y, z):
    for fx, fz in ((.050, .826), (.061, .822), (.072, .827), (.057, .815), (.068, .812), (.080, .819)): c = mix(c, 0xB86E48, .55 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0012, .0024)) * (y < 0))
    return flour(c, x, y, z)
H = Head(SKIN, WARM, 0x7C3F22, jaw=(.1000, .0900, .0790), nose=(.0135, .0150, .0118), mouth=(.7770, .0260, 14), bw=.0056, brows=((.0195, .8745), (.0370, .8790), (.0545, .8715)), lip=0x8A2C26, tint=freckles)
G = Hair(0xA9532D, 0x733318, 0xD08350, seed=7); on = H.on
KN = np.array([0, .62, .785]); KNOT = HC + KN * .1080
updo(H, G, KNOT); bun(G, KNOT, KN, 1.08)
for s in (1, -1):   # soft waves off a middle parting
    G.lock([on(s * 2, 50), on(s * 20, 41, .008), on(s * 42, 26, .010), on(s * 62, 12, .007), on(s * 76, 5, .001)], [.0120, .0215, .0225, .0185, .0090], .60, groove=.16, n=3)
for a_ in (-60, -34, -10, 14, 38, 62): G.lock([on(a_, 68, .000), on(a_ * 1.3, 78, .004), KNOT + (a_ * .00015, -.012, .004)], [.0130, .0170, .0130])   # back from the band to the bun
spots = dots(lumpy(ROSE, ROSED, .3, 50), CREAM, .0190, .20)
strip([on(180, -32, .006), on(140, -24, .008), on(112, 0, .009), on(92, 28, .010), on(62, 50, .009), on(24, 63, .008), on(0, 66, .007), on(-24, 63, .008), on(-62, 50, .009), on(-92, 28, .010), on(-112, 0, .009), on(-140, -24, .008), on(-180, -32, .006)], [.0165, .0165, .0165, .0190, .0215, .0225, .0225, .0225, .0215, .0190, .0165, .0165, .0165], .34, spots, away, groove=.10, n=2, k=.001)
T = on(-9, 64, .015)   # tied on top, its two ends standing up
blob(T, (.0150, .0130, .0125), lumpy(ROSE, ROSED, .3, 50), .002)
for a_, l in ((-1, .042), (.55, .046)): strip([T, T + (a_ * l * .55, -.004, l * .42), T + (a_ * l * 1.0, -.008, l * .62)], [.0080, .0155, .0060], .45, spots, fwd, groove=.12, n=2, k=.001)

# ---- a thick jumper pushed up at the sleeves, a big linen apron, oven mitts
BODY = [(.380, .1500, .1240, 0), (.430, .1530, .1280, -.002), (.500, .1480, .1240, -.004), (.580, .1400, .1150, -.004), (.635, .1260, .1000, 0), (.685, .0990, .0790, .004), (.720, .0650, .0610, .006), (.750, .0440, .0460, .008)]
wool = lumpy(OAT, OATD, .40, 50)
jumper(BODY, wool, lumpy(OAT, OATD, .55, 60), roll=.0145)
cloth = lambda x, y, z: mix(lumpy(CREAM, SHADE, .35, 42)(x, y, z), 0xFFFFFF, .7 * ss(noise(x + .3, y, z, 38), .30, .55))   # with flour on it
A = apron(BODY, cloth, lumpy(ROSE, ROSED, .3, 50), hem=.2350, half=.1150, bib=.0700, top=.6300)
def heart(x, z, cx, cz, s): u, v = np.abs(x - cx) / s, (z - cz) / s; return np.hypot(u, v * 1.1 - .75 * np.sqrt(np.minimum(u, 1.2))) - .80
P(lambda x, y, z: smax(A(x, y, z) - .0020, smax(heart(x, z, 0, .5750, .0230) * .0230, y + .02, .002), .002), lumpy(ROSE, ROSED, .3, 60), (-.04, .04, -.18, -.05, .53, .62), .0005)
pouch(A, .0000, .3700, .0600, .0380, cloth)
yp = front(A, .03, .41) - .0010   # a rolling pin in the pocket
rod((.0130, yp - .002, .3700), (.0270, yp - .004, .4400), .0150, 0xCB9A62, k=.001); rod((.0275, yp - .004, .4430), (.0320, yp - .005, .4650), .0065, 0xA66F3A, .0085, k=.001)
quilt = lambda u, y, z: .0022 * np.sqrt(np.abs(np.sin((u + z) * 150) * np.sin((u - z) * 150))) - .0010
hands(lambda x, y, z: mix(lumpy(0x5E8E8A, 0x3F6A68, .35, 60)(x, y, z), 0x3A6260, .55 * (1 - ss(np.minimum(np.abs(np.sin((np.abs(x) + z) * 150)), np.abs(np.sin((np.abs(x) - z) * 150))), 0, .25))), bumps=quilt)
ring(.3700, .0415, .0085, lumpy(CREAM, SHADE, .3, 60), long=1.4, rib=0)
trousers(lumpy(0x5B4638, 0x3B2C22, .45, 42), rs=(.0545, .0550, .0550, .0590, .0620), w=1.06, bottom=.155)
boots(lumpy(0x7F4A2C, 0x57301A, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x4F2C18, lace=CREAM)
P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - FX + .006, (y - .016) / 1.04) - .0545, (z - .1500) / 1.5) - .0125 - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(y - .016, np.abs(x) - FX + .006) * 14))), wool, (-.17, .17, -.07, .10, .11, .19), .001)   # her socks, over the boot tops
build()
