# Linnea, the stargazer (data/guests_data.gd): dreamy, long brown hair and round glasses, a cream bobble hat, a dusk-blue
# coat with constellations stitched on it, a violet scarf, a moon pin.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xF5D5BC, 0xE8786A
BLUE, BDARK, CREAM, SHADE, VIO, VDARK, GOLD = 0x5A8299, 0x33525F, 0xEADBC0, 0xC4AF8A, 0x7A5A8C, 0x4E3560, 0xE2B040
H = Head(SKIN, WARM, 0x5E3C28, jaw=(.0930, .0870, .0760), nose=(.0115, .0135, .0108), mouth=(.7780, .0215, 15), bw=.0050, brows=((.0190, .8815), (.0370, .8865), (.0550, .8800)), lip=0x9A3A36)
G = Hair(0x6E4A30, 0x432A1A, 0xA27650, seed=66); on = H.on; combed(H, G, thick=.0120)
def mane(x, y, z):   # hair to her shoulders, one thick curtain behind the ears; higher than the coat, it turns with her head
    a = np.arctan2(x, y - .012); f = a * 13 + 1.2 * np.sin(z * 34 + 2 * a); u = np.abs(x)
    e = np.hypot(x / 1.05, (y - .012) / .97) - np.interp(z, [.690, .715, .760, .820, .880, .910], [.0980, .1130, .1170, .1150, .1100, .1000]) + .0042 * np.sin(f * .5) ** 6 - .0018 * np.sin(f * .31 + 1)
    return smax(smax(e, .7000 + .0070 * np.cos(f) + .0140 * bump(u, .115, .03) - z, .010), -.0060 + .30 * np.maximum(.84 - z, 0) * (u > .09) * -1 - y, .012)
P(mane, lambda x, y, z: mix(mix(paint(len(x), 0x6E4A30), 0x432A1A, .35 * np.sin((np.arctan2(x, y - .012) * 13 + 1.2 * np.sin(z * 34 + 2 * np.arctan2(x, y - .012))) * .5) ** 6), 0xA27650, .25 * ss(noise(x, y, z, 40), 0, 1)), (-.14, .14, -.05, .15, .68, .92), .003)
for a0, a1, a2, z2 in ((8, 28, 50, 19), (6, -14, -36, 21), (24, 46, 66, 12), (-10, -34, -60, 13)): G.lock([on(a0, 46, .000), on(a1, 34, .007), on(a2, z2, .003)], [.0130, .0175, .0060], .55)   # a fringe under the hat
for s in (1, -1): G.lock([on(s * 72, 26, .002), on(s * 80, 8, .010), on(s * 86, -10, .016), (s * .1110, -.0080, .7700), (s * .1010, -.0120, .7260)], [.0130, .0180, .0190, .0170, .0060], .60, groove=.14, n=3)
knitc = lumpy(CREAM, SHADE, .40, 60); beanie(knitc, lumpy(CREAM, SHADE, .60, 60), top=.0960, h=.0240); pompom((0, .0100, 1.0030), .0300, lumpy(VIO, VDARK, .5, 150))
glasses(H, 0x4A3A56, r=.0345)

BODY = [(.290, .1520, .1270, .003), (.330, .1470, .1210, .002), (.430, .1330, .1070, 0), (.500, .1250, .1000, 0), (.580, .1240, .0980, -.001), (.635, .1170, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
wool = lumpy(BLUE, BDARK, .40, 50)
STARS = [(-.0980, .4000), (-.0800, .3560), (-.0480, .3760), (-.0560, .4200), (.0480, .3500), (.0760, .3760), (.1040, .3600), (.0900, .4180), (.0560, .5400), (.0840, .5650), (.0720, .6100), (-.0880, .5000)]
LINKS = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (5, 7), (8, 9), (9, 10)]
def sky(x, y, z):   # stitched constellations, on the front and on the back
    c = wool(x, y, z); body = np.abs(x) < .135
    for i, j in LINKS:
        (ax, az), (bx, bz) = STARS[i], STARS[j]; t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1); L = math.hypot(bx - ax, bz - az)
        c = mix(c, CREAM, .85 * (np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az)) < .0011) * (((t * L / .0068) % 1) < .62) * body)
    for sx, sz in STARS:
        t = np.abs((np.arctan2(x - sx, z - sz) / (2 * pi / 5) + .5) % 1 - .5) * 2; c = mix(c, GOLD, (1 - ss(np.hypot(x - sx, z - sz), .0072 * (1 - .5 * t ** .8), .0082 * (1 - .5 * t ** .8))) * body)
    return c
C = coat(BODY, sky, hem=.2900, folds=.0035, flap=.0170)
lapels(C, lumpy(BDARK, 0x1F343E, .3, 60), z0=.6350, w=.0225); buttons(C, (.5850, .5200, .4550, .3900), GOLD, r=.0085)
ring(.3420, .0490, .0125, lumpy(BDARK, 0x1F343E, .3, 60), long=1.7, rib=0)
yarn = lumpy(VIO, VDARK, .35, 60); scarf(yarn, fold=.0220); scarf_tail(C, -.0340, lambda x, y, z: mix(yarn(x, y, z), CREAM, 1.0 * (np.abs(np.abs(z - .5450) - .0080) < .0030)), z1=.5200, w=.0250, sway=-.010)
mx, mz = .0560, .6480; my = front(C, mx, mz) - .0100   # the moon pin
P(lambda x, y, z: smax(smax(np.hypot(x - mx, z - mz) - .0125, .0105 - np.hypot(x - mx - .0060, z - mz - .0040), .002), np.abs(y - my) - .0045, .002), GOLD, (mx - .02, mx + .02, my - .01, my + .01, mz - .02, mz + .02), .001)
hands(yarn, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, yarn, long=1.3, rib=13)
tights(lumpy(0x3F3E50, 0x292836, .35, 50)); socks(knitc); boots(lumpy(0x4E3A34, 0x2E211D, .45, 40), lumpy(0xEADDC2, 0xCDB78F, .4, 60), 0x241A17, lace=GOLD)
build()
