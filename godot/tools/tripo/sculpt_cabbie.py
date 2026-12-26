# The taxi driver (godot/scripts/taxi.gd, tools/bake_riders.gd): a stout old hand with a grey moustache, a black peaked cap with a checker band and a
# TAXI badge, a brown leather jacket over a mustard cardigan, a shirt and a tie.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xDFA885, 0xD0604A
BLACK, INK, CREAM, YELLOW, YDARK, HIDE, HDARK, BRASS = 0x2B2A30, 0x17161A, 0xF2E8D2, 0xEDB02E, 0xB07A18, 0x7A4A2C, 0x4A2A18, 0xD6A548
FONT.update(X=(5, 5, 2, 5, 5), I=(7, 2, 2, 2, 7))
def lines(c, x, y, z):   # crow's feet from thirty winters of low sun, a line across the brow
    u = np.abs(x)
    return mix(c, 0xB06A4E, .40 * (y < 0) * (bump(z, .8930 - 1.2 * x * x, .0014) * (u < .035) + bump(np.hypot(u - .058, z - .834), .0290, .0016) * (u > .070) * (z < .845)))
H = Head(SKIN, WARM, 0x77746F, jaw=(.1010, .0910, .0800), nose=(.0215, .0225, .0170), mouth=(.7730, .0230, 12), bw=.0090, brows=((.0180, .8745), (.0370, .8785), (.0570, .8710)), tint=lines)
G = Hair(0x9C9A96, 0x6E6C6A, 0xC9C7C2, seed=17); combed(H, G, thick=.0105, top=([-.12, .12], [.9180, .9100]))
for s in (1, -1):
    G.lock([H.on(s * 72, 20, .000), H.on(s * 74, 4, .004), H.on(s * 75, -10, .001)], [.0110, .0120, .0060], .55)   # sideburns
    strip([(s * .0030, -.1090, .8000), (s * .0200, -.1090, .7935), (s * .0390, -.0990, .7850), (s * .0530, -.0890, .7900)], [.0105, .0155, .0130, .0045], .72, lambda x, y, z: mix(paint(len(x), 0xC9C7C2), 0x9C9A96, .6 * ss(noise(x, y, z, 80), -.2, .8)), fwd, groove=.22, n=3, k=.003)

# ---- the cap: a checker band that fits his head like the hair does, a soft top out over it, a short shiny peak growing out of the band
felt = lumpy(BLACK, INK, .35, 50); BZ = lambda y: .9040 - .12 * y
fit = lambda x, y, z: H.skull(x, y, z) - .0190
def checks(x, y, z): return mix(paint(len(x), CREAM), INK, 1.0 * ((np.floor((np.arctan2(x, -y) / pi + 1) * 16) + np.floor((z - BZ(y)) / .0130)) % 2 > .5))
P(lambda x, y, z: smax(fit(x, y, z), np.abs(z - BZ(y)) - .0150, .004), checks, (-.14, .14, -.14, .14, .87, .95), .001)
crown = lambda x, y, z: ell(x, y, z + .12 * y, (0, .002, .9270), (.1310, .1270, .0400))
P(lambda x, y, z: smax(crown(x, y, z), BZ(y) + .0120 - z, .006) + .0016 * bump(np.hypot(x, y), .1060, .0030) * (z > .94), felt, (-.16, .16, -.16, .16, .90, 1.0), .002)
P(lambda x, y, z: smax(smax(np.abs(z - .8960 - .34 * (y + .100) + 2.2 * x * x) - .0055, np.hypot(x / .0880, (y + .075) / .0880) * .088 - .088, .003), y + .050, .004), INK, (-.10, .10, -.18, -.04, .82, .93), .003)
strip([(x, front(fit, x, .9040) - .0010, .9040) for x in (-.0800, -.0600, -.0300, 0, .0300, .0600, .0800)], [.0036] * 7, .7, BRASS, away, k=.001)
oval = lambda x, z: np.hypot(x / .0360, (z - .9400) / .0180)
P(lambda x, y, z: smax((oval(x, z) - 1) * .0180, np.abs(crown(x, y, z)) - .0040, .002), lambda x, y, z: mix(mix(paint(len(x), YELLOW), INK, 1.0 * (oval(x, z) > .88)), INK, 1.0 * letters('TAXI', x, z, 0, .9400, .0028)), (-.05, .05, -.15, -.08, .91, .97), .0005)   # the badge, lying along the crown

# ---- cardigan, shirt and tie, the leather jacket open over them
BODY = [(.380, .1560, .1290, 0), (.430, .1580, .1330, -.003), (.500, .1530, .1290, -.005), (.580, .1450, .1180, -.003), (.635, .1320, .1010, .001), (.685, .1030, .0790, .004), (.720, .0660, .0620, .006), (.750, .0440, .0460, .008)]
wool = lumpy(YELLOW, YDARK, .40, 50)
vee = lambda x, z: np.abs(x) - .60 * np.maximum(z - .5750, 0)   # the cardigan's neck
P(lambda x, y, z: smax(smax(loft(x, y, z, BODY) + .0030 - stitches(x, y, z, .0018), .390 - z, .010), np.where(y < 0, -vee(x, z), -.05), .005), wool, (-.16, .16, -.17, .16, .37, .74), .002)
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0060, .560 - z, .008), CREAM, (-.12, .12, -.14, .10, .55, .76), .002)
shirt = lambda x, y, z: loft(x, y, z, BODY) + .0060
strip([(0, front(shirt, 0, z) - .0030, z) for z in (.690, .650, .610, .570)], [.0085, .0110, .0130, .0130], .32, 0x8E2F34, fwd, k=.001); blob((0, front(shirt, 0, .695) - .0040, .6960), (.0120, .0080, .0100), 0x8E2F34, .001)
for s in (1, -1): strip([(s * .0060, -.0850, .7060), (s * .0330, -.0800, .7020), (s * .0560, -.0450, .7130), (s * .0540, .0060, .7280), (0, .0560, .7360)], [.0100, .0170, .0150, .0130, .0130], .36, CREAM, lambda p: (p[0], p[1], .35 * np.hypot(p[0], p[1])), k=.001)
knitted = lambda x, y, z: loft(x, y, z, BODY) + .0030
buttons(knitted, (.5450, .4950, .4450), 0x5A3A1E, r=.0068)
hide = lumpy(HIDE, HDARK, .45, 42); gap_ = lambda z: np.interp(z, [.36, .46, .60, .70], [.0640, .0600, .0660, .0600])
def jacket(x, y, z):
    u = np.abs(x); f = .0030 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10)
    e = smin(loft(x, y, z, BODY) - .0060 - f, arm(x, y, z, [.06, .12, .18, .235, .29, .335], [.0680, .0640, .0610, .0600, .0630, .0610], .338), .045)
    return smax(smax(smax(e, .372 - z, .010), z - .735, .010), np.where(y < 0, gap_(z) - u, -.05), .008)
P(jacket, hide, (-.35, .35, -.19, .19, .35, .75), .002)
for s in (1, -1):   # a wide collar laid down over the shoulders, a zip down each edge
    strip([(s * (gap_(.560) + .006), front(jacket, s * (gap_(.560) + .016), .560) - .001, .5600), (s * (gap_(.620) + .012), front(jacket, s * (gap_(.620) + .020), .620) - .002, .6200), (s * .0800, -.0660, .7000), (s * .0820, -.0040, .7340), (s * .0520, .0540, .7500), (0, .0720, .7540)], [.0080, .0230, .0260, .0240, .0230, .0230], .34, lumpy(HDARK, 0x2E190E, .4, 50), lambda p: (p[0], p[1], .45 if p[2] > .66 else 0), k=.002)
    strip([(s * (gap_(z) + .003), front(jacket, s * (gap_(z) + .012), z) - .001, z) for z in (.385, .430, .480, .540)], [.0036] * 4, .8, BRASS, fwd, rib=.0050, k=.001)
    pouch(jacket, s * .1120, .4350, .0290, .0270, hide)
P(lambda x, y, z: smax(smax(loft(x, y, z, BODY) - .0110 - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 34))), np.abs(z - .3800) - .0160, .010), np.where(y < 0, gap_(z) - np.abs(x), -.05), .006), lumpy(HDARK, 0x2E190E, .4, 60), (-.20, .20, -.18, .18, .35, .41), .002)
ring(.3450, .0540, .0135, lumpy(HDARK, 0x2E190E, .4, 60), long=1.6, rib=17)
hands(lambda x, y, z: mix(paint(len(x), SKIN), WARM, .30 * ss(np.abs(x), .435, .48)))
trousers(lumpy(0x3F4350, 0x292C38, .45, 42), rs=(.0590, .0580, .0570, .0595, .0615), w=1.05)
boots(lumpy(0x4A3628, 0x2E2018, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x241811, lace=0x201814)
build()
