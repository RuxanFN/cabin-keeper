# Theo Marsh, the record seller (data/town_folk.gd): bearded, his hair in a knot, a striped cardigan over a record-shop tee.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM, HAIR, HDARK, HLIGHT = 0xE2AF86, 0xD9775A, 0x55341F, 0x2F1B10, 0x7E5232
NAVY, RUST, GOLD, CREAM, INK = 0x31446F, 0xC4552D, 0xDDA03A, 0xF0E4CB, 0x1E1C21

# ---- head: a wide jaw, big ears, a mouth in its own window of skin in the beard
HC = np.array([0, .004, .846])
def skull(x, y, z): return smin(ell(x, y, z, HC, (.106, .101, .100)), ell(x, y, z, (0, -.010, .803), (.101, .090, .078)), .035)
EX, EZ, MZ = .0365, .8420, .7800
def mouth(x, z): return np.abs(z - (MZ - .0035 + 11 * x * x)) + 40 * np.maximum(np.abs(x) - .0215, 0)
def face(x, y, z):
    d = smin(skull(x, y, z), ell(x, y, z, (0, -.108, .8175), (.0165, .0180, .0135)), .010)
    d = d - .0035 * np.where(y < 0, bump(np.abs(x), .058, .020) * bump(z, .812, .014), 0)   # cheeks
    u = np.abs(x)
    e = ell(u, y, z, (.1160, .004, .834), (.0270, .0190, .0330))
    e = smax(e, -ell(u, y, z, (.1270, -.0150, .836), (.0150, .0130, .0210)), .007)
    d = smin(d, e, .008)
    return d + np.where(y < -.04, .0045 * np.exp(-(mouth(x, z) / .0030) ** 2), 0)   # the eyes are only painted: a dent showed round the game's own
def face_col(x, y, z):
    c = paint(len(x), SKIN); f = y < -.03; u = np.abs(x)
    c = mix(c, WARM, .50 * np.exp(-(((u - .062) / .020) ** 2 + ((z - .811) / .015) ** 2)) * f)
    c = mix(c, WARM, .45 * np.exp(-((u - .126) ** 2 + (z - .834) ** 2) / .016 ** 2) * (y < .005))
    c = mix(c, WARM, .40 * np.exp(-(x ** 2 + (z - .8165) ** 2) / .013 ** 2) * f)
    c = mix(c, 0x2A1812, (1 - ss(np.hypot((u - EX) / .0125, (z - EZ) / .0165), .94, 1.05)) * f)
    return mix(c, 0x3A1A14, (1 - ss(mouth(x, z), .0021, .0036)) * f)
P(face, face_col, (-.155, .155, -.14, .12, .70, .96))
P(lambda x, y, z: cap(x, y, z, (0, .010, .68), (0, .008, .77), .046), lambda x, y, z: mix(paint(len(x), SKIN), HAIR, 1.0 * (y > .02)), (-.06, .06, -.05, .07, .66, .79))
fwd = lambda p: (p[0] * .5, -1, .1)
for s in (1, -1): strip([(s * .0190, -.0990, .8735), (s * .0360, -.0955, .8765), (s * .0550, -.0855, .8680)], [.0060, .0074, .0052], .62, HDARK, fwd, groove=.12, n=3, k=.002)

# the beard: a shell over the jaw, from the sideburns round to a moustache, cut open round the mouth
def comb(x, z): return np.arctan2(x, .900 - z) * 13 + 1.1 * np.sin(z * 70 + 9 * np.abs(x)) + .5 * np.sin(x * 210)
def beard(x, y, z):
    u = np.abs(x)
    top = np.interp(u, [0, .012, .030, .044, .056, .068, .080, .090, .097, .103], [.8010, .8030, .7975, .7885, .7860, .7895, .7990, .8140, .8330, .8620])
    full = .0060 + .0075 * (1 - ss(z, .785, .835)) + .006 * bump(z, .745, .035)
    d = smin(skull(x, y, z) - full, ell(x, y, z, (0, -.062, .748), (.058, .046, .038)), .03)
    d = d + .0052 * (1 - np.abs(np.sin(comb(x, z)))) ** 2 - .0022 * np.sin(comb(x, z) * .37 + 2)
    win = (np.hypot(x / .0335, (z - MZ + .001 - 7 * x * x) / .0150) - 1) * .015
    return smax(smax(smax(d, z - top, .010), -np.where(y < 0, win, .05), .007), y - .010, .012)
hairy = lambda h: lambda x, y, z: mix(mix(paint(len(x), h), HDARK, .45 * (1 - ss(np.abs(np.sin(comb(x, z))), .0, .45))), HLIGHT, .30 * ss(noise(x, y, z, 55), 0, 1))
P(beard, hairy(HAIR), (-.135, .135, -.15, .03, .69, .86))
P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0145, -.1035, .7985), (.0170, .0120, .0085)), ell(np.abs(x), y, z, (.0315, -.0985, .7905), (.0130, .0110, .0085)), .008)   # the moustache
  + .0022 * (1 - np.abs(np.sin(np.arctan2(x, .826 - z) * 11))) ** 2, hairy(HAIR), (-.055, .055, -.13, -.06, .77, .82), .006)

# ---- hair: parted in the middle, tucked behind the ears, down to the collar; the top half tied up in a knot
away = lambda p: p - HC
def cap_line(x, y): return np.interp(y, [-.10, -.055, -.02, .01, .035], [.905, .892, .868, .862, .770])
P(lambda x, y, z: smax(skull(x, y, z) - .0100, cap_line(x, y) - z, .010), HAIR, (-.13, .13, -.13, .13, .75, .97))
rs = np.random.default_rng(4)
def lock(pts, w, flat=.50, k=.002):
    t = rs.uniform(-1, 1); h = HAIR
    strip(pts, w, flat, lambda x, y, z: mix(mix(paint(len(x), h), HLIGHT if t > 0 else HDARK, .28 * abs(t)), HLIGHT, .25 * ss(z, .86, .96)), away, groove=.20, n=2.6, k=k)
def on(ax, az, r=.0):   # a point on the head: ax round from the front (degrees, + his left), az up from level
    A, Z = math.radians(ax), math.radians(az); v = np.array([math.sin(A) * math.cos(Z), -math.cos(A) * math.cos(Z), math.sin(Z)])
    t = np.linspace(.06, .16, 400); q = HC[:, None] + v[:, None] * t; return HC + v * (t[np.argmax(skull(*q) > 0)] + .010 + r)
KN = np.array([0, .68, .733]); KNOT = HC + KN * .1080   # where it is tied, and which way it stands
for s in (1, -1):
    # swept from the parting back over the temple, over the top of the ear
    lock([on(s * 3, 52), on(s * 22, 40, .004), on(s * 48, 24, .006), on(s * 74, 10, .008), on(s * 100, 2, .010), on(s * 118, -14, .008)], [.0100, .0190, .0200, .0190, .0165, .0100])
    lock([on(s * 4, 62), on(s * 34, 50, .005), on(s * 66, 32, .007), on(s * 94, 16, .008), on(s * 118, 4, .010), on(s * 130, -18, .008)], [.0110, .0200, .0215, .0200, .0180, .0110])
    lock([on(s * 6, 73), on(s * 50, 61, .004), on(s * 92, 43, .006), on(s * 126, 32, .006), KNOT + (s * .012, -.002, -.012)], [.0120, .0200, .0215, .0200, .0140])
    lock([on(s * 12, 84), on(s * 95, 70, .003), on(s * 140, 52, .004), KNOT + (s * .006, -.004, -.004)], [.0120, .0190, .0200, .0140])
    # the lengths: out from under the knot, down behind the ear, flicked out at the ends
    for A, top, x, y, zb, fl, wv in ((108, 16, .101, .032, .764, .020, .004), (124, 30, .095, .060, .750, .017, -.004), (141, 38, .075, .083, .757, .013, .005), (160, 42, .042, .098, .744, .011, -.004)):
        o = np.array([s * x, y, 0]); o /= np.linalg.norm(o); side = np.array([-o[1], o[0], 0])
        lock([on(s * A, top, -.004), on(s * A, 2, .004) + side * wv, on(s * A, -24, .007) - side * wv, (s * x, y, zb + .020), np.array([s * x, y, zb]) + o * fl + side * wv], [.0100, .0195, .0225, .0180, .0045], .58)
lock([on(180, 42, -.004), on(177, 2, .005), on(183, -24, .008), (0, .103, .768), (.005, .115, .748)], [.0100, .0200, .0225, .0180, .0045], .58)
def knot(x, y, z, t):   # along the knot's own axis, and round it
    v = (x - KNOT[0], y - KNOT[1], z - KNOT[2]); h = v[1] * KN[1] + v[2] * KN[2] - t; w = v[1] * KN[2] - v[2] * KN[1]
    return h, np.hypot(x, w), np.arctan2(x, w)
def twist(x, y, z): h, q, t = knot(x, y, z, .034); return np.abs(np.sin(t * 2 + h * 75))
P(lambda x, y, z: smin(ell(x, y, z, KNOT + KN * .034, (.0385, .0360, .0350)), ell(x, y, z, KNOT + KN * .058 + (.004, 0, 0), (.0210, .0210, .0190)), .018) + .0050 * (1 - twist(x, y, z)) ** 2,
  lambda x, y, z: mix(mix(paint(len(x), HAIR), HDARK, .45 * (1 - ss(twist(x, y, z), 0, .45))), HLIGHT, .3 * ss(z, .93, .98)), (-.06, .06, .04, .18, .88, 1.03))
P(lambda x, y, z: np.hypot(knot(x, y, z, .006)[1] - .0265, knot(x, y, z, .006)[0] / 1.2) - .0070, RUST, (-.05, .05, .03, .14, .87, .98))

# ---- body: an open knitted cardigan over a record-shop tee
BODY = [(.38, .1400, .1070, 0), (.43, .1410, .1080, 0), (.50, .1340, .1040, 0), (.58, .1290, .1020, 0), (.635, .1220, .0940, .002), (.685, .0980, .0770, .004), (.72, .0640, .0600, .006), (.75, .0440, .0460, .008)]
AZ = .662   # the arms' height
def trunk(x, y, z):   # with the drag of the cloth: a sag over the hem, creases from the armpits
    u = np.abs(x)
    f = .0030 * bump(z + .10 * np.sin(x * 14 + 1), .425, .012) + .0032 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10) + .0026 * bump(z - .42 * (u - .09), .515, .010) * ss(u, .06, .11)
    return loft(x, y, z, BODY) - f
def ang(y, z): return np.arctan2(z - AZ, y - .002)
def sleeve(x, y, z):   # full, sinking at the elbow, pushed up in folds toward the cuff
    u = np.abs(x); t = ang(y, z)
    r = np.interp(u, [.06, .12, .18, .235, .29, .335], [.0640, .0590, .0555, .0535, .0565, .0550])
    f = sum(h * bump(u + .010 * np.sin(t + p), c, w) * (.25 + .75 * ss(np.sin(t + 2.1 * p), -.5, .6)) for c, w, h, p in ((.165, .008, .0034, .5), (.215, .007, .0034, 2.0), (.240, .007, .0036, 4.4), (.287, .008, .0040, 1.0), (.312, .007, .0036, 3.2)))
    return np.maximum((np.hypot(y - .002, (z - AZ) / 1.04) - r - f), np.maximum(.03 - u, u - .338))
def shell(x, y, z): return smin(trunk(x, y, z), sleeve(x, y, z), .045)
def stitches(x, y, z):
    u = np.abs(x); q = ss(u, .115, .145)
    return knit(np.arctan2(x, -y) * .125, z, .0165, .0130, .0026) * (1 - q) + knit(ang(y, z) * .056, u, .0165, .0130, .0026) * q
def gap(z): return .0610 + .012 * ss(z, .43, .38)
def cardigan(x, y, z):
    d = shell(x, y, z) - .0040 - stitches(x, y, z)
    return smax(smax(smax(d, .398 - z, .012), z - .742, .010), np.where(y < 0, gap(z) - np.abs(x), -.05), .006)
wool = lumpy(NAVY, 0x22315A, .35, 55)
def striped(x, y, z):   # three stripes round the chest, and round each arm to meet them
    c = wool(x, y, z); u = np.abs(x)
    for i, h in enumerate((RUST, GOLD, CREAM)): c = mix(c, h, 1.0 * np.where(z < .5975, (u < .155) & (np.abs(z - .5865 + i * .0195) < .00976), np.abs(u - .186 - i * .0195) < .00976))
    return c
P(cardigan, striped, (-.345, .345, -.15, .15, .37, .76), .002)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0085 - .0024 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 34))), smax(np.abs(z - .402) - .0150, np.where(y < 0, .066 - np.abs(x), -.05), .004), .010), wool, (-.17, .17, -.15, .15, .37, .43), .002)
P(lambda x, y, z: np.hypot(np.hypot(y - .002, z - AZ) - .0480, (np.abs(x) - .3470) / 1.55) - .0135 - .0022 * np.sqrt(np.abs(np.sin(ang(y, z) * 17))), wool, (-.38, .38, -.08, .08, .58, .74), .002)
tee = lambda x, y, z: smax(loft(x, y, z, BODY) + .0080 - .0016 * np.sin(z * 52 + 2.2 * np.sin(x * 30)) * ss(z, .53, .43), .416 - z, .008)
P(tee, lumpy(CREAM, 0xDCCBA9, .30, 45), (-.10, .10, -.13, .0, .40, .74))
P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0530, (z - .7210 + .16 * (y + .05)) / 1.35) - .0085 - .0012 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), CREAM, (-.07, .07, -.07, .02, .69, .76), .003)
# its print: a record, raised a little, on the chest
RZ, RR = .5520, .0420
def rq(x, z): return np.hypot(x, z - RZ)
def record(x, y, z):
    q = rq(x, z); g = np.where((q > .0205) & (q < .0395), .0011 * np.cos(q * 1500), 0)
    return smax(loft(x, y, z, BODY) + .0040 + g + .0012 * bump(q, .0178, .0012) + .005 * (1 - ss(q, .0022, .0040)), np.maximum(q - RR, y + .03), .003)
P(record, lambda x, y, z: mix(mix(mix(paint(len(x), INK), 0x5A5862, .55 * ss(np.abs(np.sin(np.arctan2(x, z - RZ) + .7)), .80, .98) * (rq(x, z) > .02)), RUST, 1 - ss(rq(x, z), .0172, .0184)), CREAM, 1 - ss(rq(x, z), .0036, .0048)),
  (-.055, .055, -.13, -.05, .50, .60), .001)
# the button band, up from the hem and round the neck as a collar
body_out = lambda p: (p[0], p[1], .25 if p[2] > .66 else 0)
for s in (1, -1):
    yb = lambda z: front(loft_y, s * gap(z), z)
    loft_y = lambda x, y, z: loft(x, y, z, BODY) - .0045
    strip([(s * gap(z), yb(z), z) for z in (.396, .44, .50, .56, .62)] + [(s * .0650, -.0750, .672), (s * .0680, -.0450, .716), (s * .0600, .0100, .748), (s * .0360, .0520, .762), (0, .0640, .765)],
          [.0150, .0150, .0150, .0150, .0155, .0185, .0215, .0225, .0220, .0220], .52, wool, body_out, rib=.0085, k=.002)
for z in (.425, .480, .535): blob((gap(z), front(lambda x, y, zz: loft(x, y, zz, BODY) - .0120, gap(z), z) - .0005, z), (.0085, .0050, .0085), 0xA8703C, .001)
# patch pockets
def pocket(px):
    def d(x, y, z):
        q = smax(np.abs(x - px) - .0290, np.abs(z - .4600) - .0310, .010)
        lip = .0030 * (1 - ss(np.abs(z - .4825), .0060, .0085)) * (1 + .35 * np.sqrt(np.abs(np.sin(x * 420))))
        belly = .0070 * np.clip(1 - ((x - px) / .031) ** 2, 0, 1) * ss(z, .428, .450)
        return smax(loft(x, y, z, BODY) - .0085 - belly - lip - .5 * stitches(x, y, z) * (z < .474), smax(q, y + .01, .004), .008)
    P(d, wool, (px - .04, px + .04, -.15, 0, .42, .50), .002)
pocket(.1010); pocket(-.1010)

# ---- mittens (thumbs up: stage3 turns the palm to the leg), corduroys with turn-ups, suede boots
def mitten(x, y, z):
    u = np.abs(x)
    e = smin(ell(u, y, z, (.4270, .001, .6600), (.0560, .0345, .0480)), ell(u, y, z, (.3880, .001, .6620), (.0380, .0360, .0440)), .025)
    e = smin(e, cap(u, y, z, (.3880, -.004, .6920), (.4070, -.010, .7320), .0205, .0175), .014)
    e = e + .0040 * bump(np.hypot(u - .386, z - .690), .0360, .0045) * (z < .702) * ss(-y, -.01, .015) + .0022 * bump(u - .10 * (z - .66), .4330, .0050) * (y < 0)   # the palm's creases
    return e - .45 * knit(z + .3 * y, u, .0130, .0105, .0024)
P(mitten, lumpy(GOLD, 0xB87C24, .35, 60), (-.50, .50, -.06, .06, .59, .77))
P(lambda x, y, z: np.hypot(np.hypot(y - .001, z - AZ) - .0385, (np.abs(x) - .3680) / 1.4) - .0095 - .0018 * np.sqrt(np.abs(np.sin(ang(y, z) * 13))), RUST, (-.39, .39, -.07, .07, .59, .74), .002)
LX = .0760
def leg_a(x, y): return np.arctan2(y - .010, np.abs(x) - LX)
def trousers(x, y, z):
    u = np.abs(x); t = leg_a(x, y)
    r = np.interp(z, [.13, .18, .26, .34, .42], [.0560, .0555, .0535, .0560, .0580])
    f = sum(h * bump(z + .016 * np.sin(t + p), c, w) * ss(np.sin(t + 2.3 * p), -.5, .7) for c, w, h, p in ((.186, .008, .0046, .4), (.205, .008, .0040, 2.6), (.262, .010, .0034, 1.3), (.284, .009, .0030, 4.0)))
    e = np.maximum(np.hypot(u - LX, (y - .010) / 1.20) - r - f, .135 - z)
    hips = smax(loft(x, y, z, [(.30, .120, .068, .010), (.37, .131, .080, .008), (.44, .134, .094, .002)]), np.maximum(.336 + .55 * np.maximum(.03 - u, 0) - z, z - .432), .020)
    e = smin(e, hips, .028)
    e = e + .0026 * bump(x, .0, .0026) * (y < 0) * (z > .33)   # the fly seam
    return e - .0021 * np.sqrt(np.abs(np.sin(t * 19))) * ss(z, .43, .36)
P(trousers, lambda x, y, z: mix(paint(len(x), 0x7C5439), 0x573722, .50 * (1 - ss(np.abs(np.sin(leg_a(x, y) * 19)), 0, .45)) * ss(z, .43, .36) + .22 * ss(noise(x, y, z, 45), 0, 1)), (-.16, .16, -.13, .13, .12, .45))
P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX, (y - .010) / 1.17) - .0560, (z - .1600) / 2.1) - .0085 - .0012 * np.sin(leg_a(x, y) * 3 + 1), lumpy(0x94684A, 0x6E4A33, .4, 60), (-.16, .16, -.10, .11, .12, .20), .002)
FX = .0860
def foot(x, y, z):
    u = np.abs(x) - FX - .06 * np.maximum(-y, 0)
    e = smin(cap(u, y, z, (0, .022, .050), (-.006, .016, .150), .0530, .0520), ell(u, y, z, (0, -.070, .040), (.0590, .0640, .0500)), .035)
    return smin(e, ell(u, y, z, (0, -.010, .030), (.0540, .0900, .0450)), .02)
def boot(x, y, z):
    u = np.abs(x) - FX - .06 * np.maximum(-y, 0)
    e = smax(smax(foot(x, y, z), .018 - z, .004), z - .158, .010)
    e = e + .0026 * bump(y + .030 + .9 * (z - .060) + 4.5 * u * u, -.024, .0030) * (z > .035) * (y < .0)   # the toe seam
    e = e + .0022 * bump(np.abs(u), .0300 + .10 * np.maximum(.10 - z, 0), .0028) * (y < -.005) * (z > .082)   # the tongue
    e = e - .0020 * bump(z + .012 * np.sin(u * 30), .078, .006) * (y < .02) - .0022 * bump(z, .104 + 0, .007) * ss(y, -.01, .04)   # the ankle's creases
    return e - .0004 * noise(x, y, z, 260)
P(boot, lumpy(0xBC8650, 0x96632F, .45, 40), (-.17, .17, -.16, .10, .0, .17))
def sole(x, y, z): return smax(foot(x, y, z * .6 + .014) - .0045 - .0010 * np.sign(np.sin(y * 300)) * (z < .012), np.abs(z - .0125) - .0125, .005)
P(sole, lumpy(0xEADDC2, 0xCDB78F, .4, 60), (-.18, .18, -.17, .11, -.01, .035), .002)
P(lambda x, y, z: smax(np.abs(foot(x, y, .030)) - .0050, np.abs(z - .0270) - .0030, .003), 0x8C5F36, (-.18, .18, -.17, .11, .015, .04), .001)   # the welt
for i in range(3):
    z0 = .0900 + i * .0190; y0 = [front(lambda x, y, z: boot(x + FX, y, z), dx, z0) for dx in (0, .026)]
    for s in (1, -1):
        for t in (1, -1):
            strip([(s * (FX + .003 + t * .0270), y0[1] - .0010, z0 - .0050), (s * (FX + .003), y0[0] - .0045, z0 + .0010), (s * (FX + .003 - t * .0270), y0[1] - .0010, z0 + .0070)], [.0036] * 3, 1.0, CREAM, fwd, k=.001)
            blob((s * (FX + .003 + t * .0280), y0[1] - .0005, z0 - .0052), (.0050, .0035, .0050), 0xC99A45, .001)

# ---- big old headphones round his neck: a padded band behind it and over the shoulders, a cup on each collarbone. A piece of
# their own (WORN): stage3 hangs it on the Torso joint, so it never bends with a shoulder or a turned head
BODY_PARTS, STEEL = len(PARTS), 0xB9BBC0
CC = np.array([.0860, -.0900, .6570]); CN = np.array([.52, -.77, .36]); CN /= np.linalg.norm(CN)   # a cup's middle, and the way its shell faces
TOP = np.array([.0980, -.0440, .7220])   # where the band ends, on the shoulder
CU = TOP - CC; CU -= CN * (CU @ CN); CU /= np.linalg.norm(CU); CS = np.cross(CN, CU)
def cup(x, y, z, off, r, h, e):
    v = (np.abs(x) - CC[0], y - CC[1], z - CC[2]); dot = lambda d: v[0] * d[0] + v[1] * d[1] + v[2] * d[2]
    q = np.hypot(dot(CS) / .95, dot(CU) / 1.05); return smax(q - r, np.abs(dot(CN) - off) - h, e), q
EB = (-.16, .16, -.17, -.03, .58, .74)
P(lambda x, y, z: cup(x, y, z, .0, .0440, .0145, .020)[0], lumpy(0x3A3338, 0x231E23, .4, 80), EB, .002)   # the cushion
P(lambda x, y, z: cup(x, y, z, .0145, .0420, .0030, .003)[0], STEEL, EB, .001)   # the rim
def shell_(x, y, z): d, q = cup(x, y, z, .0240, .0395, .0130, .016); return d + .0016 * bump(q, .0250, .0016)
P(shell_, RUST, EB, .001)   # the shell, a line pressed round its face
for s in (1, -1):
    m = lambda v: (s * v[0], v[1], v[2])
    strip([(s * .0960, -.0360, .7290), (s * .1000, -.0080, .7420), (s * .0880, .0400, .7490), (s * .0520, .0800, .7420), (0, .0950, .7360)], [.0150, .0190, .0215, .0225, .0225], .50, lumpy(RUST, 0x96401F, .35, 60), lambda p: (p[0] * .7, p[1] * .7, .075), k=.002)
    base = CC + CU * .0560 + CN * .0200
    rod(m(TOP + (-.001, .008, .006)), m(base), .0056, STEEL)
    for f in (1, -1):   # the fork that holds the cup
        strip([m(base), m(CC + CU * .0470 + CS * f * .0250 + CN * .0210), m(CC + CU * .0250 + CS * f * .0430 + CN * .0200), m(CC + CS * f * .0470 + CN * .0190)], [.0048] * 4, 1.0, STEEL, lambda p: m(CN), k=.002)
        blob(m(CC + CS * f * .0460 + CN * .0190), (.0070, .0070, .0070), STEEL, .002)

build(worn=BODY_PARTS)
