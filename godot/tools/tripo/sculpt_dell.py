# Dell Hollis, the mechanic (data/town_folk.gd): blue coveralls, a short red beanie with his goggles pushed up on it, a
# goatee, a wrench in his pocket. Ray's brother.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0xCB9069, 0xBE5F47, 0x2E2420
BLUE, BDARK, RED, REDD, CREAM = 0x3F6394, 0x28426A, 0xC8442E, 0x8E2A1C, 0xEFE2C8
def grease(c, x, y, z):
    m = np.exp(-(((x - .070 - .5 * (z - .822)) / .012) ** 2 + ((z - .822) / .0055) ** 2)) + .8 * np.exp(-(((x - .078) / .009) ** 2 + ((z - .808) / .0035) ** 2))
    return mix(c, 0x2B2422, .75 * m * (y < 0))
H = Head(SKIN, WARM, 0x231A16, jaw=(.1000, .0900, .0800), nose=(.0190, .0190, .0150), mouth=(.7780, .0205, 10), bw=.0078, brows=((.0180, .8755), (.0370, .8770), (.0560, .8690)), tint=grease)
G = Hair(HAIR, 0x17110F, 0x54423A); combed(H, G, thick=.0105)
hairy = lumpy(HAIR, 0x17110F, .5, 90)
comb = lambda x, z: .0020 * (1 - np.abs(np.sin(np.arctan2(x, .830 - z) * 12))) ** 2
P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0140, -.1020, .7975), (.0170, .0110, .0075)), ell(np.abs(x), y, z, (.0300, -.0955, .7880), (.0100, .0100, .0110)), .010) + comb(x, z), hairy, (-.05, .05, -.13, -.06, .77, .82), .005)   # moustache, and round
P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0310, -.0905, .7720), (.0090, .0100, .0150)), ell(x, y, z, (0, -.0830, .7460), (.0310, .0190, .0190)), .018) + comb(x, z), hairy, (-.05, .05, -.12, -.05, .71, .80), .005)       # to the chin

beanie(lumpy(RED, REDD, .35, 60), lumpy(RED, REDD, .35, 60), top=.0880, h=.0200)
# goggles: a strap round the cuff, two round lenses up on the front
P(lambda x, y, z: smax(np.abs((np.hypot(x / .1125, (y - .004) / .1085) - 1) * .111 - .0125) - .0035, np.abs(z - .9000 + .13 * y) - .0085, .003), 0x3A302C, (-.15, .15, -.14, .15, .86, .94), .001)
for s in (1, -1):
    c = np.array([s * .0330, -.1190, .9200]); n = np.array([s * .30, -.92, .24]); n /= np.linalg.norm(n)
    def ring_(x, y, z, c=c, n=n):
        v = (x - c[0], y - c[1], z - c[2]); h = v[0] * n[0] + v[1] * n[1] + v[2] * n[2]; return np.sqrt(np.maximum(v[0] ** 2 + v[1] ** 2 + v[2] ** 2 - h * h, 0)), h
    bx = tuple(v for i in range(3) for v in (c[i] - .04, c[i] + .04))
    P(lambda x, y, z, f=ring_: smax(f(x, y, z)[0] - .0275, np.abs(f(x, y, z)[1] + .002) - .0110, .005), 0x5A4636, bx, .001)
    P(lambda x, y, z, f=ring_: np.hypot(f(x, y, z)[0] - .0245, f(x, y, z)[1] - .0085) - .0050, 0xC9A24E, bx, .001)
    P(lambda x, y, z, f=ring_: smax(f(x, y, z)[0] - .0215, np.abs(f(x, y, z)[1] - .0060) - .0040, .003), lambda x, y, z, c=c: mix(paint(len(x), 0x7FA9B4), 0xDDEFF0, .8 * ss((z - c[2]) + (x - c[0]) * .8, .004, .009) * (1 - ss((z - c[2]) + (x - c[0]) * .8, .013, .018))), bx, .001)

# ---- the coveralls: one piece, sleeves rolled over a thermal shirt
wear = lambda x, y, z: mix(lumpy(BLUE, BDARK, .45, 42)(x, y, z), 0x221E22, .55 * np.exp(-(((x + .070) / .018) ** 2 + ((z - .485) / .012) ** 2)) * (y < 0) + .45 * np.exp(-(((x - .085) / .012) ** 2 + ((z - .300) / .018) ** 2)) * (y < 0))
def top(x, y, z):
    u = np.abs(x)
    f = .0032 * bump(z + .10 * np.sin(x * 14 + 1), .445, .010) + .0032 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10) + .0030 * bump(z + .06 * np.sin(x * 22), .418, .009)
    d = smin(loft(x, y, z, TORSO) - .002 - f, arm(x, y, z, [.06, .12, .18, .245], [.0630, .0590, .0565, .0560], .252), .045)
    d = d + .0026 * bump(np.abs(x), .0085, .0018) * (y < 0) * (z < .66)   # the flap over the zip
    return smax(smax(d, .372 - z, .020), z - .735 + .050 * ss(-y, .0, .05), .008)
P(top, wear, (-.27, .27, -.15, .15, .35, .75), .003)
P(lambda x, y, z: smax(loft(x, y, z, TORSO) - .0085, np.abs(z - .4580) - .0110, .005), lumpy(BDARK, 0x1C2F4E, .3, 60), (-.16, .16, -.13, .13, .44, .48), .002)   # the waistband
blob((0, front(top, 0, .458) - .0085, .4580), (.0085, .0050, .0085), 0xC9A24E, .001)
ring(.2500, .0560, .0130, lumpy(BLUE, BDARK, .4, 60), long=1.5, rib=0)
P(lambda x, y, z: np.maximum(arm(x, y, z, [.20, .29, .345], [.0470, .0480, .0455], .348), .243 - np.abs(x)) - .0016 * np.sqrt(np.abs(np.sin(ang(y, z) * 20))), lumpy(CREAM, 0xCDB994, .35, 55), (-.36, .36, -.08, .08, .58, .74), .002)
hands(lumpy(0x6B6560, 0x47423E, .5, 60)); ring(.3560, .0420, .0110, lumpy(RED, REDD, .3, 60), long=1.7, rib=15)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0510, (z - .7120 + .16 * (y + .05)) / 1.6) - .0090 - .0012 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), CREAM, (-.07, .07, -.08, .07, .67, .76), .003)
for s in (1, -1):
    strip([(s * .0200, front(top, s * .02, .660) - .002, .6560), (s * .0480, front(top, s * .048, .676) - .002, .6760), (s * .0740, -.0480, .7080), (s * .0700, .0100, .7360), (s * .0420, .0520, .7540), (0, .0660, .7580)], [.0150, .0240, .0230, .0215, .0210, .0210], .42, lumpy(RED, REDD, .3, 60), lambda p: (p[0], p[1], .45 * np.hypot(p[0], p[1])), k=.001)
patch(top, 'DELL', .0660, .6060, CREAM, 0x8E2A1C, w=.0360, h=.0165, px=.0031)
def pocket(d0, px, pz, w, h):
    P(lambda x, y, z: smax(d0(x, y, z) - .0050 - .0040 * np.clip(1 - ((x - px) / w) ** 2, 0, 1) - .0022 * bump(z, pz + h - .007, .0045), smax(smax(np.abs(x - px) - w, np.abs(z - pz) - h, .008), y + .01, .003), .005), lumpy(BDARK, 0x1C2F4E, .25, 60), (px - w - .01, px + w + .01, -.15, 0, pz - h - .01, pz + h + .01), .001)
STEEL = 0xB9BBC0
wy = front(top, -.066, .610) - .0060   # the wrench: open jaws up out of the pocket
rod((-.0640, wy, .5700), (-.0680, wy - .002, .6300), .0058, STEEL, k=.001)
P(lambda x, y, z: smax(smax(smax(np.hypot(x + .0690, z - .6420) - .0155, np.abs(y - wy + .002) - .0050, .002), .0060 - np.hypot(np.maximum(np.abs(x + .0700) - .0010, 0), np.minimum(z - .6440, 0)), .002), -1, .001), STEEL, (-.09, -.045, wy - .02, wy + .02, .62, .665), .001)
pocket(top, -.0660, .5760, .0290, .0270)
legs = trousers(wear, rs=(.0585, .0575, .0550, .0570, .0590), k=.022)
for s in (1, -1): P(lambda x, y, z, s=s: smax(legs(x, y, z) - .0040, smax(smax(np.abs(x - s * LX) - .0300, np.abs(z - .2350) - .0330, .010), y + .01, .003), .004), lumpy(BDARK, 0x1C2F4E, .3, 60), (s * LX - .04, s * LX + .04, -.10, 0, .19, .28), .001)   # knee patches
boots(lumpy(0x4A3C34, 0x2C231F, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x2A201B, lace=RED)
build()
