"""
The little things along the sled run, for whoever gets off and looks: the hut's clutter, a robin on the bridge's beam, a snow cat, a
trout frozen in the ice, somebody's front door in the hollow log, the cocoa stall. Used by build_sledcourse.py. Everything faces -y.
"""
import math
import numpy as np
from mathutils import Vector, Matrix
from sled_kit import *
PI = math.pi
GLASS = mat('Window', (1, .80, .45), .5, 2.2)
FUR, FUR2, PINK = mat('Fur', (.86, .85, .86), .95), mat('FurRed', (.64, .33, .18), .95), mat('Pink', (.86, .55, .55), .8)
FISH, COCOA, PAPER, SLATE = mat('Trout', (.93, .56, .36), .6, .25), mat('Cocoa', (.30, .17, .11), .7), mat('Paper', (.95, .90, .77), .9), mat('Slate', (.17, .21, .22), .85)


def at(b, p, turn=0, k=1.0):
    """The next shapes go here; hand back the frame to restore."""
    was = b.t.copy(); b.t = was @ Matrix.Translation(p) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Scale(k, 4); return was


def robin(b, p, turn=0, k=1.0):
    was = at(b, p, turn, k); b.ball((0, .01, .085), (.062, .080, .066), PLANK[2], seg=12, rings=8); b.ball((0, -.030, .080), (.052, .056, .054), CLOTH[0], seg=12, rings=8); b.ball((0, .0, .048), (.045, .055, .032), WHITE, seg=10, rings=6)
    b.ball((0, -.042, .152), .045, PLANK[2], seg=12, rings=8); b.ball((0, -.062, .143), (.034, .030, .034), CLOTH[0], seg=10, rings=6); b.cone((0, -.082, .150), (0, -.118, .146), .011, CUT, 6); b.box((0, .115, .075), (.036, .090, .010), PLANK[2], (.25, 0, 0), .003)
    for s in (1, -1): b.ball((s * .022, -.079, .163), .0075, COAL, seg=6, rings=4); b.ball((s * .056, .025, .088), (.018, .062, .036), BARK[2], seg=8, rings=6); b.tube([(s * .02, 0, .03), (s * .022, -.006, 0)], .004, BARK[2], 4); b.box((s * .022, -.014, .003), (.012, .034, .005), BARK[2], bev=0)
    b.t = was


def rabbit(b, p, turn=0, k=1.0, up=False):
    was = at(b, p, turn, k); z = .10 if up else 0; b.ball((0, .06, .13 + z * .3), (.105, .150 - z * .5, .125 + z * .6), FUR); b.ball((0, -.07, .13 + z), (.075, .085, .095), FUR, seg=12, rings=8); b.ball((0, -.13, .24 + z), (.066, .080, .064), FUR, seg=12, rings=8); b.ball((0, .205 - z * .3, .11), .042, WHITE, .2, 1, 9, 6)
    b.ball((0, -.205, .235 + z), (.012, .009, .009), PINK, seg=7, rings=5)
    for s in (1, -1):
        b.ball((s * .046, -.170, .262 + z), .011, COAL, seg=8, rings=5); b.ball((s * .024, -.194, .222 + z), (.022, .017, .017), WHITE, seg=8, rings=5); b.ball((s * .034, -.085, .365 + z), (.019, .013, .080), FUR, seg=9, rings=7); b.ball((s * .034, -.097, .365 + z), (.010, .005, .060), PINK, seg=8, rings=6)
        b.ball((s * .075, .05, .055), (.045, .105, .055), FUR, seg=10, rings=6); b.ball((s * .04, -.135, .025 + z * 1.3), (.022, .045, .024), FUR, seg=8, rings=5)
    b.t = was


def squirrel(b, p, turn=0, k=1.0):
    was = at(b, p, turn, k); b.ball((0, .02, .11), (.062, .070, .100), FUR2, seg=12, rings=8); b.ball((0, -.035, .10), (.038, .035, .070), PAPER, seg=10, rings=7); b.ball((0, -.045, .235), (.046, .055, .045), FUR2, seg=12, rings=8); b.ball((0, -.098, .226), .009, COAL, seg=6, rings=4)
    b.tube([(0, .07, .03), (0, .150, .08), (0, .165, .19), (0, .120, .29), (0, .165, .345), (0, .200, .315)], [.026, .050, .062, .058, .042, .014], FUR2, 10)
    for s in (1, -1): b.ball((s * .029, -.080, .250), .009, COAL, seg=7, rings=5); b.cone((s * .028, -.035, .27), (s * .034, -.030, .315), .015, FUR2, 6); b.ball((s * .046, -.015, .045), (.030, .060, .040), FUR2, seg=9, rings=6); b.tube([(s * .045, -.03, .16), (s * .035, -.085, .145), (s * .012, -.10, .15)], .012, FUR2, 6)
    b.ball((0, -.115, .150), (.021, .021, .025), CUT, seg=9, rings=6); b.ball((0, -.115, .166), (.023, .023, .012), BARK[1], seg=9, rings=5); b.t = was


def mug(b, p, m, turn=0, full=True):
    was = at(b, p, turn); b.tube([(0, 0, 0), (0, 0, .085)], .036, m, 12); b.ring((0, 0, .083), .035, .035, .006, WHITE, 13, 5); b.tube([(.032, 0, .065), (.062, 0, .060), (.062, 0, .030), (.032, 0, .022)], .007, m, 6)
    if full: b.ball((0, 0, .080), (.030, .030, .008), COCOA, seg=10, rings=4); b.box((.008, .006, .092), (.018, .018, .014), WHITE, (.2, .1, .4), .003); b.box((-.012, -.008, .091), (.017, .017, .014), WHITE, (0, .2, 1), .003)
    b.t = was


def lantern(b, p, k=1.0, hook=.25):
    """A hanging storm lantern, `p` its hook."""
    was = at(b, p, 0, k); z = -hook; b.tube([(0, 0, 0), (0, 0, z)], .005, IRON, 5); b.ring((0, 0, z - .06), .075, .075, .005, IRON, 11, 5, 0, PI, True); b.tube([(0, 0, z - .07), (0, 0, z - .03)], [.075, .025], IRON, 12); b.tube([(0, 0, z - .23), (0, 0, z - .07)], .055, BULBS[0], 12); b.tube([(0, 0, z - .27), (0, 0, z - .23)], .078, IRON, 12)
    for a in range(4): x, y = math.cos(a * PI / 2 + .8) * .066, math.sin(a * PI / 2 + .8) * .066; b.tube([(x, y, z - .24), (x, y, z - .06)], .006, IRON, 5)
    b.t = was


def wreath(b, p, r=.20, turn=0):
    was = at(b, p, turn)
    for i in range(46):
        a = i * 2 * PI / 46; c = Vector((math.cos(a) * r, 0, math.sin(a) * r))
        for k in range(4): q = R.uniform(0, 6.28); d = Vector((-math.sin(a) * .5 + math.cos(a) * math.cos(q), math.sin(q) * .8, math.cos(a) * .5 + math.sin(a) * math.cos(q))) * r * .34; b.tube([c, c + d], [.010, .003], SPRUCE[(i + k) % 2], 3)
        if i % 9 == 2: b.ball(c + Vector((0, -.04, 0)), .016, CLOTH[0], seg=7, rings=5)
    for s in (1, -1): b.ball((s * .055, -.05, -r), (.050, .018, .030), CLOTH[0], seg=9, rings=6); b.box((s * .030, -.045, -r - .075), (.030, .008, .11), CLOTH[0], (0, s * .3, 0), .003)
    b.ball((0, -.06, -r), .020, CLOTH[2], seg=8, rings=5); b.t = was


def icicles(b, a, c, most=.35, gap=.13):
    a, c = Vector(a), Vector(c); n = int((c - a).length / gap)
    for i in range(n):
        if R.random() < .7: p = a.lerp(c, (i + R.random()) / n); b.cone(p, p - Z * R.uniform(.06, most), R.uniform(.014, .026), ICICLE, 5)


def hut_details(b, w, d0, d1, H):
    for s in (1, -1): icicles(b, (s * (w + .55), d0 - .6, H + .22), (s * (w + .55), d1 + .9, H + .22), .30)
    y = d0 + .17   # the back wall: a painted board of the run, a clock-high shelf, a coil of rope, a snow shovel and a broom
    b.box((0, y, 1.62), (1.30, .04, .92), PLANK[2], bev=.02); b.box((0, y + .025, 1.62), (1.18, .02, .80), PAPER, bev=.006)
    run = [(-.44, .28), (-.30, .20), (-.22, .02), (-.06, -.02), (.06, .06), (.16, -.06), (.02, -.17), (.08, -.28), (.24, -.25), (.42, -.28)]
    b.tube([(-x, y + .038, 1.62 + z) for x, z in run], .016, CLOTH[3], 6); b.ball((.44, y + .045, 1.90), (.03, .012, .03), CLOTH[1], seg=8, rings=5); b.ball((-.42, y + .045, 1.34), (.03, .012, .03), CLOTH[0], seg=8, rings=5)
    for x, z in ((-.45, .15), (-.33, .24), (-.20, .16), (-.38, -.02), (.34, -.12), (.42, -.24), (.24, -.30)): b.cone((x, y + .036, 1.62 + z - .04), (x, y + .036, 1.62 + z + .06), .032, SPRUCE[1], 5)
    b.text('THE RUN', (0, y + .038, 1.95), .085, RED[0], (PI / 2, 0, PI), .003)
    b.box((1.75, y + .08, 1.35), (1.25, .22, .04), PLANK[1])
    for x in (1.30, 2.20): b.box((x, y + .06, 1.25), (.04, .16, .16), PLANK[2], (.5, 0, 0))
    for i, x in enumerate((1.25, 1.40, 1.55)): mug(b, (x, y + .09, 1.37), CLOTH[(0, 3, 1)[i]], 1.2 + i, False)
    b.tube([(1.82, y + .08, 1.37), (1.82, y + .08, 1.60)], .050, CLOTH[1], 12); b.tube([(1.82, y + .08, 1.60), (1.82, y + .08, 1.66)], [.040, .036], IRON, 12); b.box((2.12, y + .08, 1.43), (.26, .15, .12), CLOTH[2], bev=.02); b.box((2.12, y + .08, 1.495), (.27, .16, .03), RED[0], bev=.006)
    for i in range(4): b.ring((-1.55, y + .05 + i * .022, 1.55), .17 - (i % 2) * .012, .19, .014, ROPE, 18, 6, up=True)
    b.tube([(-1.55, y, 1.76), (-1.55, y + .13, 1.77)], .014, IRON, 6)
    b.tube([(-2.05, y + .22, .05), (-2.10, y + .06, 1.45)], .017, CUT, 7); b.box((-2.046, y + .20, .22), (.30, .03, .36), IRON, (.12, 0, 0), .01); b.tube([(-2.42, y + .22, .32), (-2.46, y + .06, 1.55)], .015, CUT, 7)
    for i in range(16): b.tube([(-2.42 + (i % 8 - 3.5) * .012, y + .21 + (i // 8) * .02, .34), (-2.42 + (i % 8 - 3.5) * .034, y + .24 + (i // 8) * .02, .04)], .007, STRAW[i % 2], 4)
    b.tube([(-w + .16, -1.5 + i * .3, 1.95 - .10 * math.sin(i * PI / 6)) for i in range(7)], .006, ROPE, 4)   # mittens and a sock drying on a line
    for i, m in ((1, 0), (2, 0), (4, 3), (5, 4)):
        p = Vector((-w + .17, -1.5 + i * .3, 1.94 - .10 * math.sin(i * PI / 6))); b.box(p - Z * .03, (.035, .075, .06), WHITE, bev=.01); b.ball(p - Z * .12, (.026, .050, .085), CLOTH[m], seg=10, rings=7); b.ball(p + Vector((0, .05, -.10)), (.020, .022, .040), CLOTH[m], seg=8, rings=5); b.box(p + Vector((0, 0, .01)), (.022, .016, .05), CUT, bev=.003)
    for yy in (d0 + 1.6, 1.2): lantern(b, (0, yy, H + 1.72), 1.35, .32)
    b.ring((0, d1 + .02, H + 1.46), .10, .11, .017, IRON, 12, 6, -.4, PI + .4, True)   # a horseshoe for luck
    for i in range(6): b.box((-.62 + i * .25, d1 + .45, -.005), (.23, 1.5, .05), PLANK[i % 3], bev=.01)   # worn boards where the sleds go out
    wreath(b, (-w - .02, d1 + .36, 1.55), .22, PI); wreath(b, (w + .02, d1 + .36, 1.55), .22, PI)
    robin(b, (1.3, d1 + .15, H + .40), .6 + PI); b.box((-w + .30, 1.3, .30), (.42, .62, .06), CUT, bev=.012)   # a crate of split kindling
    for i in range(4): b.box((-w + .30 + (.20 if i % 2 else -.20) * (i < 2), 1.3 + (.30 if i == 2 else -.30 if i == 3 else 0), .20), (.03, .62, .32) if i < 2 else (.42, .03, .32), CUT, bev=.006)
    for i in range(9): b.box((-w + .18 + (i % 3) * .11, 1.3 + R.uniform(-.05, .05), .38 + (i // 3) * .06), (.07, .50, .055), BARK[i % 3], (0, R.uniform(-.3, .3), R.uniform(-.1, .1)), .012)


def bridge_details(b, w, H, y0, y1):
    for y in (-3.5, 0, 3.5): lantern(b, (0, y, H - .02), 1.25, .10)
    n = Vector((1.9, -1.75, H + .13))   # a nest up on a beam, its owner beside it
    for i in range(26): a = i * .83; b.ring((n.x + R.uniform(-.01, .01), n.y, n.z + .012 + (i % 5) * .016), .09 + (i % 5) * .006, .09 + (i % 5) * .006, .006, STRAW[i % 2] if i % 3 else BARK[1], 8, 4, a, a + 2.4)
    for i in range(3): b.ball((n.x - .03 + i * .03, n.y + (i % 2) * .03, n.z + .045), (.017, .017, .022), CLOTH[3], seg=8, rings=6)
    robin(b, (n.x - .24, n.y, n.z), .3, 1.15); robin(b, (-2.3, 1.75, H + .13), -.5, 1.1)
    for s in (1, -1):
        for i in range(6):   # iron straps and pegs at the posts
            y = y0 + i * (y1 - y0) / 5
            for z in (1.12, 1.48, H - .22): b.box((s * (w - .125), y, z), (.012, .20, .045), IRON, bev=.003); [b.ball((s * (w - .135), y + q, z), .012, IRON, seg=6, rings=4) for q in (-.06, .06)]
        wreath(b, (s * w, y0 - .13, 1.95), .24)
    for i, (y, word) in enumerate(((-2.1, 'E + J'), (2.1, 'WAS HERE'))): b.text(word, (-w + .145, y, 1.30), .085, BARK[2], (PI / 2, 0, PI / 2), .002)   # carved in the rail
    b.ball((w - .10, .95, 1.42), (.05, .035, .06), CLOTH[1], seg=10, rings=7); b.ball((w - .10, .90, 1.40), (.018, .025, .025), CLOTH[1], seg=8, rings=5)   # a lost mitten, put where it will be seen


def snow_cat(b):
    """Biscuit, by the snow people: sitting up, stick whiskers, a fish-bone collar tag and a red scarf."""
    b.ball((0, .06, .24), (.24, .28, .25), SNOW, .06, 3); b.ball((0, -.06, .36), (.17, .16, .24), SNOW, .05, 4); b.ball((0, -.10, .66), (.19, .17, .165), SNOW, .04, 5)
    for s in (1, -1):
        b.cone((s * .11, -.07, .76), (s * .145, -.06, .93), .072, SNOW, 6); b.cone((s * .112, -.108, .775), (s * .140, -.088, .885), .036, PINK, 5); b.ball((s * .07, -.255, .69), (.026, .014, .032), COAL, seg=9, rings=6); b.ball((s * .076, -.268, .702), .007, WHITE, seg=5, rings=4)
        b.ball((s * .09, -.20, .06), (.065, .085, .055), SNOW, seg=10, rings=6)
        for k in (-1, 0, 1): b.tube([(s * .05, -.262, .615 + k * .012), (s * .24, -.29, .625 + k * .045)], .005, BARK[1], 4)
    b.ball((0, -.268, .640), (.020, .012, .014), PINK, seg=8, rings=5); b.tube([(-.035, -.262, .600), (-.016, -.270, .590), (0, -.270, .608), (.016, -.270, .590), (.035, -.262, .600)], .006, COAL, 5)
    b.ring((0, -.08, .515), .165, .150, .036, CLOTH[0], 18, 7); b.box((.09, -.235, .42), (.07, .03, .19), CLOTH[0], (.2, .1, 0), .01); b.tube([(.14, .24, .08), (.33, .18, .10), (.40, -.02, .12), (.32, -.16, .13)], [.06, .058, .052, .035], SNOW, 9)


def snowfolk_details(b, i, c, c2):
    f = -1
    for k in range(9): a = k * .7; b.box((math.cos(a) * .285, math.sin(a) * .275 , 1.30 + .02 * (k % 2)), (.02, .02, .10), c2, (0, 0, a), .004) if k % 2 else None   # a stripe in the scarf
    for q in range(5): b.box((.10 + q * .022, f * .395, .885), (.010, .012, .07), c, (.15, 0, 0), .002)   # and its fringe
    if i == 0: b.tube([(-.86, 0, .15), (-.80, 0, 1.95)], .020, CUT, 7); [b.tube([(-.80, 0, 1.92), (-.80 + (q % 5 - 2) * .045, (q // 5 - .5) * .05, 2.34)], .011, STRAW[q % 2], 4) for q in range(10)]; b.ring((-.80, 0, 1.98), .05, .04, .012, CLOTH[0], 10, 5)
    if i == 2: b.tube([(-.10, f * .28, 1.415), (-.17, f * .42, 1.40)], .012, COCOA, 7); b.tube([(-.17, f * .42, 1.385), (-.17, f * .42, 1.45)], [.026, .032], COCOA, 9)   # a pipe
    if i == 4: b.ring((.10, f * .265, 1.60), .048, .048, .007, CLOTH[2], 12, 5, up=True); b.tube([(.146, f * .25, 1.59), (.17, f * .26, 1.32)], .003, CLOTH[2], 4)   # an eyeglass on a cord
    if i == 5: robin(b, (.06, 0, 2.08), .4, 1.2)
    b.ball((.21, f * .345, 1.22), (.028, .018, .028), CLOTH[(i + 3) % 5], seg=8, rings=5); [b.ball((.21 + math.cos(a) * .032, f * .345, 1.22 + math.sin(a) * .032), (.017, .012, .017), WHITE, seg=6, rings=4) for a in np.linspace(0, 5.02, 5)]   # a paper flower


def bear_details(b):
    b.tube([(-.80, -.35, -.3), (-.80, -.35, .95)], .035, BARK[1], 8); b.box((-.80, -.39, .78), (.86, .04, .36), CUT, (0, -.05, 0), .015); b.text('HELLO!', (-.80, -.42, .775), .20, RED[0], deep=.006); b.hat((-.80, -.38, .95), .16, .05)
    for i in range(3): b.tube([(-1.16 + i * .30, -.41, .60 + .02 * (i % 2)), (-1.08 + i * .30, -.415, .605)], .006, BARK[1], 4)
    for i, (x, y) in enumerate(((.55, -.45), (.66, -.22), (.48, -.62))): b.ball((x, y, .16), (.055, .055, .045), CLOTH[0], seg=9, rings=6); b.tube([(x, y, .20), (x + .01, y, .235)], .005, BARK[1], 4)   # apples left for it
    squirrel(b, (.52, .10, .15), .5, 1.25)
    for i in range(8): a = i * .8; b.box((math.cos(a) * .75, math.sin(a) * .75 - .1, -.09), (.07, .03, .01), CUT, (0, 0, a * 2.3), 0)   # the carver's chips


def trout(b, p, turn=0, k=1.0):
    """Frozen where it swam."""
    was = at(b, p, turn, k); b.ball((0, 0, 0), (.24, .055, .085), FISH, seg=14, rings=9); b.add([(.20, 0, 0), (.38, 0, .11), (.33, 0, 0), (.38, 0, -.11)], [(0, 1, 2), (0, 2, 3)], FISH); b.add([(-.03, 0, .07), (.09, 0, .15), (.12, 0, .06)], [(0, 1, 2)], FISH)
    for s in (1, -1): b.ball((-.165, s * .037, .018), .014, COAL, seg=7, rings=5); [b.ball((-.06 + q * .05, s * .049, .03 * (-1) ** q), .009, CLOTH[0], seg=5, rings=4) for q in range(5)]
    b.t = was


def log_door(b, p, turn):
    """Somebody lives in there: a round-topped door, a lit window, a doormat and a letter box."""
    was = at(b, p, turn, 1.25); arch = lambda r, y, z0=0: [(math.cos(a) * r, y, .34 + math.sin(a) * r) for a in np.linspace(0, PI, 11)]; o = [(.21, 0, 0)] + arch(.21, 0) + [(-.21, 0, 0)]
    b.box((0, .26, .27), (.62, .48, .60), BARK[1], bev=.10); b.box((.48, .22, .38), (.42, .40, .46), BARK[1], bev=.08)   # a burr on the trunk, hollowed out for it
    b.tube([Vector(q) for q in o], .032, STONE[0], 7)
    for i in range(6): x = -.165 + i * .066; h = .34 + math.sqrt(max(.20 ** 2 - x * x, 0)); b.box((x, .0, h / 2), (.062, .035, h), CLOTH[1], bev=.005)
    for z in (.12, .38): b.box((-.06, -.022, z), (.25, .010, .022), IRON, bev=.002)
    b.ball((.12, -.034, .25), .017, CLOTH[2], seg=8, rings=6); b.tube([(0, -.012, .42), (0, -.024, .42)], .055, GLASS, 12); b.ring((0, -.026, .42), .055, .055, .010, CUT, 13, 5, up=True); b.tube([(-.05, -.03, .42), (.05, -.03, .42)], .005, CUT, 4); b.tube([(0, -.03, .37), (0, -.03, .47)], .005, CUT, 4)
    b.box((0, -.15, .010), (.34, .20, .025), STRAW[1], bev=.004); b.box((0, -.06, -.02), (.52, .12, .06), STONE[1], bev=.015)
    q = Vector((.48, 0, .40)); b.box(q, (.24, .035, .26), GLASS, bev=.004); [b.box(q + Vector(d), e, CUT, bev=.004) for d, e in (((0, -.015, .14), (.30, .03, .03)), ((0, -.03, -.14), (.32, .06, .035)), ((.135, -.015, 0), (.03, .03, .28)), ((-.135, -.015, 0), (.03, .03, .28)), ((0, -.015, 0), (.015, .02, .26)), ((0, -.015, 0), (.24, .02, .015)))]
    b.box(q + Vector((0, -.09, -.17)), (.28, .09, .07), PLANK[1], bev=.008); [b.ball(q + Vector((-.10 + i * .05, -.09, -.11)), .026, (CLOTH[0], CLOTH[2])[i % 2], seg=7, rings=5) for i in range(5)]   # a window box
    b.tube([(-.46, -.22, -.1), (-.46, -.22, .30)], .016, CUT, 6); b.box((-.46, -.22, .35), (.10, .17, .10), RED[1], bev=.02); b.box((-.405, -.19, .40), (.010, .015, .09), CLOTH[2], bev=.002)
    b.tube([(.10, .15, .70), (.14, .10, .98), (.12, .10, 1.10)], .045, IRON, 9); b.tube([(.12, .10, 1.10), (.12, .10, 1.13)], .065, IRON, 9); lantern(b, (-.29, -.09, .70), .55, .05); b.t = was


def stall(b):
    """The cocoa stall: a counter under a striped awning, the kettle on, and mugs for whoever comes down."""
    for x in (-1.15, 1.15):
        b.log((x, .45, -.4), (x, .45, 2.15), .065, 1, 9); b.log((x, -.45, -.4), (x, -.45, 1.95), .065, 2, 9)
    for i in range(12): b.box((-1.10 + i * .20, -.47, .48), (.185, .035, .92), RED[i % 3] if i % 2 else WHITE, bev=.006)
    b.box((0, -.36, .98), (2.62, .60, .07), CUT, bev=.015); b.box((0, .42, .62), (2.3, .30, .04), PLANK[1])
    n = 14
    for i in range(n):   # the awning sags a little and ends in scallops
        x = -1.33 + (i + .5) * 2.66 / n; m = CLOTH[0] if i % 2 else WHITE
        for k in range(4): t0, t1 = k / 4, (k + 1) / 4; f = lambda t: (.62 - 1.42 * t, 2.24 - .42 * t - .07 * math.sin(PI * t)); (ya, za), (yb, zb) = f(t0), f(t1); b.box((x, (ya + yb) / 2, (za + zb) / 2), (2.66 / n, .375, .022), m, (math.atan2(za - zb, ya - yb), 0, 0), .003)
        b.tube([(x, -.80, 1.83), (x, -.815, 1.83)], .095, m, 12)
    b.box((0, -.90, 2.06), (1.30, .05, .34), PLANK[2], bev=.015); b.text('HOT COCOA', (0, -.93, 2.055), .185, CREAM, deep=.008)
    for x in (-.55, .55): b.tube([(x, -.88, 1.92), (x, -.78, 1.84)], .012, IRON, 5)
    b.tube([(-.72, -.30, 1.02), (-.72, -.30, 1.06)], .17, IRON, 14); b.ball((-.72, -.30, 1.20), (.165, .165, .145), CLOTH[3], rings=10); b.tube([(-.72, -.30, 1.32), (-.72, -.30, 1.35)], [.085, .07], CLOTH[3], 12); b.ball((-.72, -.30, 1.375), .022, CUT, seg=8, rings=5); b.tube([(-.60, -.33, 1.19), (-.50, -.36, 1.26), (-.46, -.37, 1.33)], [.040, .026, .020], CLOTH[3], 9); b.ring((-.72, -.30, 1.29), .15, .20, .010, IRON, 11, 6, .3, PI - .3, True)
    for i in range(5): mug(b, (-.22 + i * .19, -.42 + (i % 2) * .10, 1.015), CLOTH[(0, 1, 2, 4, 3)[i]], i * 1.1)
    b.tube([(.95, -.35, 1.015), (.95, -.35, 1.24)], .075, WHITE, 14); b.tube([(.95, -.35, 1.24), (.95, -.35, 1.27)], .080, CLOTH[0], 14); [b.box((.95 + math.cos(q) * .04, -.35 + math.sin(q) * .04, 1.30 + (q % 2) * .018), (.032, .032, .026), WHITE, (q, q * .7, q), .006) for q in range(6)]
    b.box((.62, -.52, .80), (.44, .03, .34), CUT, (-.1, 0, 0), .01); b.box((.62, -.538, .80), (.38, .015, .28), SLATE, (-.1, 0, 0), .003); b.text('FREE FOR', (.62, -.552, .865), .058, WHITE, (PI / 2 - .1, 0, 0), .001); b.text('THE BRAVE', (.62, -.546, .775), .058, WHITE, (PI / 2 - .1, 0, 0), .001)
    b.bulbs((-1.25, -.78, 1.80), (1.25, -.78, 1.80), .06, .22, .028); lantern(b, (0, .1, 2.08), 1.1, .10); wreath(b, (0, -.50, .55), .20); robin(b, (.48, -.90, 2.23), .5)
    for i in range(3): b.box((-.8 + i * .5, .42, .73), (.30, .22, .18), CLOTH[(2, 1, 4)[i]], bev=.02)


def finish_details(b, w, H):
    for s in (1, -1):   # chequered flags, lanterns and wreaths on the posts
        q = Vector((s * (w + .62), 0, H + 2.55)); b.tube([(s * (w + .62), 0, H + .2), q + Z * .1], [.03, .02], WHITE, 8); b.ball(q + Z * .12, .045, CLOTH[2], seg=9, rings=6)
        for i in range(6):
            for k in range(4): v = lambda x, z: (q.x + s * x * .13, .07 * math.sin(x * 1.1), q.z - z * .13 - .015 * x); b.add([v(i, k), v(i + 1, k), v(i + 1, k + 1), v(i, k + 1)], [(0, 1, 2, 3)], COAL if (i + k) % 2 else WHITE)
        lantern(b, (s * (w - .55), -.05, H - .02), 1.5, .12); wreath(b, (s * w, -.42, 2.1), .26); icicles(b, (s * (w + .85), -.70, H + 1.25), (s * .2, -.70, H + 1.96), .28)
    robin(b, (-1.2, 0, H + 1.28), .3, 1.3); robin(b, (-.95, 0, H + 1.28), -.5, 1.2); b.ring((w, -.42, 1.35), .16, .20, .016, ROPE, 16, 6, up=True)


def camp_details(b):
    for i in range(3):   # marshmallows toasting on sticks propped at the ring
        a = 1.0 + i * .5; o, e = Vector((math.cos(a), math.sin(a), 0)), Vector((math.cos(a + .1), math.sin(a + .1), 0)); b.tube([o * 1.25 + Z * .02, o * .70 + Z * .24, e * .30 + Z * .56], .010, BARK[1], 5); b.tube([e * .36 + Z * .52, e * .28 + Z * .575], .030, (WHITE, PAPER, STRAW[1])[i], 9)
    for i in range(10): r = i % 4; row = i // 4; b.log((2.5, -.5 + r * .24 + row * .12, .10 + row * .20), (3.35, -.5 + r * .24 + row * .12, .10 + row * .20), .105, i, 9)
    b.log((2.2, 1.15, -.1), (2.2, 1.15, .36), .22, 1, 12); b.tube([(2.20, 1.10, .42), (2.48, 1.00, .92)], .020, CUT, 7); b.box((2.18, 1.11, .40), (.17, .035, .11), IRON, (0, -.5, 0), .008)   # the chopping block
    mug(b, (1.62, .95, .47), CLOTH[0], .5); mug(b, (-.55, 1.75, .47), CLOTH[3], 2.0); b.box((-1.0, -1.45, .475), (.20, .27, .035), CLOTH[4], (0, 0, .5), .005)   # a book left face down
    b.tube([(-1.38, -1.2, .46), (-1.36, -1.2, .56)], .02, CUT, 6); rabbit(b, (-2.9, -1.4, .02), 2.4, 1.1); rabbit(b, (-3.25, -1.0, .02), 1.9, .75, True)


def tracks(b, pts, pair=False):
    """Prints crossing the snow: `pts` in the world, on it."""
    for i in range(len(pts) - 1):
        p, d = Vector(pts[i]), (Vector(pts[i + 1]) - Vector(pts[i])).normalized(); s = d.cross(Z).normalized()
        for k, (x, y, r) in enumerate(((.07, .10, .040), (-.07, .10, .040), (.02, -.08, .024), (-.02, -.16, .024)) if pair else (((.05 if i % 2 else -.05), 0, .034),)): b.ball(p + s * x + d * y + Z * .004, (r, r * 1.3, .006), PRINT, seg=8, rings=4)


PRINT = mat('Print', (.66, .74, .86), .95)
