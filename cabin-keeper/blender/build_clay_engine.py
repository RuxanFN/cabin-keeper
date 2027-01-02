"""
The engine bay of the keeper's pickup in clay (Kevin, 2027-01-01: "one-to-one with the actual truck"): a 1981 half-ton's 4.9 litre straight six,
laid out as in the real one. Driver's side (-X): plugs, coil, distributor, fuel pump, oil filter, power steering, brake booster, washer bottle.
Passenger's side (+X): both manifolds, the one-barrel carburettor under its air cleaner, alternator, starter, battery, heater blower.

  blender.exe -b --factory-startup --python build_clay_engine.py [-- --out <dir>] [--draft]     (about 4 minutes; --draft skips the bake)

Writes data/clay_engine.blend, which build_car.py puts in the truck (rebuild that after this). Metres in the truck's own place: Z up, front +Y,
ground at z -.03. Everything keeps inside BAY and under LID, or the shut hood cuts it. What car_fix.gd and car_parts.gd move has its own origin:
  Fan          turns round its local Y.            AirLid    the air cleaner's lid with its wing nut, lifts straight up.
  LeadOn       the third plug's lead, fitted; LeadBoot is its loose boot (local +Z runs out of the plug along the lead).
  BattClamp    the red clamp, its origin in the middle of the battery's post, turns round Z. Wrench: its jaw at the origin, the handle along +Y.
  Ice0..Ice4   lumps of ice in the carburettor's mouth.
"""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)) if '__file__' in globals() else ENGINE_HERE
sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, 'data')
DRAFT = '--draft' in A or globals().get('ENGINE_DRAFT', False)

BLUE, BLUE_D, ALU, ALU_D, CAST, RUST = 0x2F6DB0, 0x1E4C82, 0xA9AAA4, 0x74767A, 0x7A6A5E, 0x8A5A42
BLACK, SOFT, COAL, CREAM, RED, GOLD = 0x2B2A2C, 0x3A393B, 0x46474B, 0xEADFC4, 0xB23A2C, 0xC79A48
BOOT, YELLOW, WASH, IRON, ICE, STEEL = 0xC8562E, 0xE0B040, 0x7FB4D0, 0x4A4744, 0xCFE6F2, 0xC4C5C1
BAY, LID = (.62, .70, 1.66, .41), 1.084          # half width, rear y, front y, lowest z; and how high anything may stand
YC = [1.365 - i * .1 for i in range(6)]          # the cylinders, number 1 at the front
LEAD = 2                                         # the plug whose lead comes off (number 3)
CRANK, PUMP, ALT, PS = (0, .635), (0, .765), (.185, .815), (-.185, .775)   # the pulleys' middles (x, z)
CARB = (.190, 1.105)
POST = (.535, 1.365, .945)                       # the battery's red post: where BattClamp sits
blue = lumpy(BLUE, BLUE_D, .35, 34); cast = lumpy(CAST, 0x54483F, .5, 60); alu = lumpy(ALU, ALU_D, .4, 55)

def along_y(c, x, y, z): return c.at((x, y, z), ax=-90)      # local z then runs forward (+Y)
def out_x(c, x, y, z, s=1): return c.at((x, y, z), ay=90 * s)   # local z runs out to +X (s 1) or -X (s -1)
def bolt(c, p, n='z', r=.0075, h=.006, col=STEEL):
    w = {'z': c.at(p), 'y': c.at(p, ax=-90), 'x': c.at(p, ay=90), '-x': c.at(p, ay=-90)}[n]
    with w: c.cyl((0, 0, -.002), r, h + .002, col, .002, k=.0012)
def clip(c, p, r, ax): c.torus(p, r, .0030, STEEL, axis=ax, k=.001)   # a hose clamp


def block(c):   # the iron: pan, block, head, rocker cover, and what hangs on the driver's side
    c.box((0, 1.115, .560), (.224, .610, .060), BLACK, .012)   # the pan: shallow over the axle
    c.box((0, .930, .445), (.205, .225, .140), BLACK, .035, k=.02)                                                            # and its deep end
    c.cyl((.0, .90, .436), .012, .012, STEEL, .002)
    for s in (-1, 1):
        for i in range(8): bolt(c, (s * .112, .835 + i * .08, .616), 'x' if s > 0 else '-x', .006, .005)
    c.box((0, 1.115, .612), (.206, .612, .232), blue, .014, k=.004)                                                           # the block
    c.box((0, 1.115, .612), (.232, .612, .085), blue, .018, k=.014)                                                           # its skirt
    with along_y(c, 0, .790, .640): c.lathe([(0, 0), (.112, 0), (.118, .012), (.108, .030), (0, .030)], blue, r=.004)         # the flange to the gearbox's bell
    for i in range(7):                                                                                                         # passenger's side: ribs between the bores
        c.rod((.104, 1.415 - i * .1, .70), (.104, 1.415 - i * .1, .815), .008, blue, k=.010)
    for y in YC[::2]:
        with out_x(c, .100, y - .02, .745): c.cyl((0, 0, 0), .020, .008, GOLD, .003)                                           # core plugs
    # the long pressed cover over the pushrods, a cross between every two bolts
    c.box((-.106, 1.115, .715), (.014, .560, .098), blue, .006, k=.002)
    for i in range(6):
        y0, y1 = .850 + i * .0885, .850 + (i + 1) * .0885
        for a, b in (((y0 + .008, .727), (y1 - .008, .801)), ((y0 + .008, .801), (y1 - .008, .727))): c.rod((-.113, a[0], a[1]), (-.113, b[0], b[1]), .0062, blue, k=.003)
        bolt(c, (-.113, (y0 + y1) / 2, .764), '-x', .0085, .007)
    # the head, with a pocket round every plug
    c.box((0, 1.115, .838), (.212, .606, .006), IRON, .002, k=.0015)
    def head(x, y, z):
        d = rbox(x, y, z, (0, 1.115, .880), (.102, .300, .038), .010)
        for q in YC: d = smax(d, -cap(x, y, z, (-.108, q, .862), (-.108, q, .935), .034, .034), .010)
        return d
    c.P(head, blue, (-.104, .104, .812, 1.418, .840, .920))
    for i, y in enumerate(YC):                                                                                                 # plugs
        a, d = np.array((-.082, y, .874)), np.array((-.80, 0, .60))
        c.rod(tuple(a), tuple(a + d * .020), .0105, STEEL, k=.001); c.rod(tuple(a + d * .018), tuple(a + d * .034), .0070, CREAM, k=.001)
    # the rocker cover: a flange with its bolts, and a top that swells over every cylinder
    c.box((0, 1.115, .917), (.198, .606, .008), blue, .003, k=.0015)
    def cover(x, y, z):
        w = .5 + .5 * np.cos((y - YC[0]) / .1 * tau); return rbox(x, y, z, (0, 1.115, .957), (.082 + .004 * w, .292, .036 + .0045 * w), .020)
    c.P(cover, blue, (-.090, .090, .820, 1.410, .915, 1.000), .005)
    for s in (-1, 1):
        for y in (.845, 1.025, 1.205, 1.385): bolt(c, (s * .0925, y, .924), 'z', .0078, .006); c.box((s * .0925, y, .9235), (.016, .030, .004), STEEL, .0015, k=.001)
    c.cyl((-.012, 1.345, .992), .019, .010, BLACK, .003)                                                                       # oil filler and its knurled cap
    c.lathe([(0, 1.000), (.030, 1.000), (.032, 1.006), (.030, 1.020), (.022, 1.024), (0, 1.024)], BLACK, (-.012, 1.345, 0), .002, ribs=14, rib=.0025)
    c.cyl((-.012, 1.345, 1.022), .011, .010, COAL, .003)
    c.cyl((-.018, .880, .992), .014, .012, BLACK, .003); c.cyl((-.018, .880, 1.002), .010, .018, COAL, .003)                   # the PCV valve
    c.box((-.020, 1.170, .9990), (.082, .150, .0060), CREAM, .001, k=.0006)                                                    # the emissions label, on the crown
    with c.at((-.020, 1.170, 1.0016), az=-90): c.text('4.9 LITER', (0, .016, .0008), .017, RED, .003, up=True); c.text('STRAIGHT SIX', (0, -.014, .0008), .011, BLUE_D, .003, up=True)
    # the gear cover at the front
    c.P(lambda x, y, z: smax(np.minimum(np.hypot(x, z - .645) - .098, np.hypot(x + .035, z - .735) - .072), np.abs(y - 1.430) - .016, .006), alu, (-.11, .10, 1.41, 1.45, .545, .81), .004)
    for a in range(8):
        t = a / 8 * tau + .3; bolt(c, (.086 * math.cos(t), 1.444, .645 + .086 * math.sin(t)), 'y', .0065, .005)
    # oil filter, screwed on low and leaning out
    with c.at((-.112, .965, .668), ay=-104, az=0):
        c.cyl((0, 0, -.004), .034, .018, blue, .004); c.cyl((0, 0, .012), .044, .105, CREAM, .010); c.torus((0, 0, .020), .0435, .0035, ALU); c.cyl((0, 0, .050), .0448, .026, RED, .0008, k=.0006)
    # the distributor: a shaft out of the block, a fat cap, a tower for each lead
    with c.at((-.118, 1.070, .700), ay=-16):
        c.cyl((0, 0, -.02), .024, .060, ALU, .004); c.cyl((0, 0, .034), .036, .032, ALU, .006); c.cyl((0, 0, .064), .046, .010, BLUE, .003); c.cyl((0, 0, .072), .043, .026, lumpy(0x5A3A2C, 0x3E271E, .4, 80), .008)
        c.box((-.045, 0, .046), (.034, .030, .024), ALU, .008, k=.003)                                                         # the vacuum advance's arm and can
        with c.at((-.066, 0, .058), ay=-90): c.lathe([(0, 0), (.022, 0), (.026, .008), (.022, .018), (.008, .022), (0, .022)], GOLD, r=.002)
    for p in TOWERS: c.rod(p, tuple(np.array(p) + TUP * .016), .0095, 0x5A3A2C, .0085, k=.001)
    # the coil, lying along the head
    with along_y(c, -.136, 1.150, .846): c.cyl((0, 0, 0), .025, .094, BLACK, .006); c.cyl((0, 0, .090), .018, .012, 0x5A3A2C, .003); c.cyl((0, 0, .098), .009, .012, 0x5A3A2C, .002); c.torus((0, 0, .030), .0255, .0035, STEEL); c.torus((0, 0, .062), .0255, .0035, STEEL)
    # the fuel pump, its glass bowl up, and its line away over the rocker cover to the carburettor
    with out_x(c, -.110, 1.265, .668, -1): c.cyl((0, 0, 0), .026, .020, ALU, .004); c.cyl((0, 0, .012), .018, .034, ALU, .004)
    c.lathe([(0, .640), (.030, .640), (.040, .656), (.042, .668), (.036, .682), (.024, .690), (.026, .700), (.026, .728), (.018, .738), (0, .738)], GOLD, (-.172, 1.265, 0), .002)
    c.torus((-.172, 1.265, .666), .0415, .0035, ALU)
    for s in (-1, 1): bolt(c, (-.112, 1.265 + s * .034, .668), '-x', .0075, .008)
    c.line([(-.172, 1.265, .735), (-.172, 1.268, .80), (-.150, 1.285, .93), (-.110, 1.285, 1.008), (-.03, 1.262, 1.012), (.06, 1.235, 1.008), (.118, 1.205, .968), (.162, 1.168, .952)], .0055, STEEL, n=6)
    c.line([(-.198, 1.275, .668), (-.240, 1.25, .650), (-.262, 1.12, .600), (-.30, .95, .565), (-.34, .80, .560)], .0075, BLACK, n=6)
    # the dipstick
    c.line([(-.112, .885, .640), (-.132, .885, .74), (-.134, .880, .90), (-.140, .874, .965)], .0050, STEEL, n=5); c.torus((-.141, .873, .983), .013, .0036, YELLOW, axis=1, k=.001)
    # engine mounts, out to the frame rails
    for s in (-1, 1):
        c.box((s * .135, 1.135, .590), (.065, .120, .055), IRON, .008, k=.004); c.rod((s * .16, 1.135, .604), (s * .225, 1.135, .575), .036, SOFT, .032, k=.004)
        c.box((s * .315, 1.135, .533), (.205, .090, .040), IRON, .010, k=.006); bolt(c, (s * .225, 1.135, .604), 'z', .013, .012)
    # the leads that stay on, a boot at each plug, in a loom along the cover
    for i, y in enumerate(YC):
        if i != LEAD: lead(c, i)
    t = np.array(TOWERS[6]) + TUP * .012; c.line([tuple(t), (t[0] + .004, 1.108, t[2] + .024), (-.139, 1.185, .905), (-.137, 1.270, .880), (-.136, 1.266, .847)], .0052, BLACK, n=7)
def paint_(h): return lambda x, y, z: paint(len(x), h)

_t = math.radians(-16); TUP = np.array((math.sin(_t), 0, math.cos(_t)))      # the way the distributor leans
_cap = np.array((-.118, 1.070, .700)) + TUP * .094
TOWERS = [tuple(_cap + np.array((math.cos(a) * .029 * math.cos(_t), math.sin(a) * .029, -math.cos(a) * .029 * math.sin(_t)))) for a in [math.radians(60 - 60 * i) for i in range(6)]] + [tuple(_cap)]
PLUG_D = np.array((-.80, 0, .60))
def plug(i): return np.array((-.082, YC[i], .874)) + PLUG_D * .026           # where a boot sits
def boot(c, a, d): c.rod(tuple(a), tuple(a + d * .030), .0125, BOOT, .0110, k=.001); c.rod(tuple(a + d * .028), tuple(a + d * .044), .0092, BOOT, .0070, k=.002)
def lead(c, i):
    a = plug(i); e = a + PLUG_D * .040; t = np.array(TOWERS[i]) + TUP * .010; boot(c, a, PLUG_D); c.rod(tuple(t), tuple(t + TUP * .018), .0100, BOOT, .0080, k=.001)
    h = .925 + .010 * (i % 3); m = (e[1] + t[1]) / 2; x = -.170 - .008 * (i % 3)
    c.line([tuple(e), tuple(e + PLUG_D * .018 + np.array((0, (t[1] - e[1]) * .08, 0))), (x, m, h), tuple(t + TUP * .045 + np.array((0, (e[1] - t[1]) * .10, 0))), tuple(t + TUP * .014)], .0050, BLACK, n=7)


def breath(c):   # the passenger's side: both manifolds, the carburettor, the starter
    for i, y in enumerate(YC):                                                                                                 # exhaust ports, down into the log
        c.line([(.098, y + (.022 if i % 2 else -.022), .868), (.140, y + (.020 if i % 2 else -.020), .858), (.168, y * .92 + 1.105 * .08, .800)], .0195, cast, n=5, k=.010)
    c.line([(.168, 1.345, .795), (.176, 1.20, .785), (.180, 1.02, .775), (.170, .885, .795)], .0265, cast, n=6, k=.012)
    c.line([(.180, 1.03, .780), (.196, 1.02, .740), (.205, 1.005, .705)], .030, cast, n=4, k=.012)
    with c.at((.204, 1.006, .700), ay=12): c.cyl((0, 0, -.014), .046, .014, lumpy(RUST, 0x5A3628, .6, 90), .004); bolt(c, (.032, .022, .0), 'z', .007, .010); bolt(c, (-.030, -.024, .0), 'z', .007, .010)
    # intake: a cast aluminium log on top, its arms curling in to the head, and the carburettor's pad
    for a, b in ((1.335, 1.325), (1.215, 1.205), (1.015, 1.015), (.895, .905)):
        c.line([(.098, a, .890), (.135, a, .902), (.178, b, .900), (.198, b * .94 + 1.105 * .06, .884)], .0200, alu, .0225, n=5, k=.012)
    c.line([(.196, 1.318, .886), (.208, 1.25, .880), (.212, 1.105, .876), (.208, .96, .880), (.196, .910, .886)], .0270, alu, n=6, k=.010)
    for y in (1.390, 1.275, 1.155, 1.060, .955, .840): c.box((.108, y, .872), (.012, .034, .026), ALU_D, .004, k=.003); bolt(c, (.113, y, .885), 'x', .0085, .008)
    c.box((CARB[0] + .010, CARB[1], .880), (.100, .096, .026), alu, .010, k=.006)
    x, y = CARB                                                                                                                # the one-barrel carburettor
    c.box((x, y, .904), (.078, .080, .010), BLACK, .003, k=.0015); c.box((x, y, .913), (.066, .068, .020), ALU, .008, k=.003); c.cyl((x, y, .928), .033, .060, lumpy(STEEL, ALU_D, .4, 90), .004)
    c.box((x - .004, y + .050, .922), (.060, .056, .044), lumpy(STEEL, ALU_D, .4, 90), .010, k=.006); c.box((x - .004, y + .050, .965), (.066, .062, .007), GOLD, .002, k=.001)
    for q in ((-.028, .026), (.020, .026), (-.028, .074), (.020, .074)): bolt(c, (x + q[0], y + q[1], .971), 'z', .0045, .004)
    with out_x(c, x + .030, y - .006, .950): c.cyl((0, 0, 0), .023, .020, COAL, .004); c.cyl((0, 0, .018), .014, .006, GOLD, .002)   # the choke's round housing
    c.rod((x - .040, y - .020, .922), (x + .052, y - .020, .922), .0045, GOLD); c.box((x + .050, y - .034, .905), (.006, .020, .044), GOLD, .002)   # throttle shaft and lever
    c.line([(x + .054, y - .030, .944), (x + .040, .98, .965), (.190, .86, .985), (.120, .760, .985), (.10, .705, .975)], .0052, BLACK, n=7)
    c.torus((x, y, .990), .036, .0045, STEEL)                                                                                  # its mouth, where the ice sits
    with along_y(c, .158, .815, .640): c.cyl((0, 0, 0), .038, .125, BLACK, .008); c.cyl((0, 0, .122), .024, .012, IRON, .004)   # starter and its solenoid
    with along_y(c, .176, .830, .695): c.cyl((0, 0, 0), .020, .070, COAL, .005); c.cyl((0, 0, .068), .006, .014, GOLD, .002)
def tray(c):   # the air cleaner, open at the top: the pan, the paper filter, and the snorkel to the front
    x, y = CARB; z = 1.000
    def pan(a, b, h):
        q = np.hypot(a - x, b - y); d = smax(q - .150, np.abs(h - (z + .0235)) - .0225, .008)
        d = smax(d, -smax(q - .145, -(h - (z + .006)), .003), .003); return smax(d, .034 - q, .003)
    c.P(pan, lumpy(SOFT, BLACK, .5, 50), (x - .152, x + .152, y - .152, y + .152, z, z + .048))
    def paper(a, b, h):
        q, t = np.hypot(a - x, b - y), np.arctan2(b - y, a - x); return smax(np.abs(q - .108 - .0022 * np.sin(t * 64)) - .013, np.abs(h - (z + .026)) - .0205, .003)
    c.P(paper, lambda a, b, h: mix(paint(len(a), YELLOW), 0xA87A2C, .6 * ss(-np.sin(np.arctan2(b - y, a - x) * 64), -.2, 1)), (x - .126, x + .126, y - .126, y + .126, z + .004, z + .048), .001)
    c.torus((x, y, z + .044), .108, .0045, BOOT, flat=.7, k=.001)
    c.torus((x, y, z + .006), .036, .004, BLACK)
    # the snorkel, blue as the rocker cover, then a ribbed duct to the radiator's shoulder
    a, b = np.array((x + .085, y + .115, z + .020)), np.array((.368, 1.385, z + .018))
    c.P(lambda X, Y, Z: _snork(X, Y, Z, a, b), blue, (.25, .40, 1.19, 1.42, .990, 1.050), .003)
    L = curve([tuple(b + (-.012, -.018, 0)), (.400, 1.440, 1.010), (.425, 1.510, .990), (.430, 1.575, .965), (.430, 1.625, .955)], 8); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))])
    def duct(X, Y, Z):
        d = np.full(X.shape, 1e9); g = np.zeros(X.shape)
        for i in range(len(L) - 1):
            v = L[i + 1] - L[i]; t = np.clip(((X - L[i][0]) * v[0] + (Y - L[i][1]) * v[1] + (Z - L[i][2]) * v[2]) / (v @ v), 0, 1); e = np.sqrt((X - L[i][0] - v[0] * t) ** 2 + (Y - L[i][1] - v[1] * t) ** 2 + (Z - L[i][2] - v[2] * t) ** 2)
            g = np.where(e < d, s[i] + t * (s[i + 1] - s[i]), g); d = np.minimum(d, e)
        return d - .030 - .0045 * np.abs(np.sin(g * math.pi / .016))
    c.P(duct, paint_(BLACK), (.33, .47, 1.33, 1.655, .915, 1.055), .002)
    c.torus((.430, 1.622, .955), .037, .0055, COAL, axis=1)
    # the cover's two hoses: breather cap to the pan, and the PCV's round to the carburettor
    c.line([(-.012, 1.345, 1.029), (.010, 1.335, 1.040), (.055, 1.290, 1.036), (.088, 1.235, 1.022)], .0095, BLACK, n=6)
    c.line([(-.018, .880, 1.018), (.000, .876, 1.034), (.060, .885, 1.030), (.130, .935, .985), (.170, 1.010, .935), (.182, 1.060, .918)], .0095, BLACK, n=7)
def _snork(X, Y, Z, a, b):
    v = (b - a); n = math.hypot(v[0], v[1]); u = (v[0] / n, v[1] / n); p, q = (X - a[0]) * u[0] + (Y - a[1]) * u[1], -(X - a[0]) * u[1] + (Y - a[1]) * u[0]
    w = .034 - .006 * np.clip(p / n, 0, 1); return smax(smax(np.abs(q) - w, np.abs(Z - a[2]) - .020, .010), np.abs(p - n / 2) - n / 2, .004)
def lid(c):   # round its own middle
    def d(x, y, z):
        q = np.hypot(x, y); top = .0095 + .0030 * np.cos(np.clip((q - .040) / .024, 0, 3) * tau) * (q > .040) * (q < .112) + .003 * (q < .034)
        return smax(smax(q - .157, z - top, .006), -z - .002, .003)
    c.P(d, lumpy(SOFT, BLACK, .45, 40), (-.158, .158, -.158, .158, -.003, .018), .002)
    c.torus((0, 0, -.001), .1545, .0040, COAL); c.cyl((0, 0, .010), .005, .016, STEEL, .002)
    c.cyl((0, 0, .012), .012, .008, STEEL, .003)
    for s in (-1, 1): c.rod((s * .008, 0, .018), (s * .021, 0, .024), .0048, STEEL, .0058, k=.003)


def front(c):   # pumps, pulleys, belts, radiator and its hoses
    def pulley(x, y, z, r, w, col=COAL, grooves=1):
        with along_y(c, x, y, z):
            c.cyl((0, 0, 0), r, w, col, .004)
            for g in range(grooves): c.torus((0, 0, w * (g + .5) / grooves), r, .0010, col)
            c.lathe([(0, w - .004), (r * .40, w - .004), (r * .36, w + .010), (0, w + .010)], STEEL, r=.001)
            for k in range(4): a = k * tau / 4 + .4; c.ball((r * .62 * math.cos(a), r * .62 * math.sin(a), w), (r * .15, r * .15, .003), BLACK)
    pulley(CRANK[0], 1.452, CRANK[1], .072, .040, COAL, 2)
    with along_y(c, PUMP[0], 1.415, PUMP[1]): c.lathe([(0, 0), (.064, 0), (.060, .018), (.034, .030), (.028, .044), (0, .044)], alu, r=.003)   # the water pump
    c.line([(.030, 1.430, .745), (.075, 1.436, .715), (.118, 1.450, .690)], .024, alu, n=4, k=.008)
    pulley(PUMP[0], 1.466, PUMP[1], .058, .024)
    with along_y(c, ALT[0], 1.335, ALT[1]):                                                                                     # the alternator, finned, its slots dark
        c.lathe([(0, 0), (.046, 0), (.058, .012), (.060, .030), (.060, .058), (.056, .074), (.040, .084), (0, .084)], alu, r=.003)
        c.torus((0, 0, .043), .0605, .0035, COAL)
        for k in range(10): a = k * tau / 10; c.ball((.043 * math.cos(a), .043 * math.sin(a), .083), (.0075, .0075, .004), BLACK); c.ball((.058 * math.cos(a), .058 * math.sin(a), .014), (.006, .006, .007), BLACK)
        c.cyl((0, 0, .084), .012, .030, STEEL, .002)
    pulley(ALT[0], 1.442, ALT[1], .036, .022); c.line([(ALT[0] - .03, 1.36, ALT[1] + .058), (.10, 1.40, .885), (.06, 1.42, .880)], .009, IRON, n=4); c.rod((ALT[0] - .04, 1.37, ALT[1] - .055), (.09, 1.385, .720), .012, IRON)
    with along_y(c, PS[0], 1.372, PS[1]): c.cyl((0, 0, 0), .044, .070, COAL, .010); c.cyl((0, 0, .066), .012, .020, STEEL, .002)     # the power steering pump under its can
    c.box((PS[0], 1.385, .808), (.092, .100, .100), lumpy(0x8E949A, 0x6A7076, .4, 50), .022, k=.010)
    c.cyl((PS[0], 1.385, .902), .016, .018, COAL, .003); c.lathe([(0, .918), (.024, .918), (.025, .930), (.018, .934), (0, .934)], YELLOW, (PS[0], 1.385, 0), .002, ribs=10, rib=.002)
    pulley(PS[0], 1.458, PS[1], .046, .022); c.rod((PS[0] + .035, 1.395, PS[1] - .02), (-.085, 1.40, .705), .014, IRON)
    c.line([(PS[0] - .02, 1.365, .752), (-.255, 1.37, .700), (-.325, 1.43, .600), (-.370, 1.50, .515)], .0095, BLACK, n=6)
    for y, cs in ((1.478, ((*CRANK, .074), (*PUMP, .060), (*ALT, .038))), (1.463, ((*CRANK, .074), (*PS, .048), (*PUMP, .058)))): belt(c, y, cs)
    # thermostat housing and the top hose, to the driver's side of the radiator
    c.cyl((-.010, 1.428, .838), .028, .052, ALU, .006); c.ball((-.010, 1.432, .892), (.030, .028, .022), ALU); c.line([(-.010, 1.432, .894), (-.016, 1.455, .910), (-.030, 1.474, .930)], .0205, ALU, n=4, k=.006)
    c.line([(-.024, 1.466, .922), (-.045, 1.488, .955), (-.110, 1.510, .990), (-.200, 1.535, 1.000), (-.262, 1.570, .985), (-.280, 1.605, .972)], .0255, lumpy(BLACK, 0x1E1D1F, .4, 70), n=7)
    with c.at((-.034, 1.478, .938), ax=-38, ay=-22): clip(c, (0, 0, 0), .0262, 2)
    clip(c, (-.276, 1.585, .978), .0265, 1)
    c.line([(.112, 1.448, .692), (.170, 1.480, .668), (.240, 1.530, .655), (.285, 1.580, .668), (.290, 1.605, .672)], .0235, BLACK, n=6); clip(c, (.289, 1.583, .668), .0245, 1)
    # the radiator: a dark finned core between two tanks, its cap on the passenger's side
    def core(x, y, z): return mix(mix(paint(len(x), 0x3B3A3C), 0x6F6E6C, .8 * ss(np.sin(z * tau / .0125), .1, .9)), BLACK, .5 * ss(np.cos(x * tau / .038), .6, 1))
    c.P(lambda x, y, z: rbox(x, y, z, (0, 1.622, .835), (.315, .016, .195), .004) + .0010 * np.sin(z * tau / .0125), core, (-.318, .318, 1.603, 1.641, .636, 1.034))
    for s in (-1, 1): c.box((s * .338, 1.622, .625), (.058, .052, .420), lumpy(COAL, BLACK, .4, 40), .016)
    for z in (.630, 1.018): c.box((0, 1.622, z), (.640, .046, .024), COAL, .006)
    c.cyl((.338, 1.622, 1.040), .018, .012, STEEL, .002); c.lathe([(0, 1.050), (.026, 1.050), (.028, 1.055), (.026, 1.062), (.012, 1.068), (0, 1.068)], STEEL, (.338, 1.622, 0), .0015); c.box((.338, 1.622, 1.060), (.060, .014, .006), STEEL, .002)
    # the fan's shroud, with the warning every one of them has
    def shroud(x, y, z):
        q = np.hypot(x, z - PUMP[1]); ring = np.abs(q - .158) - .004; d = smax(ring, np.abs(y - 1.535) - .030, .004)
        plate = smax(smax(np.abs(x) - .300, np.abs(z - .835) - .190, .03), np.abs(y - 1.585) - .020, .004)
        plate = smax(plate, -(rbox(x, y, z, (0, 1.600, .835), (.292, .030, .182), .02)), .003); cone = smax(rbox(x, y, z, (0, 1.572, .835), (.300, .008, .190), .004), .158 - q, .003)
        return np.minimum(np.minimum(d, plate), cone)
    c.P(shroud, lumpy(SOFT, BLACK, .4, 36), (-.303, .303, 1.500, 1.607, .605, 1.028), .004)
def belt(c, y, cs):
    """A V-belt round pulleys (x, z, r): a strap following the hull of their rims."""
    P = sorted((x + math.cos(a) * r, z + math.sin(a) * r) for x, z, r in cs for a in np.linspace(0, tau, 40, endpoint=False))
    def half(ps):
        h = []
        for p in ps:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0: h.pop()
            h.append(p)
        return h
    H = half(P)[:-1] + half(P[::-1])[:-1]; xs, zs = [p[0] for p in H], [p[1] for p in H]
    c.P(lambda x, Y, z: smax(np.abs(poly2(x, z, H)) - .0042, np.abs(Y - y) - .0062, .002), paint_(BLACK), (min(xs) - .005, max(xs) + .005, y - .007, y + .007, min(zs) - .005, max(zs) + .005), .0008)
def fan(c):   # round the pump's axle: local y is the axle
    with c.at((0, 0, 0), ax=-90): c.cyl((0, 0, -.022), .020, .030, STEEL, .003); c.cyl((0, 0, .000), .036, .010, ALU, .004); [bolt(c, (.024 * math.cos(a), .024 * math.sin(a), .010), 'z', .006, .005) for a in np.arange(4) * tau / 4]
    for k in range(5):
        with c.at((0, 0, 0), ay=k * 72):
            def blade(x, y, z, k=k):
                t = np.clip((z - .02) / .12, 0, 1); a = .62 - .16 * t; u, v = x * math.cos(.5) + y * math.sin(.5), -x * math.sin(.5) + y * math.cos(.5)
                return smax(smax(np.abs(v - .004 - 2.0 * u * u) - .0026, np.abs(u) - (.021 + .012 * t), .003), np.abs(z - .082) - .062, .008)
            c.P(blade, lumpy(STEEL, ALU_D, .35, 60), (-.040, .040, -.034, .034, .018, .146), .003)


def round_bay(c):   # what stands round it: battery, blower, brakes, bottles, looms
    bx, by, z = .490, 1.395, .772                                                                                              # the battery, in its tray by the radiator
    c.box((bx, by, z), (.225, .205, .012), BLACK, .005); c.box((bx, by, z + .008), (.196, .172, .140), lumpy(BLACK, 0x1E1D1F, .4, 40), .010); c.box((bx, by, z + .140), (.204, .180, .018), COAL, .006)
    for s in (-1, 1):
        c.box((bx + s * .045, by + .030, z + .156), (.076, .058, .010), SOFT, .004)
        for i in range(3): c.cyl((bx + s * .045 + (i - 1) * .023, by + .030, z + .164), .0085, .005, YELLOW, .002)
    c.box((bx, by - .0865, z + .040), (.140, .004, .070), CREAM, .001, k=.0008); c.text('KEEP WARM', (bx, by - .089, z + .088), .0145, RED, .006); c.text('12 VOLT', (bx, by - .089, z + .062), .0125, BLUE_D, .006)
    c.cyl((POST[0], POST[1], z + .150), .0135, .034, ALU, .003, r1=.0115); c.cyl((.445, POST[1], z + .150), .0135, .034, ALU, .003, r1=.0115)
    c.torus((.445, POST[1], z + .170), .0165, .0062, IRON, flat=1.3); c.box((.424, POST[1], z + .163), (.030, .016, .014), IRON, .003)
    c.line([(.410, POST[1], z + .170), (.370, 1.350, .930), (.320, 1.320, .860), (.255, 1.25, .760), (.16, 1.18, .690), (.115, 1.15, .670)], .0088, BLACK, n=7)   # earth, to the block
    c.line([(.590, 1.300, .925), (.604, 1.22, .900), (.598, 1.130, .890), (.585, 1.090, .905)], .0088, RED, n=6)               # live, to the relay on the wing
    c.box((.592, 1.060, .880), (.036, .060, .052), BLACK, .006); bolt(c, (.585, 1.085, .930), 'z', .0065, .010, GOLD); bolt(c, (.585, 1.035, .930), 'z', .0065, .010, GOLD)
    c.line([(.585, 1.035, .938), (.560, .985, .905), (.48, .955, .800), (.34, .94, .720), (.20, .905, .698)], .0088, RED, n=7)
    c.box((.598, .945, .870), (.030, .090, .060), BLUE, .004); [c.box((.583, .945, .880 + i * .012), (.006, .080, .004), BLUE_D, .001) for i in range(4)]   # the voltage regulator
    # the heater's blower on the firewall, its motor in the middle
    with along_y(c, .400, .706, .925):
        c.cyl((0, 0, 0), .125, .050, lumpy(SOFT, BLACK, .4, 30), .014); c.cyl((0, 0, .046), .098, .012, COAL, .006); c.cyl((0, 0, .054), .046, .050, GOLD, .012); c.cyl((0, 0, .100), .014, .008, STEEL, .003)
        for k in range(6): a = k * tau / 6; bolt(c, (.108 * math.cos(a), .108 * math.sin(a), .050), 'z', .0065, .005)
    for x, e, q in ((.225, (.120, 1.432, .800), .000), (.262, (.072, 1.412, .868), .020)):                                      # its two hoses, along to the pump and the head
        c.line([(x, .708, .840 + q), (x + .010, .765, .842 + q), (.285 + q, .860, .842 + q), (.300 + q, 1.05, .838 + q), (.290 + q, 1.22, .842 + q), (.240 + q, 1.315, .893 + q * .4), (.150, 1.400, .880 + q * .3), e], .0125, BLACK, n=8)
    # the brakes: a wide black booster on the firewall, the master cylinder out of it with a gold lid under a bail
    bx = -.385
    with along_y(c, bx, .704, .935): c.lathe([(0, 0), (.110, 0), (.124, .014), (.126, .030), (.118, .046), (.080, .066), (.040, .072), (0, .072)], lumpy(BLACK, COAL, .4, 30), r=.004); c.torus((0, 0, .028), .1255, .0040, COAL)
    c.box((bx, .855, .905), (.062, .165, .042), lumpy(0x7C5A48, RUST, .5, 60), .012); c.box((bx, .858, .940), (.078, .140, .036), STEEL, .010, k=.006); c.box((bx, .858, .974), (.086, .148, .010), GOLD, .004)
    for y in (.828, .890): c.box((bx, y, .982), (.052, .040, .006), GOLD, .003, k=.003)
    c.line([(bx - .046, .858, .950), (bx - .046, .858, .992), (bx, .858, .996), (bx + .046, .858, .992), (bx + .046, .858, .950)], .0030, STEEL, n=4)
    for y, t in ((.83, 0), (.90, .02)): c.line([(bx + .030, y, .920), (bx + .060, y + .01, .905 - t), (bx + .066, y + .03, .840), (bx + .020, y + .05, .800 - t), (-.43, 1.02, .792)], .0038, STEEL, n=6)
    c.line([(bx + .07, .768, 1.000), (bx + .10, .772, 1.030), (-.20, .790, 1.040), (-.06, .815, 1.032), (.05, .850, 1.018), (.120, .905, .935)], .0085, BLACK, n=7)   # its vacuum hose, over to the intake
    # the wiper motor, by the middle
    with along_y(c, -.155, .704, .990): c.cyl((0, 0, 0), .044, .016, ALU, .005); c.cyl((.0, .0, .014), .032, .052, lumpy(STEEL, ALU_D, .3, 60), .008); c.cyl((0, 0, .064), .010, .006, GOLD, .002)
    c.box((-.100, .722, .962), (.046, .030, .040), ALU, .006)
    # washer fluid and the radiator's overflow: one cream bottle in two halves by the radiator
    c.box((-.492, 1.440, .772), (.205, .190, .168), lumpy(CREAM, 0xCDBB92, .5, 24), .030); c.box((-.492, 1.3440, .795), (.120, .006, .075), WASH, .002, k=.004)
    c.box((-.492, 1.440, .935), (.160, .150, .012), lumpy(CREAM, 0xCDBB92, .5, 24), .006, k=.012)
    for x, h in ((-.540, WASH), (-.445, BLACK)): c.cyl((x, 1.455, .940), .023, .014, CREAM, .004); c.lathe([(0, .952), (.027, .952), (.028, .966), (.020, .971), (0, .971)], h, (x, 1.455, 0), .002, ribs=12, rib=.0018)
    c.line([(-.445, 1.478, .962), (-.425, 1.530, .985), (-.34, 1.585, 1.045), (-.10, 1.592, 1.052), (.20, 1.592, 1.052), (.318, 1.606, 1.048)], .0052, BLACK, n=8)
    c.line([(-.540, 1.428, .955), (-.585, 1.33, .945), (-.602, 1.10, .955), (-.600, .85, .975), (-.560, .712, .985)], .0045, BLACK, n=7)
    # the loom along the driver's wing, taped, with its plugs; the vacuum ball on the other side
    c.line([(-.575, .712, .880), (-.598, .80, .870), (-.600, 1.02, .862), (-.598, 1.22, .858), (-.560, 1.325, .840)], .0120, BLACK, n=7)
    for y in (.84, 1.00, 1.16): c.torus((-.600, y, .864), .0120, .0030, BLUE, axis=1)
    c.line([(-.598, .98, .868), (-.52, 1.01, .830), (-.38, 1.045, .800), (-.25, 1.075, .782), (-.190, 1.072, .775)], .0070, BLACK, n=7); c.box((-.420, 1.035, .800), (.052, .026, .022), YELLOW, .005)
    c.box((-.598, 1.255, .872), (.030, .095, .070), ALU, .005); [c.box((-.582, 1.255, .884 + i * .013), (.006, .085, .005), ALU_D, .001) for i in range(4)]   # the ignition's box of tricks
    c.ball((.545, .790, .850), .060, lumpy(BLACK, COAL, .4, 30)); c.torus((.545, .790, .850), .0595, .0035, COAL); c.cyl((.545, .790, .905), .008, .018, STEEL, .002); c.line([(.545, .790, .920), (.53, .84, .945), (.43, .90, .940), (.30, .955, .925), (.222, .985, .905)], .0050, BLACK, n=7)


def lead_on(c): lead(c, LEAD)
def lead_boot(c): boot(c, np.zeros(3), np.array((0, 0, 1.)))
def clamp(c):
    c.torus((0, 0, 0), .0175, .0068, RED, flat=1.3); c.box((0, -.032, -.010), (.026, .034, .020), RED, .005, k=.004)
    c.rod((-.020, -.034, 0), (.020, -.034, 0), .0045, STEEL); c.cyl((0, -.034, .006), .0085, .012, STEEL, .002)
    c.line([(0, -.045, -.002), (.018, -.060, -.008), (.050, -.066, -.018)], .0088, RED, n=4)
def wrench(c):
    def d(x, y, z):
        h = np.hypot(x, y) - .024; h = smax(h, -smax(np.abs(x) - .0095, y - .006, .001), .002)
        s = smax(smax(np.abs(x) - .0095, -(y - .016), .003), y - .150, .003); r = np.abs(np.hypot(x, y - .160) - .0155) - .0065
        return smax(smin(smin(h, s, .010), r, .008), np.abs(z) - .0055, .003)
    c.P(d, lumpy(STEEL, ALU_D, .3, 70), (-.027, .027, -.027, .186, -.007, .007), .002)
def ice(i):
    r = (.019, .015, .016, .014, .013)[i]
    def f(c):
        rng = np.random.default_rng(i + 4); N = rng.normal(size=(11, 3)); N /= np.linalg.norm(N, axis=1)[:, None]; h = r * rng.uniform(.72, 1., 11)
        def d(x, y, z):
            e = np.full(x.shape, -1e9)
            for n, q in zip(N, h): e = smax(e, x * n[0] + y * n[1] + z * n[2] - q, .002)
            return smax(e, np.sqrt(x * x + y * y + z * z) - r * 1.15, .002)
        c.P(d, lumpy(ICE, 0x9CC8E0, .5, 120), (-r * 1.2, r * 1.2) * 3, .001)
    return f
ICE_AT = [(0, 0, .996), (.020, .012, .997), (-.018, .016, .998), (-.010, -.022, .996), (.018, -.016, .998)]

# ---------------------------------------------------------------- forty winters (Kevin, 2027-01-02: "dusty, oil, like a real engine")
DUST, OIL, GREASE, RUSTY, BARE = 0x8E867A, 0x17100B, 0x2A2119, 0x7E4524, 0x6E6A62
def aged(d, col, org, k=1.0):
    """A part's colour with its years on it: bare metal at the edges, rust, oil weeping from the joints, grease low down, dust on what faces up. d: the part's distance, org: its piece's place in the truck."""
    ox, oy, oz = org; much = k
    def c(x, y, z):
        h = .0035; a = [d(x + h, y, z), d(x - h, y, z), d(x, y + h, z), d(x, y - h, z), d(x, y, z + h), d(x, y, z - h)]
        gx, gy, gz = a[0] - a[1], a[2] - a[3], a[4] - a[5]; up = gz / np.maximum(np.sqrt(gx * gx + gy * gy + gz * gz), 1e-9); edge = sum(a) - 6 * d(x, y, z)   # edge: how sharply it turns outward
        q = col(x, y, z); X, Y, Z = x + ox, y + oy, z + oz; n1, n2, n3 = (soft_noise(X * f, Y * f, Z * f) for f in (11., 46., 170.))
        k = much * (1 - .85 * ((np.abs(X + .020) < .043) & (np.abs(Y - 1.170) < .077) & (Z > .990)))                    # the label stays clean enough to read
        lum = q.mean(1); grey = ss(.25 - (q.max(1) - q.min(1)) / np.maximum(q.max(1), 1e-6), 0, .15); metal = grey * ss(lum, .25, .40); bluish = ss(q[:, 2] - q[:, 0], .08, .2)
        q = mix(q, BARE, k * bluish * ss(edge / h, .30, .75) * ss(n3 + .5 * n2, -.1, .5) * .85)                     # paint gone from the edges
        q = mix(q, RUSTY, k * np.maximum(bluish * ss(n2 + .6 * n3, .92, 1.15), metal * ss(n2 + .4 * n1, .05, .8) * .7))   # and rust where it has chipped, and on the bolts
        inside = ss(.150 - np.abs(X), 0, .02) * ss(Y, .76, .80) * ss(1.46 - Y, 0, .04)                                  # on the engine itself:
        run = soft_noise(Y * 60., X * 60. + 9., Z * 5.); q = mix(q, OIL, k * inside * (1 - np.abs(up)) * ss(.920 - Z, 0, .006) * ss(Z, .62, .90) * ss(run, .12, .60) * .80)   # oil out of the cover's gasket, in runs
        cap_ = np.hypot(X + .012, Y - 1.345); q = mix(q, OIL, k * inside * ss(Z, .95, .97) * ss(.060 - cap_ + .016 * n2, 0, .018) * .72)     # spilled round the filler
        q = mix(q, GREASE, k * ss(.80 - Z + .09 * n1 + .03 * n2, 0, .22) * .80)                                         # grease, thicker to the bottom
        q = mix(q, DUST, k * ss(up, .25, .95) * (.22 + .18 * n1 + .10 * n2) * ss(Z, .60, .80))                          # road dust on top
        return mix(q, GREASE, k * ss(n1 + .5 * n2, .45, 1.1) * .32)                                                     # and a film of hands and years
    return c
CLEAN = {'LeadBoot': .45, 'LeadOn': .45, 'Wrench': .5, 'AirLid': .8, 'BattClamp': .6}

# name, sculptor, grain of the clay, triangles, its origin in the truck
V = 1.9 if DRAFT else 1
PIECES = [('EngineBlock', block, .0017, 24000, (0, 0, 0)), ('EngineBreath', breath, .0017, 12000, (0, 0, 0)), ('EngineTray', tray, .0016, 11000, (0, 0, 0)), ('EngineFront', front, .0018, 18000, (0, 0, 0)),
          ('EngineRound', round_bay, .0020, 23000, (0, 0, 0)), ('AirLid', lid, .0013, 3500, (*CARB, 1.048)), ('Fan', fan, .0014, 4500, (PUMP[0], 1.524, PUMP[1])), ('LeadOn', lead_on, .0013, 1800, (0, 0, 0)),
          ('LeadBoot', lead_boot, .0010, 500, tuple(plug(LEAD))), ('BattClamp', clamp, .0010, 1200, (POST[0], POST[1], POST[2])), ('Wrench', wrench, .0010, 900, (0, 0, 0))]
PIECES += [('Ice%d' % i, ice(i), .0008, 260, (CARB[0] + ICE_AT[i][0], CARB[1] + ICE_AT[i][1], ICE_AT[i][2])) for i in range(5)]
ONLY = globals().get('ENGINE_ONLY')

def sheen(mt):
    """Oil is wet: where the colour map is near OIL or GREASE it shines, the rest stays matte clay."""
    nt = mt.node_tree; bs = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); tex = bs.inputs['Base Color'].links[0].from_node.image; n = tex.size[0]
    a = np.empty(n * n * 4, np.float32); tex.pixels.foreach_get(a); a = a.reshape(n // 2, 2, n // 2, 2, 4).mean((1, 3))
    lum = a[..., :3].mean(-1); wet = ss(.20 - lum, 0, .07) * ss(a[..., 0] - a[..., 2], .012, .035); out = np.ones_like(a); out[..., :3] = (.84 - .50 * wet)[..., None]
    img = bpy.data.images.new('EngineSheen', n // 2, n // 2); img.colorspace_settings.name = 'Non-Color'; img.pixels.foreach_set(out.ravel()); img.update(); img.file_format = 'PNG'; img.pack()
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t.outputs['Color'], sp.inputs['Color']); nt.links.new(sp.outputs['Green'], bs.inputs['Roughness'])

def build():
    his, tris, at = [], [], {}
    for name, f, vox, n, org in PIECES:
        if ONLY and name not in ONLY: continue
        c = Clay(name, vox * V, n); f(c)
        if not name.startswith('Ice'): c.parts = [(p[0], aged(p[0], p[1], org, CLEAN.get(name, 1.0)), *p[2:]) for p in c.parts]
        o = sculpt(c); his.append(o); tris.append(n); at[name] = org
        v = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', v); v = v.reshape(-1, 3) + (0, 0, o['low']) + np.array(org); lo, hi = v.min(0), v.max(0)
        bad = name not in ('Wrench',) and (hi[2] > LID or max(-lo[0], hi[0]) > BAY[0] or lo[1] < BAY[1] - .005 or hi[1] > BAY[2] or lo[2] < BAY[3])
        print('sculpted', name, len(o.data.polygons), [round(float(q), 3) for q in (*lo, *hi)], 'OUT OF THE BAY' if bad else '', flush=True)
    low = {o.name: o['low'] for o in his}
    if DRAFT:
        m = bpy.data.materials.new('draft'); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; nt.links.new(a.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .78
        los = {o.name: o for o in his}
        for o in his: o.data.materials.append(m)
    else: los = bake(his, tris, 2048, 'Engine')
    if not DRAFT: sheen(next(iter(los.values())).data.materials[0])
    for name, o in los.items():
        for v in o.data.vertices: v.co.z += low[name]   # sculpt() stands a prop on the ground: back to its own origin
        o.name = o.data.name = name; o.location = at[name]
    return los
if __name__ == '__main__':
    bpy.ops.wm.read_homefile(use_empty=True)
    los = build()
    bpy.data.libraries.write(os.path.join(OUT, 'clay_engine.blend'), set(los.values()), fake_user=True, compress=True)
    print('ENGINE OK', sum(len(o.data.polygons) for o in los.values()), 'triangles', flush=True)
