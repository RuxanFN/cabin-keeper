# Barty, the tinker (data/guests_data.gd): a stout little man in brass spectacles, a flat cap and a grey beard, a rust scarf
# and a leather apron with his tools in its pocket.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xE8B896, 0xD6604A
BROWN, BDARK, CAP, CDARK, RUST, RDARK, LEATHER, LDARK, BRASS, STEEL, CREAM = 0x7E624C, 0x523B2B, 0x5A4C46, 0x362C29, 0xC2553F, 0x7E2F20, 0xA4713F, 0x6E4522, 0xD6A548, 0xA9B0B5, 0xEFE3CA
def lines(c, x, y, z):
    return mix(c, 0x4A3E38, .35 * (y < 0) * bump(np.hypot((x + .066) / .013, (z - .822 - .3 * (x + .066)) / .0045), 0, .8))   # a smudge of grease
H = Head(SKIN, WARM, 0x8E8A86, jaw=(.1030, .0920, .0800), nose=(.0215, .0225, .0165), mouth=(.7800, .0205, 10), bw=.0090, brows=((.0180, .8820), (.0370, .8870), (.0580, .8790)), tint=lines)
G = Hair(0xB6B3AE, 0x7F7C78, 0xDEDBD6, seed=65); combed(H, G, thick=.0115); beard(H, G, chin=(.0620, .0470, .0380), cz=.7480, full=.0010, tache=1.25, n=14, gap=1.15)
for s in (1, -1): G.lock([H.on(s * 68, 24, .002), H.on(s * 76, 8, .009), H.on(s * 82, -8, .011), H.on(s * 78, -22, .003)], [.0130, .0170, .0160, .0070], .65)
glasses(H, BRASS, r=.0345)
# the flat cap: a soft crown pulled forward onto a short peak
tweed = lambda x, y, z: mix(lumpy(CAP, CDARK, .40, 60)(x, y, z), 0x8A786C, .55 * ((np.abs((x / .021) % 1 - .5) < .05) | (np.abs((y / .021) % 1 - .5) < .05)))
P(lambda x, y, z: smax(ell(x, y + .010 + .35 * (z - .93), z, (0, .004, .9180), (.1200, .1240, .0560 )) , .9050 - .14 * y - z, .010) + .0020 * bump(np.abs(x) - .30 * (y + .16), 0, .0024) * (z > .93), tweed, (-.14, .14, -.17, .14, .87, .99), .003)
P(lambda x, y, z: smax(smax(np.abs(z - .9060 - .40 * (y + .100) + 3.0 * x * x) - .0060, np.hypot(x / .0760, (y + .075) / .0790) * .075 - .075, .004), y + .070, .004), tweed, (-.09, .09, -.17, -.05, .84, .94), .002)
blob((0, -.0070, .9750), (.0095, .0095, .0060), CDARK, .001)

BODY = [(.380, .1580, .1330, 0), (.430, .1590, .1360, -.003), (.500, .1540, .1310, -.006), (.580, .1450, .1190, -.004), (.635, .1310, .1020, 0), (.685, .0990, .0770, .004), (.720, .0600, .0560, .006), (.750, .0410, .0430, .008)]
J = coat(BODY, lumpy(BROWN, BDARK, .45, 45), rs=(.0670, .0640, .0610, .0590, .0620, .0600), hem=.3700, folds=.0025)
ring(.3420, .0520, .0135, lumpy(BDARK, 0x33241A, .3, 60), long=1.7, rib=0)
hide = lumpy(LEATHER, LDARK, .45, 40); A = apron(BODY, hide, lumpy(LDARK, 0x4A2C14, .35, 50), hem=.2500, half=.1130, bib=.0680, top=.6250)
stitch = lambda u, v, w: mix(hide(u, v, w), CREAM, .8 * ((np.abs(np.abs(u) - .0500) < .0012) | (np.abs(w + .0230) < .0012)))
yp = front(A, 0, .4000); box((0, yp - .0060, .4000), (.0560, .0090, .0290), 0, stitch, r=.006, puff=.003)   # the tool pocket
box((0, yp - .0155, .4000), (.0009, .0030, .0260), 0, LDARK, r=.0008)
def tool(x, h, lean, r, c): a = np.array([x, yp - .0060, .4180]); b = a + (lean, -.004, h); rod(a, b, r, c, k=.001); return b
b = tool(-.0350, .0440, -.004, .0046, STEEL)   # a spanner
P(lambda x, y, z: smax(np.hypot(x - b[0], z - b[2] - .0060) - .0120, np.abs(y - b[1]) - .0032, .002) + 9 * np.maximum(.0052 - np.hypot(np.minimum(np.abs(x - b[0] + .001), 9), np.minimum(z - b[2] - .0110, 0)), 0), STEEL, (b[0] - .02, b[0] + .02, b[1] - .01, b[1] + .01, b[2] - .01, b[2] + .025), .001)
c = tool(-.0030, .0260, .003, .0026, STEEL); rod(c - (0, 0, .004), c + (.0025, -.002, .0300), .0068, 0xC8402E, .0060, k=.001)   # a screwdriver
d = tool(.0310, .0420, .005, .0042, 0xC99A62); box(d + (0, 0, .0040), (.0190, .0068, .0074), 0, STEEL, r=.003)   # a little hammer
yb = front(A, 0, .5550); P(lambda x, y, z: smax(np.abs(np.hypot(x - .024, z - .5550) - .0095 - .0016 * ss(np.sin(np.arctan2(z - .5550, x - .024) * 8), -.3, .3)) - .0045, np.abs(y - yb) - .0045, .001), BRASS, (.005, .045, yb - .01, yb + .01, .535, .575), .001)   # a cog pinned to his bib
yarn = lumpy(RUST, RDARK, .35, 60); scarf(yarn, fold=.0245)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, yarn, long=1.3, rib=13)
trousers(lumpy(0x5A4A3C, 0x362B22, .45, 42), rs=(.0590, .0580, .0570, .0590, .0610), w=1.04)
boots(lumpy(0x66452E, 0x40291A, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x33231A, lace=0x2A201A)
build()
