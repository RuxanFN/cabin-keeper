"""
The zipline home (Kevin, 2027-01-01; docs/superpowers/specs/2027-01-01-zipline-home-design.md): the jetty it leaves from at the lookout tower's corner,
the seat and its trolley, and the landing in front of the cabin with the winch. scripts/zipline.gd sets them down and strings the cable.

  blender.exe -b --factory-startup --python build_clay_zipline.py -- zipline [--out <dir>] [--preview <png>]

The ride goes along +Y (the game's -Z). Zip_jetty stands on its boards (z 0) with the frame at y 0; Zip_land on the ground with its frame at y 0;
Zip_seat hangs from the middle of the cable. The numbers in capitals are zipline.gd's too.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_cellar import *
SETS.clear(); RES.update(zipline=4096)
OLD, OLD_D, RED, RED_D = 0x8F6F4C, 0x5A4229, 0x9A3B2E, 0x662219
old = lambda axis=0: grain(OLD, OLD_D, axis, 90, .55); grey = lambda axis=0: grain(0x9C8A70, 0x685844, axis, 90, .5); post = lambda axis=2: grain(0x6E4C34, 0x3C2719, axis, 90, .6)
red = lambda axis=0: grain(RED, RED_D, axis, 90, .5)
SNOW_ = lumpy(0xF1F5FB, 0xD5E0EE, .35, 9); STEEL_ = lumpy(0x8E9297, 0x5C6066, .5, 60); ROPE_ = lumpy(0xD8C193, 0x9F8556, .6, 140); HIDE = lumpy(0x6B4128, 0x3E2415, .5, 50)
HIGH = 2.42        # the cable over the jetty's boards at the frame
LOW = 2.30         # and over the ground at the landing's
SEAT = -1.64       # the seat's top under the cable
BAR = (.34, -1.20) # the grab bar: ahead of it, under the cable
WHEEL = .062       # a trolley wheel's tread

def snow(c, at, size, seed=0):   # a soft pad of it on something flat
    x0, y0, z0 = at; c.P(lambda x, y, z: smax(ell(x, y, z, (x0, y0, z0), size) + .006 * noise(x + seed, y, z, 14), -(z - z0), .012), SNOW_, (x0 - size[0], x0 + size[0], y0 - size[1], y0 + size[1], z0 - .01, z0 + size[2]), .004)
def bolt(c, at, axis=1, r=.017):
    q = [r, r, r]; q[axis] = .010; c.ball(at, q, IRON_)
def pulley(c, at, r=.085):   # a grooved wheel on a pin along X, in an iron cheek either side
    x, y, z = at
    c.P(lambda a, b, e: smax(np.hypot(b - y, e - z) - r + .018 * (1 - np.clip(np.abs(a - x) / .018, 0, 1)), np.abs(a - x) - .020, .003), STEEL_, (x - .02, x + .02, y - r, y + r, z - r, z + r), .001)
    for s in (-1, 1): c.box((x + s * .030, y, z - .035), (.010, .075, r + .125), IRON_, .004)
    c.rod((x - .042, y, z), (x + .042, y, z), .014, IRON_)

@prop('zipline', 'Zip_jetty', .0062)
def jetty(p):
    R = random_.Random(4); c = p.part('Jetty', 11000); W = .53
    y = -1.75; i = 0
    while y < 1.74:   # boards across it, each its own tone; the corner past the deck only
        c.box((R.uniform(-.008, .008), y + .07, -.045), (2 * W + R.uniform(-.02, .03), .132, .045), (old, grey, old, post)[R.randrange(4)](0), .010, .002, .002); y += .1445; i += 1
    for s in (-1, 1):
        c.box((s * .40, .42, -.235), (.11, 2.62, .185), post(1), .016, .003, .003)
        c.rod((s * .40, 1.05, -.20), (s * .33, -1.25, -2.15), .062, post(2), k=.006)      # a strut back to the tower's leg
        c.box((s * .50, 0, -.24), (.135, .135, 2.98), post(), .020, .004, .004)           # the frame
        c.rod((s * .50, -.05, 1.95), (s * .50, -1.22, .02), .040, post(2), k=.006)        # its stay
        c.rod((s * .50, .0, 2.13), (s * .20, .0, 2.56), .040, post(2), k=.006)
        y0 = -1.70 if s < 0 else -.66                                                     # the rail, from the deck's own on
        for y in ((-1.68, -.86) if s < 0 else (-.64,)) + (.62, 1.36): c.rod((s * .50, y, -.20), (s * .50, y, 1.03), .037, post(2), k=.004)
        for z, r in ((1.02, .040), (.54, .029)): c.rod((s * .50, y0, z), (s * .50, 1.40, z), r, old(1), k=.004)
        for k in range(3): snow(c, (s * .50, y0 + .35 + k * (1.05 - y0) / 2.4, 1.045), (.045, .24 + .05 * (k == 1), .036), k + s)
        for z in (1.0, .54): bolt(c, (s * .50 - s * .055, .62, z), 0)
    c.box((0, 0, 2.54), (1.34, .165, .165), post(0), .024, .004, .004); [bolt(c, (s * .50, -.088, 2.62)) for s in (-1, 1)]
    snow(c, (-.28, 0, 2.70), (.34, .085, .062), 1); snow(c, (.36, 0, 2.70), (.26, .080, .050), 7); snow(c, (.33, 1.18, -.004), (.17, .30, .040), 3); snow(c, (-.38, -.42, -.004), (.11, .34, .034), 5)
    pulley(c, (0, 0, HIGH - .085)); pulley(c, (-.50, -.115, HIGH - .13), .060)
    c.rod((-.012, -.012, HIGH), (-.50, -.112, HIGH - .066), .0135, STEEL_, k=.001)        # the cable's tail over to the post and down it
    c.line([(-.50, -.176, HIGH - .14), (-.517, -.120, 1.9), (-.517, -.105, 1.2), (-.517, -.105, .80), (-.500, -.108, .735), (-.483, -.105, .80), (-.483, -.105, 1.25), (-.478, -.108, 1.56), (-.470, -.130, 1.63)], .0135, STEEL_, k=.001)
    c.box((-.50, -.075, .70), (.105, .020, .19), IRON_, .006); c.torus((-.50, -.108, .775), .027, .010, IRON_, 1)   # the ring it turns round
    c.box((-.30, -.62, .0), (.36, .26, .020), old(0), .006)                                 # a crate for the loose clamps
    for s in (-1, 1): c.box((-.30, -.62 + s * .12, .015), (.36, .020, .115), old(0), .006); c.box((-.30 + s * .17, -.62, .015), (.020, .25, .115), old(1), .006)
    for i in range(3):   # the clamps: a saddle behind, a U of rod, two nuts
        z = .93 + .20 * i; k = p.part('Clamp%d' % i, 520, pivot=('ClampAt%d' % i, (-.50, -.115, z)))
        k.box((-.50, -.100, z - .030), (.094, .030, .060), IRON_, .007)
        for s in (-1, 1): k.rod((-.50 + s * .033, -.105, z), (-.50 + s * .033, -.168, z), .0085, STEEL_); k.ball((-.50 + s * .033, -.150, z), (.017, .010, .017), BRASS_)
        k.box((-.50, -.143, z - .014), (.088, .010, .028), IRON_, .004)

@prop('zipline', 'Zip_seat', .0036)
def seat(p):
    c = p.part('Trolley', 3600)
    for s in (-1, 1):
        c.P(lambda x, y, z, s=s: smax(poly2(y, z, [(-.235, .030), (-.205, .105), (.205, .105), (.235, .030), (.075, -.100), (-.075, -.100)]) - .012, np.abs(x - s * .040) - .007, .003), red(1), (s * .040 - .01, s * .040 + .01, -.25, .25, -.12, .125), .001)
        for y in (-.14, .14): bolt(c, (s * .050, y, WHEEL), 0, .022)
        bolt(c, (s * .050, 0, -.075), 0, .020)
    c.rod((-.05, 0, -.075), (.05, 0, -.075), .013, IRON_); c.box((0, 0, .088), (.074, .30, .018), IRON_, .005); c.box((0, .236, .012), (.080, .030, .075), HIDE, .012)   # a leather bumper ahead
    for i, y in enumerate((-.14, .14)):
        w = p.part('Wheel%d' % i, 700, pivot=('Axle%d' % i, (0, y, WHEEL)))
        w.P(lambda x, b, z, y=y: smax(np.hypot(b - y, z - WHEEL) - .050 - .030 * ss(np.abs(x), .006, .022), np.abs(x) - .024, .003), STEEL_, (-.025, .025, y - .083, y + .083, WHEEL - .083, WHEEL + .083), .001)
        for a in range(5): t = a * tau / 5; w.ball((.024, y + math.cos(t) * .034, WHEEL + math.sin(t) * .034), (.004, .009, .009), IRON_); w.ball((-.024, y + math.cos(t) * .034, WHEEL + math.sin(t) * .034), (.004, .009, .009), IRON_)
    c = p.part('Swing', 9000, pivot=('Hang', (0, 0, -.075))); by, bz = BAR; w = .285
    c.torus((0, 0, -.110), .034, .012, IRON_, 0); c.rod((0, 0, -.145), (0, 0, -.285), .017, IRON_); c.ball((0, 0, -.215), (.026, .026, .030), BRASS_)   # a swivel
    c.rod((-w - .035, 0, -.300), (w + .035, 0, -.300), .026, oak(0)); c.rod((0, -.02, -.300), (0, by + .03, -.300), .020, oak(1)); c.rod((-.20, by, -.300), (.20, by, -.300), .019, oak(0)); c.rod((0, .02, -.17), (0, by - .03, -.285), .009, IRON_)
    for s in (-1, 1):
        c.rod((s * w, 0, -.30), (s * w, 0, SEAT + .01), .0125, ROPE_); c.torus((s * w, 0, -.300), .030, .0125, ROPE_, 0); c.ball((s * w, 0, SEAT - .062), (.030, .030, .026), ROPE_); c.ball((s * w, 0, SEAT + .030), (.019, .019, .024), ROPE_)
        c.rod((s * .172, by, -.30), (s * .172, by, bz), .0078, ROPE_); c.torus((s * .172, by, -.300), .023, .0080, ROPE_, 0); c.torus((s * .172, by, bz), .024, .0080, ROPE_, 0)
        c.ball((s * .218, by, bz), .0235, BRASS_)
    c.rod((-.21, by, bz), (.21, by, bz), .0165, oak(0)); c.rod((-.052, by, bz), (.052, by, bz), .0205, HIDE)
    c.box((0, 0, SEAT - .040), (.68, .255, .036), red(0), .014, .003, .002); c.box((0, 0, SEAT - .006), (.50, .225, .040), check(0xE8D9BC, 0x3F6076, .050, (0, 1)), .018, .004, .003)   # a plank and a gingham cushion
    for s in (-1, 1): c.box((s * .20, 0, SEAT - .066), (.050, .230, .030), oak(1), .008)
    c.line([(-w, -.01, SEAT + .33), (-.16, -.125, SEAT + .285), (0, -.155, SEAT + .275), (.16, -.125, SEAT + .285), (w, -.01, SEAT + .33)], .016, HIDE, k=.003)   # the strap behind your back

@prop('zipline', 'Zip_land', .0062)
def land(p):
    R = random_.Random(9); c = p.part('Land', 12000); T = .18
    y = -2.05
    while y < .62:
        c.box((R.uniform(-.012, .012), y + .07, T - .045), (1.62 + R.uniform(-.03, .04), .134, .045), (old, grey, old, post)[R.randrange(4)](0), .010, .002, .002); y += .1455
    for s in (-1, 0, 1): c.box((s * .66, -.70, -.10), (.13, 2.62, .235), post(1), .018, .003, .003)
    for s in (-1, 1):
        c.box((s * .62, 0, -.55), (.165, .165, 3.16), post(), .024, .004, .004); c.rod((s * .62, .03, 2.02), (s * .22, .03, 2.44), .045, post(2), k=.006)
        c.rod((s * .62, .06, 2.30), (s * .74, 1.55, .05), .012, STEEL_, k=.001); c.rod((s * .742, 1.60, .22), (s * .730, 1.45, -.45), .040, post(2)); c.torus((s * .738, 1.54, .085), .045, .010, IRON_, 2)   # guyed back to a stake
        snow(c, (s * .62, .0, 2.60), (.10, .10, .065), s)
        snow(c, (s * .88, -.9, -.02), (.28, 1.05, .15), s * 3); snow(c, (s * .60, .48, T - .004), (.19, .16, .05), s + 6)
    c.box((0, 0, 2.40), (1.62, .175, .185), post(0), .024, .004, .004); [bolt(c, (s * .62, -.094, 2.49)) for s in (-1, 1)]; snow(c, (.02, 0, 2.58), (.44, .095, .07), 2)
    c.box((0, -.100, 2.44), (.78, .030, .245), red(0), .014, .002, .002); c.text('HOME', (0, -.115, 2.562), .135, 0xF6E8C8)
    pulley(c, (0, 0, LOW - .085)); pulley(c, (.62, .125, LOW - .17), .060)
    c.rod((.012, .012, LOW), (.60, .125, LOW - .108), .0135, STEEL_, k=.001); c.line([(.62, .187, LOW - .17), (.66, .150, 1.7), (.80, .06, 1.10)], .0135, STEEL_, k=.001)
    for s in (-1, 1):   # a rope-wound buffer on the frame's lower bar, for the seat to nudge
        c.rod((s * .13, -.10, 2.02), (s * .13, -.02, 2.40), .010, IRON_)
    c.rod((-.19, -.11, 2.0), (.19, -.11, 2.0), .040, ROPE_); [c.torus((-.15 + .06 * k, -.11, 2.0), .037, .009, ROPE_, 0) for k in range(6)]
    for s in (-1, 1): c.box((.78 + s * .125, 0, .74), (.022, .20, .42), IRON_, .010)       # the winch's cheeks, on a bracket off the right post
    c.box((.74, 0, .70), (.32, .18, .045), post(0), .010); c.rod((.66, .0, .42), (.90, .0, .71), .030, post(2))
    c.torus((-.96, 0, 2.285), .018, .006, IRON_, 1); c.rod((-.70, 0, 2.47), (-.99, 0, 2.47), .030, post(0)); c.rod((-.96, 0, 2.47), (-.96, 0, 2.30), .007, IRON_)   # the lantern's arm
    k = p.part('Crank', 2200, pivot=('CrankPivot', (.78, 0, .98)))
    k.rod((.60, 0, .98), (.985, 0, .98), .019, STEEL_); k.rod((.675, 0, .98), (.885, 0, .98), .058, STEEL_); [k.torus((.69 + .027 * i, 0, .98), .060, .0135, STEEL_, 0) for i in range(8)]
    for s in (-1, 1): k.P(lambda x, y, z, s=s: smax(np.hypot(y, z - .98) - .108 - .008 * np.sign(np.sin(np.arctan2(z - .98, y) * 14)) * (s > 0), np.abs(x - .78 - s * .100) - .008, .002), IRON_, (.77 + s * .1, .79 + s * .1, -.12, .12, .86, 1.10), .001)
    k.box((.985, 0, .955), (.022, .050, .29), IRON_, .008); k.rod((.985, 0, 1.215), (1.14, 0, 1.215), .0125, IRON_); k.rod((1.005, 0, 1.215), (1.135, 0, 1.215), .0210, red(0)); k.ball((1.14, 0, 1.215), .020, BRASS_)
    l = p.part('Lantern', 1500, pivot=('LanternHang', (-.96, 0, 2.285)))
    l.torus((-.96, 0, 2.235), .045, .0065, IRON_, 1); l.lathe([(0, 2.13), (.075, 2.13), (.030, 2.195), (0, 2.20)], IRON_, (-.96, 0, 0)); l.cyl((-.96, 0, 1.885), .070, .030, IRON_)
    for a in range(4): t = a * tau / 4 + .78; l.rod((-.96 + .060 * math.cos(t), .060 * math.sin(t), 1.90), (-.96 + .060 * math.cos(t), .060 * math.sin(t), 2.14), .0065, IRON_)
    l.cyl((-.96, 0, 1.912), .024, .050, 0xF1E6CC, .004); g = p.part('LanternGlow', 400, pivot=('GlowAt', (-.96, 0, 1.99))); g.lathe([(0, 1.962), (.017, 1.975), (.012, 2.005), (0, 2.045)], 0xFFC66B, (-.96, 0, 0))


if __name__ == '__main__':
    import build_clay_props
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if '--preview' in A: preview(['zipline'], os.path.abspath(A[A.index('--preview') + 1]))
    else: build('zipline')
