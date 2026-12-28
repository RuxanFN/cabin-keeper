"""
The yard snowman by the inn's porch, in clay (Kevin, 2026-12-28: "three balls and keep it clay style", not the round-eyed, rosy, all-knitted one
before him): three hand-rolled balls set down a little crooked, thumb marks left in, lumps of coal, a bent carrot, twigs, an old felt hat and a
plain scarf cut from a flat strip. Nothing on him is mirrored, shiny or patterned: keep it so.

  blender.exe -b --factory-startup --python build_snowman.py [-- --out <dir>] [--preview <prefix>]

Writes clay_snowman.glb (default godot/assets/models): `Item_snowman`, its front -Y (Godot +Z), 9 cm of its foot for the snow to cover
(inn_dress.gd sets it that deep). Then import, bash godot/tools/tripo/vram.sh and bake the colliders. --preview only renders him.
"""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
SNOW, SHADE, COAL, COAL_L = 0xE9EDF2, 0xBFCBDA, 0x24211F, 0x3B3734
CARROT, CARROT_D, TWIG, TWIG_D = 0xD9742C, 0x9C4A1B, 0x6A4A33, 0x412C1F
FELT, FELT_D, BAND, WOOL, WOOL_D, WOOL_L = 0x5A4638, 0x3B2D24, 0x2C2521, 0x9C3A30, 0x6E2620, 0xD9C6A2
LOW, LOW_R = (.010, 0, .355), (.415, .400, .365)
MID, MID_R = (-.018, .008, .860), (.305, .292, .272)
HEAD, HEAD_R = (.016, -.012, 1.255), (.222, .214, .204)


def on(c, r, x, z, out=0.0):   # the point on the front of a ball at x, z
    k = 1 - ((x - c[0]) / r[0]) ** 2 - ((z - c[2]) / r[2]) ** 2
    return (x, c[1] - r[1] * math.sqrt(max(k, 0)) - out, z)
def rolled(c, C, R, seed, n):   # a ball rolled between two hands: broad flats, and thumb marks pressed in here and there
    g = np.random.default_rng(seed); p = g.normal(size=(n, 3)); p /= np.linalg.norm(p, axis=1)[:, None]
    w, h = g.uniform(.045, .085, n), g.uniform(.006, .013, n); r = float(np.mean(R)); q = p * np.array(R) + np.array(C)
    def dents(x, y, z): return sum(h[i] * np.exp(-(((x - q[i, 0]) ** 2 + (y - q[i, 1]) ** 2 + (z - q[i, 2]) ** 2) / w[i] ** 2) ** 1.6) for i in range(n))
    def d(x, y, z): return ell(x, y, z, C, R) - .045 * r * noise(x + seed, y, z, 2.1 / r) + dents(x, y, z)
    def col(x, y, z): return mix(paint(len(x), SNOW), SHADE, .18 + .16 * noise(x, y, z + seed, 9) + 18 * dents(x, y, z))
    m = .03; c.P(d, col, sum(((C[i] - R[i] - m, C[i] + R[i] + m) for i in range(3)), ()), .012)
def lump(c, p, r, seed, col=COAL):   # a broken bit of coal: flat faces, no two alike
    g = np.random.default_rng(seed); n = g.normal(size=(26, 3)); n /= np.linalg.norm(n, axis=1)[:, None]; k = g.uniform(.86, 1.0, 26) * r
    def d(x, y, z): return np.max([(x - p[0]) * n[i, 0] + (y - p[1]) * n[i, 1] + (z - p[2]) * n[i, 2] - k[i] for i in range(26)], 0)
    c.P(d, lambda x, y, z: mix(paint(len(x), col), COAL_L, .5 + .5 * noise(x, y, z, 70)), sum(((v - 1.5 * r, v + 1.5 * r) for v in p), ()), .003)


def balls(c):
    rolled(c, LOW, LOW_R, 3, 26); rolled(c, MID, MID_R, 8, 20); rolled(c, HEAD, HEAD_R, 21, 12)
    def smear(x, y, z):   # clay thumbed into the joint so that he stays up: thick here, thin there
        t = np.arctan2(y, x + .008); return np.hypot((np.hypot(x + .008, y) - .232) / 1.25, z - .682 - .010 * np.sin(2 * t + 1)) - .026 - .012 * np.sin(3 * t + .5) - .007 * np.sin(7 * t)
    c.P(smear, lambda x, y, z: mix(paint(len(x), SNOW), SHADE, .25 + .2 * noise(x, y, z, 14)), (-.33, .33, -.32, .32, .61, .75), .035)
def face(c):
    lump(c, on(HEAD, HEAD_R, -.070, 1.300, -.004), .032, 2); lump(c, on(HEAD, HEAD_R, .092, 1.306, -.004), .029, 14)
    for i, (x, z) in enumerate(((-.088, 1.222), (-.054, 1.190), (-.004, 1.174), (.050, 1.182), (.092, 1.212))): lump(c, on(HEAD, HEAD_R, x, z, -.003), (.0125, .014, .013, .0145, .012)[i], 30 + i)
    x, y, z = on(HEAD, HEAD_R, .010, 1.258, -.03)
    def skin(X, Y, Z): return mix(paint(len(X), CARROT), CARROT_D, .8 * ss(np.sin(Y * 150 + 2.2 * np.sin(X * 45 + Z * 30)), .72, 1))
    c.line([(x, y, z), (x + .006, y - .075, z + .004), (x + .022, y - .150, z - .006), (x + .048, y - .222, z - .030)], .033, skin, .008, k=.004)
def buttons(c):
    for i, (x, z) in enumerate(((-.004, .985), (-.022, .880), (-.010, .775))): lump(c, on(MID, MID_R, x, z, -.007), (.023, .027, .024)[i], 50 + i)
def hat(c):   # felt, worn soft: the brim has dropped on one side, the crown is pinched
    felt = lambda x, y, z: mix(paint(len(x), FELT), FELT_D, .35 + .35 * noise(x, y, z, 17) + .15 * noise(x, y, z, 80))
    with c.at((HEAD[0] + .012, HEAD[1] + .014, 1.385), ax=-9, ay=8):
        def brim(x, y, z):
            r, t = np.hypot(x, y), np.arctan2(y, x); R = .240 + .010 * np.sin(2 * t + .6) + .005 * np.sin(5 * t)
            up = ss(r, .13, .27) * (-.012 + .012 * np.sin(2 * t + 1.1) - .020 * np.cos(t - .5))
            return np.hypot(np.maximum(r - R, 0), np.maximum(np.abs(z - up) - .004, 0)) * .85 - .010
        c.P(brim, felt, (-.30, .30, -.30, .30, -.08, .09), .010)
        def crown(x, y, z):
            t = np.clip(z / .21, 0, 1); R = .163 - .030 * t; e = smax(np.hypot(x, y * 1.05) - R, np.abs(z - .085) - .125, .045)
            crease = .034 * np.exp(-(x / .055) ** 2) * ss(z, .10, .21) * (1 - .4 * ss(y, 0, .14))
            pinch = sum(.016 * np.exp(-(((x - s * .125) / .05) ** 2 + ((y + .085) / .055) ** 2 + ((z - .165) / .055) ** 2)) for s in (-1, 1))
            return (e + crease + pinch - .004 * noise(x, y, z, 22)) * .85
        c.P(crown, felt, (-.18, .18, -.18, .18, -.04, .22), .012)
        c.P(lambda x, y, z: np.hypot(np.maximum(np.abs(np.hypot(x, y * 1.05) - .160 + .14 * (z - .035) - .003) - .003, 0), np.maximum(np.abs(z - .035 - .004 * np.sin(np.arctan2(y, x) * 2)) - .017, 0)) - .004, BAND, (-.18, .18, -.18, .18, 0, .07), .003)
def scarf(c):   # one flat strip, wound once; one end over his chest, the other behind his shoulder
    wool = lambda x, y, z: mix(paint(len(x), WOOL), WOOL_D, .35 + .35 * noise(x, y, z, 21))
    def wrap(x, y, z):
        t = np.arctan2(y - .0, x); q = np.hypot(x, y * 1.04); v = z - 1.070 - .012 * np.sin(t + .7) - .005 * np.sin(3 * t)
        fold = .006 * np.cos(v * 95 + 1.6 * np.sin(t * 2))
        return np.hypot(np.maximum(np.abs(q - .190 + .30 * v) - .014, 0), np.maximum(np.abs(v) - .040, 0)) - .017 - fold
    c.P(wrap, wool, (-.27, .27, -.27, .27, 1.00, 1.17), .006)
    def tail(x0, x1, z0, z1, w, side, off):
        def surf(x, z): return MID[1] + side * (MID_R[1] * np.sqrt(np.maximum(1 - ((x - MID[0]) / MID_R[0]) ** 2 - ((z - MID[2]) / MID_R[2]) ** 2, .02)) + off)
        def mid(z): return x0 + (x1 - x0) * (z0 - z) / (z0 - z1) + .008 * np.sin((z - z1) * 24)
        def lay(x, z): k = ss(z, .99, 1.07); return surf(x, z) * (1 - k) + k * side * .215
        def d(x, y, z):
            u = x - mid(z); e = y - lay(x, z) - .006 * np.sin(u * 60 + z * 9)
            cut = np.where(z < z1 + .045, .007 * ss(np.cos((u / w) * pi * 2.5 + .4), .75, 1), 0)   # a few cuts for a fringe
            return (np.hypot(np.maximum(np.abs(u) - w * (1 + .10 * ss(z0 - z, 0, .3)), 0), np.maximum(np.maximum(z1 - z + .010 * np.sin(u * 50), z - z0), 0)) * .9 + np.maximum(np.abs(e) - .009, 0)) * .75 - .008 + cut
        def col(x, y, z): k = ss(z, z1 + .058, z1 + .062) * (1 - ss(z, z1 + .083, z1 + .087)); return mix(wool(x, y, z), WOOL_L, .9 * k)
        c.P(d, col, (min(x0, x1) - w - .04, max(x0, x1) + w + .04, *sorted((side * .15, side * .37)), z1 - .03, z0 + .02), .004)
    tail(.105, .150, 1.09, .775, .050, -1, .010)
    tail(-.090, -.125, 1.09, .860, .048, 1, .010)
    c.ball((.098, -.214, 1.080), (.050, .030, .046), wool, .010, .006, 40)   # tucked under itself
def arms(c):
    bark = lambda x, y, z: mix(paint(len(x), TWIG), TWIG_D, .5 + .5 * noise(x, y, z, 60))
    c.line([(.23, -.01, .900), (.36, -.035, .955), (.46, -.030, 1.055), (.585, -.060, 1.110)], .019, bark, .012, k=.004)
    for q in ([(.460, -.030, 1.055), (.480, -.020, 1.120), (.470, -.030, 1.180)], [(.575, -.058, 1.106), (.630, -.050, 1.165), (.640, -.060, 1.205)], [(.575, -.058, 1.106), (.645, -.085, 1.110), (.695, -.090, 1.090)]): c.line(q, .0105, bark, .0075, k=.005)
    c.line([(-.24, -.02, .915), (-.37, -.060, .900), (-.47, -.070, .820), (-.600, -.120, .790)], .018, bark, .0115, k=.004)
    for q in ([(-.385, -.062, .890), (-.440, -.050, .925), (-.500, -.060, .930)], [(-.590, -.116, .792), (-.650, -.130, .820), (-.690, -.150, .825)], [(-.590, -.116, .792), (-.640, -.150, .750), (-.655, -.160, .710)]): c.line(q, .0100, bark, .0070, k=.005)


def model(vox=.0045, tris=14000):
    c = Clay('Item_snowman', vox, tris)
    for f in (balls, face, buttons, hat, scarf, arms): f(c)
    return c
def preview(o, prefix):   # a dull winter light, from the front, a side, the back and close on the face
    sc = bpy.context.scene; w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs['Color'].default_value = (.30, .36, .46, 1)
    s = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); s.data.energy = 2.6; s.data.angle = .1; s.rotation_euler = (.9, .15, -.7); sc.collection.objects.link(s)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.render.resolution_x, sc.render.resolution_y = 560, 700; sc.view_settings.view_transform = 'Standard'
    for n, p, t in (('front', (-.9, -3.7, 1.35), .84), ('side', (3.7, -.9, 1.2), .84), ('back', (1.2, 3.6, 1.5), .84), ('face', (-.35, -1.35, 1.38), 1.27)):
        cam.location = p; cam.rotation_euler = (Vector((0, 0, t)) - Vector(p)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = prefix + n + '.png'; bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    c = model(); o = sculpt(c); print('sculpted', len(o.data.polygons), flush=True)
    o = bake([o], [c.tris], 1024, 'Snowman')['Item_snowman']; o.name = o.data.name = 'Item_snowman'
    print(len(o.data.polygons), 'triangles', [round(v, 3) for v in o.dimensions]); only(o)
    if '--preview' in A: preview(o, A[A.index('--preview') + 1])
    else: bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_snowman.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
    print('SNOWMAN OK')
