# Hollis, the ice fisherman (data/guests_data.gd): broad, a round white beard under a wine beanie, green fishing waders over
# a cream cabled jumper, a mustard scarf.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xE8B896, 0xD8604C
GREEN, GDARK, WINE, WDARK, CREAM, SHADE, MUST, MDARK, BRASS = 0x4F7059, 0x2F4838, 0x8E3B35, 0x5C221E, 0xEFE3CA, 0xCDBB98, 0xD9A441, 0xA5762A, 0xD6A548
def lines(c, x, y, z):
    u = np.abs(x); c = mix(c, WARM, .40 * np.exp(-((x / .020) ** 2 + ((z - .818) / .014) ** 2)) * (y < -.09))
    return mix(c, 0xB8704E, .42 * (y < 0) * bump(np.hypot(u - .066, z - .846), .0230, .0014) * (u > .080))
H = Head(SKIN, WARM, 0xBDBAB4, jaw=(.1030, .0920, .0800), nose=(.0210, .0215, .0165), mouth=(.7800, .0200, 6), bw=.0095, brows=((.0180, .8765), (.0370, .8810), (.0580, .8735)), tint=lines)
G = Hair(0xDCD9D3, 0xA9A6A1, 0xF6F4F0, seed=61); combed(H, G, thick=.0105)
beard(H, G, chin=(.0700, .0500, .0480), cz=.7400, full=.0060, tache=1.35, n=13, gap=.84)
for s in (1, -1): G.lock([H.on(s * 70, 22, .000), H.on(s * 73, 6, .004), H.on(s * 74, -10, .004), H.on(s * 71, -22, .000)], [.0120, .0140, .0130, .0085], .6)
beanie(lumpy(WINE, WDARK, .40, 60), lumpy(WINE, WDARK, .60, 60), top=.0880, h=.0250); pompom((0, .0080, .9950), .0260, lumpy(CREAM, SHADE, .5, 150))

BODY = [(.380, .1600, .1340, 0), (.430, .1610, .1370, -.003), (.500, .1570, .1330, -.006), (.580, .1480, .1210, -.005), (.635, .1330, .1040, 0), (.685, .0980, .0750, .004), (.720, .0580, .0540, .006), (.750, .0400, .0420, .008)]
J = jumper(BODY, lumpy(CREAM, SHADE, .50, 55), lumpy(CREAM, SHADE, .55, 60), rs=(.0680, .0640, .0610, .0590, .0620, .0600), roll=.0145)
rubber = lumpy(GREEN, GDARK, .35, 40)
def bib(x, y, z):   # the waders: up to the chest in front, lower behind, on two braces
    l = loft(x, y, z, BODY) - .0120 - .0030 * bump(z + .06 * np.sin(x * 15), .455, .012)
    e = smax(smax(l, .330 - z, .010), z - np.where(y < 0, .6080, .5450), .006); w = np.interp(z, [.4600, .5150, .6100], [.20, .0900, .0700])
    e = smax(e, np.abs(x) - w, .010); return e - .0020 * bump(np.minimum(np.abs(np.abs(x) - w + .009), np.abs(z - .5980)), 0, .0018) * (y < 0) * (z > .50)
P(bib, rubber, (-.21, .21, -.19, .19, .31, .63), .002)
for s in (1, -1):
    strip([(s * .0560, front(bib, s * .056, .590) - .002, .5880), (s * .0660, front(J, s * .066, .650) - .004, .6500), (s * .0740, -.0380, .7230), (s * .0700, .0200, .7360), (s * .0560, .0800, .6850), (s * .0420, behind(J, s * .042, .600) + .004, .6000), (s * .0360, behind(bib, s * .036, .530) + .002, .5300)], [.0120] * 7, .36, lumpy(LEATHER := 0x7A4E31, 0x4E2F1C, .35, 60), lambda p: (p[0] * .3, p[1], .4 * (p[2] > .7)), k=.001)
    box((s * .0560, front(bib, s * .056, .583) - .0060, .5830), (.0110, .0035, .0100), 0, BRASS, r=.003)
K = pouch(bib, 0, .5350, .0420, .0300, rubber)
yy = front(bib, .02, .56) - .010; rod((.0180, yy, .5500), (.0240, yy, .5960), .0052, 0xC8402E, .0042, k=.001); rod((.0240, yy, .5960), (.0250, yy, .6060), .0040, CREAM, .0016, k=.001)   # a float in the pocket
yarn = lumpy(MUST, MDARK, .35, 60); scarf(yarn, fold=.0250)
hands(lumpy(WINE, WDARK, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3720, .0400, .0085, lumpy(WINE, WDARK, .35, 60), long=1.3, rib=13)
trousers(rubber, rs=(.0600, .0590, .0580, .0600, .0620), w=1.05)
boots(lumpy(0x3E4A42, 0x232C27, .35, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x20241F)
build()
