"""
The dial phone on the cabin's front wall, by the coat pegs (Christian, 2027-01-01): a green wall phone on a walnut board. The dial, the handset and the coiled
cord are pieces of their own: godot/scripts/story_phone.gd rattles and lifts the handset, turns the dial and stretches the cord between phone and handset.

  blender.exe -b --factory-startup --python blender/build_clay_phone.py -- phone [--out <dir>] [--preview <png>]

Writes godot/assets/models/clay_phone.glb; the build itself is build_clay_props.py's. Facing -Y (into the room), its back on y 0, z 0 the middle of its board.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
RES['phone'] = 1024
brass_ = lumpy(0xC9A04F, 0x8E6A2B, .5, 60)
green_ = lumpy(0x3F7560, 0x2A5444, .5, 40)
cream_ = lumpy(0xF3E7CC, 0xDFCBA2, .5, 50)
dark_ = lumpy(0x3A2A24, 0x241915, .5, 60)
DIAL = (0, -.104, -.026)   # the middle of its face
TOP = .128                 # the handset's handle, lying in the cradle
HY = -.066


@prop('phone', 'Phone_wall', .0016)
def phone(p):
    c = p.part('PhoneBody', 5200); w = grain(0x7A4B2E, 0x4A2B1A, 2, 60)
    half = [(.104, -.150), (.110, -.142), (.110, .120), (.098, .142), (.070, .150), (.040, .168), (0, .174)]
    c.slab(half + [(-x, z) for x, z in half[::-1][1:]], .018, w, (0, -.009, 0), .006)
    for s in (-1, 1): [c.ball((s * .092, -.019, z), (.0055, .0028, .0055), brass_, .001) for z in (-.132, .118)]
    c.box((0, -.052, -.122), (.168, .076, .206), green_, .022); c.box((0, -.050, -.128), (.180, .078, .020), green_, .009)
    with c.at((DIAL[0], -.086, DIAL[2]), ax=90): c.cyl((0, 0, 0), .066, .010, green_, .005); c.cyl((0, 0, .006), .0585, .008, cream_, .003)   # the face under the dial, and its rim
    c.box((0, HY + .004, .078), (.120, .044, .012), green_, .006)
    for s in (-1, 1):   # the cradle: two brass prongs, each a fork round the handle
        x = s * .046; c.rod((x, HY, .084), (x, HY, .104), .0075, brass_)
        c.line([(x, HY - .021, .134), (x, HY - .019, .119), (x, HY - .010, .109), (x, HY, .106), (x, HY + .010, .109), (x, HY + .019, .119), (x, HY + .021, .134)], .0052, brass_)
    for i in range(10):   # the numbers, painted where the holes show them
        a = math.radians(62 + i * 28.5); r = .0435; c.text('1234567890'[i], (r * math.cos(a), -.100, DIAL[2] + r * math.sin(a)), .0115, 0x3A2A24, .002)
    a = math.radians(-22); c.line([(.063 * math.cos(a), -.094, DIAL[2] + .063 * math.sin(a)), (.058 * math.cos(a), -.112, DIAL[2] + .058 * math.sin(a)), (.046 * math.cos(a), -.1125, DIAL[2] + .046 * math.sin(a))], .0028, brass_)   # the finger stop
    c.rod((-.072, -.060, -.124), (-.072, -.060, -.140), .0070, dark_)   # where the cord comes out
    d = p.part('PhoneDial', 2200, pivot=('Dial', DIAL))
    def ring(x, y, z):
        X, Z = x - DIAL[0], z - DIAL[2]; r = np.hypot(X, Z); e = smax(r - .0555, np.abs(y - DIAL[1]) - .0024, .002)
        for i in range(10):
            a = math.radians(62 + i * 28.5); e = smax(e, .0088 - np.hypot(X - .0435 * math.cos(a), Z - .0435 * math.sin(a)), .0015)
        return e
    d.P(ring, dark_, (-.058, .058, DIAL[1] - .005, DIAL[1] + .005, DIAL[2] - .058, DIAL[2] + .058), .002)
    with d.at(DIAL, ax=90): d.cyl((0, 0, 0), .0250, .0050, brass_, .002); d.cyl((0, 0, .003), .0205, .0035, cream_, .001)


@prop('phone', 'Phone_handset', .0015)
def handset(p):   # lying as it lies in the cradle: its handle along x through the origin, the cups hanging
    c = p.part('Handset', 2600)
    c.line([(-.094, 0, -.006), (-.070, 0, .006), (-.035, 0, .003), (0, 0, .001), (.035, 0, .003), (.070, 0, .006), (.094, 0, -.006)], .0120, green_)
    for s in (-1, 1):
        c.lathe([(0, -.036), (.0235, -.036), (.0270, -.032), (.0265, -.020), (.0200, -.004), (.0120, .008), (0, .010)], green_, (s * .098, 0, 0), .003)
        c.torus((s * .098, 0, -.029), .0264, .0040, brass_)
        [c.ball((s * .098 + .010 * math.cos(a), .010 * math.sin(a), -.0362), (.0022, .0022, .0012), 0x1B1512, .0005) for a in np.arange(6) * tau / 6]


@prop('phone', 'Phone_cord', .0014)
def cord(p):   # a coil along +z from 0 to .2 m; the game stretches it
    c = p.part('Cord', 2600); N = 15; pts = [(0, 0, 0)] + [(.0078 * math.cos(t * tau), .0078 * math.sin(t * tau), .012 + .176 * t / N) for t in np.arange(0, N + .01, .125)] + [(0, 0, .2)]
    c.line(pts, .0030, dark_, n=1)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if '--preview' in A: preview(['phone'], os.path.abspath(A[A.index('--preview') + 1]))
    else: build('phone')
