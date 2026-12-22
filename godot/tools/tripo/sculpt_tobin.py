# Tobin, Mags's husband, the retired schoolteacher (data/story_data.gd): long and kind-faced, a trim white beard, half-round
# glasses, a brown trilby, a navy coat over a knitted vest, a mustard scarf, a pen in his pocket.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xF1C7A5, 0xDE7260
NAVY, NDARK, FELT, FDARK, MUST, MDARK, WINE, WDARK, CREAM, SHADE = 0x3E5374, 0x24344E, 0x6B5242, 0x43312A, 0xD9A441, 0xA5762A, 0x8E3B35, 0x5C221E, 0xF0E5D0, 0xCFBE9E
def lines(c, x, y, z):
    u = np.abs(x); return mix(c, WARM, .40 * (y < 0) * bump(np.hypot(u - .066, z - .846), .0230, .0014) * (u > .080))
H = Head(SKIN, WARM, 0xC4C1BC, jaw=(.0960, .0890, .0810), nose=(.0160, .0215, .0145), mouth=(.7800, .0225, 13), bw=.0072, brows=((.0185, .8820), (.0370, .8875), (.0565, .8790)), tint=lines)
G = Hair(0xE2DFDA, 0xAFACA8, 0xF8F6F3, seed=68); combed(H, G, thick=.0115); beard(H, G, chin=(.0500, .0420, .0300), cz=.7530, full=-.0025, tache=1.05, n=16, gap=.92)
for s in (1, -1): G.lock([H.on(s * 68, 24, .001), H.on(s * 73, 8, .005), H.on(s * 75, -8, .004), H.on(s * 72, -20, .000)], [.0115, .0135, .0120, .0065], .55)
glasses(H, 0x5A3A2A, r=.0345)
felt = lumpy(FELT, FDARK, .40, 50); T = lambda x, y, z: (x, y - .004, z - .9060 + .13 * y)
def brim(x, y, z):
    x, y, z = T(x, y, z); r = np.hypot(x, y / 1.05); return smax(np.abs(z - .45 * np.maximum(np.abs(x) - .108, 0) + .30 * np.maximum(-y - .11, 0) - .35 * np.maximum(y - .10, 0)) - .0062, r - .1500, .008)
P(brim, felt, (-.18, .18, -.19, .19, .84, .97), .002)
def crown(x, y, z):
    x, y, z = T(x, y, z); w = 1 - .15 * ss(z, .02, .10); p = .0090 * bump(np.abs(x), .060, .022) * bump(y, -.070, .035) * ss(z, .04, .08)
    return smax(smax((np.hypot(x / (.1150 * w), y / (.1120 * w)) - 1) * .112 + p, z - .0900 + .0230 * bump(x, 0, .026) - .06 * y, .020), -z, .004)
P(crown, felt, (-.14, .14, -.14, .14, .88, 1.03), .008)
P(lambda x, y, z: smax(crown(x, y, z) - .0050, np.abs(T(x, y, z)[2] - .0190) - .0120, .004), lumpy(NDARK, 0x162236, .3, 60), (-.14, .14, -.14, .14, .87, .96), .001)

BODY = [(.270, .1540, .1280, .004), (.330, .1460, .1200, .003), (.430, .1330, .1070, 0), (.500, .1270, .1010, 0), (.580, .1260, .0990, 0), (.635, .1190, .0930, .001), (.685, .0970, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(NAVY, NDARK, .40, 50); vest = lumpy(WINE, WDARK, .40, 50)
argyle = lambda x, y, z: mix(vest(x, y, z), CREAM, .9 * (np.abs(((x / .0300 + z / .0440) % 1) - .5) < .035) + .9 * (np.abs(((x / .0300 - z / .0440) % 1) - .5) < .035))
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0060 - .35 * stitches(x, y, z), .400 - z, .010), argyle, (-.14, .14, -.15, .05, .38, .74), .002)
gap_ = lambda z: np.interp(z, [.27, .42, .56, .70], [.0560, .0480, .0430, .0560])
def coat_(x, y, z):   # open over the vest
    u = np.abs(x); f = .0030 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10) + .0035 * ss(z, .44, .29) * np.sin(np.arctan2(x, -y) * 9)
    e = smin(loft(x, y, z, BODY) - .0065 - f, arm(x, y, z, [.06, .12, .18, .235, .29, .335], [.0650, .0610, .0580, .0570, .0600, .0585], .338), .045)
    return smax(smax(smax(e, .275 - z, .010), z - .738, .010), np.where(y < 0, gap_(z) - u, -.05), .008)
P(coat_, wool, (-.35, .35, -.19, .19, .25, .76), .002)
for s in (1, -1):
    strip([(s * (gap_(z) + .003), front(coat_, s * (gap_(z) + .014), z) + .001, z) for z in (.300, .380, .460, .530)] + [(s * .0600, front(coat_, s * .064, .600) - .001, .6000), (s * .0720, -.0680, .6780), (s * .0740, -.0100, .7280), (s * .0480, .0500, .7520), (0, .0680, .7560)], [.0070, .0070, .0070, .0110, .0230, .0230, .0220, .0210, .0210], .42, lumpy(NDARK, 0x162236, .3, 60), lambda p: (p[0], p[1], .25 if p[2] > .66 else 0), k=.002)
    pouch(coat_, s * .0980, .3950, .0310, .0320, wool)
buttons(lambda x, y, z: loft(x, y, z, BODY) + .0040, (.5700, .5250, .4800, .4350), CREAM, r=.0068)
yy = front(coat_, .092, .43) - .0110
for dx, col in ((-.008, 0xC8402E), (.006, 0x2F6E70)): rod((.0960 + dx, yy, .4200), (.0980 + dx * 1.3, yy, .4580), .0044, col, k=.001); blob((.0980 + dx * 1.3, yy, .4590), (.0040, .0040, .0050), CREAM, .001)   # pens
ring(.3420, .0500, .0125, lumpy(NDARK, 0x162236, .3, 60), long=1.7, rib=0)
yarn = lumpy(MUST, MDARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(coat_, .0600, lambda x, y, z: mix(yarn(x, y, z), WINE, 1.0 * (np.abs(np.abs(z - .5400) - .0090) < .0036)), z1=.5100, w=.0235, sway=.006)
hands(lumpy(WINE, WDARK, .35, 60), bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, lumpy(WINE, WDARK, .35, 60), long=1.3, rib=13)
trousers(lumpy(0x5A4E4A, 0x38302D, .45, 42), rs=(.0540, .0530, .0520, .0550, .0580), w=.94)
boots(lumpy(0x4E382B, 0x2D1E16, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x261A13, lace=0x1E1613)
build()
