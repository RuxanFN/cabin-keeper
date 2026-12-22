# Gus Brennan, the hardware man (data/town_folk.gd): broad, a great brown beard, his sleeves rolled up, braces and a loaded
# tool belt, a pencil behind his ear.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xDDA380, 0xCF6450
OAT, ODARK, CREAM, LEATHER, LDARK, STEEL, RED = 0xE4D3B0, 0xB49E76, 0xF0E2C6, 0x8A5530, 0x55311A, 0xB9BBC0, 0x9E3A2C
H = Head(SKIN, WARM, 0x4A2B17, jaw=(.1020, .0910, .0800), nose=(.0200, .0210, .0160), mouth=(.7800, .0220, 11), bw=.0086, brows=((.0180, .8760), (.0370, .8790), (.0570, .8705)))
G = Hair(0x6B3F22, 0x3E2210, 0x94623A, seed=9); on = H.on
beard(H, G, chin=(.0680, .0500, .0480), cz=.7350, full=.0060, tache=1.25, n=12)
combed(H, G)
for a_, z_, w_ in ((-62, 30, .0165), (-44, 36, .0190), (-24, 40, .0205), (-3, 41, .0205), (18, 40, .0190), (38, 36, .0165)): G.lock([on(a_, z_, .001), on(a_ + 14, z_ + 10, .013), on(a_ + 34, z_ + 22, .017), on(a_ + 66, z_ + 34, .006)], [.0070, w_, w_ * 1.05, .0090], .60, groove=.16, n=3)   # swept up and over to one side
for s in (1, -1): G.lock([on(s * 72, 30, .000), on(s * 74, 14, .004), on(s * 75, -4, .003), on(s * 72, -18, -.001)], [.0120, .0140, .0125, .0070], .55)   # sideburns into the beard
px = lambda t: (.1290 + .0120 * math.sin(pi * min(t * 1.15, 1)), -.0600 + .1300 * t, .8780 - .010 * t)
rod(px(.08), px(1.0), .0056, 0xC8412E, k=.001); rod(px(.0), px(.08), .0018, 0xE8C79A, .0056, k=.001); blob(px(.0), (.0024,) * 3, 0x2A2422, .001)

BODY = [(.380, .1480, .1160, 0), (.430, .1510, .1200, -.002), (.500, .1480, .1190, -.003), (.580, .1430, .1130, -.002), (.635, .1320, .1010, .001), (.685, .1040, .0800, .004), (.720, .0670, .0620, .006), (.750, .0440, .0460, .008)]
canvas = lumpy(OAT, ODARK, .40, 45)
C = coat(BODY, canvas, rs=(.0680, .0640, .0610, .0600), us=(.06, .12, .18, .225), end=.232, neck=.055, flap=.0140)
ring(.2300, .0590, .0150, lumpy(OAT, ODARK, .5, 60), long=1.5, rib=0)
P(lambda x, y, z: np.maximum(arm(x, y, z, [.20, .27, .345], [.0500, .0490, .0420], .360, folds=.0010), .222 - np.abs(x)), SKIN, (-.38, .38, -.08, .08, .58, .74), .006)
hands(lambda x, y, z: mix(paint(len(x), SKIN), WARM, .30 * ss(np.abs(x), .435, .48)), k=.020)
P(lambda x, y, z: smax(loft(x, y, z, BODY) + .0040, .630 - z, .008), CREAM, (-.10, .10, -.10, .08, .61, .76), .002)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0520, (z - .7120 + .16 * (y + .05)) / 1.6) - .0090 - .0014 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), CREAM, (-.08, .08, -.08, .08, .67, .76), .002)
lapels(C, canvas, z0=.6420, w=.0225); buttons(C, (.6000, .5550, .5100), LDARK, r=.0068)
for s in (1, -1):   # braces
    strip([(s * .0800, front(C, s * .08, .440) - .003, .4400), (s * .0820, front(C, s * .082, .520) - .003, .5200), (s * .0800, front(C, s * .08, .600) - .003, .6000), (s * .0790, front(C, s * .079, .660) - .003, .6600), (s * .0860, -.0400, .7120), (s * .0820, .0200, .7230)] + [(s * x, behind(C, s * x, z) + .003, z) for x, z in ((.0720, .690), (.0600, .640), (.0400, .560), (.0260, .500), (.0220, .445))], [.0110] * 11, .38, lumpy(RED, 0x6B2218, .3, 60), lambda p: (p[0] * .4, p[1], .9 * (p[2] > .69)), k=.001)
    box((s * .0800, front(C, s * .08, .455) - .0070, .4600), (.0125, .0030, .0100), s * .35, 0xC9A24E, r=.002)
# the tool belt
hide = lumpy(LEATHER, LDARK, .40, 50)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0120, np.abs(z - .4260 + .04 * y) - .0140, .005), hide, (-.18, .18, -.15, .15, .39, .46), .001)
fy = lambda x, z: front(C, x, z) - .0120
box((0, fy(0, .43) - .0010, .4300), (.0185, .0040, .0150), 0, 0xC9A24E, r=.003); box((0, fy(0, .43) - .0040, .4300), (.0110, .0030, .0080), 0, LDARK, r=.002)
box((.0900, fy(.09, .43) - .0090, .3820), (.0330, .0170, .0390), .52, hide, r=.009, puff=.005); box((.0895, fy(.09, .43) - .0210, .3700), (.0230, .0100, .0230), .52, lumpy(0x9C6438, LDARK, .35, 50), r=.007, puff=.003)
for dx, l, h in ((-.016, .046, 0xD8A02E), (.002, .056, RED), (.018, .042, 0x3F6A8A)):   # screwdrivers and a chisel, handles up
    b = np.array([.0900 + dx * .87, fy(.09, .43) - .0060 + dx * .50, .4080]); rod(b, b + (0, -.002, l), .0068, h, .0080, k=.001)
box((-.0600, fy(-.06, .43) - .0120, .3920), (.0230, .0140, .0225), -.34, lambda u, v, w: mix(paint(len(u), 0xE2B02C), 0x2B2A30, 1.0 * ((np.hypot(u, w) < .0125) & (np.hypot(u, w) > .0100)) + 1.0 * (np.abs(w + .0180) < .0030)), r=.007)   # a tape measure
hx, hy = -.1180, fy(-.112, .43) - .0020   # and a hammer in its loop
rod((hx, hy, .3080), (hx + .004, hy - .003, .4300), .0085, 0xC08A4E, .0065, k=.001); rod((hx - .0200, hy - .0100, .4400), (hx + .0230, hy + .0040, .4400), .0098, STEEL, k=.001); rod((hx - .0200, hy - .0100, .4400), (hx - .0270, hy - .0120, .4400), .0130, STEEL, k=.001)
P(lambda x, y, z: np.hypot(np.hypot(x - hx - .003, y - hy + .001) - .0120, (z - .4020) / 2.2) - .0036, hide, (hx - .03, hx + .03, hy - .03, hy + .03, .37, .43), .001)
trousers(lumpy(0x465068, 0x2D354A, .45, 42), cuff=lumpy(0x727C94, 0x505A72, .4, 60), rs=(.0585, .0580, .0565, .0595, .0620), w=1.06)
boots(lumpy(0x8A5A34, 0x5E3A1E, .45, 40), lumpy(0xD9C49C, 0xB59C6E, .4, 60), 0x4F2F18, lace=0xE2C28A)
build()
