"""
The yard snowman by the inn's porch, in clay (Kevin, 2026-12-26: "way cuter and cozier and not look like 1.0"): two fat balls with a big head,
round shiny eyes, a stubby carrot, rosy cheeks, a knitted hat with ear flaps, a thick scarf and mittens, one of them waving.

  blender.exe -b --factory-startup --python build_snowman.py [-- --out <dir>]

Writes clay_snowman.glb (default godot/assets/models): `Item_snowman`, its front -Y (Godot +Z), 9 cm of its foot for the snow to cover
(inn_dress.gd sets it that deep). Then import, bash godot/tools/tripo/vram.sh and bake the colliders.
"""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
SNOW, SHADE, COAL, BLUSH = 0xEEF3FA, 0xC9D6E8, 0x211C1C, 0xF09A94
RED, RED_D, CREAM, CREAM_D, GOLD, GOLD_D = 0xA8352F, 0x74211F, 0xF3E4C6, 0xD2B98F, 0xDD9B38, 0xA86A1E
CARROT, CARROT_D, TWIG, TWIG_D, OAK, OAK_D = 0xEB8130, 0xC25F1C, 0x6E4A30, 0x46301F, 0x9A623A, 0x5E3820
BODY, BODY_R = (0, 0, .40), (.455, .435, .42)
HEAD, HEAD_R = (0, -.015, 1.03), (.365, .345, .325)
TILT = 7   # degrees the hat sits over to one side


def on(c, r, x, z, out=0.0):   # the point on the front of a ball at x, z
    k = 1 - ((x - c[0]) / r[0]) ** 2 - ((z - c[2]) / r[2]) ** 2
    return (x, c[1] - r[1] * math.sqrt(max(k, 0)) - out, z)
snow = lumpy(SNOW, SHADE, .30, 13)
def rosy(x, y, z):   # snow, pink on the cheeks
    c = snow(x, y, z)
    for s in (-1, 1): c = mix(c, BLUSH, .85 * np.exp(-(((x - s * .205) / .062) ** 2 + ((z - .945) / .046) ** 2) ** 1.5) * (y < 0))
    return c
def knit(u, v):   # rows of little V stitches: u along a row, v across the rows, both in stitches. 0..1, 1 on the wool
    w = np.abs((u % 1) - .5) * 2; return .5 + .5 * np.cos((v + .45 * w) * tau) * (1 - .35 * w ** 4)


def balls(c):
    c.ball(BODY, BODY_R, snow, .05, .009, 11)
    c.P(lambda x, y, z: ell(x, y, z, HEAD, HEAD_R) - .006 * noise(x, y, z, 12), rosy, (-.38, .38, -.38, .35, .69, 1.37), .02)
def face(c):
    for s in (-1, 1):
        x, y, z = on(HEAD, HEAD_R, s * .118, 1.035, -.004)
        c.ball((x, y, z), (.040, .024, .051), COAL, .0015)
        c.ball((x - .013, y - .0205, z + .020), (.0125, .0065, .0135), 0xFFF8EA, .0005)   # the light in his eye
        c.ball((x + .013, y - .0205, z - .018), (.006, .004, .006), 0xCFC4BC, .0005)
    for i in range(5):   # a small smile, close under the nose
        a = (i - 2) * .50; x, y, z = on(HEAD, HEAD_R, math.sin(a) * .080, .940 - math.cos(a) * .046, -.003)
        c.ball((x, y, z), (.0145, .012, .0135), COAL, .001)
    x, y, z = on(HEAD, HEAD_R, 0, .972, -.03)
    def ring(X, Y, Z): return mix(paint(len(X), CARROT), CARROT_D, .7 * ss(np.sin((Y + .25 * X) * 175 + 1.5 * np.sin(X * 60)), .55, 1))
    c.line([(0, y, z), (0, y - .075, z + .002), (.004, y - .155, z + .016)], .046, ring, .017, k=.004)
def hat(c):
    with c.at(HEAD, ay=TILT, ax=-6):
        Rx, Ry, Rz = HEAD_R[0] + .022, HEAD_R[1] + .022, HEAD_R[2] + .050
        def wool(x, y, z):   # cranberry, with a cream band of diamonds
            t = np.arctan2(y, x) / tau * 40; c_ = paint(len(x), RED)
            c_ = mix(c_, RED_D, .55 * (1 - knit(t, z / .030)))
            v = (z - .235) / .050; d = np.abs((t / 2.5 % 1) - .5) * 2
            c_ = mix(c_, CREAM, 1.0 * (np.abs(v) + d < .80)); return mix(c_, CREAM, 1.0 * ((np.abs(np.abs(v) - 1.12) < .16)))
        def dome(x, y, z):
            t = np.arctan2(y, x) / tau * 40; e = ell(x, y, z, (0, 0, 0), (Rx, Ry, Rz)) - .005 * (knit(t, z / .030) - .5) * ss(np.hypot(x, y), .03, .12)
            return smax(e, .12 - z, .012)
        c.P(dome, wool, (-Rx - .01, Rx + .01, -Ry - .01, Ry + .01, .10, Rz + .02), .006)
        def rib(x, y, z): return mix(paint(len(x), CREAM), CREAM_D, .75 * ss(-np.cos(np.arctan2(y, x) * 34), .1, 1))
        def cuff(x, y, z):   # the turned-up edge, thick ribs
            s = np.sqrt(np.maximum(1 - (z / Rz) ** 2, .05)); q = np.sqrt((x / (Rx * s)) ** 2 + (y / (Ry * s)) ** 2); e = (q - 1) * Rx * s
            return np.hypot(np.maximum(np.abs(e - .012) - .010, 0), np.maximum(np.abs(z - .135) - .030, 0)) - .024 - .006 * np.cos(np.arctan2(y, x) * 34)
        c.P(cuff, rib, (-.45, .45, -.44, .44, .07, .20), .005)
        def fluff(x, y, z): return mix(paint(len(x), CREAM), CREAM_D, .6 * ss(noise(x, y, z, 95), -.1, .9))
        c.P(lambda x, y, z: ell(x, y, z, (0, 0, Rz + .062), (.098, .098, .090)) - .010 * noise(x, y, z, 95) - .004 * noise(x, y, z, 210), fluff, (-.115, .115, -.115, .115, Rz - .05, Rz + .17), .006)
        for s in (-1, 1):   # ear flaps, and a plait with a tassel from each
            def flap(x, y, z, s=s):
                e = np.abs(ell(x, y, z, (0, 0, 0), (Rx + .004, Ry + .004, HEAD_R[2] + .026))) - .017
                w = np.hypot((y + .010) / .125, (z - .10) / .245) - 1; return smax(e, w * .125, .016)
            c.P(flap, lambda x, y, z: mix(mix(paint(len(x), RED), RED_D, .55 * (1 - knit(y / .055, z / .030))), CREAM, ss(np.hypot((y + .010) / .125, (z - .10) / .245), .80, .86)), tuple(sorted((s * .24, s * .42))) + (-.15, .13, -.16, .16), .006)
def plaits(c):
    for s, p in ((-1, [(-.374, -.030, .935), (-.396, -.100, .82), (-.385, -.205, .68), (-.375, -.235, .585)]), (1, [(.350, -.030, .860), (.385, -.130, .76), (.388, -.200, .665), (.372, -.240, .575)])):
        L = curve(p, 6)
        for i, q in enumerate(L): c.ball((q[0] + .008 * (-1) ** i, q[1], q[2]), (.017, .017, .016), RED if i % 2 else CREAM, .003)
        x, y, z = L[-1]
        c.ball((x, y, z - .014), .019, GOLD, .002)
        for i in range(6): a = i * tau / 6; c.rod((x + .006 * math.cos(a), y + .006 * math.sin(a), z - .02), (x + .017 * math.cos(a), y + .017 * math.sin(a), z - .078), .008, CREAM if i % 2 else RED, k=.002)
def scarf(c):
    def coil(R, Q, r, h, z0, tip, box, phase):   # a thick wrap: an oval ring, tipped, with stitches round it
        def parts(x, y, z):
            t = np.arctan2(y / Q, x / R); q = np.hypot(x / R, y / Q); e = (q - 1) * (R + Q) / 2; v = z - z0 - tip * np.sin(t + phase)
            return t, e, v
        def d(x, y, z):
            t, e, v = parts(x, y, z); f = np.arctan2(v / h, e / r)
            return (np.hypot(e / r, v / h) - 1) * min(r, h) * .92 - .0065 * (knit(f / tau * 9, t / tau * 46) - .5)
        def col(x, y, z):
            t, e, v = parts(x, y, z); f = np.arctan2(v / h, e / r); s = (t / tau * 9 + phase) % 1
            return mix(mix(paint(len(x), GOLD), CREAM, 1.0 * (s < .26)), GOLD_D, .5 * (1 - knit(f / tau * 9, t / tau * 46)))
        c.P(d, col, box, .006)
    coil(.300, .290, .092, .070, .735, .012, (-.42, .42, -.42, .42, .63, .84), 0)
    coil(.268, .258, .088, .058, .805, -.014, (-.40, .40, -.40, .40, .72, .89), 1.9)
    def tail(x0, x1, z0, z1, w, off):   # an end hanging down over his belly
        def mid(z): return x0 + (x1 - x0) * (z0 - z) / (z0 - z1)
        def surf(x, z): return BODY[1] - BODY_R[1] * np.sqrt(np.maximum(1 - (x / BODY_R[0]) ** 2 - ((z - BODY[2]) / BODY_R[2]) ** 2, .02)) - off
        def low(z): return np.minimum(1, ss(z, .60, .76))   # near the neck it comes off the wrap
        def d(x, y, z):
            u = x - mid(z); e = y - (surf(x, z) * (1 - low(z)) + low(z) * -.375); q = np.hypot(np.maximum(np.abs(u) - w + .016, 0), np.maximum(np.abs(z - (z0 + z1) / 2) - (z0 - z1) / 2, 0))
            return (np.hypot(q, e * .8) - .024 - .006 * (knit(z / .022, u / .026) - .5)) * .8
        def col(x, y, z): return mix(mix(paint(len(x), GOLD), CREAM, 1.0 * (((z - z1) % .125) < .036)), GOLD_D, .5 * (1 - knit(z / .022, (x - mid(z)) / .026)))
        c.P(d, col, (min(x0, x1) - w - .03, max(x0, x1) + w + .03, -.52, -.26, z1 - .03, z0 + .03), .004)
        for i in range(6):
            x = x1 - w + .010 + i * (2 * w - .020) / 5; y = float(surf(np.array(x), np.array(z1 - .02))); y2 = float(surf(np.array(x), np.array(z1 - .085)))
            c.rod((x, y, z1 - .008), (x + .006 * (-1) ** i, y2 - .004, z1 - .082), .0095, CREAM, .0115, k=.002)
    tail(.135, .200, .76, .385, .066, .010)
    tail(.075, .060, .74, .520, .060, .020)
    c.ball((.110, -.392, .742), (.074, .046, .062), lambda x, y, z: mix(paint(len(x), GOLD), GOLD_D, .5 * (1 - knit(x / .026, z / .022))), .008)   # the knot
def buttons(c):
    for z in (.50, .335):
        x, y, _ = on(BODY, BODY_R, -.045, z, 0); a = math.degrees(math.asin((z - BODY[2]) / BODY_R[2]))
        with c.at((x, y, z), ax=90 - a):
            def wood_(X, Y, Z):
                h = np.min([np.hypot(X - p, Y - q) for p in (-.013, .013) for q in (-.013, .013)], 0); return mix(mix(paint(len(X), OAK), OAK_D, .45 * ss(np.sin(X * 190 + 2 * np.sin(Y * 60)), .2, 1)), 0x2E1A10, 1 - ss(h, .0055, .0085))
            c.lathe([(0, -.012), (.040, -.012), (.046, .004), (.042, .015), (.034, .012), (0, .011)], wood_, r=.004)
def arms(c):
    bark = lambda x, y, z: mix(paint(len(x), TWIG), TWIG_D, .6 * ss(noise(x, y, z, 70), 0, 1))
    for s, p, twig in ((1, [(.37, -.03, .56), (.52, -.06, .66), (.60, -.09, .82), (.635, -.11, .96)], ((.555, -.075, .73), (.675, -.05, .775))), (-1, [(-.37, -.05, .55), (-.50, -.10, .555), (-.61, -.17, .53), (-.68, -.22, .485)], ((-.55, -.13, .545), (-.625, -.10, .645)))):
        c.line(p, .024, bark, .019, k=.004); c.rod(*twig, .013, bark, .007, k=.005)
        e, d = np.array(p[-1]), np.array(p[-1]) - np.array(p[-2]); d /= np.linalg.norm(d); side = np.cross(d, (0, -1, 0)); side /= np.linalg.norm(side); thumb = -side if s > 0 else side
        if thumb[2] < 0 and s < 0: thumb = -thumb
        fwd = np.cross(d, side)
        R = np.stack([side, fwd, d], 1); at = c.at(tuple(e)); at.R = R if np.linalg.det(R) > 0 else np.stack([-side, fwd, d], 1); t = 1.0 if np.dot(at.R[:, 0], thumb) > 0 else -1.0
        with at:   # a mitten, its fingers along +Z
            stitch = lambda x, y, z: mix(paint(len(x), RED), RED_D, .55 * (1 - knit(np.arctan2(y, x) / tau * 14, z / .022)))
            c.P(lambda x, y, z: ell(x, y, z, (0, 0, .085), (.070, .052, .088)) - .003 * knit(np.arctan2(y, x) / tau * 14, z / .022), stitch, (-.08, .08, -.06, .06, -.01, .18), .004)
            c.rod((t * .040, 0, .050), (t * .088, -.004, .100), .027, stitch, .025, k=.014)
            c.P(lambda x, y, z: np.hypot(np.hypot(x, y) - .040, (z + .004) / 1.25) - .021 - .004 * np.cos(np.arctan2(y, x) * 12), CREAM, (-.07, .07, -.07, .07, -.04, .035), .003)


def model(vox=.0055, tris=14000):
    c = Clay('Item_snowman', vox, tris)
    for f in (balls, face, hat, plaits, scarf, buttons, arms): f(c)
    return c


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    c = model(); o = sculpt(c); print('sculpted', len(o.data.polygons), flush=True)
    o = bake([o], [c.tris], 1024, 'Snowman')['Item_snowman']; o.name = o.data.name = 'Item_snowman'
    print(len(o.data.polygons), 'triangles', [round(v, 3) for v in o.dimensions]); only(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_snowman.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
    print('SNOWMAN OK')
