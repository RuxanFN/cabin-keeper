# Ray Hollis, who minds the pumps all night (data/town_folk.gd): a trapper hat with its flaps down, a quilted vest over
# flannel, two days' stubble. Dell's brother.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR = 0xE3B08A, 0xD9775A, 0x6A4A30
RUST, RDARK, FLEECE, FDARK = 0xA5412F, 0x74291E, 0xEBD6AC, 0xC4A672
def stubble(c, x, y, z):   # over the jaw and lip
    u = np.abs(x); lip = bump(z, .796, .007) * (u < .040)
    return mix(c, 0x7A5A44, .34 * np.clip(ss(np.hypot(x / .085, (z - .838) / .062), .80, 1.05) * ss(.862 - z, 0, .040) + .8 * lip, 0, 1) * (y < .02) * (.75 + .25 * np.sin(x * 900) * np.sin(z * 900)))
H = Head(SKIN, WARM, 0x4E3320, jaw=(.1010, .0900, .0800), nose=(.0185, .0195, .0145), mouth=(.7780, .0250, 13), bw=.0074, brows=((.0180, .8765), (.0370, .8790), (.0560, .8700)), tint=stubble)
G = Hair(HAIR, 0x442C1A, 0x8E6A48); combed(H, G, thick=.0105)
for s in (1, -1): G.lock([H.on(s * 60, 24, -.002), H.on(s * 66, 8, .002), H.on(s * 70, -8, -.001)], [.0110, .0120, .0050], .5)
for s, a0, a1, z1 in ((1, 6, 30, 25), (1, 26, 50, 19), (-1, 2, 22, 27), (-1, 20, 46, 21)): G.lock([H.on(s * a0, 44, -.002), H.on(s * (a0 + a1) / 2, 35, .003), H.on(s * a1, z1, -.001)], [.0110, .0130, .0045], .5)

# ---- the trapper hat: a corduroy crown, a fleece brim turned up, flaps over the ears
wool = lambda x, y, z: .0030 * noise(x, y, z, 190) + .0016 * noise(x, y, z, 330)
cord = lambda x, y, z: mix(paint(len(x), RUST), RDARK, .5 * (1 - ss(np.abs(np.sin(x * 260)), 0, .5)) + .25 * ss(noise(x, y, z, 40), 0, 1))
fleece = lumpy(FLEECE, FDARK, .55, 170)
P(lambda x, y, z: smax(ell(x, y, z, (0, .008, .893), (.1130, .1110, .1000)), .890 - z, .006) - .0014 * np.sqrt(np.abs(np.sin(x * 260))) + .0030 * bump(np.abs(x), .056, .0026), cord, (-.14, .14, -.13, .15, .87, 1.01), .002)
def turnup(x, y, z):   # high over the brow, a low band round the back
    t = np.arctan2(np.abs(x), -y); hi = np.interp(t, [0, .75, 1.15, pi], [.9620, .9580, .9130, .9080]); lo = np.interp(t, [0, 1.1, pi], [.8990, .8800, .8500])
    return smax(np.abs((np.hypot(x / .1170, (y - .006) / .1140) - 1) * .115) - .0110 - .0130 * bump(t, 1.62, .40), np.maximum(z - hi, lo - z), .012) - wool(x, y, z)
P(turnup, fleece, (-.15, .15, -.15, .15, .84, .98), .002)
def flap(x, y, z):
    u = np.abs(x); q = np.hypot((y - .004) / np.interp(z, [.76, .82, .89], [.030, .044, .052]), np.maximum(.822 - z, 0) / .050)
    return smax(smax(np.abs(u - .1290 - .10 * (z - .84)) - .0165, (q - 1) * .040, .014), z - .892, .016), q
P(lambda x, y, z: flap(x, y, z)[0] - np.where(flap(x, y, z)[1] > .78, wool(x, y, z), 0), lambda x, y, z: np.where(((flap(x, y, z)[1] > .80) | (np.abs(x) < .134))[:, None], fleece(x, y, z), cord(x, y, z)), (-.17, .17, -.07, .08, .75, .91), .003)

# ---- flannel, and the vest over it
check = plaid(0x4E7355, 0x24402F, 0xE8D9B0)
def flannel(x, y, z): return smax(smin(loft(x, y, z, TORSO) + .001, arm(x, y, z, [.06, .12, .18, .235, .29, .335], [.0600, .0560, .0530, .0515, .0540, .0520], .338), .045), z - .738 + .045 * ss(-y, .0, .05), .010)
P(flannel, on_cloth(check), (-.345, .345, -.14, .14, .37, .75), .002)
ring(.3440, .0445, .0110, lambda x, y, z: check(np.abs(x), ang(y, z) * .054), long=1.7, rib=0)
hands(lumpy(0xC08A4A, 0x8E5E2C, .45, 60)); ring(.3700, .0400, .0070, 0x8E5E2C, long=1.2, rib=0)
def vest(x, y, z):
    u = np.abs(x); hole = np.minimum(.0660 - np.hypot(y - .002, z - AZ), u - .1020)
    d = loft(x, y, z, TORSO) - .0100 - .0085 * np.sqrt(np.abs(np.sin(pi * (z - .426) / .0400))) - .0015 * noise(x, y, z, 60)
    d = smax(smax(d, .398 - z, .012), smax(hole, z - .745, .006), .010)
    return smax(d, np.where(y < 0, np.interp(z, [.560, .600, .700], [-.02, .004, .050]) - u, -.05), .010)
P(vest, lumpy(RUST, RDARK, .35, 50), (-.18, .18, -.16, .16, .38, .76), .002)
P(lambda x, y, z: smax(loft(x, y, z, TORSO) - .0125 - .0024 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 34))), np.abs(z - .4020) - .0140, .010), lumpy(RDARK, 0x4E1A14, .3, 60), (-.17, .17, -.15, .15, .37, .43), .002)
zy = lambda z: front(vest, 0, z) - .0015
strip([(0, zy(z), z) for z in (.410, .430, .470, .510, .550, .585)], [.0062] * 6, .55, lambda x, y, z: mix(paint(len(x), 0xC9A24E), 0x6E5320, .8 * (np.abs(np.sin(z * 640)) < .45)), fwd, rib=.0050, k=.001)
blob((0, zy(.585) - .0060, .5760), (.0045, .0035, .0110), 0xC9A24E, .001)
for s in (1, -1):
    strip([(s * .0100, zy(.590) - .001, .5950), (s * .0420, -.0980, .6480), (s * .0720, -.0700, .6920), (s * .0800, -.0200, .7280), (s * .0640, .0420, .7560), (0, .0720, .7680)], [.0130, .0210, .0250, .0255, .0250, .0250], .55, fleece, lambda p: (p[0], p[1], .3), k=.002)
    strip([(s * .0720, front(vest, s * .072, .488) - .002, .4880), (s * .0980, front(vest, s * .098, .466) - .002, .4660), (s * .1160, front(vest, s * .116, .440) - .002, .4400)], [.0075] * 3, .6, RDARK, fwd, k=.001)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0510, (z - .7180 + .16 * (y + .05)) / 1.35) - .0085 - .0012 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), 0xF0E4CB, (-.07, .07, -.07, .07, .69, .76), .003)
patch(vest, 'RAY', .0700, .5660, 0xF0E4CB, 0x8E2F24, h=.0165, px=.0036, thick=.0050, lift=.0030)

# ---- jeans with turn-ups, a rag in the pocket, work boots
trousers(lumpy(0x41485C, 0x2B3042, .45, 40), cuff=lumpy(0x6D768C, 0x4C546A, .4, 60))
P(lambda x, y, z: smax(np.abs(y + .0870 + .30 * (z - .37) - .35 * (np.abs(x) - .09) - .0040 * np.sin(x * 190 + z * 20)) - .0050, smax(np.abs(x - .0960 - .10 * (z - .37)) - .0230, np.abs(z - .3650) - .0450 - .006 * np.sin(x * 120), .008), .003), lambda x, y, z: mix(paint(len(x), 0xEADFC8), 0xB04434, .8 * (np.abs(z - .3400) < .0050) + .8 * (np.abs(z - .3560) < .0025)), (.06, .13, -.13, -.05, .31, .43), .001)
boots(lumpy(0x7A4E30, 0x55331C, .45, 40), lumpy(0xD9C49C, 0xB59C6E, .4, 60), 0x4A2D18, lace=0xE2C28A)
build()
