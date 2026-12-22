# The Yeti (visitors' costume "yeti", porch_visitors.gd), after the Tripo yeti Christian liked ("yeti monster 3d model") with
# slimmer arms: icy blue fur in rows of leaf-shaped tufts, a slate face with one heavy brow, stubby horns, bare hands and feet.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, SDARK = 0x5F7C9C, 0x7C7DA6, 0x3F5672
SNOW, FURD, ICE, HORN, HDARK = 0xCFE0EE, 0x83A0BC, 0xE4EEF6, 0xDCCDA6, 0xA38F66
def leaves(t, v, n=9, dv=.047, seed=0):   # rows of overlapping pointed tufts, n to a turn (t radians, v downward): 0 at a root, 1 at a tip's ridge
    h = np.zeros(t.shape)
    for k in (0, 1, 2):   # the row that starts here and the two above that still hang over it
        row = np.floor(v / dv) - k; u = t / (2 * pi) * n + .5 * (row % 2) + .18 * np.sin(row * 2.7 + seed)
        col = np.mod(np.floor(u), n); j = np.mod(np.sin(col * 12.99 + row * 78.23 + seed) * 43758.5, 1)
        s_ = (v / dv - row - .25 * j) / (1.65 + .35 * j); x = (np.mod(u, 1) - .5 + .16 * (j - .5) * s_) / .60
        w = np.sqrt(np.clip(1 - s_, 0, 1)) * np.clip(s_ * 5, 0, 1)
        e = np.clip(1 - (x / np.maximum(w, 1e-3)) ** 2, 0, 1)
        h = np.maximum(h, np.where((s_ > 0) & (s_ < 1), (.25 + .75 * s_) * e ** .45 * (.90 + .10 * np.cos(x * 24 + 2 * j)), 0))
    return h * 1.5 - .75
hide = lumpy(SKIN, SDARK, .45, 45)
def tone(q): return lambda x, y, z: mix(mix(paint(len(x), SNOW), FURD, .62 * ss(-q(x, y, z), -.30, .28)), ICE, .4 * ss(noise(x, y, z, 30), 0, 1))
H = Head(SKIN, WARM, SDARK, jaw=(.1090, .0940, .0830), nose=(.0270, .0200, .0165), mouth=(.7790, .0360, 6), bw=.0190, brows=((.0010, .8720), (.0370, .8830), (.0700, .8730)), lip=0x1F2A3A, tint=lambda c, x, y, z: mix(c, SDARK, .55 * np.exp(-((x / .024) ** 2 + ((z - .8180) / .0145) ** 2)) * (y < -.085)))
G = Hair(SNOW, FURD, 0xFFFFFF, seed=31); on = H.on

# the head's fur: a thick hood of it all round the face, the same fur as the body, coming to a tuft on top
hq = lambda x, y, z: leaves(np.arctan2(x, -(y - .01)), 2 - z, 10, .046)
def cowl(x, y, z):
    e = smin(ell(x, y, z, (0, .0130, .8560), (.1260, .1180, .1190)), ell(x, y, z, (0, .0160, .7850), (.1300, .1130, .0860)), .05) - .0120 * hq(x, y, z)
    face = ell(x, y, z, (0, -.1150, .8280), (.0960, .0920, .0840)) + .0040 * np.sin(np.arctan2(x, z - .828) * 15)
    return smax(e, -face, .014)
P(cowl, tone(hq), (-.17, .17, -.14, .16, .68, 1.0), .006)
for i, a in enumerate((-52, -26, 0, 26, 52)): G.lock([on(a * .5, 84, .018), on(a * .8, 72, .032), on(a * .95, 60, .032), on(a, 52 - 3 * (i % 2), .016)], [.0150, .0220, .0190, .0055], .65, groove=.15, n=3)   # short tufts, clear of the brow
G.lock([on(0, 88, .020), (.004, .004, .990), (.018, -.012, 1.0080)], [.0260, .0180, .0050], .8, groove=.15, n=3); G.lock([on(180, 84, .022), (-.012, .020, .988), (-.026, .014, 1.0000)], [.0220, .0150, .0050], .8, groove=.15, n=3)
for s in (1, -1):   # little horns, ringed, curling in at the tip
    L = curve([(s * .0860, .0000, .9150), (s * .1330, -.0020, .9330), (s * .1520, -.0060, .9740), (s * .1290, -.0120, 1.0060)], 6); r = np.interp(np.linspace(0, 1, len(L)), [0, .5, 1], [.0300, .0250, .0120])
    def horn(x, y, z, L=L, r=r):
        e = np.full(x.shape, 9.)
        for i in range(len(L) - 1): e = np.minimum(e, cap(x, y, z, L[i], L[i + 1], r[i], r[i + 1]))
        return e + .0016 * bump((z * 1.0 + s * x * .6) % .0140, .0070, .0022)
    P(horn, lumpy(HORN, HDARK, .55, 70), (min(s * .06, s * .18), max(s * .06, s * .18), -.06, .03, .88, 1.04), .003)

# a thick ruff where the head sits down into the shoulders
rq = lambda x, y, z: leaves(np.arctan2(x, -y) + .7, 2 - z, 11, .046, 3)
P(lambda x, y, z: np.hypot(np.hypot(x / 1.22, (y - .004) / 1.06) - .0760, (z - .6980 + .10 * (y + .02)) / 1.35) - .0330 - .0120 * rq(x, y, z), tone(rq), (-.17, .17, -.16, .16, .62, .77), .006)

# the body: one great pear of fur, arms and legs in it, a paler blue chest
BODY = [(.290, .1050, .0950, .006), (.310, .1500, .1330, .005), (.350, .1740, .1540, .002), (.430, .1840, .1620, -.004), (.520, .1740, .1500, -.004), (.600, .1590, .1310, -.001), (.660, .1330, .1080, .003), (.700, .1080, .0900, .006), (.750, .0800, .0750, .008)]
bq = lambda x, y, z: np.where(np.abs(x) > .175, leaves(ang(y, z) + .4, np.abs(x), 7), leaves(np.arctan2(x, -y), 2 - z, 13))
def body(x, y, z):
    u = np.abs(x); e = smin(loft(x, y, z, BODY), np.maximum(np.hypot(y - .002, (z - AZ) / 1.04) - np.interp(u, [.06, .14, .22, .30, .35], [.0800, .0780, .0720, .0720, .0660]), np.maximum(.03 - u, u - .3500)), .055)
    leg = np.maximum(np.hypot(u - LX - .004, (y - .010) / 1.06) - np.interp(z, [.10, .16, .30], [.0700, .0660, .0660]), np.maximum(z - .36, .1050 + .0100 * np.sin(np.arctan2(y - .01, u - LX) * 5) - z))
    k = ss(u, .155, .195); q = leaves(np.arctan2(x, -y), 2 - z, 13) * (1 - k) + leaves(ang(y, z) + .4, u, 7) * k; low = ss(z, .330, .290); q = q * (1 - low) + leaves(np.arctan2(u - LX, -(y - .01)), 2 - z, 7) * low
    return smax(smin(smax(e, .285 - z, .05), leg, .030), z - .755, .012) - .0125 * q
def coat_(x, y, z): c = tone(bq)(x, y, z); return mix(c, ICE, .85 * (1 - ss(np.hypot(x / .0900, (z - .4700) / .1250), .75, 1.05)) * (y < -.06))
P(body, coat_, (-.38, .38, -.21, .21, .07, .78), .004)
hands(hide, bumps=lambda u, y, z: 0)
for s in (1, -1):
    for i in range(7): t = i / 7 * 2 * pi; c, q = math.cos(t), math.sin(t); G.lock([(s * .3300, .002 + .060 * c, AZ + .062 * q), (s * .3560, .002 + .064 * c, AZ + .066 * q), (s * .3860, .002 + .050 * c, AZ + .052 * q)], [.0210, .0220, .0060], .6, out=lambda p, c=c, q=q: (0, c, q), groove=.15, n=3)   # fur over its wrists

def nail(s, i):   # a toenail, just proud of its toe
    P(lambda x, y, z: ell(x, y, z, (s * (FX + .0090) + i * .0400, -.1500 + .010 * abs(i), .0360), (.0120, .0080, .0110)), lumpy(0x33445A, 0x26354A, .4, 60), (s * FX - .08, s * FX + .1, -.18, -.12, .01, .06), .002)
# big bare feet, three round toes each
def feet(x, y, z):
    u = np.abs(x) - FX - .06 * np.maximum(-y, 0); e = smin(foot(x, y, z) - .0050, ell(u, y, z, (0, -.0700, .0360), (.0680, .0640, .0420)), .02)
    for i in (-1, 0, 1): e = smin(e, ell(u, y, z, (i * .0400, -.1270 + .010 * abs(i), .0290), (.0230, .0280, .0270)), .007)
    return smax(smax(e, .002 - z, .004), z - .150, .01)
P(feet, hide, (-.22, .22, -.20, .12, -.01, .17), .004)
for s in (1, -1):
    for i in (-1, 0, 1): nail(s, i)
build()
