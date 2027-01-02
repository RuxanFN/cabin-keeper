# The animals, sculpted with the clay kit (clay.py) on the joints the game moves them by: Body, Head, LegFL/FR/BL/BR, Tail...
#   blender -b --factory-startup --python animals.py -- <kind> <out.glb> [voxel] [--hi]      (all of them: bash animals.sh)
# Shapes are given in the game's own metres and axes: x to its left, y up, z the way it faces. Each joint's piece is a mesh of its own,
# the pieces overlap at the hips, and all of them are baked onto one map.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
KIND, OUTGLB = sys.argv[sys.argv.index('--') + 1:][:2]; HI = '--hi' in sys.argv
sys.argv = [v for v in sys.argv if v != '--hi']; sys.argv[sys.argv.index('--') + 1:] = [OUTGLB] + sys.argv[sys.argv.index('--') + 3:]
import clay
from clay import *
from mathutils import Vector

# ---------------------------------------------------------------- shapes, in metres
S = 1.0          # metres to one clay unit: about the animal's height, so creases and thumb marks come out the size they do on people
PIECES = {}      # name -> (parent, pivot, first part, last part, flat material)
def piece(name, at, parent='Body', flat=None): global CUR; CUR = name; PIECES[name] = [parent, at, len(PARTS), None, flat]
def put(d, col, lo, hi, k=.006):
    c = col if callable(col) else (lambda x, y, z, h=col: paint(len(x), h))
    P(lambda X, Y, Z: d(X * S, Z * S, -Y * S) / S, lambda X, Y, Z: c(X * S, Z * S, -Y * S), tuple(v / S for v in (lo[0], hi[0], -hi[2], -lo[2], lo[1], hi[1])), k); PIECES[CUR][3] = len(PARTS)
def E(c, r): return ('e', c, r)
def C(p, q, r0, r1=None): return ('c', p, q, r0, r0 if r1 is None else r1)
def L(c, u, n, r):   # a leaf: long axis u, flat across n; radii along u, across, through
    u = np.array(u, float); u /= np.linalg.norm(u); n = np.array(n, float); n -= u * (n @ u); n /= np.linalg.norm(n); return ('l', c, (u, np.cross(n, u), n), r)
def dist(e, x, y, z):
    if e[0] == 'e': return ell(x, y, z, e[1], e[2])
    if e[0] == 'c': return cap(x, y, z, e[1], e[2], e[3], e[4])
    v = (x - e[1][0], y - e[1][1], z - e[1][2]); a, b, c = (sum(v[i] * w[i] for i in range(3)) for w in e[2]); return ell(a, b, c, (0, 0, 0), e[3])
def bounds(es, m):
    lo, hi = np.full(3, 9.), np.full(3, -9.)
    for e in es:
        if e[0] == 'c': ps = [(np.array(e[1]), e[3]), (np.array(e[2]), e[4])]
        else: ps = [(np.array(e[1]), np.array(e[2]) if e[0] == 'e' else max(e[3]))]
        for p, r in ps: lo = np.minimum(lo, p - r); hi = np.maximum(hi, p + r)
    return lo - m, hi + m
def mass(es, col, k=.05, fur=0, cut=None, m=.03, melt=.006):   # shapes melted together over k metres; fur: how deep its clumps are; cut(x, y, z): kept where it is below 0
    lo, hi = bounds(es, m + k * .3 + fur)
    def d(x, y, z):
        e = dist(es[0], x, y, z)
        for q in es[1:]: e = smin(e, dist(q, x, y, z), k)
        if fur: e = e - fur * clumps(x, y, z)
        return e if cut is None else smax(e, cut(x, y, z), .010)
    put(d, col, lo, hi, melt)
def clumps(x, y, z):   # locks of fur lying back along the body and down its sides
    f = 26 / S; w = .5 * np.sin(z * f * .45 + 2.1 * np.sin(y * f * .5)) + .35 * np.sin(x * f * .6 + 1)
    r = np.sin((np.abs(x) * .55 + y) * f * 1.15 + 1.5 * w + 1.3 * np.sin(z * f * .37)); s = np.sin(z * f * .8 + 1.7 * np.sin(y * f * .9) + 1.2 * r)
    return .55 * (1 - np.abs(r)) * (.6 + .4 * s) + .30 * noise(x / S, y / S, z / S, 40) - .15
def tube(pts, rs, col, n=5, k=.012, melt=.006): Lp = curve(pts, n); r = np.interp(np.linspace(0, 1, len(Lp)), np.linspace(0, 1, len(rs)), rs); mass([C(tuple(Lp[i]), tuple(Lp[i + 1]), r[i], r[i + 1]) for i in range(len(Lp) - 1)], col, k, melt=melt)
def tuft(at, to, r, col, k=.010): a = np.array(at, float); b = np.array(to, float); mass([C(tuple(a), tuple(a * .45 + b * .55), r, r * .72), C(tuple(a * .45 + b * .55), tuple(a * .15 + b * .85), r * .72, r * .30)], col, k, melt=r * .5 / S)
def eyes(x, y, z, r, white=None, look=.35):   # big, dark and glossy, two glints, the way the people's are
    for s in (1, -1):
        c = np.array([s * x, y, z]); n = np.array([s * look, .05, 1.]); n /= np.linalg.norm(n); up = np.array([0, 1., 0]); side = np.cross(up, n); side /= np.linalg.norm(side); up = np.cross(n, side)
        def col(X, Y, Z, c=c, side=side, up=up):
            v = np.stack([X, Y, Z], 1) - c; a, b = v @ side / r, v @ up / r; o = mix(paint(len(X), 0x1C1210), 0x5A382A, .75 * ss(-b, .15, 1.0)); q = 1 - ss(np.hypot(a - .28, b - .48), .26, .34); o = mix(o, 0xFFFFFF, q); return mix(o, 0xFFF6EC, .9 * (1 - ss(np.hypot(a + .34, b + .42), .10, .17)))
        if white: mass([L(tuple(c - n * r * .30), tuple(up), tuple(n), (r * 1.55, r * 1.30, r * .80))], white, .01)
        mass([L(tuple(c), tuple(up), tuple(n), (r * 1.18, r, r * .72))], col, .01, melt=.001)
def shade(h, d, a=.45, f=10): return lambda x, y, z: mix(paint(len(x), h), d, a * ss(noise(x / S, y / S, z / S, f), -.2, 1) + .22 * ss(clumps(x, y, z), .45, -.15))
def two(a, b, edge, soft=.012): return lambda x, y, z: (lambda t: a(x, y, z) * (1 - t) + b(x, y, z) * t)(ss(edge(x, y, z) + .010 * S * noise(x / S, y / S, z / S, 34), -soft, soft).reshape(-1, 1))   # b where edge > 0
def mirror(f):
    for s in (1, -1): f(s)
def hoof(x, y0, z, w, h, l, col):   # a split hoof, flat on the ground
    mass([C((x - w * .45, y0 + h * .5, z), (x - w * .40, y0 + h * .35, z + l * .55), w * .62, w * .55), C((x + w * .45, y0 + h * .5, z), (x + w * .40, y0 + h * .35, z + l * .55), w * .62, w * .55), E((x, y0 + h * .9, z), (w * 1.05, h * .5, w * 1.05))], col, .008, cut=lambda X, Y, Z: y0 - Y)

ANIMALS = {}
def animal(name, size): return lambda f: ANIMALS.__setitem__(name, (f, size)) or f

@animal('deer', 1.45)
def deer():   # a white-tailed buck
    coat, dark, cream = shade(0xB9824F, 0x8A5A32), shade(0x7A4E30, 0x5A3822), shade(0xF4E8D2, 0xD8C6A6); HOOF, HORN = 0x33261F, shade(0xE2CFA6, 0xB89A68)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .855, .27), (.170, .205, .225)), E((0, .850, -.04), (.165, .175, .310)), E((0, .880, -.36), (.165, .185, .200)), C((0, .90, .36), (0, .98, .50), .130, .115)], two(coat, cream, lambda x, y, z: np.maximum(.735 + .06 * ss(z, -.1, -.4) - y, np.minimum(np.hypot(x * .95, y - .90) * -1 + .105, -.53 - z))), .09, .0075)
    piece('Head', (0, .95, .5))
    neck = two(coat, cream, lambda x, y, z: (z - .47) - .62 * (y - .88) - .042 - 1.5 * np.abs(x) + .05, .014)
    mass([C((0, .930, .440), (0, 1.080, .600), .128, .104), C((0, 1.080, .600), (0, 1.250, .730), .104, .088)], neck, .05, .0070)
    mass([C((0, 1.120, .690), (0, 1.000, .655), .062, .078), C((0, 1.000, .655), (0, .880, .600), .078, .050)], cream, .03, .0110, melt=.02)
    mask = lambda x, y, z: np.maximum(np.maximum(.018 - np.abs(z - .985 + .1 * (y - 1.3)), 1.262 - y - .25 * np.maximum(1.0 - z, 0)), .030 - np.hypot(np.abs(x) - .090, (y - 1.355) * .8))
    mass([E((0, 1.345, .790), (.118, .118, .130)), E((0, 1.290, .900), (.076, .070, .085)), E((0, 1.272, .985), (.062, .055, .070)), E((.055, 1.29, .83), (.055, .055, .06)), E((-.055, 1.29, .83), (.055, .055, .06))], two(coat, cream, mask, .008), .05, .0040)
    mass([E((0, 1.300, 1.040), (.036, .027, .026))], 0x2A1E1A, .01); mass([C((-.018, 1.245, 1.040), (.018, 1.245, 1.040), .0035)], 0x4A2E22, .004)
    eyes(.092, 1.372, .890, .0275, look=.75)
    def ear(s):
        inner = lambda x, y, z: mix(coat(x, y, z), 0xF0D8C4, 1.0 * (ss(z - .790 + .30 * np.abs(np.abs(x) - .19), .0, .010)))
        mass([L((s * .185, 1.440, .775), (s * .92, .42, -.05), (0, .15, 1), (.100, .050, .022)), C((s * .09, 1.40, .775), (s * .13, 1.42, .775), .030)], two(coat, lambda x, y, z: mix(paint(len(x), 0xEFC9B4), 0xF8EBDC, ss(np.abs(y - 1.44 - .45 * (np.abs(x) - .185)), .012, .035)), lambda x, y, z: np.minimum(z - .785, .030 - np.abs(y - 1.44 - .45 * (np.abs(x) - .185))), .005), .02)
        tube([(s * .048, 1.430, .780), (s * .085, 1.530, .745), (s * .155, 1.625, .760), (s * .180, 1.735, .840)], [.021, .018, .015, .007], HORN)
        for p, q in (((s * .100, 1.555, .745), (s * .080, 1.665, .700)), ((s * .152, 1.625, .760), (s * .210, 1.715, .715)), ((s * .060, 1.465, .770), (s * .058, 1.530, .850))): tube([p, tuple((np.array(p) + q) / 2 + (0, .008, .004)), q], [.014, .011, .006], HORN)
    mirror(ear)
    def legs(s, n):
        low = two(coat, dark, lambda x, y, z: .34 - y, .05)
        piece('LegF' + n, (s * .1, .78, .34)); mass([E((s * .098, .775, .330), (.066, .150, .098)), C((s * .098, .680, .335), (s * .095, .430, .350), .056, .040), C((s * .095, .430, .350), (s * .095, .120, .340), .040, .032), E((s * .095, .430, .352), (.043, .048, .044))], low, .04, .0035); hoof(s * .095, .04, .340, .036, .075, .055, HOOF)
        piece('LegB' + n, (s * .1, .8, -.38)); mass([E((s * .098, .780, -.375), (.072, .175, .130)), C((s * .098, .680, -.355), (s * .095, .490, -.330), .070, .048), C((s * .095, .490, -.330), (s * .095, .370, -.440), .046, .036), C((s * .095, .370, -.440), (s * .095, .120, -.410), .036, .032)], low, .04, .0035); hoof(s * .095, .04, -.410, .036, .075, .055, HOOF)
    legs(1, 'L'); legs(-1, 'R')
    piece('Tail', (0, .96, -.62)); mass([C((0, .975, -.545), (0, .955, -.640), .036, .044), C((0, .955, -.640), (0, .820, -.700), .046, .016)], two(coat, cream, lambda x, y, z: -.655 + .35 * (.95 - y) * -1 - z + .02, .008), .02, .006)

@animal('fox', .62)
def fox():
    rust, white, sock = shade(0xD2692F, 0xA0461A), shade(0xFAF0E0, 0xE0CDB0), shade(0x3E2A24, 0x261814)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .300, .155), (.086, .100, .105)), E((0, .298, .000), (.080, .084, .160)), E((0, .302, -.170), (.088, .098, .110)), C((0, .33, .17), (0, .37, .25), .072, .062)], two(rust, white, lambda x, y, z: np.maximum(.245 - y + .10 * np.maximum(z, 0), z - .185 - .9 * np.abs(x) - .35 * (y - .27))), .05, .0050)
    mass([C((0, .315, .212), (0, .250, .205), .054, .040)], white, .02, .0065, melt=.010)
    piece('Head', (0, .34, .24))
    face = lambda x, y, z: np.maximum(np.minimum(.418 - y + .55 * np.maximum(np.abs(x) - .03, 0) * (np.abs(x) < .3), z - .30), -9)
    mass([E((0, .428, .335), (.104, .088, .090)), E((.052, .400, .355), (.054, .048, .056)), E((-.052, .400, .355), (.054, .048, .056)), E((0, .400, .425), (.050, .042, .055)), C((0, .393, .440), (0, .390, .495), .034, .023), C((0, .36, .25), (0, .40, .31), .066, .066)], two(rust, white, lambda x, y, z: np.maximum(face(x, y, z), np.minimum(z - .262 - .9 * np.abs(x) - .35 * (y - .34), .395 - y)), .006), .03, .0025)
    mirror(lambda s: [tuft((s * .080, .405 + j * .004, .335 - j * .012), (s * (.128 - .012 * j), .366 - .024 * j, .322 - .010 * j), .030, white, .008) for j in range(3)])
    mass([E((0, .402, .512), (.0180, .0145, .0140))], 0x2A1A18, .01); mirror(lambda s: tube([(0, .383, .512), (s * .012, .377, .500), (s * .026, .384, .474)], [.0026, .0026, .0016], 0x5A2A20, k=.003))
    eyes(.056, .440, .408, .0190, look=.45)
    def ear(s):
        mass([L((s * .070, .520, .322), (s * .20, 1, -.06), (s * .25, 0, 1), (.078, .044, .017))], two(two(rust, sock, lambda x, y, z: y - .5480, .006), white, lambda x, y, z: np.minimum(z - .326 - .15 * (np.abs(x) - .07), .026 - .40 * np.maximum(y - .50, 0) - np.abs(np.abs(x) - .070 - .20 * (y - .52))), .003), .01, cut=lambda x, y, z: .455 - y)
        tuft((s * .058, .485, .345), (s * .066, .530, .345), .012, white, .004)
    mirror(ear)
    def legs(s, n):
        low = two(rust, sock, lambda x, y, z: .155 - y, .010)
        piece('LegF' + n, (s * .06, .26, .2)); mass([E((s * .058, .262, .190), (.036, .066, .046)), C((s * .058, .225, .195), (s * .057, .060, .198), .029, .024), E((s * .057, .046, .212), (.029, .026, .040))], low, .02, .0018, cut=lambda x, y, z: .02 - y)
        piece('LegB' + n, (s * .06, .27, -.2)); mass([E((s * .060, .262, -.190), (.044, .082, .064)), C((s * .060, .205, -.185), (s * .059, .130, -.215), .034, .026), C((s * .059, .130, -.215), (s * .058, .055, -.200), .026, .023), E((s * .058, .046, -.184), (.029, .026, .040))], low, .02, .0018, cut=lambda x, y, z: .02 - y)
    legs(1, 'L'); legs(-1, 'R')
    piece('Tail', (0, .33, -.3)); mass([C((0, .335, -.245), (0, .310, -.360), .034, .048), C((0, .310, -.360), (0, .275, -.500), .052, .080), C((0, .275, -.500), (0, .270, -.640), .080, .066), C((0, .270, -.640), (0, .300, -.775), .064, .012)], two(rust, white, lambda x, y, z: -.625 - z + .5 * np.abs(x) * np.sin(np.arctan2(y - .27, x) * 5) * .6, .006), .05, .0080)

@animal('moose', 2.0)
def moose():
    coat, dark, pale = shade(0x6E4B36, 0x452C1E), shade(0x4A3226, 0x2E1E16), shade(0xB49C80, 0x8A745A); HORN = shade(0xDCC496, 0xA8895A); HOOF = 0x241A16
    piece('Body', (0, 0, 0), None)
    mass([E((0, 1.500, .300), (.250, .290, .310)), E((0, 1.330, .280), (.265, .290, .330)), E((0, 1.330, -.120), (.275, .280, .470)), E((0, 1.350, -.560), (.255, .265, .270)), E((0, 1.42, -.78), (.05, .09, .07))], two(coat, dark, lambda x, y, z: 1.17 - y, .06), .13, .0110)
    piece('Head', (0, 1.6, .62))
    mass([C((0, 1.520, .480), (0, 1.560, .860), .235, .180)], two(coat, dark, lambda x, y, z: 1.44 - y, .05), .05, .0120)
    mass([C((0, 1.400, .62), (0, 1.420, .92), .115, .085)], dark, .03, .0170, melt=.02)
    muz = two(coat, pale, lambda x, y, z: z - 1.375 - .25 * (1.45 - y), .03)
    mass([E((0, 1.590, 1.000), (.165, .165, .190)), C((0, 1.560, 1.080), (0, 1.480, 1.360), .135, .125), E((0, 1.460, 1.460), (.142, .125, .140)), E((0, 1.375, 1.490), (.120, .080, .110))], muz, .09, .0050)
    mirror(lambda s: mass([L((s * .068, 1.488, 1.582), (s * .5, 1, 0), (s * .45, 0, 1), (.030, .017, .016))], 0x2A1C18, .005))
    mass([C((-.055, 1.385, 1.602), (.055, 1.385, 1.602), .0075)], 0x3A241C, .004)
    mass([C((0, 1.40, 1.02), (0, 1.26, 1.03), .060, .055), C((0, 1.26, 1.03), (0, 1.12, 1.05), .055, .012)], dark, .03, .010)   # its bell
    eyes(.142, 1.640, 1.110, .0390, look=.95)
    def side(s):
        mass([L((s * .245, 1.700, .900), (s * .85, .38, -.18), (0, .1, 1), (.135, .062, .028))], two(coat, pale, lambda x, y, z: np.minimum(z - .905, .034 - np.abs(y - 1.70 - .45 * (np.abs(x) - .245))), .006), .02)
        tube([(s * .090, 1.720, .930), (s * .260, 1.780, .900), (s * .460, 1.800, .900)], [.050, .046, .052], HORN, k=.02)
        blade = [L((s * .690, 1.900, .900), (s * .80, .50, 0), (0, -.35, 1), (.330, .175, .034))]
        for (px, py, pz), (qx, qy, qz), r in (((.52, 1.95, .92), (.46, 2.10, .95), .034), ((.66, 2.02, .92), (.64, 2.16, .95), .036), ((.82, 2.06, .92), (.84, 2.20, .94), .036), ((.94, 2.03, .91), (1.05, 2.13, .92), .034), ((.94, 1.95, .90), (1.12, 1.98, .92), .034), ((.55, 1.80, .93), (.56, 1.72, 1.10), .032), ((.44, 1.80, .92), (.38, 1.74, 1.10), .030)): blade.append(C((s * px, py, pz), (s * (px + qx) / 2, (py + qy) / 2, (pz + qz) / 2), r, r * .8)); blade.append(C((s * (px + qx) / 2, (py + qy) / 2, (pz + qz) / 2), (s * qx, qy, qz), r * .8, r * .32))
        mass(blade, HORN, .05)
    mirror(side)
    def legs(s, n):
        low = two(two(coat, dark, lambda x, y, z: 1.17 - y, .06), pale, lambda x, y, z: .74 - y, .10)
        piece('LegF' + n, (s * .2, 1.2, .46)); mass([E((s * .190, 1.215, .430), (.110, .240, .165)), C((s * .190, 1.080, .440), (s * .185, .660, .460), .098, .068), E((s * .185, .650, .465), (.072, .080, .074)), C((s * .185, .650, .460), (s * .185, .180, .450), .064, .054)], low, .06, .0060); hoof(s * .185, .06, .450, .062, .120, .090, HOOF)
        piece('LegB' + n, (s * .2, 1.22, -.55)); mass([E((s * .190, 1.220, -.550), (.120, .270, .205)), C((s * .190, 1.060, -.510), (s * .185, .760, -.480), .118, .078), C((s * .185, .760, -.480), (s * .185, .580, -.620), .074, .060), C((s * .185, .580, -.620), (s * .185, .180, -.590), .060, .054)], low, .06, .0060); hoof(s * .185, .06, -.590, .062, .120, .090, HOOF)
    legs(1, 'L'); legs(-1, 'R')

@animal('reindeer', 1.75)
def reindeer():
    coat, mane, dark = shade(0x8E6A4C, 0x624430), shade(0xF0E6D2, 0xCFBD9C), shade(0x4E3A2C, 0x34251B); HORN = shade(0xDCC79E, 0xAC9060); HOOF = 0x241C1A
    piece('Body', (0, 0, 0), None)
    mass([E((0, 1.010, .330), (.215, .245, .260)), E((0, 1.000, -.040), (.225, .225, .380)), E((0, 1.030, -.400), (.215, .230, .230)), C((0, 1.06, .42), (0, 1.14, .56), .165, .150), E((0, 1.09, -.640), (.055, .085, .055))], two(coat, mane, lambda x, y, z: np.maximum(.855 - y, np.minimum(-.555 - z, .13 - np.hypot(x, y - 1.06))), .025), .10, .0100)
    piece('Head', (0, 1.12, .55))
    mass([C((0, 1.080, .470), (0, 1.260, .690), .165, .130), C((0, 1.260, .690), (0, 1.450, .830), .130, .105)], two(coat, mane, lambda x, y, z: (z - .50) - .72 * (y - 1.05) + .035 - .25 * np.abs(x), .02), .06, .0100)
    mass([C((0, 1.390, .835), (0, 1.270, .815), .072, .098), C((0, 1.270, .815), (0, 1.130, .775), .098, .058)], mane, .04, .0170, melt=.02)
    mass([E((0, 1.560, .930), (.140, .140, .150)), E((0, 1.500, 1.060), (.094, .086, .100)), E((0, 1.480, 1.150), (.080, .070, .075)), E((.06, 1.50, .98), (.07, .07, .07)), E((-.06, 1.50, .98), (.07, .07, .07))], two(coat, mane, lambda x, y, z: np.maximum(1.455 - y, z - 1.115 - .3 * np.abs(y - 1.49)), .010), .06, .0050)
    mass([C((-.024, 1.442, 1.205), (.024, 1.442, 1.205), .0045)], 0x4A2E22, .004)
    eyes(.112, 1.595, 1.035, .0330, look=.75)
    def side(s):
        mass([L((s * .205, 1.640, .895), (s * .92, .34, -.10), (0, .15, 1), (.100, .050, .024)), C((s * .10, 1.61, .90), (s * .14, 1.62, .90), .034)], two(coat, mane, lambda x, y, z: np.minimum(z - .903, .028 - np.abs(y - 1.64 - .37 * (np.abs(x) - .205))), .005), .02)
        tube([(s * .058, 1.660, .910), (s * .130, 1.790, .860), (s * .220, 1.920, .800), (s * .285, 2.040, .810), (s * .315, 2.125, .890)], [.030, .027, .023, .019, .011], HORN, k=.02)
        for p, q in (((s * .205, 1.900, .808), (s * .235, 2.060, .715)), ((s * .275, 2.020, .806), (s * .350, 2.130, .745)), ((s * .145, 1.810, .855), (s * .205, 1.900, .985)), ((s * .305, 2.09, .865), (s * .325, 2.135, .985)), ((s * .078, 1.700, .895), (s * .045, 1.740, 1.110))): tube([p, tuple((np.array(p) + q) / 2 + (0, .012, .010)), q], [.021, .017, .010], HORN, k=.015)
    mirror(side)
    # a red harness collar with a gold bell
    n = np.array([0, .60, .80]); c0 = np.array([0, 1.165, .600]); n /= np.linalg.norm(n); w = np.cross(n, (1, 0, 0))
    def ringd(x, y, z): v = (x - c0[0], y - c0[1], z - c0[2]); h = v[1] * n[1] + v[2] * n[2]; g = v[1] * w[1] + v[2] * w[2]; return smax(np.abs(np.hypot(x, g) - .1720) - .0110, np.abs(h) - .0250, .008)
    put(ringd, lambda x, y, z: mix(paint(len(x), 0xB8322A), 0xE2B040, 1.0 * (np.abs(np.abs((x * n[0] + (y - c0[1]) * n[1] + (z - c0[2]) * n[2])) - .0190) < .0035)), (-.20, .97, .42), (.20, 1.36, .80), .002)
    b0 = c0 - w * .195 if w[1] > 0 else c0 + w * .195; mass([E(tuple(b0 + (0, -.030, .012)), (.040, .040, .040))], lambda x, y, z: mix(paint(len(x), 0xE2B040), 0x6A4A14, 1.0 * ((np.abs(x) < .0045) & (y < b0[1] - .028))), .01, melt=.001)
    piece('ReindeerNose', (0, 1.505, 1.215), 'Head', 0x2A1E1A); mass([E((0, 1.512, 1.212), (.042, .034, .032))], 0x2A1E1A, .01)
    def legs(s, nn):
        low = two(coat, dark, lambda x, y, z: .52 - y, .07); fringe = lambda z: [tuft((s * .125 + .035 * math.sin(a), .165, z + .035 * math.cos(a)), (s * .125 + .056 * math.sin(a), .070, z + .056 * math.cos(a)), .022, mane, .008) for a in np.linspace(0, 2 * pi, 8)[:-1]]
        piece('LegF' + nn, (s * .13, .95, .38)); mass([E((s * .128, .955, .365), (.082, .170, .115)), C((s * .128, .840, .370), (s * .125, .530, .385), .070, .050), E((s * .125, .520, .388), (.053, .058, .054)), C((s * .125, .520, .385), (s * .125, .120, .375), .048, .042)], low, .05, .0045); fringe(.375); hoof(s * .125, .0, .375, .048, .085, .070, HOOF)
        piece('LegB' + nn, (s * .13, 1, -.4)); mass([E((s * .128, .985, -.400), (.092, .200, .155)), C((s * .128, .860, -.380), (s * .125, .600, -.350), .086, .060), C((s * .125, .600, -.350), (s * .125, .450, -.470), .058, .046), C((s * .125, .450, -.470), (s * .125, .120, -.430), .046, .042)], low, .05, .0045); fringe(-.430); hoof(s * .125, .0, -.430, .048, .085, .070, HOOF)
    legs(1, 'L'); legs(-1, 'R')

@animal('polarbear', 1.25)
def polarbear():
    fur, inn = shade(0xF6F0E2, 0xD2C6AC, .5), shade(0xD8B8A4, 0xB89680); CLAW, PAD = 0x3A302C, 0x3A2C2A
    piece('Body', (0, 0, 0), None)
    mass([E((0, .930, .360), (.330, .330, .340)), E((0, .850, -.030), (.375, .355, .460)), E((0, .930, -.440), (.355, .350, .360)), C((0, .97, .50), (0, 1.00, .74), .270, .225), E((0, .99, -.80), (.060, .060, .070))], fur, .16, .0130)
    piece('Head', (0, .97, .74))
    mass([C((0, .980, .660), (0, 1.010, .880), .225, .205), E((0, 1.040, .980), (.215, .200, .205)), E((.100, .985, 1.020), (.105, .095, .110)), E((-.100, .985, 1.020), (.105, .095, .110)), C((0, .975, 1.120), (0, .960, 1.230), .098, .080)], fur, .07, .0070)
    mass([E((0, 1.005, 1.302), (.046, .034, .030))], 0x2A2022, .01); mass([C((0, .985, 1.312), (0, .925, 1.306), .0045)], 0x4A3A38, .004); mirror(lambda s: tube([(0, .925, 1.306), (s * .025, .912, 1.292), (s * .048, .920, 1.262)], [.0045, .0045, .003], 0x4A3A38, k=.004))
    eyes(.092, 1.078, 1.160, .0270, look=.35)
    mirror(lambda s: mass([L((s * .155, 1.200, .930), (s * .35, 1, 0), (s * .15, 0, 1), (.066, .062, .034))], two(fur, inn, lambda x, y, z: np.minimum(z - .938, .038 - np.hypot(np.abs(x) - .158, y - 1.205)), .006), .02))
    def legs(s, n):
        def paw(x, z):
            for k in range(4): a = (k - 1.5) * .34; mass([E((x + .108 * math.sin(a) * 1.0, .056, z + .118 * math.cos(a)), (.042, .050, .052))], fur, .01, .002, cut=lambda X, Y, Z: -Y); mass([C((x + .132 * math.sin(a), .050, z + .160 * math.cos(a)), (x + .148 * math.sin(a), .020, z + .196 * math.cos(a)), .0125, .004)], CLAW, .004)
        piece('LegF' + n, (s * .2, .82, .4)); mass([E((s * .205, .800, .390), (.150, .250, .185)), C((s * .205, .640, .410), (s * .205, .380, .425), .148, .130), C((s * .205, .380, .425), (s * .205, .120, .425), .130, .122), E((s * .205, .070, .465), (.132, .070, .140))], fur, .06, .0090, cut=lambda x, y, z: -y); paw(s * .205, .465)
        piece('LegB' + n, (s * .21, .88, -.45)); mass([E((s * .215, .820, -.450), (.175, .300, .240)), C((s * .212, .600, -.450), (s * .210, .360, -.490), .170, .135), C((s * .210, .360, -.490), (s * .210, .120, -.460), .135, .125), E((s * .210, .070, -.420), (.132, .070, .145))], fur, .07, .0090, cut=lambda x, y, z: -y); paw(s * .210, -.420)
    legs(1, 'L'); legs(-1, 'R')

@animal('huskygrey', .72)
@animal('huskyblack', .72)
@animal('huskyred', .72)
@animal('huskywhite', .72)
@animal('dog', .72)
def dog():   # a husky
    grey, white = shade(*{'huskyblack': (0x3A3A40, 0x1E1E24), 'huskyred': (0xA8653A, 0x74401F), 'huskywhite': (0xE4DCCB, 0xBFB29A)}.get(KIND, (0x6C7078, 0x44484F))), shade(0xF6F1E6, 0xD6CBB8); PINK = 0xE8A79C; TEAM = KIND.startswith('husky')   # the kennel's four wear a harness
    piece('Body', (0, 0, 0), None)
    BODY = [E((0, .455, .130), (.112, .125, .130)), E((0, .450, -.040), (.105, .108, .180)), E((0, .465, -.200), (.106, .115, .115)), C((0, .49, .17), (0, .54, .25), .100, .090)]; mass(BODY, two(grey, white, lambda x, y, z: np.maximum(.435 + .10 * np.sin(z * 14 + 1) * .2 - y, z - .205 - .5 * np.abs(x) - .3 * (y - .46)), .010), .07, .0062)
    mass([C((0, .490, .205), (0, .400, .200), .070, .052)], white, .02, .0075, melt=.012)
    piece('Head', (0, .5, .22))
    def mask(x, y, z):   # white face, a grey cap that comes down between the eyes
        u = np.abs(x); return np.minimum(np.maximum(.640 - y - .25 * np.maximum(.028 - u, 0) * 12 * .2, .024 - np.hypot(u - .044, (y - .672) * .8)), z - .300)
    mass([C((0, .520, .200), (0, .590, .270), .096, .092), E((0, .640, .310), (.114, .100, .102)), E((.056, .608, .335), (.058, .052, .062)), E((-.056, .608, .335), (.058, .052, .062)), E((0, .612, .400), (.056, .048, .058)), C((0, .605, .420), (0, .602, .462), .042, .035)], two(grey, white, mask, .006), .035, .0030)
    mirror(lambda s: [tuft((s * .092, .615 - .012 * j, .300 - .012 * j), (s * (.146 - .010 * j), .575 - .026 * j, .285 - .012 * j), .028, white, .010) for j in range(3)])
    mass([E((0, .620, .492), (.0220, .0170, .0165))], 0x241C1E, .01); mirror(lambda s: tube([(0, .585, .482), (s * .014, .577, .476), (s * .028, .583, .462)], [.0026, .0026, .0018], 0x4A3230, k=.003)); mass([L((0, .562, .478), (0, -1, .35), (0, .35, 1), (.022, .0135, .006))], PINK, .004)
    eyes(.046, .668, .392, .0190, look=.35)
    mirror(lambda s: mass([L((s * .070, .745, .300), (s * .16, 1, -.05), (s * .22, 0, 1), (.076, .042, .018))], two(grey, white, lambda x, y, z: np.minimum(z - .304 - .12 * (np.abs(x) - .07), .024 - .38 * np.maximum(y - .73, 0) - np.abs(np.abs(x) - .070 - .16 * (y - .745))), .003), .01, cut=lambda x, y, z: .680 - y))
    piece('Collar', (0, .53, .235), 'Head'); n = np.array([0, .72, .69]); c0 = np.array([0, .545, .235]); w = np.array([0, .69, -.72])
    put(lambda x, y, z: smax(np.abs(np.hypot(x, (y - c0[1]) * w[1] + (z - c0[2]) * w[2]) - .1030) - .0055, np.abs((y - c0[1]) * n[1] + (z - c0[2]) * n[2]) - .0125, .004), 0xB23A30, (-.12, .44, .13), (.12, .65, .34), .002); mass([E((0, .468, .325), (.0150, .0165, .0050))], 0xE2B040, .004)
    def legs(s, nn):
        low = two(grey, white, lambda x, y, z: np.where(z > 0, .425, .345) - y, .010)
        def paw(z): return [E((s * .070, .038, z + .016), (.040, .030, .046))]
        piece('LegF' + nn, (s * .07, .4, .16)); mass([E((s * .072, .412, .150), (.046, .080, .060)), C((s * .070, .350, .155), (s * .070, .070, .160), .040, .033)] + paw(.166), low, .025, .0024, cut=lambda x, y, z: .01 - y)
        piece('LegB' + nn, (s * .08, .41, -.2)); mass([E((s * .076, .402, -.195), (.056, .105, .080)), C((s * .074, .320, -.185), (s * .072, .190, -.225), .046, .035), C((s * .072, .190, -.225), (s * .070, .070, -.205), .035, .032)] + paw(-.196), low, .025, .0024, cut=lambda x, y, z: .01 - y)
    legs(1, 'L'); legs(-1, 'R')
    if TEAM:   # webbing over the shoulders and round the ribs, a strap along each side back to the tug over the tail
        piece('Harness', (0, .46, 0))
        def shell(x, y, z):
            e = dist(BODY[0], x, y, z)
            for q in BODY[1:]: e = smin(e, dist(q, x, y, z), .07)
            return np.abs(e - .0120) - .0050
        web = {'huskygrey': 0xC23F32, 'huskyblack': 0xE2A32E, 'huskyred': 0x3F78B5, 'huskywhite': 0x3E8A5E}[KIND]
        for d in (lambda x, y, z: np.abs((z - .155) * .88 + (y - .46) * .47) - .0125, lambda x, y, z: np.abs(z + .020) - .0125, lambda x, y, z: np.maximum(np.abs(y - .475 - .10 * np.maximum(-z - .05, 0)) - .0105, np.maximum(z - .16, -.262 - z))):
            put(lambda x, y, z, d=d: smax(shell(x, y, z), d(x, y, z), .004), shade(web, {0xC23F32: 0x8C2820, 0xE2A32E: 0xA9741A, 0x3F78B5: 0x26517F}.get(web, 0x27613F), .4, 40), (-.16, .30, -.34), (.16, .62, .30), .002)
        for s in (1, -1): tube([(s * .100, .497, -.262), (s * .060, .512, -.335), (0, .505, -.372)], [.0065, .0060, .0070], web, k=.002)
        mass([E((0, .505, -.380), (.014, .012, .012))], 0x9A9EA4, .004)
    piece('Tail', (0, .52, -.3)); tl = curve([(0, .515, -.270), (0, .600, -.350), (0, .700, -.350), (0, .742, -.270), (0, .705, -.200)], 5); rr = np.interp(np.linspace(0, 1, len(tl)), [0, .2, .55, .85, 1], [.036, .050, .058, .042, .010]); mass([C(tuple(tl[i]), tuple(tl[i + 1]), rr[i], rr[i + 1]) for i in range(len(tl) - 1)], two(grey, white, lambda x, y, z: .055 - np.hypot(y - .635, z + .245) + .02, .010), .02, .0065)

@animal('hare', .40)
def hare():   # in its winter coat: Prop_hare, only its head turns
    fur, tip, pink = shade(0xF4EEE2, 0xCFC3AE, .5), shade(0x4A3E3A, 0x2E2624), shade(0xE8BBAA, 0xD09A88)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .125, -.075), (.095, .110, .125)), E((0, .140, .040), (.074, .090, .092)), E((.074, .088, -.085), (.044, .078, .088)), E((-.074, .088, -.085), (.044, .078, .088)), C((.050, .11, .080), (.050, .022, .100), .026, .020), C((-.050, .11, .080), (-.050, .022, .100), .026, .020), E((.050, .018, .112), (.022, .018, .032)), E((-.050, .018, .112), (.022, .018, .032)), E((.084, .020, -.010), (.027, .020, .062)), E((-.084, .020, -.010), (.027, .020, .062)), C((0, .17, .06), (0, .215, .105), .058, .050)], fur, .02, .0040, cut=lambda x, y, z: -y)
    mass([E((0, .150, -.215), (.044, .046, .042))], fur, .01, .006)
    piece('Head', (0, .22, .11))
    mass([E((0, .248, .140), (.068, .062, .070)), E((.030, .226, .168), (.036, .032, .038)), E((-.030, .226, .168), (.036, .032, .038)), E((0, .232, .192), (.026, .022, .024))], fur, .02, .0018)
    mass([E((0, .2435, .2150), (.0092, .0070, .0065))], 0xD88A80, .005); mass([C((0, .238, .2155), (0, .2290, .2150), .0013)], 0x8A5A50, .002); mirror(lambda s: tube([(0, .2290, .2150), (s * .006, .2265, .2125), (s * .013, .2290, .2060)], [.0013, .0013, .001], 0x8A5A50, k=.002))
    eyes(.0445, .262, .184, .0135, look=.75)
    def ear(s): mass([L((s * .036, .385, .110), (s * .13, 1, -.10), (s * .25, 0, 1), (.098, .026, .012))], two(two(fur, tip, lambda x, y, z: y - .447, .006), pink, lambda x, y, z: np.minimum(z - .114 + .10 * (y - .385), .013 - np.abs(np.abs(x) - .036 - .13 * (y - .385)) - .10 * np.maximum(y - .40, 0)), .002), .01, cut=lambda x, y, z: .285 - y)
    mirror(ear)

@animal('bullfinch', .125)
@animal('bird', .125)
def bird():   # a round little tit: grey back, black cap, white cheeks, a warm belly (Prop_bird)
    back, cap_, white, warm = shade(0x7E8C9A, 0x586674), shade(0x2E2C32, 0x1C1A20), shade(0xF8F2E6, 0xDCD0BC), shade(0xE8B878, 0xC88E4C); LEG = 0x4A3A34
    if KIND == 'bullfinch': back, white, warm = shade(0x8E8C94, 0x66646E), shade(0xDC7466, 0xB84E44), shade(0xDC7466, 0xB84E44)   # the ones on the road's feeders
    piece('Body', (0, 0, 0), None)
    mass([E((0, .0690, .0050), (.0400, .0400, .0480)), E((0, .0780, -.0220), (.0310, .0290, .0360)), C((0, .085, .018), (0, .100, .030), .031, .027)], two(back, warm, lambda x, y, z: .0820 - y + .55 * (z - .005) - .10 * np.abs(x), .003), .02, .0010)
    mirror(lambda s: [mass([C((s * .0145, .036, .004), (s * .0150, .004, .006), .0024)], LEG, .002), mass([C((s * .0150, .0030, .004), (s * .0150 + dx, .0028, z), .0022, .0015) for dx, z in ((0, .022), (.008, .019), (-.008, .019), (0, -.009))], LEG, .002)])
    piece('Head', (0, .1, .04))
    mass([E((0, .1200, .0400), (.0330, .0310, .0320))], two(two(white, cap_, lambda x, y, z: y - .1260 - .12 * (z - .04), .0015), cap_, lambda x, y, z: np.minimum(.1075 - y, z - .050), .002), .01, .0006)
    mass([C((0, .1170, .0680), (0, .1155, .0835), .0062, .0012)], 0x3A322E, .002); eyes(.0195, .1265, .0640, .0052, look=.7)
    piece('Tail', (0, .06, -.06)); mass([L((x, .0640, -.0900), (x * 4, .06, -1), (0, 1, .1), (.0400, .0095, .0035)) for x in (0, .0060, -.0060)], two(back, cap_, lambda x, y, z: -.100 - z, .004), .004)
    for s, n in ((-1, 'L'), (1, 'R')):
        piece('Wing' + n, (s * .04, .09, 0)); mass([L((s * .0410, .0800, -.0140), (0, -.28, -1), (s, .28, 0), (.0460, .0240, .0080)), L((s * .0400, .0740, -.0360), (0, -.18, -1), (s, .2, 0), (.0340, .0110, .0060))], lambda x, y, z: mix(two(back, cap_, lambda x, y, z: -.034 - z + .3 * (.07 - y), .004)(x, y, z), 0xF4EDE0, 1.0 * (np.abs(z + .012 + .5 * (y - .08)) < .0024)), .006)

@animal('pigeon', .27)
def pigeon():   # a plump town pigeon: slate head, green and violet neck, two dark bars on a pale wing (Prop_pigeon)
    grey, pale, slate, dark = shade(0x8D95A3, 0x6E7686), shade(0xB4BAC4, 0x959DAB), shade(0x5F6878, 0x474F5E), shade(0x3A3E48, 0x2A2D36); LEG = 0xC9675C
    neck = two(shade(0x4E8573, 0x376A66), shade(0x7F5E88, 0x614870), lambda x, y, z: .176 - y + .25 * np.abs(x), .008)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .125, -.005), (.066, .060, .100)), E((0, .134, .048), (.060, .062, .058)), E((0, .134, -.085), (.040, .034, .060)), C((0, .168, .066), (0, .212, .084), .041, .029)], two(grey, neck, lambda x, y, z: y - .158 + .30 * (z - .06), .006), .03, .0014)
    mirror(lambda s: [mass([C((s * .026, .080, .004), (s * .029, .008, .008), .0085, .0060)], LEG, .004), mass([C((s * .029, .0065, .006), (s * .029 + dx, .0060, z), .0058, .0040) for dx, z in ((0, .046), (.018, .038), (-.018, .038), (0, -.020))], LEG, .004)])
    piece('Head', (0, .212, .084))
    mass([E((0, .236, .092), (.031, .031, .035)), C((0, .205, .082), (0, .225, .088), .029, .029)], two(slate, neck, lambda x, y, z: .214 - y, .005), .015, .0010)
    mass([C((0, .232, .121), (0, .2255, .149), .0085, .0032)], 0x4A4246, .003); mass([E((s * .0045, .2395, .1265), (.0055, .0048, .0070)) for s in (1, -1)], 0xEFE8DC, .003); eyes(.0225, .2430, .1080, .0072, look=1.1)
    piece('Tail', (0, .132, -.110)); mass([L((x, .1280, -.1700), (x * 3.5, -.06, -1), (0, 1, .06), (.0700, .0200, .0060)) for x in (0, .0150, -.0150)], two(grey, dark, lambda x, y, z: -.198 - z, .005), .006)
    for s, n in ((-1, 'L'), (1, 'R')):
        piece('Wing' + n, (s * .060, .155, .030)); bars = lambda x, y, z: np.minimum(np.abs(z + .052 + .35 * (y - .13)), np.abs(z + .086 + .35 * (y - .13))) - .0068
        mass([L((s * .0600, .1360, -.0300), (s * -.16, -.10, -1), (s, .30, 0), (.0950, .0450, .0140)), L((s * .0440, .1330, -.1050), (s * -.16, -.02, -1), (s, .30, 0), (.0850, .0190, .0100))], two(two(pale, dark, lambda x, y, z, b=bars: -b(x, y, z), .003), dark, lambda x, y, z: -.122 - z, .006), .012)

@animal('crow', .36)
def crow():   # a sleek crow, blue in the sheen of its back, with a stout bill (Prop_crow)
    black, sheen = shade(0x2B2B33, 0x1D1D24), shade(0x3C4256, 0x2A2D3C); LEG = 0x26242A; coat = two(black, sheen, lambda x, y, z: y - .200, .02)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .176, -.010), (.072, .066, .125)), E((0, .192, .060), (.062, .064, .066)), E((0, .178, -.115), (.042, .036, .070)), C((0, .225, .084), (0, .268, .108), .046, .037)], coat, .035, .0022)
    mirror(lambda s: [mass([C((s * .032, .130, .000), (s * .034, .060, -.006), .0200, .0095), C((s * .034, .062, -.006), (s * .036, .008, .006), .0080, .0065)], LEG, .010), mass([C((s * .036, .0070, .004), (s * .036 + dx, .0065, z), .0065, .0042) for dx, z in ((0, .054), (.022, .044), (-.022, .044), (0, -.030))], LEG, .004)])
    piece('Head', (0, .268, .108))
    mass([E((0, .294, .120), (.039, .038, .046)), C((0, .258, .104), (0, .280, .112), .037, .037), E((0, .288, .152), (.022, .022, .026))], coat, .018, .0014)
    mass([C((0, .2895, .160), (0, .2850, .205), .0165, .0110), C((0, .2850, .205), (0, .2740, .232), .0110, .0035)], 0x1E1C20, .008); eyes(.0290, .3020, .1400, .0085, look=1.0)
    piece('Tail', (0, .184, -.150)); mass([L((x, .1760, -.2300), (x * 3, -.08, -1), (0, 1, .08), (.0950, .0230, .0070)) for x in (0, .0190, -.0190)], coat, .007)
    for s, n in ((-1, 'L'), (1, 'R')):
        piece('Wing' + n, (s * .066, .212, .040)); mass([L((s * .0650, .1900, -.0400), (s * -.16, -.12, -1), (s, .30, 0), (.1200, .0520, .0150)), L((s * .0460, .1820, -.1450), (s * -.14, -.05, -1), (s, .30, 0), (.1150, .0230, .0110))], two(sheen, black, lambda x, y, z: -.070 - z, .015), .014)

# ---- the pet shop's (scripts/pet_shop.gd): puppies, bunnies and kittens in three coats each, kept small and round
def small(f, size, kinds): return [ANIMALS.__setitem__(k, (lambda k=k: f(k), size)) for k in kinds]
PINK_ = 0xE6A89C
def dim(h, k=.82): return sum(int((h >> b & 255) * k) << b for b in (16, 8, 0))
def paws(s, n, x, zf, zb, top, r, col, thigh):   # four short legs, hinged at shoulder and hip
    piece('LegF' + n, (s * x, top, zf)); mass([E((s * x, top - .004, zf - .004), (r * 1.25, r * 1.7, r * 1.45)), C((s * x, top - .03, zf), (s * x, r * 1.3, zf + .002), r * 1.08, r), E((s * x, r * .82, zf + r * .55), (r * 1.18, r * .86, r * 1.45))], col, .014, .0013, cut=lambda X, Y, Z: -Y)
    piece('LegB' + n, (s * x, top, zb)); mass([E((s * x * 1.06, top - .012, zb + .006), (r * 1.35 * thigh, r * 2.0 * thigh, r * 1.9 * thigh)), C((s * x, top - .04, zb - .004), (s * x, r * 1.3, zb - .006), r * 1.1, r), E((s * x, r * .82, zb + r * .5), (r * 1.18, r * .86, r * 1.55))], col, .014, .0013, cut=lambda X, Y, Z: -Y)
def puppy(kind):
    base, dk, pale = {'pup_gold': (0xDDA25A, 0xB0763A, 0xF6E4C4), 'pup_brown': (0x7A5036, 0x553622, 0xD9A878), 'pup_spot': (0xF7F1E6, 0xDACDB8, 0xFBF7EF)}[kind]
    fur, lite, ear_ = shade(base, dk), shade(pale, dim(pale, .86)), shade(*((0xB87C40, 0x8E5A2A) if kind == 'pup_gold' else (0x553424, 0x3C2418) if kind == 'pup_brown' else (0x4A3A34, 0x30241F)))
    patch = lambda x, y, z: np.maximum(.072 - np.hypot(np.hypot(x - .030, y - .205), z + .045), .045 - np.hypot(np.hypot(x + .045, y - .190), z + .140))
    body = two(fur, ear_, patch, .004) if kind == 'pup_spot' else fur
    piece('Body', (0, 0, 0), None)
    mass([E((0, .148, .060), (.066, .070, .072)), E((0, .140, -.018), (.068, .072, .092)), E((0, .148, -.090), (.064, .068, .064)), C((0, .180, .075), (0, .222, .108), .054, .050)], two(body, lite, lambda x, y, z: (.112 - y) if kind != 'pup_spot' else y * 0 - 1, .006), .040, .0030)
    mass([C((0, .176, .116), (0, .128, .112), .034, .026)], lite, .015, .0034, melt=.008)
    piece('Head', (0, .215, .105))
    blaze = lambda x, y, z: np.maximum(.047 - np.hypot(x * 1.15, y - .238), .013 + .10 * np.maximum(.290 - y, 0) - np.abs(x)) if kind != 'pup_spot' else y * 0 - 1
    face = two(fur, lite, lambda x, y, z: np.minimum(blaze(x, y, z), z - .150), .004)
    spot = two(face, ear_, lambda x, y, z: .034 - np.hypot(np.hypot(x - .040, y - .288), z - .190), .003) if kind == 'pup_spot' else face
    mass([E((0, .280, .140), (.084, .077, .078)), E((.036, .252, .168), (.044, .039, .046)), E((-.036, .252, .168), (.044, .039, .046)), E((0, .246, .214), (.038, .030, .036))], spot, .026, .0016)
    mass([E((0, .2610, .2490), (.0165, .0120, .0105))], 0x2A1E1C, .006); mirror(lambda s: tube([(0, .2440, .2510), (s * .010, .2335, .2470), (s * .024, .2385, .2330)], [.0020, .0020, .0013], 0x4A302A, k=.002))
    mass([E((0, .2280, .2400), (.0110, .0052, .0100))], PINK_, .004)
    eyes(.0385, .288, .2030, .0155, look=.35)
    if kind == 'pup_brown': mirror(lambda s: mass([E((s * .036, .3130, .1960), (.0095, .0070, .0070))], lite, .004, melt=.004))
    def ear(s):
        piece('Ear' + 'RL'[s > 0], (s * .066, .326, .128), 'Head'); mass([L((s * .0900, .2790, .1330), (s * .34, -1, .10), (s, .30, .12), (.0600, .0330, .0125)), C((s * .062, .326, .128), (s * .080, .310, .130), .0150, .0170)], ear_, .016, .0014)
    mirror(ear)
    piece('Collar', (0, .205, .098), 'Head'); n = np.array([0, .78, .62]); c0 = np.array([0, .205, .096]); w = np.array([0, .62, -.78])
    put(lambda x, y, z: smax(np.abs(np.hypot(x, (y - c0[1]) * w[1] + (z - c0[2]) * w[2]) - .0570) - .0042, np.abs((y - c0[1]) * n[1] + (z - c0[2]) * n[2]) - .0085, .003), {'pup_gold': 0xB9372F, 'pup_brown': 0x4E8FB8, 'pup_spot': 0x4E9A6A}[kind], (-.07, .14, .02), (.07, .27, .17), .002)
    mass([E((0, .164, .146), (.0100, .0110, .0045))], 0xE2B84C, .003)
    sock = lite if kind != 'pup_spot' else fur
    low = two(fur, sock, lambda x, y, z: .045 - y, .005); paws(1, 'L', .042, .070, -.090, .120, .0215, low, 1.0); paws(-1, 'R', .042, .070, -.090, .120, .0215, low, 1.0)
    piece('Tail', (0, .178, -.140)); tube([(0, .172, -.128), (0, .200, -.170), (0, .240, -.190), (0, .272, -.184)], [.0190, .0175, .0140, .0060], two(fur, lite, lambda x, y, z: y - .246, .004), melt=.004)
small(puppy, .34, ('pup_gold', 'pup_brown', 'pup_spot'))

def bunny(kind):
    base, dk = {'bun_white': (0xF7F2E8, 0xDCD0BE), 'bun_tan': (0xBE9468, 0x94693F), 'bun_grey': (0x9A9CA4, 0x737680)}[kind]; fur, lite, pink = shade(base, dk), shade(0xFBF6EC, 0xE6DCCB), shade(0xEDBDB0, 0xD79C8E)
    belly = two(fur, lite, lambda x, y, z: .060 - y, .010)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .088, -.050), (.072, .080, .088)), E((0, .085, .030), (.056, .064, .068)), C((0, .110, .050), (0, .135, .075), .042, .038)], belly, .035, .0032)
    mass([E((0, .088, -.146), (.030, .030, .028))], lite, .008, .0040)
    piece('Head', (0, .130, .070))
    mass([E((0, .170, .096), (.053, .050, .058)), E((.022, .153, .126), (.027, .024, .028)), E((-.022, .153, .126), (.027, .024, .028)), E((0, .160, .144), (.018, .015, .016))], two(fur, lite, lambda x, y, z: np.minimum(.026 - np.hypot(x, (y - .148) * .9), z - .120), .004), .016, .0016)
    mass([E((0, .1690, .1590), (.0070, .0052, .0045))], 0xD88A80, .003); mass([C((0, .1650, .1600), (0, .1570, .1585), .0011)], 0x8A5A50, .002); mirror(lambda s: tube([(0, .1570, .1585), (s * .005, .1535, .1560), (s * .011, .1550, .1510)], [.0011, .0011, .0008], 0x8A5A50, k=.002))
    eyes(.0375, .184, .1230, .0118, look=.75)
    def ear(s):
        piece('Ear' + 'RL'[s > 0], (s * .020, .208, .084), 'Head'); mass([L((s * .0280, .2740, .0740), (s * .12, 1, -.12), (s * .18, 0, 1), (.0720, .0205, .0095))], two(fur, pink, lambda x, y, z: np.minimum(z - .0785 + .12 * (y - .274), .0110 - np.abs(np.abs(x) - .0280 - .12 * (y - .274))), .0025), .010, .0010)
    mirror(ear)
    for s, n in ((1, 'L'), (-1, 'R')):
        piece('LegF' + n, (s * .030, .062, .058)); mass([C((s * .030, .062, .056), (s * .030, .016, .066), .0185, .0140), E((s * .030, .0120, .076), (.0155, .0125, .0230))], lite if kind != 'bun_white' else fur, .010, .0012, cut=lambda X, Y, Z: -Y)
        piece('LegB' + n, (s * .050, .070, -.050)); mass([E((s * .054, .064, -.052), (.030, .052, .056)), E((s * .052, .0140, -.020), (.0195, .0145, .0480))], fur, .016, .0020, cut=lambda X, Y, Z: -Y)
small(bunny, .30, ('bun_white', 'bun_tan', 'bun_grey'))

def kitten(kind):
    base, dk, stripe = {'kit_ginger': (0xE8A052, 0xC27A30, 0xB4641E), 'kit_grey': (0x6A6E7A, 0x4C505B, 0x3E414B), 'kit_cream': (0xF6EEE0, 0xDCCFBA, 0xCB8C4E)}[kind]; fur, lite, st_ = shade(base, dk), shade(0xFBF5EA, 0xE4DAC8), shade(stripe, dim(stripe, .8))
    bands = lambda x, y, z: np.minimum((np.sin(z * 150 + y * 50) - .45) * .01, y - .135)
    coat = two(fur, st_, bands, .0015) if kind != 'kit_cream' else two(fur, st_, lambda x, y, z: .055 - np.hypot(np.hypot(x + .02, y - .175), z + .05), .004)
    piece('Body', (0, 0, 0), None)
    mass([E((0, .125, .048), (.046, .050, .056)), E((0, .120, -.018), (.048, .052, .078)), E((0, .124, -.078), (.047, .050, .050)), C((0, .145, .065), (0, .170, .090), .038, .034)], two(coat, lite, lambda x, y, z: .096 - y, .006), .032, .0024)
    piece('Head', (0, .168, .085))
    top = two(fur, st_, lambda x, y, z: np.minimum(.0045 - np.abs(np.abs(x) - .014), y - .232), .0015) if kind != 'kit_cream' else two(fur, st_, lambda x, y, z: .028 - np.hypot(x - .035, y - .240), .003)
    mass([E((0, .214, .112), (.063, .056, .056)), E((.024, .194, .140), (.029, .024, .026)), E((-.024, .194, .140), (.029, .024, .026)), E((0, .196, .156), (.020, .016, .016))], two(top, lite, lambda x, y, z: np.minimum(.032 - np.hypot(x, (y - .190) * 1.1), z - .140), .003), .018, .0012)
    mass([E((0, .2050, .1715), (.0070, .0050, .0045))], 0xDE8E84, .003); mirror(lambda s: tube([(0, .1990, .1725), (s * .006, .1940, .1700), (s * .014, .1965, .1640)], [.0012, .0012, .0008], 0x6A4438, k=.002))
    eyes(.0285, .2200, .1560, .0125, look=.35)
    def ear(s): mass([L((s * .0420, .2620, .1050), (s * .24, 1, -.04), (s * .22, 0, 1), (.0360, .0250, .0100))], two(fur, shade(0xEDBDB0, 0xD79C8E), lambda x, y, z: np.minimum(z - .1080, .0125 - .30 * np.maximum(y - .255, 0) - np.abs(np.abs(x) - .0420 - .24 * (y - .262))), .0025), .008)
    mirror(ear)
    low = two(coat, lite, lambda x, y, z: .032 - y, .004); paws(1, 'L', .029, .058, -.074, .100, .0150, low, 1.0); paws(-1, 'R', .029, .058, -.074, .100, .0150, low, 1.0)
    piece('Tail', (0, .145, -.118)); tube([(0, .138, -.110), (0, .160, -.150), (0, .205, -.172), (0, .250, -.160)], [.0130, .0125, .0115, .0070], coat, melt=.003)
small(kitten, .26, ('kit_ginger', 'kit_grey', 'kit_cream'))

def perched(kind):   # a cage bird or the shop's macaw, feet on y 0 (the perch), made at one size and scaled
    K = 2.05 if kind == 'macaw' else 1.0
    coat, back, head, wing, tip, bill = {'budgie_green': (0x5AB06A, 0x3F8E54, 0xF2D25A, 0x3F8E54, 0x3F7FB8, 0xE8A13A), 'budgie_white': (0xF4F0E6, 0xE0D9CA, 0xF8F4EA, 0xE4DED0, 0xCFC8B8, 0xE8A13A), 'macaw': (0xD0382E, 0xA02820, 0xD0382E, 0xE9B53E, 0x2F6FB0, 0x3A3434)}[kind]
    v = lambda *q: tuple(a * K for a in q); sh = lambda h: shade(h, dim(h, .78), .4)
    piece('Body', (0, 0, 0), None)
    mass([E(v(0, .055, 0), v(.036, .050, .037)), E(v(0, .085, .004), v(.032, .034, .032))], two(sh(coat), sh(back), lambda x, y, z: -z - .006 * K, .006), .02 * K, .0016 * K)
    mirror(lambda s: mass([E(v(s * .013, .006, .008), v(.0080, .0070, .0130))], 0x6A5E58, .004))
    piece('Head', v(0, .100, .006))
    face = two(sh(head), sh(0xF6EEDF), lambda x, y, z: np.minimum(.017 * K - np.hypot(np.abs(x) - .022 * K, y - .124 * K), z - .008 * K) if kind == 'macaw' else y * 0 - 1, .002)
    mass([E(v(0, .124, .010), v(.031, .030, .031))], face, .01, .0010 * K)
    mass([C(v(0, .124, .037), v(0, .117, .0475), .0088 * K, .0058 * K), C(v(0, .117, .0475), v(0, .107, .0455), .0058 * K, .0022 * K)], bill, .004 * K); eyes(.0170 * K, .130 * K, .0315 * K, .0052 * K, look=.9)
    if kind == 'budgie_white': [tube([v(0, .150, .008 - .008 * j), v(0, .168, .002 - .012 * j), v(0, .180 - .006 * j, -.010 - .014 * j)], [.0050, .0045, .0018], 0xF2C53A) for j in range(3)]
    L_ = .135 if kind == 'macaw' else .075
    piece('Tail', v(0, .040, -.026)); mass([L(v(0, .040 - L_ * .46, -.030 - L_ * .24), (0, -1, -.45), (0, -.45, 1), v(L_ * .56, .0125, .0055))], two(sh(back), sh(tip), lambda x, y, z: (.040 - L_ * .5) * K - y, .004), .006)
    for s, n in ((1, 'L'), (-1, 'R')):
        piece('Wing' + n, v(s * .030, .088, .002)); mass([L(v(s * .0375, .056, -.006), (s * -.10, -1, -.30), (s, -.05, .1), v(.046, .0235, .0078))], two(sh(wing), sh(tip), lambda x, y, z: .046 * K - y, .004), .006, .0008 * K)
for k_ in ('budgie_green', 'budgie_white', 'macaw'): ANIMALS[k_] = ((lambda k=k_: perched(k)), .30 if k_ == 'macaw' else .16)

@animal('fish', .10)
def fish():   # a white one: the tank gives each its colour (scripts/pet_shop.gd)
    w = shade(0xFFFFFF, 0xD8D8D8, .35, 30); fin = shade(0xF0F0F0, 0xC8C8C8, .4, 40)
    piece('Head', (0, 0, 0), None)
    mass([E((0, 0, .004), (.0150, .0270, .0450)), C((0, 0, -.03), (0, 0, -.05), .012, .006)], two(w, fin, lambda x, y, z: np.sin(z * 150) * .004 - .003, .001), .012, .0004)
    mass([L((0, .0270, -.004), (0, .25, -1), (1, 0, 0), (.0260, .0120, .0028))], fin, .004); mirror(lambda s: mass([L((s * .0170, -.006, .004), (s * .8, -.35, -1), (s * .3, 1, 0), (.0150, .0075, .0020))], fin, .004))
    eyes(.0118, .0060, .0300, .0048, look=2.5); mass([C((-.004, -.005, .0475), (.004, -.005, .0475), .0016)], 0xB08A80, .001)
    mass([L((0, .0130, -.0640), (0, .75, -1), (1, 0, 0), (.0230, .0100, .0028)), L((0, -.0130, -.0640), (0, -.75, -1), (1, 0, 0), (.0230, .0100, .0028))], fin, .008)

# ---------------------------------------------------------------- meshed piece by piece, baked onto one map, set on the joints
def export():
    global S
    f, S = ANIMALS[KIND]; f(); bpy.ops.wm.read_factory_settings(use_empty=True); his, los = {}, {}; vox = VOX
    for n, (_, _, a_, b_, flat) in PIECES.items():
        ps = PARTS[a_:b_]; lo = np.min([[p[2][0], p[2][2], p[2][4]] for p in ps], 0) - .02; hi = np.max([[p[2][1], p[2][3], p[2][5]] for p in ps], 0) + .02
        clay.LO = lo; clay.N = np.ceil((hi - lo) / vox / clay.B).astype(int) * clay.B; mesh(n, ps); his[n] = bpy.data.objects[n]
    if HI: bpy.ops.object.select_all(action='SELECT'); [setattr(o, 'scale', (S,) * 3) for o in his.values()]; bpy.ops.wm.save_as_mainfile(filepath=OUTGLB); return
    total = sum(len(o.data.polygons) for o in his.values()); TRIS, RES = 1200 if KIND == 'fish' else 7000 if KIND in ('budgie_green', 'budgie_white', 'macaw') else 8000 if KIND in ('pigeon', 'crow') else 12000 if KIND[:4] in ('pup_', 'bun_', 'kit_') else 16000 if KIND in ('hare', 'bird', 'bullfinch') else 30000, 256 if KIND == 'fish' else 512 if KIND in ('budgie_green', 'budgie_white', 'macaw', 'bird', 'bullfinch', 'pigeon', 'crow') else 1024
    img = {k: bpy.data.images.new(k, RES, RES) for k in ('Tex', 'Nrm')}; img['Nrm'].colorspace_settings.name = 'Non-Color'
    mat = bpy.data.materials.new('Fur'); mat.use_nodes = True; nt = mat.node_tree; bs = nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = .85; tx = {}
    for k in img: tx[k] = nt.nodes.new('ShaderNodeTexImage'); tx[k].image = img[k]
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tx['Tex'].outputs['Color'], bs.inputs['Base Color']); nt.links.new(tx['Nrm'].outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bs.inputs['Normal'])
    for n, h in his.items():
        l = h.copy(); l.data = h.data.copy(); bpy.context.collection.objects.link(l); h.name = 'Hi_' + n; l.name = n; bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = l; l.select_set(True)
        m = l.modifiers.new('d', 'DECIMATE'); m.ratio = max(TRIS / 2 / total, 150 / len(h.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        l.data.materials.clear(); l.data.color_attributes.remove(l.data.color_attributes['Col']); l.data.uv_layers.new(name='UV'); los[n] = l
        if PIECES[n][4] is None: l.data.materials.append(mat)
        else: fm = bpy.data.materials.new(n); fm.use_nodes = True; c = rgb(PIECES[n][4]); fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*c, 1); fm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .4; l.data.materials.append(fm)
    baked = [n for n in los if PIECES[n][4] is None]; bpy.ops.object.select_all(action='DESELECT')
    for n in baked: los[n].select_set(True); bpy.context.view_layer.objects.active = los[n]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=5 / RES); bpy.ops.object.mode_set(mode='OBJECT')
    uv = los['Head'].data.uv_layers['UV'].data; q = np.empty(len(uv) * 2, np.float32); uv.foreach_get('uv', q); uv.foreach_set('uv', q * 1.7)   # the face gets more of the map
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=False, margin_method="FRACTION", margin=5 / RES); bpy.ops.object.mode_set(mode='OBJECT')
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.device = 'CPU'; bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = .006; bk.max_ray_distance = .024; bk.margin = 2; bk.use_clear = False
    for n in baked:
        h = his[n]; t = h.data.materials[0].node_tree; b = t.nodes['Principled BSDF']; t.links.new(b.inputs['Base Color'].links[0].from_socket, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
        bpy.ops.object.select_all(action='DESELECT'); h.select_set(True); los[n].select_set(True); bpy.context.view_layer.objects.active = los[n]
        for k, kind in (('Tex', 'EMIT'), ('Nrm', 'NORMAL')): nt.nodes.active = tx[k]; bpy.ops.object.bake(type=kind)
    for h in his.values(): bpy.data.objects.remove(h)
    for i in img.values(): i.file_format = 'PNG'; i.pack()
    root = bpy.data.objects.new(('Prop_' if KIND in ('hare', 'bird', 'bullfinch', 'pigeon', 'crow') else 'Animal_') + KIND, None); bpy.context.collection.objects.link(root); wp = {n: Vector((p[1][0], -p[1][2], p[1][1])) for n, p in PIECES.items()}
    for n, l in los.items():
        me = l.data; me.transform(__import__('mathutils').Matrix.Scale(S, 4)); me.transform(__import__('mathutils').Matrix.Translation(-wp[n])); me.name = n; par = PIECES[n][0]
        l.parent = los[par] if par else root; l.location = wp[n] - (wp[par] if par else Vector())
    bpy.ops.export_scene.gltf(filepath=OUTGLB, export_format='GLB', export_image_format='WEBP', export_image_quality=88, export_yup=True, export_animations=False)
    print('built', KIND, sum(len(l.data.polygons) for l in los.values()), 'tris', round(time.time() - clay.t0), 's', flush=True)
export()
