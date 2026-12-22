# Walt Pruitt, the grocer (data/town_folk.gd): grey, balding and bespectacled, a great moustache, a bow tie, a striped
# grocer's apron with the evening's vegetables in the pocket.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, GREY, GDARK, GLIGHT = 0xE4B28D, 0xD9705A, 0x9C9A96, 0x6E6C6A, 0xC9C7C2
GREEN, GREEND, CREAM, SHADE, WINE = 0x5F7F4C, 0x3F5A34, 0xF2E8D2, 0xD3C3A4, 0x8E2F34
def lines(c, x, y, z):   # laughter lines, a line across the brow
    u = np.abs(x)
    return mix(c, WARM, .40 * (y < 0) * (bump(z, .8990 - 1.5 * x * x, .0016) * (u < .035) + bump(np.hypot(u - .058, z - .834), .0290, .0016) * (u > .070) * (z < .845)))
H = Head(SKIN, WARM, 0x77746F, jaw=(.0980, .0900, .0790), nose=(.0200, .0220, .0165), mouth=(.7730, .0230, 12), bw=.0082, brows=((.0180, .8810), (.0370, .8855), (.0570, .8790)), tint=lines)
G = Hair(GREY, GDARK, GLIGHT, seed=5); on = H.on
combed(H, G, line=(1.02, 1.02, .872, .862, .768), n=17, thick=.0155, top=([-.03, .0, .05, .10], [.892, .915, .930, .930]))   # a horseshoe round the sides and back
for i, a_ in enumerate((74, 92, 110, 128)): G.lock([on(a_, 34, .001), on(a_ + 2, 60, -.003), on(180 - a_ + 180 - 4 * i, 84, -.004), on(-a_ + 6, 58, -.003), on(-a_, 36, .001)], [.0060, .0075, .0080, .0075, .0055], .45)   # what is left on top, combed right over
for s in (1, -1):   # puffs over the ears, sideburns and the moustache
    for z0, z1, z2 in ((25, 27, 24), (12, 15, 11)): G.lock([on(s * 71, z0, .000), on(s * 90, z1, .012), on(s * 108, z2, .012), on(s * 128, z2 - 4, .003)], [.0100, .0165, .0165, .0080])
    G.lock([on(s * 74, 8, -.002), on(s * 76, -4, .003), on(s * 78, -14, .000)], [.0090, .0095, .0045], .5)   # sideburns
    # the moustache
    strip([(s * .0030, -.1090, .8000), (s * .0200, -.1090, .7935), (s * .0390, -.0990, .7850), (s * .0530, -.0890, .7900)], [.0100, .0150, .0125, .0045], .72, lambda x, y, z: mix(paint(len(x), GLIGHT), GREY, .6 * ss(noise(x, y, z, 80), -.2, .8)), fwd, groove=.22, n=3, k=.003)
glasses(H, 0x6B4526, r=.0345)

# ---- the green jumper over a shirt and bow tie
wool = lumpy(GREEN, GREEND, .40, 50)
BODY = [(.380, .1440, .1150, 0), (.430, .1460, .1190, -.002), (.500, .1420, .1160, -.004), (.580, .1330, .1070, -.002), (.635, .1220, .0950, .002), (.685, .0980, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
J = jumper(BODY, wool, lumpy(GREEND, 0x2C4025, .3, 60), neck=.040)
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0040, .640 - z, .008), CREAM, (-.10, .10, -.10, .08, .62, .76), .002)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0540, (z - .7100 + .16 * (y + .05)) / 1.35) - .0100 - .0018 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), lumpy(GREEND, 0x2C4025, .3, 60), (-.08, .08, -.08, .08, .66, .76), .002)
for s in (1, -1): strip([(s * .0060, -.0880, .7120), (s * .0330, -.0800, .7080), (s * .0560, -.0450, .7220), (s * .0540, .0060, .7440), (0, .0560, .7540)], [.0110, .0190, .0160, .0140, .0140], .36, CREAM, lambda p: (p[0], p[1], .35 * np.hypot(p[0], p[1])), k=.001)
bow((0, -.0960, .6880), .0430, .0400, dots(lumpy(WINE, 0x631E24, .3, 60), CREAM, .0110, .20), -1, 0)
# the apron
stripe = lambda x, y, z: mix(lumpy(CREAM, SHADE, .30, 45)(x, y, z), 0x4F6F48, 1.0 * (np.abs((x / .0240) % 1 - .5) < .20))
A = apron(BODY, stripe, lumpy(CREAM, SHADE, .4, 45), hem=.2200, half=.1120, bib=.0680, top=.6200)
pouch(A, .0100, .3650, .0700, .0400, lumpy(CREAM, SHADE, .35, 45))
strip([(.0100, front(A, .01, .365) - .0060, .3650), (.0100, front(A, .01, .39) - .0080, .4020)], [.0014, .0014], 1.0, SHADE, fwd, k=.001)
ya = front(A, .04, .41) - .0020
rod((-.0360, ya, .3700), (-.0390, ya - .002, .4500), .0105, lambda x, y, z: mix(paint(len(x), 0xF3EEDC), 0x86A85A, ss(z, .405, .440)), .0120, k=.001)   # a leek
for dx, dz in ((-.024, .050), (-.008, .062), (.010, .058), (.024, .044)): strip([(-.0390 + dx * .2, ya - .002, .4430), (-.0390 + dx * .7, ya - .004, .4430 + dz * .6), (-.0390 + dx * 1.25, ya - .003, .4430 + dz)], [.0100, .0105, .0030], .35, 0x55803E, fwd, groove=.2, n=1, k=.001)
rod((.0440, ya, .3700), (.0480, ya - .002, .4200), .0130, lumpy(0xD9762C, 0xB2581A, .4, 160), .0150, k=.001)   # and a carrot
for dx, dz in ((-.012, .040), (.003, .048), (.016, .038)): strip([(.0480, ya - .002, .4260), (.0480 + dx * .6, ya - .003, .4260 + dz * .6), (.0480 + dx * 1.3, ya - .002, .4260 + dz)], [.0050, .0085, .0040], .6, 0x4C7A38, fwd, rib=.0060, k=.001)
hands(lambda x, y, z: mix(paint(len(x), SKIN), WARM, .30 * ss(np.abs(x), .435, .48)))
trousers(lumpy(0x4A4858, 0x302F3C, .45, 42), w=1.03)
boots(lumpy(0x5E4430, 0x3E2B1C, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x35241A, lace=0x2E2620)
build()
