"""
The last cabin pieces in clay (Christian's wish list, "Remodel in clay"): record shelf, cauldron, plaque, open/closed sign, supply crate, mantel garland and
table candle. Each stands in for the 1.0 model of the same name, with its origin and its size.

  blender.exe -b --factory-startup --python blender/build_clay_cabinbits.py -- cabinbits [--out <dir>] [--only Item_candle] [--preview <png>]

Writes godot/assets/models/clay_cabinbits.glb; the build itself is build_clay_props.py's. The records on the shelf, the tonearm's rest and its finger lift
stay in vinyl_shelf.glb (build_vinyl_shelf.py): they lie as close as cards.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
from clay_front import soft
RES['cabinbits'] = 2048
brass_ = lumpy(0xC9A04F, 0x8E6A2B, .5, 60)


@prop('cabinbits', 'VinylShelf', .0030)
def vinylshelf(p):   # the records stand on z 0 between the sides, a hair apart: the boards' tops and the sides' inner faces are build_vinyl_shelf.py's
    c = p.part('Shelf', 5200); HALF, TOP, DEEP = 21 * .0204 / 2 + .012, .300, .306; w, d = lambda a: grain(0x8A5632, 0x5C361E, a, 70, .5), lambda a: grain(0x63402A, 0x3E2517, a, 70, .6)
    prof = [(.004, -.135), (.022, -.140), (.05, -.128), (.075, -.098), (.12, -.066), (.18, -.052), (.235, -.050), (.272, -.040), (.288, -.018), (.290, .006), (.282, .035), (.262, .075), (.246, .125), (.243, .175), (.252, .225),
            (.270, .262), (.279, .292), (.272, .322), (.250, .336), (.222, .336), (.196, .343), (.170, .360), (.140, .376), (.105, .381), (.060, .383), (.004, .383)]
    for s in (-1, 1):
        x = s * (HALF + .0125)
        with c.at((x, 0, 0), az=90): c.slab([(-u * 1.07, v) for u, v in prof], .022, d(2), r=.004)
        for z in (-.011, TOP - .009): [c.ball((x + s * .0115, -y, z), (.0045, .0090, .0090), w(0), .001) for y in (.06, .20)]
    for z0, z1 in ((-.022, 0), (TOP - .018, TOP)): c.box((0, -(DEEP - .016) / 2, z0), (2 * HALF + .006, DEEP - .024, z1 - z0), w(0), .003, .001)
    for z, y, r in ((.005, DEEP - .018, 1.0), (TOP + .062, .128, .75)):   # the low lip that keeps the records in, and the rail over the top board
        c.rod((-HALF, -y, z), (HALF, -y, z), .0088 * r, d(0) if r == 1 else w(0), k=.001); [c.ball((x, -y, z), (.012, .0125 * r, .0125 * r), d(0) if r == 1 else w(0), .003) for x in (-HALF + .034, 0, HALF - .034)]
    c.box((0, -.2275, TOP - .001), (.30, .011, .011), d(0), .003)
    for z0, z1 in ((.012, .098), (.106, .192), (.200, .277)): c.box((0, -.008, z0), (2 * HALF + .006, .010, z1 - z0), d(0), .002, .001)
    [c.ball((s * (HALF - .03), -.0135, z), (.0058, .0028, .0058), brass_, .001) for s in (-1, 1) for z in (.055, .238)]
    y, z = -(DEEP - .027), TOP - .009; c.ball((0, y - .001, z), (.0150, .0045, .0150), brass_, .001)   # a brass button with a note on it
    for q in (-.0036, .0044): c.ball((q - .0015, y - .0055, z - .0052), (.0030, .0016, .0024), 0x3E2517, .0005); c.rod((q, y - .0055, z - .005), (q, y - .0055, z + .0065), .0011, 0x3E2517, k=.0005)
    c.rod((-.0036, y - .0055, z + .0060), (.0044, y - .0055, z + .0075), .0016, 0x3E2517, k=.0005)


IRON_P, COP_P = (0x2F2B38, 0x1B1822), (0x9A6654, 0x66402F)   # Kevin's pot: iron and old copper
OUTER = [(.0, -.238), (.150, -.238), (.215, -.185), (.247, -.105), (.250, -.045), (.233, .028), (.2115, .078), (.2070, .098)]
LIP = [(.2270, .104), (.2320, .128), (.2260, .155), (.1900, .157)]
INNER = [(.1865, .112), (.194, .078), (.2065, .030), (.2085, -.030), (.205, -.100), (.165, -.175), (.110, -.205), (.0, -.205)]   # soup_pot.gd WALL: the soup touches it
@prop('cabinbits', 'Item_cauldron', .0034)
def cauldron(p):   # Kevin's cauldron (build_kitchen.py), its sixteen hammered sides pressed soft: every size there is kept
    c = p.part('Cauldron', 7600); ir, co = lumpy(*IRON_P, .7, 34), lumpy(*COP_P, .7, 44); P_, N = np.array(OUTER + LIP + INNER), 16
    def turn(x, y, q=.45): a = np.arctan2(y, x); f = (a / tau * N) % 1 - .5; r = np.hypot(x, y); return r * ((1 - q) + q * np.cos(f * tau / N) / math.cos(pi / N))   # the radius, eased on to flats
    c.P(lambda x, y, z: poly2(turn(x, y), z, P_) - .0022 + .0012 * noise(x, y, z, 30) * (np.hypot(x, y) > .212), lambda x, y, z: mix(ir(x, y, z), 0x4B4552, .5 * ss(z, .12, .155) * (np.hypot(x, y) > .2)), (-.245, .245, -.245, .245, -.245, .165), .003)
    B = np.array([(.236, -.142), (.246, -.142), (.2535, -.105), (.2550, -.090), (.240, -.090)]); c.P(lambda x, y, z: poly2(turn(x, y), z, B) - .0030, co, (-.265, .265, -.265, .265, -.150, -.082), .002)
    for k in range(8): a = -pi / 2 + k / 8 * tau + pi / 16; c.ball((math.cos(a) * .2535, math.sin(a) * .2535, -.116), .0125, co, .002)
    for s in (1, -1):
        with c.at((s * .2225, 0, 0), az=90): c.slab([(-.021, .150), (.021, .150), (.026, .140), (.026, .076), (.013, .049), (-.013, .049), (-.026, .076), (-.026, .140)], .031, co, r=.003)
        c.ball((s * .2590, 0, .092), (.0085, .0165, .0165), co, .002)
    c.line([(.2485, 0, .080), (.2485, 0, .165), (.227, 0, .234), (.181, 0, .286), (.115, 0, .319), (.050, 0, .333), (.020, 0, .347), (0, 0, .361), (-.020, 0, .347), (-.050, 0, .333), (-.115, 0, .319), (-.181, 0, .286), (-.227, 0, .234), (-.2485, 0, .165), (-.2485, 0, .080)], .0118, ir, n=5)
    c.line([(0, .015, .368), (0, .013, .352), (0, 0, .3445), (0, -.014, .354), (0, -.013, .374), (0, 0, .392), (0, .014, .412), (0, .013, .432), (0, 0, .4425), (0, -.014, .432), (0, -.015, .419)], .0070, ir, n=4)
    for z, turned_, h, w, r in ((.4494, False, .054, .040, .0068), (.4930, True, .086, .064, .0070)):
        q = [(w / 2 - r, h / 4), (w / 5, h / 2 - r), (-w / 5, h / 2 - r), (-w / 2 + r, h / 4), (-w / 2 + r, -h / 4), (-w / 5, -h / 2 + r), (w / 5, -h / 2 + r), (w / 2 - r, -h / 4)]; q.append(q[0]); c.line([(0, u, z + v) if turned_ else (u, 0, z + v) for u, v in q], r, ir, n=3)
    X = .299; c.box((X, 0, -.37), (.035, .035, .945), ir, .006); c.box((.1295, 0, .491), (.366, .028, .028), ir, .005); c.rod((-.036, 0, .505), (-.058, 0, .543), .0135, ir, .0115)   # the crane
    with c.at((.187, 0, .350), ay=-math.degrees(math.atan2(.224, .300))): c.box((0, 0, -.187), (.023, .023, .374), ir, .005)
    for z in (-.25, .455): c.P(lambda x, y, Z, z=z: soft([np.abs(x - X) - .029, np.hypot(y, Z - z) - .0275], .006), co, (X - .03, X + .03, -.029, .029, z - .029, z + .029), .002); c.box((.322, 0, z - .012), (.046, .024, .024), ir, .004)
    c.ball((X, 0, .588), (.024, .024, .015), co, .003)


@prop('cabinbits', 'Item_shipcrate', .0044)
def shipcrate(p):   # slats on battens, a boarded lid, rope handles, straw coming out under it, a tag
    c = p.part('Crate', 3400); W, D, H, T = .56, .40, .36, .018; pine, dk = lambda a: grain(0xC9A06A, 0x9A7343, a, 60, .5), lambda a: grain(0xA87F4F, 0x775230, a, 60, .6); rng = np.random.default_rng(5); rope = lambda x, y, z: mix(paint(len(x), 0xC9AE7A), 0x8A6D3E, .65 * ss(np.sin((y * 1.2 + z) * 430), 0, .9)); nail = 0x4A4542
    c.box((0, 0, .004), (W - .05, D - .05, H - .02), 0x4A3220, .004)   # dark between the slats
    for s in (-1, 1):
        for k in range(3):
            z = .022 + k * .114; c.box((0, s * (D / 2 - T / 2), z), (W - .02, T, .103), pine(0) if k % 2 else dk(0), .006, .001); [c.ball((x, s * (D / 2 + .001), z + q), (.0055, .0025, .0055), nail, .0005) for x in (-W / 2 + .045, W / 2 - .045) for q in (.026, .076)]
        for k in range(2): c.box((s * (W / 2 - T / 2), 0, .022 + k * .171), (T, D - .05, .158), dk(1) if k % 2 else pine(1), .006, .001)
        for q in (-1, 1): c.box((s * (W / 2 - .006), q * (D / 2 - .006), 0), (.036, .036, H), dk(2), .007)
        e = s * (W / 2 - .002); c.line([(e, -.072, .226), (e + s * .017, -.052, .190), (e + s * .022, 0, .168), (e + s * .017, .052, .190), (e, .072, .226)], .0088, rope); [c.ball((e + s * .003, q * .072, .230), .0135, rope) for q in (-1, 1)]
    c.box((0, 0, 0), (W - .01, D - .01, .030), dk(0), .006)
    for k in range(4):
        y = -D / 2 + .053 + k * (D - .106) / 3
        with c.at((0, y, H - .001), ay=rng.uniform(-.7, .7)): c.box((0, 0, 0), (W + .008, .088, T), pine(0) if k % 2 else dk(0), .006, .001)
        [c.ball((s * (W / 2 - .032), y + q, H + T), (.0055, .0055, .0025), nail, .0005) for s in (-1, 1) for q in (-.022, .022)]
    for k in range(20): s = 1 if k % 2 else -1; x = rng.uniform(-.22, .22); c.line([(x, s * (D / 2 - .02), H - .004), (x + rng.uniform(-.02, .02), s * (D / 2 + .008), H - .002), (x + rng.uniform(-.045, .045), s * (D / 2 + rng.uniform(.014, .026)), H - rng.uniform(.015, .040))], .0036, 0xE3C36E if k % 3 else 0xCFA94E, .0022)
    c.line([(W / 2 - .03, -D / 2 + .004, H + .010), (W / 2 - .05, -D / 2 - .008, H - .020), (W / 2 - .070, -D / 2 - .010, H - .056)], .0028, 0x8A6D3E)
    with c.at((W / 2 - .082, -D / 2 - .009, H - .092), ay=14): c.slab([(-.038, -.022), (.030, -.022), (.038, -.012), (.038, .012), (.030, .022), (-.038, .022)], .0045, lumpy(0xEBDDBB, 0xCDB98E, .4, 60), r=.002); [c.box((-.006 - k * .003, -.0028, .008 - k * .010), (.044 - k * .009, .002, .0035), 0x5A3826, .001) for k in range(3)]


@prop('cabinbits', 'Item_opensign', .0021)
def opensign(p):   # hangs on a nail at its origin; OPEN to the front (-Y), CLOSED behind
    c = p.part('OpenSign', 1700); W, H, T, Z = .34, .14, .016, -.145; edge = grain(0x8A5A36, 0x5A3820, 0, 110, .5); twine = lambda x, y, z: mix(paint(len(x), 0xC9AE7A), 0x8A6D3E, .6 * ss(np.sin((x * 1.4 + z) * 900), 0, .9)); F = [word(t, q, os.path.join(HERE, 'fonts', 'Ultra-Regular.ttf')) for t, q in (('OPEN', .064), ('CLOSED', .044))]
    def face(x, y, z): q = mix(grain(0xF0E4C8, 0xD8C49A, 0, 90, .4)(x, y, z), 0xC9AE7A, .4 * ss(noise(x, y, z, 17), .4, 1)); return mix(mix(q, 0x3F6B55, (y < 0) * (1 - ss(F[0](x, z - Z), -.0004, .0004))), 0x9C3B2E, (y > 0) * (1 - ss(F[1](-x, z - Z), -.0004, .0004)))   # a word painted on each side
    c.P(lambda x, y, z: soft([np.abs(x) - W / 2 + .010, np.abs(y) - T / 2 + .006, np.abs(z - Z) - H / 2 + .010, (np.abs(x) - W / 2 + np.abs(z - Z) - H / 2 + .030) * .7071], .006) - .0006 * noise(x, y, z, 30), face, (-W / 2, W / 2, -T / 2, T / 2, Z - H / 2, Z + H / 2), .001)
    c.P(lambda x, y, z: smax(np.abs(smax(np.maximum(np.abs(x) - W / 2 + .007, np.abs(z - Z) - H / 2 + .007), (np.abs(x) - W / 2 + np.abs(z - Z) - H / 2 + .024) * .7071, .004)) - .0062, np.abs(y) - T / 2 - .0040, .003), edge, (-W / 2 - .002, W / 2 + .002, -T / 2 - .005, T / 2 + .005, Z - H / 2 - .002, Z + H / 2 + .002), .001)
    for s in (-1, 1): c.line([(s * (W / 2 - .032), 0, -.080), (s * (W / 2 - .034), 0, -.062), (s * .065, 0, -.028), (0, 0, -.003)], .0030, twine); c.ball((s * (W / 2 - .032), 0, -.076), .0078, brass_, .001)
    c.ball((0, 0, -.001), (.0075, .0100, .0075), brass_, .001)


@prop('cabinbits', 'Deco_plaque', .0021)
def plaque(p):   # walnut, a brass plate and a worn inscription
    c = p.part('Plaque', 900); c.PRINTED = True; bv = lambda a, b: [(-a + .014, -b), (a - .014, -b), (a, -b + .014), (a, b - .014), (a - .014, b), (-a + .014, b), (-a, b - .014), (-a, -b + .014)]
    c.slab(bv(.146, .076), .020, walnut(0), r=.004); c.slab(bv(.130, .060), .006, grain(0x4A2C1C, 0x2C190F, 0, 90, .4), (0, -.010, 0), .003); c.slab(bv(.121, .051), .010, lumpy(0xD2AC58, 0xA57F38, .5, 26), (0, -.012, 0), .003)
    c.text('WITH THANKS', (0, -.017, .021), .0170, 0x4A2C1A, .002); c.text('FROM EVERY GUEST', (0, -.017, -.004), .0120, 0x4A2C1A, .002); c.text('KEEP THE FIRE LIT', (0, -.017, -.026), .0120, 0x4A2C1A, .002)
    for sx in (-1, 1): [c.ball((sx * .109, -.0185, sz * .039), (.0055, .0026, .0055), 0x6E5024, .001) for sz in (-1, 1)]


@prop('cabinbits', 'Item_candle', .0018)
def candle(p):   # its wick's tip is where the game sets the flame: (.006, .168)
    c = p.part('Candle', 1900); wax = lumpy(0xF6EAD0, 0xE3CFA6, .5, 50)
    c.lathe([(0, 0), (.052, 0), (.066, .002), (.0745, .008), (.0755, .0145), (.071, .0155), (.063, .0105), (.040, .0085), (.026, .011), (.020, .016), (.0185, .022), (.0215, .030), (.0275, .038), (.0285, .043), (.025, .045), (0, .045)], brass_, r=.0013); c.torus((0, 0, .0148), .0745, .0030, brass_)
    c.torus((.084, 0, .0155), .0195, .0050, brass_, axis=1); c.ball((.094, 0, .037), (.0125, .0100, .0045), brass_, .003)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .0236 - .0008 * np.sin(z * 90), np.maximum(z - .1600 + .0050 * (1 - ss(np.hypot(x, y), .006, .019)) + .0016 * np.sin(np.arctan2(y, x) * 2), .043 - z), .003), lambda x, y, z: mix(wax(x, y, z), 0xFFD79A, .7 * ss(z, .125, .160)), (-.026, .026, -.026, .026, .042, .164), .002)
    for a, L, w in ((.3, .045, .0052), (1.4, .022, .0042), (2.3, .070, .0055), (3.6, .030, .0046), (4.7, .055, .0050), (5.6, .016, .0040)): r = .0238; x, y = r * math.cos(a), r * math.sin(a); c.rod((x, y, .1575), (x * 1.03, y * 1.03, .1575 - L), w * .72, wax, w * .80, k=.004); c.ball((x * 1.04, y * 1.04, .1575 - L), (w, w, w * 1.3), wax, .003)
    c.line([(0, 0, .152), (.001, 0, .160), (.0035, 0, .1655), (.0055, 0, .1670)], .0022, 0x2A2420, .0018)


@prop('cabinbits', 'Decor_garland', .0038)
def garland(p):   # pine rope along the mantel, swagged between five bows
    c = p.part('Garland', 16000, vox=.0034); rng = np.random.default_rng(11); SAG = .11; G3 = (PINE, PINE_D, 0x4C7A52)
    def rope(t): f = t * 4 - min(3, int(t * 4)); return np.array([-1.35 + t * 2.7, 0, -SAG * math.sin(pi * f)])
    for k in range(4): c.line([tuple(rope(min(.9999, (k + i / 6) / 4)) if i < 6 else np.array([-1.35 + (k + 1) * .675, 0, 0])) for i in range(7)], .023, PINE_D, n=4)
    N = 1200
    for i in range(N):   # fat little sprigs all round it, combed along the rope
        t = (i + .5) / N; q = rope(t); a = i * 2.39996; u = np.array([0, -math.cos(a), math.sin(a)]); u[1] = u[1] * (.8 if u[1] > 0 else 1.05); g = rng.uniform(.5, .9) * (1 if i % 2 else -1); d = u + np.array([g, 0, 0]); d /= np.linalg.norm(d); L = rng.uniform(.034, .056); b = q + u * .012
        c.rod(tuple(b), tuple(b + d * L), .0078, G3[i % 3], .0034, k=.0015)
    for i in range(26): q = rope(rng.uniform(.03, .97)); a = rng.uniform(-1.0, 1.0); m = q + np.array([0, -.046 * math.cos(a), .044 * math.sin(a)]); [c.ball(tuple(m + np.array([math.cos(b * 2.1 + i) * .012, -.004 * b, math.sin(b * 2.1 + i) * .012])), .0115, 0xC2362C, .001) for b in range(3)]
    for i in range(12): q = rope((i + .5) / 12 + rng.uniform(-.02, .02)); c.ball((q[0], -.050, q[2] + .012), .0095, 0xD9B04A, .001)
    cone = lambda x, y, z: mix(paint(len(x), 0x7A5030), 0x43291A, .7 * (np.sin(z * 520) > .1))
    for f in (.125, .375, .625, .875):   # two pinecones at the bottom of each swag
        q = rope(f)
        for s in (-1, 1):
            X, Y, Z = q[0] + s * .032, -.036, q[2] - .050; c.P(lambda x, y, z, X=X, Y=Y, Z=Z: ell(x, y, z, (X, Y, Z), (.021, .021, .032)) - .0040 * np.abs(np.sin((z - Z) * 150 + .5)) * np.abs(np.sin(np.arctan2(y - Y, x - X) * 4 + np.floor((z - Z) * 48) * 1.6)), cone, (X - .028, X + .028, Y - .028, Y + .028, Z - .038, Z + .036), .002)
    red2 = lambda x, y, z: mix(lumpy(0xB0262A, 0x861C20, .6, 70)(x, y, z), 0xD8504A, .3 * ss(z, .01, .03))
    for i, x in enumerate((-1.35, -.675, 0, .675, 1.35)):
        for s in (-1, 1):
            with c.at((x + s * .036, -.052, .012), az=s * 24, ay=s * -10): c.P(lambda X, Y, Z: np.hypot(np.hypot(X / 1.25, Z) - .0235, Y / 2.3) - .0078, red2, (-.045, .045, -.022, .022, -.036, .036), .003)
            c.line([(x + s * .006, -.054, .004), (x + s * .022, -.058, -.030), (x + s * .036, -.052, -.066), (x + s * .042, -.050, -.090)], .0080, 0x9A2024, .0120, .003)
        c.ball((x, -.064, .010), (.0180, .0140, .0165), red2, .003)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if '--preview' in A: preview(['cabinbits'], os.path.abspath(A[A.index('--preview') + 1]))
    else: build('cabinbits')
