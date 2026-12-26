"""
The four other people's cars that build_npc_cars.py builds: their outlines (metres; side views as (y, z), plans as (y, half width), sections as
(half width, z)), and what each one carries.

  wagon    a woodie estate: ash-framed panels, cream roof, two pairs of skis on a slatted rack, cases in the back.
  sedan    a round-shouldered fifties saloon: whitewall tyres, a chrome spear, a sun visor, a blanket on the parcel shelf.
  pickup   an old farm pickup: pontoon wings, running boards, a slatted bed with split logs and a spruce under twine.
  hatch    a little bubble of a car, two-tone, a sledge in its roof basket.
"""
import bpy, math, random, sys
import numpy as np
from mathutils import Vector, Matrix
from car_kit import *
import clay_kit as ck
from clay_kit import Clay, lumpy, mix, paint as flat
DRAFT = '--draft' in sys.argv
VOX = .009 if DRAFT else .0055
HINGE, RUBBER, IRON = .15, 0x201F20, 0x2A2826
ASH, OAK, BARK, LOG, TWINE = 0xC99B60, 0x8A5530, 0x5B4030, 0xDDB680, 0xD8BE8A
UP = (0, 0, 1)
DOORS = ((-1, 'DoorL'), (1, 'DoorR'))

def cases(q, c):   # luggage behind the back seat
    for x, y, z, s, col, az in ((-.28, -1.45, .43, (.52, .30, .36), 0x8C4A2F, 6), (.30, -1.50, .43, (.46, .32, .30), 0x3F5B6B, -8), (.28, -1.50, .735, (.40, .26, .16), 0xC49A5A, 10)):
        with q.at((x, y, z), az=az):
            q.box((0, 0, 0), s, col, .03)
            for sx in (-1, 1): q.box((sx * s[0] * .28, 0, -.004), (.035, s[1] + .012, s[2] + .010), 0x4A3022, .008)
            q.line([(-.06, 0, s[2]), (-.04, 0, s[2] + .035), (.04, 0, s[2] + .035), (.06, 0, s[2])], .009, 0x4A3022)

def blanket(q, c): q.box((.05, -.98, c.belt - .10), (.95, .20, .07), lambda x, y, z: mix(mix(flat(len(x), 0xA8362B), 0x4A1A18, .6 * (np.abs(x % .10 - .05) < .018)), 0xEFE4C8, .8 * (np.abs(y % .07 - .035) < .006)), .03, sag=.008)

def parcel(q, c):
    q.box((-.25, -.99, c.belt - .04), (.26, .18, .14), 0xB98F5C, .012)
    for s in ((.03, .186, .146), (.266, .03, .146)): q.box((-.25, -.99, c.belt - .042), s, 0xA8362B, .004)

def rack(c, y0, y1, w):   # a roof rack: chrome feet and rails, ash slats across. Returns the slats' top
    z = []
    for y in np.linspace(y0, y1, 5): z.append(c.on_top([(x, y) for x in (-w, 0, w)])[0][:, 2].max() + .055)
    z = [max(z)] * 5
    for y, h in zip(np.linspace(y0, y1, 5), z): c.add(bar('Slat', (2 * w + .06, .045, .018), Vector((0, y, h)), TRIM, ASH, .005))
    for sx in (-1, 1):
        c.add(sweep('Rail', [(sx * w, y, h - .018) for y, h in zip(np.linspace(y0 + .06, y1 - .06, 5), z)], [UP] * 5, oval(.022, .022, 8), CHROME))
        for y in (y0, (y0 + y1) / 2, y1): p, _ = c.on_top([(sx * w, y)]); c.add(sweep('Foot', [p[0] - np.array([0, 0, .005]), (sx * w, y, z[0] - .01)], [(0, 1, 0)] * 2, oval(.026, .034, 8), CHROME, cap=False), bar('FootPad', (.055, .07, .014), Vector(p[0]), TRIM, RUBBER, .005))
    return z[0] + .010

def skis(c):
    z = rack(c, -.10, -1.70, .50)
    for x, col in ((-.34, 0xA8362B), (-.24, 0xA8362B), (.24, 0x35607A), (.34, 0x35607A)):
        y = np.array([-1.86, -1.80, -1.2, -.5, .10, .22, .30, .355]); h = np.array([.004, 0, 0, 0, 0, .022, .062, .115]) + z + .006; p = np.stack([np.full(8, x), y, h], 1); n = np.stack([np.zeros(8), -np.gradient(h, y), np.ones(8)], 1)
        c.add(sweep('Ski', p, n, half_round(.076, .013, 5, .005), TRIM, col), sweep('SkiStripe', p[1:6] + np.array([0, 0, .0125]), n[1:6], half_round(.016, .003, 3, .002), TRIM, 0xEFE4C8),
              bar('Binding', (.070, .11, .020), Vector((x, -.82, z + .026)), TRIM, IRON, .006), bar('Toe', (.082, .030, .034), Vector((x, -.77, z + .034)), CHROME, None, .008))
    for x in (-.07, .07): c.add(sweep('Pole', [(x, -1.75, z + .012), (x, -.45, z + .012)], [UP] * 2, oval(.016, .016, 8), CHROME), sweep('Grip', [(x, -.47, z + .014), (x, -.33, z + .014)], [UP] * 2, oval(.030, .030, 8), TRIM, IRON), turn('Basket', (x, -1.64, z + .040), (0, 1, 0), [(0, .012), (.002, .040), (.008, .040), (.010, .012)], TRIM, IRON, 14))
    for y in (-.38, -1.32): c.add(sweep('Strap', [(-.42, y, z), (-.40, y, z + .026), (0, y, z + .030), (.40, y, z + .026), (.42, y, z)], [(-1, 0, .3), UP, UP, UP, (1, 0, .3)], half_round(.034, .005, 3, .002), TRIM, 0x5A3D2A))

def woodie(c):   # ash frames round oak panels, following the flank
    z0, z1 = .47, c.belt - .055; fr = .038
    def wood(a, b, f, w):
        def col(C, n, Q): y, z = Q[:, 1], Q[:, 2]; return np.zeros(len(C), int), mix(flat(len(Q), a), b, w * ss(noise(y * .25, y * .25, z, f) + .4 * noise(y, z, z, f * 2.3), -.3, .9))
        return col
    for sg, D in DOORS:
        for y0, y1, to in ((.80, HINGE + .015, 'Body'), (HINGE - .015, -.775, D), (-.83, -1.93, 'Body')):
            o = Out(soft([(y0, z0), (y0, z1), (y1, z1), (y1, z0)], .03)); ribs = list(np.arange(y0 - .30, y1 + .15, -.30)) if y0 < -.8 else []
            def reg(x, y, z, o=o): return np.maximum(np.maximum(o(y, z), .47 - c.rr(y, z)), .5 - sg * x)
            def frame(x, y, z):
                r = reg(x, y, z); e = np.maximum(r, -(r + fr)); q = c.outer(x, y, z)
                for u in ribs: e = np.minimum(e, np.maximum(np.abs(y - u) - .016, r))
                return rmax(.007, e, q - .021, -(q + .004))
            def oak(x, y, z): q = c.outer(x, y, z); return np.maximum(np.maximum(reg(x, y, z) + .01, q - .009), -(q + .004))
            bd = (min(sg * .5, sg * .98), max(sg * .5, sg * .98), y1 - .02, y0 + .02, z0 - .02, z1 + .02); n = (y0 - y1) / .9
            c.add(panel('Ash', frame, bd, VOX, 1500 * n, wood(ASH, 0xA87844, 110, .6), [TRIM]), panel('Oak', oak, bd, VOX, 500 * n, wood(OAK, 0x5E3519, 95, .7), [TRIM]), to=to)

def gate(c):   # a chrome pull and a lamp hood for a tailgate
    c.band('end', [(x, c.belt - .13) for x in np.linspace(-.13, .13, 6)], -1, .030, .024, CHROME, closed=False, step=.2); c.band('end', [(x, c.belt - .22) for x in np.linspace(-.20, .20, 8)], -1, .045, .012, CHROME, closed=False, step=.2)

def spear(c):   # a chrome line down the flank, dipping behind the door
    for sg, D in DOORS:
        for a, b, to in ((1.86, HINGE + .012, 'Body'), (HINGE - .012, -.785, D), (-.815, -1.90, 'Body')):
            c.band('side', [(y, float(.735 - .035 * (1.9 - y) / 3.8 - .05 * ss(np.array(y), -.6, -1.0))) for y in np.linspace(a, b, 16)], sg, .028, .013, CHROME, None, to, closed=False, step=.2)

def visor(c):   # a painted peak over the windscreen
    x = np.linspace(-.52, .52, 15); n = len(x); p = onto(c.outer, [(u, 0, c.top - .070) for u in x], 1, 1, -.5, 1.0); o = p + np.array([0, .13, -.035]); o[[0, -1]] = p[[0, -1]] + np.array([0, .035, -.02])
    v = np.concatenate([p, o, p - [0, 0, .012], o - [0, 0, .010]]); f = [(0, n, 3 * n, 2 * n), (n - 1, 3 * n - 1, 4 * n - 1, 2 * n - 1)]
    for i in range(n - 1): f += [(i, i + 1, n + i + 1, n + i), (2 * n + i, 3 * n + i, 3 * n + i + 1, 2 * n + i + 1), (n + i, n + i + 1, 3 * n + i + 1, 3 * n + i)]
    c.add(angle_smooth(outward(obj('Visor', v, f, PAINT)), 40), sweep('VisorEdge', o - [0, 0, .005], [(0, 1, 0)] * n, oval(.014, .012, 6), CHROME))

def mascot(c):   # a chrome dart on the bonnet, a bead behind it
    p = c.on_top([(0, 1.66)])[0][0]; c.add(sweep('Mascot', [p + [0, .10, .014], p + [0, .04, .030], p + [0, -.06, .036], p + [0, -.15, .012]], [UP] * 4, oval(.022, .030, 8), CHROME))
    c.band('top', [(0, y) for y in np.linspace(1.48, .72, 10)], 1, .022, .010, CHROME, closed=False, step=.2)

TAXI = material('TaxiLamp', 0xFFE3AE, .3)   # the game lights it (taxi.gd)
def cab(c):   # a taxi: checks from end to end, TAXI on the front doors, a lit sign on the roof
    e, (h, r) = c.k['edge'], [f(u for u, _ in c.k['rdoor']) for f in (max, min)]; st = .038; ys = np.arange(1.84, -2.24, -st)
    for sg, D in DOORS:
        at = {k: c.on_side([(y, .802 + k * st) for y in ys], sg) for k in range(3)}; at = [p + n * .007 for p, n in at.values()]
        for to, on in ((D, lambda y: e + .015 < y < HINGE - .02), ('DoorB' + D[-1], lambda y: r + .015 < y < h - .015), ('Body', lambda y: y > HINGE + .02 or y < r - .015)):
            for odd, col in ((0, 0xF6EBCF), (1, 0x1E1B1C)):
                v, f = [], []
                for i in range(len(ys) - 1):
                    if not on(ys[i]) or not on(ys[i + 1]): continue
                    for j in (0, 1):
                        if (i + j) % 2 == odd: f.append(tuple(range(len(v), len(v) + 4))[::sg]); v += [at[j][i + 1], at[j][i], at[j + 1][i], at[j + 1][i + 1]]
                c.add(tint(obj('Check', np.array(v), f, TRIM), col), to=to)
        for a, b, to in ((1.86, HINGE + .012, 'Body'), (HINGE - .012, e + .015, D), (h - .012, r + .015, 'DoorB' + D[-1]), (r - .015, -2.23, 'Body')): c.band('side', [(y, .795) for y in np.linspace(a, b, 16)], sg, .012, .008, CHROME, None, to, closed=False, step=.2)
        p, _ = c.on_side([(-.25, .61)], sg); c.add(lettering('DoorWord', 'TAXI', .250, Matrix(((0, 0, sg, p[0][0] + sg * .001), (sg, 0, 0, -.25), (0, 1, 0, .61), (0, 0, 0, 1))), 0x1E1B1C, th=.003), to=D)
    top = c.on_top([(0, -.36)])[0][0][2]
    c.add(bar('SignFoot', (.50, .13, .035), Vector((0, -.36, top + .008)), TRIM, 0x1E1B1C, .010), bar('SignLamp', (.44, .105, .125), Vector((0, -.36, top + .085)), TAXI, None, .026),
          bar('SignCap', (.46, .12, .018), Vector((0, -.36, top + .152)), CHROME, None, .007))
    for g in (-1, 1):
        R = Matrix.Rotation(math.pi / 2, 4, 'X') if g < 0 else Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X')
        c.add(lettering('SignWord', 'TAXI', .150, Matrix.Translation((0, -.36 + g * .0525, top + .083)) @ R, 0x1E1B1C, th=.002))

def bed(c):   # the pickup's load bed: a steel floor, posts, slats, a chained tailgate, and what is on it
    y0, y1, w, z0, z1 = -.93, -2.00, .60, .52, 1.02; ym = (y0 + y1) / 2; cols = (ASH, 0xB98A52, 0xC4955A)
    c.add(bar('BedFloor', (2 * w + .04, y0 - y1, .04), Vector((0, ym, z0)), PAINT, None, .01), bar('BedHead', (2 * w + .06, .035, .42), Vector((0, y0, z0 + .20)), PAINT, None, .01), bar('Frame', (.70, y0 - y1 + .1, .14), Vector((0, ym, z0 - .10)), TRIM, 0x121213, .02))
    for sx in (-1, 1):
        for y in (y0 - .04, ym, y1 + .04):
            c.add(bar('Post', (.045, .055, z1 - z0 + .06), Vector((sx * w, y, (z0 + z1) / 2 + .02)), PAINT, None, .010))
            for z in (z1 - .04, z0 + .12): c.add(turn('Bolt', (sx * (w + .022), y, z), (sx, 0, 0), [(0, .012), (.008, .009), (.009, 0)], CHROME, None, 8))
        for i in range(3): c.add(bar('Slat', (.026, y0 - y1 - .02, .115), Vector((sx * (w - .030), ym, z0 + .115 + i * .155)), TRIM, cols[i], .007))
        a, b = np.array([sx * (w - .01), y1 + .10, z1 - .02]), np.array([sx * (w - .09), y1 - .035, z0 + .40])
        for i in range(9):   # the gate's chains
            t = (i + .5) / 9; p = a + (b - a) * t - np.array([0, 0, .05 * math.sin(math.pi * t)]); r = Matrix.Rotation(i % 2 * math.pi / 2, 3, 'Y'); ring = [np.array(r @ Vector((.011 * math.cos(u), .015 * math.sin(u), 0))) for u in np.linspace(0, math.tau, 8, endpoint=False)]
            c.add(sweep('Link', [p + q for q in ring], ring, oval(.005, .005, 4), CHROME, closed=True))
    for i in range(3): c.add(bar('GateSlat', (2 * w - .02, .028, .125), Vector((0, y1 - .012, z0 + .085 + i * .150)), TRIM, cols[2 - i], .007))
    for x in (-.50, .50): c.add(bar('GateStrap', (.05, .010, .46), Vector((x, y1 - .030, z0 + .23)), TRIM, IRON, .004))
    c.add(lettering('Gate', 'MAPLEWOOD', .105, Matrix.Translation((0, y1 - .0275, z0 + .235)) @ Matrix.Rotation(math.pi / 2, 4, 'X'), 0x4A2E1C, th=.002, font='slab'))
    rnd = random.Random(7); q = Clay('Load', .012 if DRAFT else .008); r = .078
    for row in range(3):   # split logs stacked by the cab, ends out
        for i in range(4 - row):
            s = rnd.uniform(0, 6.28); split = rnd.random() < .55
            def d(X, Y, Z, s=s, split=split):
                e = np.hypot(X, Z) - r * (1 + .05 * np.sin((np.arctan2(Z, X) - s) * 5))
                if split: e = rmax(.008, e, X * math.cos(s) + Z * math.sin(s) - .02)
                return rmax(.008, e, np.abs(Y) - .225)
            def col(X, Y, Z, s=s, split=split):
                R = np.hypot(X, Z); cut = (np.abs(Y) > .215) | split & (X * math.cos(s) + Z * math.sin(s) > .008)
                return np.where((cut & (R < r * .93))[:, None], mix(flat(len(X), LOG), 0xB98A52, .5 * (np.sin(R * 330) > .3)), lumpy(BARK, 0x3A281E, .6, 70)(X, Y, Z))
            with q.at((-.07 + i * .165 + row * .083 + rnd.uniform(-.01, .01), -1.27 + rnd.uniform(-.03, .03), z0 + .095 + row * .135)): q.P(d, col, (-.1, .1, -.24, .24, -.1, .1), .002)
    with q.at((-.36, -1.90, z0 + .19), ax=-90):   # a spruce for somebody's front room, beside the logs
        q.rod((0, 0, -.06), (0, 0, .90), .024, BARK, .008)
        for i in range(7):
            h = .08 + i * .115; R = .150 - i * .016
            q.P(lambda X, Y, Z, R=R, h=h: (np.hypot(X, Y) - R * (1 - (Z - h) / .24) * (1 + .20 * np.sin(np.arctan2(Y, X) * 9 + h * 40))) * .55, lambda X, Y, Z: mix(lumpy(0x2F5A3B, 0x1C3A27, .6, 60)(X, Y, Z), 0xEEF2F8, .85 * ss(noise(X, Y, Z, 34), .35, .7)), (-.23, .23, -.23, .23, h, h + .22), .012)
        for h in (.30, .58): q.torus((0, 0, h), .135 - h * .07, .006, TWINE)
    q.box((.36, -1.76, z0 + .02), (.34, .26, .20), 0x8E3A2C, .014); q.box((.36, -1.76, z0 + .22), (.35, .27, .028), 0x7A3024, .010); q.box((.36, -1.625, z0 + .19), (.05, .014, .05), 0xC9CCD0, .005)   # a tool chest
    q.line([(.28, -1.76, z0 + .245), (.30, -1.76, z0 + .285), (.42, -1.76, z0 + .285), (.44, -1.76, z0 + .245)], .010, IRON)
    c.add(clay(q, 3200 if DRAFT else 5200))

def boards(c):   # running boards with ribbed rubber
    for sx in (-1, 1):
        c.add(bar('Board', (.24, 1.70, .045), Vector((sx * .80, 0, .305)), PAINT, None, .016), bar('Edge', (.012, 1.66, .030), Vector((sx * .922, 0, .306)), CHROME, None, .005))
        for i in range(5): c.add(bar('Rib', (.014, 1.50, .010), Vector((sx * (.735 + i * .032), 0, .330)), TRIM, RUBBER, .004))

def basket(c):   # a roof basket with somebody's sledge in it
    z = rack(c, -.24, -1.18, .46); cen = np.array([0, -.71, 0])
    for lv in (.055, .105): P = np.array([(x, y, z + lv) for x, y in soft([(-.50, -.18), (.50, -.18), (.50, -1.24), (-.50, -1.24)], .10)]); c.add(sweep('Basket', P, (P - cen) * [1, 1, 0], oval(.014, .014, 8), CHROME, closed=True))
    for x, y in [(sx * .50, y) for sx in (-1, 1) for y in (-.34, -.71, -1.08)] + [(x, y) for x in (-.25, .25) for y in (-.18, -1.24)]: c.add(sweep('Stay', [(x, y, z - .02), (x, y, z + .105)], [(1, 0, 0)] * 2, oval(.010, .010, 6), CHROME, cap=False))
    zr = z + .010   # steam-bent runners, five slats, a rope
    for x in (-.17, .17):
        P = ck.curve([(x, -1.20, zr), (x, -.9, zr), (x, -.45, zr), (x, -.26, zr + .03), (x, -.17, zr + .11), (x, -.20, zr + .19), (x, -.28, zr + .20)], 4); t = np.gradient(P, axis=0); c.add(sweep('Runner', P, np.stack([np.zeros(len(P)), -t[:, 2], t[:, 1]], 1), oval(.026, .020, 8), TRIM, ASH))
        for y in (-1.08, -.78, -.50): c.add(bar('Strut', (.022, .026, .10), Vector((x, y, zr + .055)), TRIM, 0xB98A52, .005))
    for i, x in enumerate(np.linspace(-.16, .16, 5)): c.add(bar('SledSlat', (.058, .86, .014), Vector((x, -.76, zr + .118)), TRIM, 0xA8362B if i in (0, 4) else ASH, .005))
    for y in (-1.10, -.48): c.add(bar('SledBar', (.40, .04, .018), Vector((0, y, zr + .102)), TRIM, 0xB98A52, .005))
    R = ck.curve([(-.17, -.24, zr + .19), (-.10, -.36, zr + .150), (.02, -.50, zr + .135), (.12, -.38, zr + .150), (.17, -.24, zr + .19)], 5); c.add(sweep('Rope', R, [UP] * len(R), oval(.012, .012, 6), TRIM, TWINE))

FLAP = lambda y, z: (0, [(y, z), (y, z + .10), (y + .12, z + .10), (y + .12, z)], .02)   # the fuel flap, on the right
CARS = {
    'wagon': dict(belt=.99, top=1.56, back=-1.94, plate='SKI 041', wheel='cream', seat=(0x9C5F3A, 0xE3D3B0, 0x9C5F3A), rear=-1.02, inside=[cases], extras=[woodie, skis, gate], two=1, badge=0x3D6B4F, tail_y=-2.03, nose_y=2.05, beltline=(.70, -1.88),
        side=[(-1.98, .28), (1.96, .28), (2.03, .42), (2.04, .66), (1.97, .82), (1.75, .90), (1.2, .955), (.62, 1.0), (.2, 1.01), (-1.90, 1.01), (-2.0, .95), (-2.03, .75), (-2.02, .42)],
        plan=[(2.05, 0), (2.03, .45), (1.90, .74), (1.55, .82), (.9, .85), (-1.3, .86), (-1.75, .82), (-1.98, .72), (-2.03, .4), (-2.03, 0)], crown=.05, sec=[(.70, .25), (.80, .30), (.850, .50), (.858, .68), (.835, .88), (.79, 1.02), (.70, 1.35)],
        wings=[([(2.05, .36), (2.07, .62), (2.02, .80), (1.88, .90), (1.4, .925), (.8, .88), (.35, .70), (.30, .36)], .675, .195, .09), ([(-.70, .36), (-.80, .64), (-1.05, .79), (-1.4, .83), (-1.8, .80), (-2.02, .66), (-2.04, .36)], .70, .175, .09)],
        green=[(.66, .90), (.55, 1.0), (.10, 1.47), (-.05, 1.545), (-.6, 1.565), (-1.5, 1.55), (-1.80, 1.50), (-1.97, .98), (-1.98, .90)], gsec=[(.80, .85), (.765, 1.0), (.70, 1.30), (.655, 1.565)], ym=-.7, bow=.09,
        door=[(HINGE, .37), (HINGE, .99), (.02, 1.22), (-.08, 1.475), (-.77, 1.485), (-.80, 1.0), (-.80, .37)],
        glass=dict(door=[(.10, 1.045), (-.02, 1.22), (-.12, 1.435), (-.735, 1.445), (-.755, 1.045)], side=[[(-.87, 1.045), (-.85, 1.445), (-1.30, 1.445), (-1.32, 1.045)], [(-1.39, 1.045), (-1.37, 1.445), (-1.70, 1.43), (-1.84, 1.045)]], front=[(.61, 1.055), (.53, 1.46)], rear=[(.63, 1.10), (.55, 1.44)]),
        gutter=[(-.06, 1.503), (-.6, 1.512), (-1.4, 1.502), (-1.72, 1.475)], seams=[(2, mirror([(1.97, 0), (1.93, .50), (.76, .56), (.74, 0)]), .06), (1, [(-.62, .50), (.62, .50), (.66, .95), (-.66, .95)], .06), FLAP(-1.60, .80)],
        grille=[(-.42, .56), (.42, .56), (.45, .66), (.42, .76), (-.42, .76), (-.45, .66)], bars=('v', 17), lamp=(.655, .715, .088), tail=(.70, .70, .048), snow=[(-.52, .52, -1.80, -.12, 1.40), (-.60, .60, .62, .98, .85)]),
    'sedan': dict(belt=1.0, top=1.52, back=-1.12, plate='PIE 314', wheel='white', seat=(0x3F5E63, 0xE3D3B0, 0x3F5E63), bench=1, pleats=11, rear=-.92, inside=[blanket, parcel], extras=[spear, visor, mascot], tail_y=-2.05, nose_y=2.05, blend=.12, crown=.03,
        side=[(-1.97, .28), (1.93, .28), (1.99, .42), (2.0, .64), (1.94, .84), (1.72, .935), (1.2, .985), (.62, 1.01), (.2, 1.01), (-1.0, 1.01), (-1.45, .985), (-1.80, .90), (-1.98, .74), (-2.0, .42)],
        plan=[(2.01, 0), (1.99, .34), (1.84, .52), (1.2, .64), (.6, .79), (.2, .835), (-.9, .835), (-1.4, .76), (-1.82, .62), (-1.99, .40), (-2.01, 0)], sec=[(.70, .25), (.79, .30), (.835, .50), (.842, .68), (.825, .88), (.78, 1.02), (.70, 1.35)],
        wings=[([(2.03, .38), (2.07, .60), (2.04, .78), (1.90, .895), (1.55, .925), (1.1, .895), (.55, .80), (.05, .64), (-.10, .36)], .655, .215, .13), ([(-.62, .36), (-.72, .62), (-.95, .80), (-1.3, .875), (-1.7, .865), (-1.97, .77), (-2.06, .60), (-2.04, .36)], .655, .215, .13)],
        green=[(.64, .92), (.52, 1.01), (.15, 1.40), (.0, 1.49), (-.35, 1.53), (-.75, 1.49), (-1.02, 1.36), (-1.30, 1.05), (-1.42, .92)], gsec=[(.80, .85), (.765, 1.0), (.70, 1.28), (.62, 1.54)], gr=.13, ym=-.45, bow=.13,
        door=[(HINGE, .37), (HINGE, 1.0), (.03, 1.20), (-.07, 1.405), (-.72, 1.415), (-.79, 1.02), (-.80, .37)],
        glass=dict(door=[(.10, 1.055), (-.01, 1.20), (-.11, 1.365), (-.685, 1.375), (-.745, 1.055)], side=[[(-.86, 1.055), (-.80, 1.37), (-.92, 1.33), (-1.11, 1.055)]], front=[(.60, 1.065), (.50, 1.405)], rear=[(.56, 1.13), (.47, 1.38)]),
        gutter=[(-.08, 1.448), (-.40, 1.462), (-.78, 1.435), (-.93, 1.37)], seams=[(2, mirror([(1.90, 0), (1.86, .36), (1.2, .47), (.76, .55), (.74, 0)]), .06), (2, mirror([(-1.34, 0), (-1.36, .47), (-1.80, .42), (-1.90, 0)]), .06), FLAP(-1.60, .73)],
        grille=[(-.36, .54), (.36, .54), (.44, .64), (.34, .76), (-.34, .76), (-.44, .64)], grille_r=.09, bars=('h', 5), lamp=(.655, .735, .092), tail=(.66, .68, .050), snow=[(-.46, .46, -.86, -.06, 1.36), (-.56, .56, .60, .92, .88), (-.42, .42, -1.82, -1.36, .78)]),
    'pickup': dict(belt=1.05, top=1.66, back=-.80, plate='LOG 772', wheel='red', seat=(0x6E4A34, 0x4A3022, 0x5E4A3A), bench=1, pleats=9, extras=[boards, bed], tail_y=-2.05, nose_y=2.06, blend=.06, crown=.07, r=.10, aerial=0,
        side=[(-.80, .30), (1.88, .30), (1.95, .45), (1.96, .74), (1.90, .93), (1.68, 1.02), (1.2, 1.055), (.62, 1.065), (-.72, 1.065), (-.86, 1.0), (-.87, .42)],
        plan=[(1.97, 0), (1.94, .24), (1.80, .38), (1.2, .46), (.72, .60), (.42, .775), (.1, .79), (-.74, .79), (-.86, .72), (-.87, 0)], sec=[(.66, .27), (.76, .32), (.79, .50), (.795, .70), (.785, .92), (.755, 1.06), (.70, 1.4)],
        wings=[([(2.03, .40), (2.08, .60), (2.05, .76), (1.90, .885), (1.55, .935), (1.15, .90), (.85, .74), (.68, .50), (.62, .28), (1.0, .28)], .660, .225, .15), ([(-.72, .30), (-.80, .54), (-.96, .74), (-1.25, .845), (-1.55, .835), (-1.85, .70), (-2.0, .48), (-2.02, .30)], .745, .135, .11)],
        green=[(.58, .95), (.48, 1.06), (.20, 1.50), (.08, 1.61), (-.25, 1.665), (-.62, 1.63), (-.80, 1.50), (-.875, 1.06), (-.88, .95)], gsec=[(.785, .90), (.755, 1.06), (.70, 1.36), (.615, 1.68)], gr=.14, ym=-.3, bow=.10,
        door=[(HINGE, .40), (HINGE, 1.06), (.09, 1.30), (.0, 1.545), (-.60, 1.555), (-.70, 1.40), (-.725, 1.05), (-.725, .40)],
        glass=dict(door=[(.10, 1.11), (.04, 1.32), (-.04, 1.50), (-.575, 1.51), (-.65, 1.38), (-.675, 1.11)], front=[(.59, 1.125), (.49, 1.545)], rear=[(.50, 1.19), (.44, 1.47)]),
        gutter=[(-.02, 1.597), (-.30, 1.612), (-.60, 1.590)], seams=[(2, mirror([(1.86, 0), (1.80, .20), (1.2, .33), (.72, .42), (.70, 0)]), .06)],
        grille=[(-.20, .50), (.20, .50), (.30, .70), (.27, .92), (.16, .97), (-.16, .97), (-.27, .92), (-.30, .70)], grille_r=.10, bars=('h', 9), lamp=(.66, .775, .098), blink=(.74, .60), tail=(.745, .66, .046), snow=[(-.46, .46, -.62, .0, 1.50), (-.46, .46, .60, .90, .90)]),
    'hatch': dict(belt=.99, top=1.55, back=-1.62, plate='SNO 808', wheel='steel', seat=(0xB0492F, 0xEFE4C8, 0xB0492F), rear=-1.05, extras=[basket, gate], two=1, badge=0x35607A, tail_y=-1.92, nose_y=2.0, beltline=(.62, -1.60), blend=.10, crown=.05, r=.12, len=(2.13, -2.03),
        side=[(-1.80, .28), (1.84, .28), (1.93, .42), (1.95, .62), (1.86, .80), (1.6, .905), (1.15, .965), (.62, 1.0), (.2, 1.01), (-1.55, 1.01), (-1.78, .92), (-1.88, .72), (-1.86, .42)],
        plan=[(1.96, 0), (1.92, .36), (1.74, .58), (1.2, .70), (.6, .80), (.1, .835), (-1.0, .83), (-1.5, .76), (-1.80, .58), (-1.88, .32), (-1.89, 0)], sec=[(.68, .25), (.78, .30), (.83, .48), (.84, .66), (.82, .88), (.77, 1.02), (.70, 1.35)],
        wings=[([(1.98, .40), (2.01, .60), (1.95, .78), (1.76, .885), (1.4, .905), (1.0, .85), (.62, .70), (.45, .50), (.40, .32)], .660, .215, .16), ([(-.70, .32), (-.78, .55), (-.95, .76), (-1.25, .86), (-1.55, .84), (-1.80, .70), (-1.91, .52), (-1.90, .32)], .660, .215, .16)],
        green=[(.62, .90), (.52, 1.0), (.18, 1.40), (.02, 1.505), (-.35, 1.555), (-.95, 1.535), (-1.35, 1.44), (-1.62, 1.14), (-1.72, .90)], gsec=[(.79, .85), (.755, 1.0), (.70, 1.28), (.61, 1.56)], gr=.15, ym=-.6, bow=.13,
        door=[(HINGE, .37), (HINGE, .99), (.04, 1.20), (-.06, 1.43), (-.73, 1.44), (-.79, 1.02), (-.80, .37)],
        glass=dict(door=[(.10, 1.045), (.0, 1.20), (-.10, 1.39), (-.695, 1.40), (-.745, 1.045)], side=[[(-.87, 1.045), (-.82, 1.395), (-1.10, 1.375), (-1.30, 1.25), (-1.44, 1.045)]], front=[(.59, 1.055), (.49, 1.43)], rear=[(.53, 1.10), (.45, 1.37)]),
        gutter=[(-.08, 1.473), (-.40, 1.492), (-.90, 1.48), (-1.12, 1.425)], seams=[(2, mirror([(1.80, 0), (1.74, .40), (1.2, .50), (.76, .58), (.74, 0)]), .07), (1, [(-.46, .52), (.46, .52), (.54, .74), (.52, .95), (-.52, .95), (-.54, .74)], .08), FLAP(-1.60, .72)],
        grille=[(-.24, .56), (.24, .56), (.31, .63), (.24, .70), (-.24, .70), (-.31, .63)], grille_r=.06, bars=('h', 3), lamp=(.640, .700, .108), blink=(.44, .60), tail=(.66, .66, .046), snow=[(-.48, .48, -1.28, -.08, 1.38), (-.56, .56, .60, .92, .86)]),
}
# The station's taxi (godot/scripts/taxi.gd), after the old Checker cabs (Christian's photos): upright and slab-sided, a tall roof, twin headlamps, a wide
# chrome grille over a deep bumper, four doors and four seats. Its rear axle is 40 cm further back than the others'. Not one of the four the game picks
# from (npc_car_model.gd). You ride in it, so its pillars are lined inside, where the others' are painted.
def rear_doors(c):   # their handles and armrests
    for sg, D in ((-1, 'DoorBL'), (1, 'DoorBR')):
        p, n = c.on_side([(-1.34 + d, c.belt - .112 - abs(d) * .04) for d in (.075, .04, 0, -.04, -.075)], sg); lift = np.array([.006, .026, .030, .026, .006])[:, None]
        c.add(sweep('Handle', p + n * lift, n, oval(.020, .012), CHROME), *(turn('HandleFoot', p[i] - n[i] * .004, n[i], [(0, .017), (.007, .015), (.009, 0)], CHROME, None, 12) for i in (0, 4)), to=D)
        m, _ = c.on_side([(-1.05, c.belt + .025)], sg); c.add(bar('Armrest', (.05, .30, .045), Vector((sg * (abs(m[0][0]) - .085), -1.05, c.belt - .27)), TRIM, 0xE7C265, .018), to=D)
CARS['taxi'] = dict(belt=1.0, top=1.60, edge=-.64, back=-1.68, axle=-1.70, plate='CAB 7', wheel='thin', lined=True, seat=(0x3A2E2A, 0xE7C265, 0x3A2E2A), four=1, rear=-1.36, extras=[cab, rear_doors], tail_y=-2.45, nose_y=2.05, len=(2.13, -2.56),
    blend=.015, crown=.035, r=.06, bump_h=1.45, pad=(.39, .10), wheel_y=.09,
    side=[(-2.36, .29), (1.95, .29), (2.02, .42), (2.04, .84), (1.97, .955), (1.3, .985), (.62, 1.0), (.2, 1.01), (-1.75, 1.01), (-2.22, .98), (-2.39, .92), (-2.43, .72), (-2.41, .42)],
    plan=[(2.05, 0), (2.03, .52), (1.95, .78), (1.5, .84), (.9, .85), (-1.5, .85), (-2.0, .84), (-2.33, .77), (-2.42, .52), (-2.44, 0)], sec=[(.74, .25), (.83, .30), (.853, .46), (.856, .80), (.835, .92), (.79, 1.02), (.70, 1.35)],
    wings=[([(2.05, .36), (2.07, .60), (2.05, .85), (1.93, .945), (1.3, .962), (.75, .93), (.45, .80), (.40, .36)], .69, .166, .07), ([(-1.05, .36), (-1.10, .78), (-1.35, .925), (-2.1, .945), (-2.36, .88), (-2.45, .66), (-2.43, .36)], .69, .166, .07)],
    green=[(.52, .92), (.43, 1.01), (.20, 1.47), (.06, 1.575), (-.4, 1.605), (-1.40, 1.60), (-1.62, 1.53), (-1.87, 1.04), (-1.94, .92)], gsec=[(.81, .85), (.785, 1.0), (.735, 1.35), (.675, 1.62)], gr=.10, ym=-.65, bow=.10,
    door=[(HINGE, .37), (HINGE, 1.0), (.13, 1.20), (.03, 1.495), (-.61, 1.505), (-.64, 1.40), (-.64, .37)],   # front and back doors .79 m wide each
    rdoor=[(-.685, .37), (-.685, 1.40), (-.715, 1.505), (-1.405, 1.50), (-1.475, 1.02), (-1.475, .74), (-1.38, .658), (-1.31, .565), (-1.25, .37)],
    glass=dict(door=[(.10, 1.055), (.08, 1.20), (-.01, 1.450), (-.56, 1.460), (-.595, 1.40), (-.595, 1.055)], side=[[(-.73, 1.055), (-.73, 1.40), (-.765, 1.460), (-1.345, 1.450), (-1.405, 1.20), (-1.425, 1.055)], [(-1.535, 1.055), (-1.485, 1.44), (-1.52, 1.425), (-1.72, 1.055)]], front=[(.655, 1.065), (.585, 1.465)], rear=[(.60, 1.12), (.53, 1.43)]),
    gutter=[(.02, 1.535), (-.4, 1.545), (-1.38, 1.54), (-1.62, 1.46)], seams=[(2, mirror([(1.94, 0), (1.90, .47), (1.2, .54), (.62, .58), (.60, 0)]), .06), (2, mirror([(-1.95, 0), (-1.96, .55), (-2.30, .53), (-2.36, 0)]), .06), FLAP(-2.28, .62)],
    grille=[(-.47, .55), (.47, .55), (.49, .63), (.40, .77), (.30, .80), (-.30, .80), (-.40, .77), (-.49, .63)], grille_r=.05, bars=('h', 5), lamp=(.735, .815, .058), lamp2=.600, blink=(.665, .670), tail=(.70, .70, .050), snow=[(-.46, .46, -2.31, -1.98, .85)])
