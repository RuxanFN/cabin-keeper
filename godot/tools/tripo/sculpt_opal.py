# Opal, the retired knitter (data/guests_data.gd): small and round, white hair in a high bun with her needles through it, round
# glasses, a cream shawl over a violet cardigan, pale green mittens.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xF3CDB0, 0xE27A6C
VIO, VDARK, CREAM, SHADE, MINT, MIDARK, GOLD, ROSE = 0x7A5A8C, 0x4E3560, 0xF0E5D0, 0xCFBE9E, 0x9FCFA0, 0x6E9E72, 0xCB9A44, 0xC96A74
def lines(c, x, y, z):
    u = np.abs(x); return mix(c, WARM, .38 * (y < 0) * (bump(np.hypot(u - .058, z - .834), .0280, .0015) * (u > .072) * (z < .848) + bump(np.hypot(u - .012, z - .800), .0250, .0014) * (u > .030) * (z < .802)))
H = Head(SKIN, WARM, 0xB9B6B2, jaw=(.0990, .0900, .0800), nose=(.0140, .0160, .0125), mouth=(.7770, .0235, 16), bw=.0050, brows=((.0190, .8815), (.0370, .8870), (.0550, .8800)), lip=0x92383A, tint=lines)
G = Hair(0xE4E2DE, 0xB2AFAC, 0xFAF9F6, seed=63); on = H.on; KN = np.array([0, .42, .91]); KNOT = HC + KN * .1080
updo(H, G, KNOT); bun(G, KNOT, KN, 1.20, tie=lumpy(MINT, MIDARK, .3, 60))
for s in (1, -1): G.lock([on(s * 2, 50, -.004), on(s * 20, 39, .004), on(s * 42, 26, .008), on(s * 62, 13, .007), on(s * 76, 4, .001)], [.0110, .0190, .0210, .0175, .0085], .56, groove=.16, n=3)
c = KNOT + KN * .034
for s, col in ((1, ROSE), (-1, GOLD)):   # her needles
    a, b = c + np.array([-s * .0560, .004 * s, -.0180]), c + np.array([s * .0620, .004 * s, .0330]); rod(a, b, .0030, 0xD9B47A, k=.001); blob(b, (.0072,) * 3, col, .001)
glasses(H, 0xA8743C, r=.0345)

BODY = [(.380, .1560, .1300, -.002), (.430, .1560, .1320, -.004), (.500, .1470, .1220, -.004), (.580, .1390, .1120, -.003), (.635, .1260, .0990, 0), (.685, .0990, .0790, .004), (.720, .0650, .0610, .006), (.750, .0440, .0460, .008)]
wool = lumpy(VIO, VDARK, .40, 50)
SK = [(.160, .1640, .1400, .004), (.300, .1600, .1360, .002), (.400, .1520, .1270, 0), (.440, .1420, .1180, 0)]
P(lambda x, y, z: smax(smax(loft(x, y, z, SK) - ss(z, .42, .20) * .0055 * np.sin(np.arctan2(x, -y) * 12), .172 - z, .008), z - .430, .008) - .0026 * bump(z, .1840, .006), lambda x, y, z: mix(lumpy(0x5C4A60, 0x3C2E42, .40, 45)(x, y, z), ROSE, .9 * (np.abs(z - .2060) < .0030)), (-.19, .19, -.17, .17, .15, .45), .002)
J = jumper(BODY, wool, lumpy(VDARK, 0x342040, .3, 60), neck=.0400, rs=(.0650, .0620, .0590, .0570, .0600, .0580))
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0095, np.abs(x) - .0075, .003) + 9 * np.maximum(y + .02, 0) + 9 * np.maximum(z - .66, 0), lumpy(VDARK, 0x342040, .3, 60), (-.02, .02, -.17, -.02, .39, .68), .001)
buttons(lambda x, y, z: J(x, y, z) - .0045, (.5450, .4950, .4450), CREAM, r=.0085)
# the shawl: round the shoulders, crossed low on her chest, a pin
lace = lumpy(CREAM, SHADE, .50, 60)
def shawl(x, y, z):
    u = np.abs(x); low = np.where(y < 0, .5650 + .50 * u, .5100 + .85 * u)
    e = smin(loft(x, y, z, BODY), arm(x, y, z, [.06, .12, .18], [.0650, .0620, .0590], .30, folds=0), .05) - .0170 - .45 * stitches(x, y, z)
    return smax(smax(e, low - z + .0030 * np.sin(np.arctan2(x, -y) * 34), .010), u - .1560 - .10 * (z - .66), .012)
P(shawl, lace, (-.20, .20, -.17, .17, .48, .78), .002)
strip([(.0840, -.0420, .7120), (.0560, front(shawl, .056, .665) + .004, .6650), (.0130, front(shawl, .010, .622) - .002, .6200), (-.0150, front(J, -.015, .560) - .010, .5650), (-.0260, front(J, -.026, .515) - .006, .5150)], [.0170, .0190, .0180, .0170, .0190], .42, lace, fwd, rib=.0110, k=.002)
strip([(-.0840, -.0420, .7120), (-.0560, front(shawl, -.056, .665) + .004, .6650), (-.0130, front(shawl, -.010, .622) - .005, .6200), (.0170, front(J, .017, .565) - .012, .5700), (.0300, front(J, .030, .525) - .007, .5250)], [.0170, .0190, .0180, .0170, .0190], .42, lace, fwd, rib=.0110, k=.002)
blob((0, front(shawl, 0, .620) - .0170, .6200), (.0125, .0055, .0095), ROSE, .001)
mit = lumpy(MINT, MIDARK, .40, 60); hands(mit, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, mit, long=1.3, rib=13)
tights(lumpy(0x5A5560, 0x3E3A44, .35, 50)); socks(mit); boots(lumpy(0x7A4E36, 0x4F301F, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x43291A, lace=CREAM)
build()
