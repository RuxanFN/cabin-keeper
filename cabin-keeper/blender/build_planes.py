"""
The little planes that cross the sky, and the letters some of them tow (Christian, 2026-12-25), in clay. planes.gd flies them.

  blender.exe -b --factory-startup --python build_planes.py [-- --out <dir>] [--preview <prefix>] [--only a,b]

Writes clay_planes.glb (default godot/assets/models). Metres, each plane's nose toward -Y (Godot's +Z), its wings' middle near the origin:
  Plane_cub, Plane_bipe, Plane_ski     the planes; each has <name>_Prop (its origin on the shaft, turning round Y) and an empty <name>_Tow at the tail
  PropBlur                             a faint disc as wide as a propeller
  Let_A..Let_Z, Let_AND, Let_BANG      banner letters 1.7 m tall, their middle on the origin, read from +X, the plane's left, the first letter next to its tail
"""
import bpy, math, os, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import clay_shop
from clay_front import *
from clay_shop import Big, opt, preview
OUT = clay_shop.OUT
YEL, YEL2, RED, RED2, TEAL, TEAL2, BLACK, CHROME, GLASS, LEATHER = 0xF0B832, 0xC98A1E, 0xC23A30, 0x8A2420, 0x3A8E92, 0x246468, 0x26242A, 0xD5DBDE, 0x6FA9BC, 0x6E4226
def fuse(c, rows_, col, p=2.5):   # a body along y: rows of (y, middle z, half width, half height)
    R = np.array(rows_, float); at = lambda y, i: np.interp(y, R[:, 0], R[:, i])
    def d(x, y, z):
        a, b = at(y, 2), at(y, 3); q = (np.abs(x / a) ** p + np.abs((z - at(y, 1)) / b) ** p + 1e-9) ** (1 / p)
        return smax((q - 1) * np.minimum(a, b), np.maximum(R[0, 0] - y, y - R[-1, 0]), .10)
    m = R[:, 2].max(); c.P(d, col, (-m, m, R[0, 0], R[-1, 0], (R[:, 1] - R[:, 3]).min(), (R[:, 1] + R[:, 3]).max()), .05)
def wing(c, y, z, span, chord, col, tip, th=.075, rise=.035, sweep=0.0, k=.03):   # fat, round-ended; its tips painted
    d = lambda x, Y, Z: soft([np.abs(x) - span / 2 + chord * .42, np.abs(Y - y - sweep * np.abs(x)) - chord * .08, 0 * x - 9], chord * .42)
    def f(x, Y, Z): e = d(x, Y, Z); return smax(e, np.abs(Z - z - rise * np.abs(x) + .05 * ((Y - y) / chord) ** 2) - th - .035 * np.clip((y - Y) / chord + .3, 0, 1) - .006 * np.sin(x * 9.5) ** 8, .07)
    c.P(f, lambda x, Y, Z: np.where((np.abs(x) > span / 2 - span * .085)[:, None], rgb(tip), wood(*col, 2, .25)(x, Y, Z)), (-span / 2 - .05, span / 2 + .05, y - chord, y + chord, z - .25, z + .35 + rise * span / 2), k)
def fin(c, pts, col, th=.05):   # in the y-z plane
    with c.at((0, 0, 0), az=90): c.slab(pts, th, col, r=.04, k=.03)   # (its x runs along the body, tailward)
def rego(c, words, y, z, x, size, col, a=10):   # on both flanks, which narrow toward the tail
    for g in (-1, 1):
        with c.at((g * x, y, z), az=g * (90 + a)): c.text(words, (0, 0, 0), size, col, .03)
def ski(c, x, y, z, L=1.7): c.P(lambda X, Y, Z: soft([np.abs(X - x) - .10, np.abs(Y - y) - L / 2 + .06, np.abs(Z - z - .35 * ss(y - Y, L * .30, L * .56)) - .02], .04), wood(0xD9A860, 0xA8743A, 5, .4), (x - .16, x + .16, y - L / 2 - .05, y + L / 2 + .05, z - .08, z + .45), .01)
def gear(c, y, zb, zs, x, col):
    for g in (-1, 1): c.rod((g * .30, y - .25, zb), (g * x, y, zs + .10), .050, col); c.rod((g * .30, y + .35, zb), (g * x, y + .05, zs + .10), .045, col); ski(c, g * x, y, zs)
def pilot(c, y, z, scarf=0xE3A83A):   # leather cap, goggles, and a scarf that never stops
    c.ball((0, y, z), (.21, .22, .24), 0xEBB88E, .01); c.P(lambda x, Y, Z: np.maximum(ell(x, Y, Z, (0, y + .02, z + .02), (.235, .245, .26)), Y - 9 + 9 * ((Y < y - .10) & (Z < z + .08))), LEATHER, (-.26, .26, y - .25, y + .3, z - .26, z + .3), .01)
    for g in (-1, 1): c.ball((g * .085, y - .215, z + .045), (.085, .05, .075), CHROME, .004); c.ball((g * .085, y - .245, z + .045), (.062, .035, .054), 0x34505E, .002)
    c.ball((0, y - .22, z - .055), (.036, .04, .034), 0xE0A077); c.torus((0, y + .01, z - .22), .17, .075, scarf); c.line([(.06, y + .16, z - .16), (.02, y + .50, z - .02), (.10, y + .85, z - .10), (.02, y + 1.20, z + .02)], .070, scarf, .045, n=6)
def cub(c):   # a high-wing two-seater
    def col(x, y, z):
        q = wood(YEL, YEL2, 2, .3)(x, y, z); s = np.interp(y, [-2.3, -.6, 3.4], [.02, .06, .30]); q = np.where((np.abs(z - s) < .085)[:, None], rgb(RED), q); g = (y > -1.02) & (y < 1.05) & (z > .30) & (z < .72) & (np.abs((y + .02) % .70 - .35) < .29)
        q = np.where((g & (np.abs(x) > .3))[:, None], rgb(GLASS), q); return np.where(((y < -.98) & (y > -1.42) & (z > .36))[:, None], rgb(GLASS), q)
    fuse(c, [(-2.42, -.02, .30, .30), (-2.2, -.02, .44, .42), (-1.45, .0, .52, .50), (-1.0, .22, .56, .72), (.9, .22, .55, .70), (1.6, .14, .42, .48), (3.55, .18, .10, .20)], col)
    wing(c, -.20, .98, 9.4, 1.55, (YEL, YEL2), RED); wing(c, 3.25, .22, 3.1, .95, (YEL, YEL2), RED, .05, 0)
    fin(c, [(2.75, .22), (3.15, 1.10), (3.45, 1.24), (3.80, 1.10), (3.84, .10), (3.5, .02)], wood(RED, RED2, 3, .3))
    for g in (-1, 1): c.rod((g * .50, -.35, -.20), (g * 2.6, -.40, .98), .050, YEL2); c.rod((g * .50, .15, -.20), (g * 2.6, .20, .98), .045, YEL2); [c.box((g * .50, y, -.10), (.26, .20, .17), BLACK, .05) for y in (-2.02, -1.72)]
    gear(c, -.95, -.35, -1.15, .95, YEL2); c.rod((0, 3.3, .0), (0, 3.55, -.34), .045, IRON); ski(c, 0, 3.55, -.42, .6); rego(c, 'N94LS', 1.75, .10, .425, .32, BLACK)
def bipe(c):   # an open biplane, its pilot out in the weather
    def col(x, y, z): q = wood(RED, RED2, 2, .3)(x, y, z); q = np.where((np.abs(z - .10 - .03 * y) < .065)[:, None], rgb(CREAM), q); return np.where((y < -1.62)[:, None], rgb(CREAM), q)
    fuse(c, [(-2.35, 0, .52, .52), (-2.15, 0, .62, .62), (-1.6, .0, .62, .62), (-.6, .04, .56, .60), (.9, .06, .50, .56), (1.6, .10, .38, .42), (3.35, .18, .10, .18)], col, 2.2)
    wing(c, -.75, 1.42, 8.2, 1.35, (CREAM, 0xD8CBB0), RED); wing(c, -.35, -.34, 7.4, 1.25, (CREAM, 0xD8CBB0), RED, .07, .045); wing(c, 3.05, .24, 2.9, .90, (CREAM, 0xD8CBB0), RED, .05, 0)
    fin(c, [(2.55, .26), (2.95, 1.05), (3.25, 1.24), (3.62, 1.10), (3.68, .10), (3.3, .0)], wood(CREAM, 0xD8CBB0, 3, .3))
    for g in (-1, 1):
        for x in (2.75,): [c.rod((g * x, y0, -.22), (g * x, y1, 1.50), .048, wood(0x9A6236, 0x6A4022)) for y0, y1 in ((-.72, -1.10), (.02, -.38))]; c.rod((g * x, .02, -.20), (g * x, -1.10, 1.48), .026, IRON)
        c.rod((g * .55, -.55, -.1), (g * 2.7, -.75, 1.46), .026, IRON); c.rod((g * .5, -.75, 1.38), (g * 2.7, -.35, -.18), .026, IRON); [c.rod((g * .42, y, .42), (g * .52, y - .05, 1.42), .040, wood(0x9A6236, 0x6A4022)) for y in (-1.15, -.45)]
    for k in range(9): a = k * tau / 9; c.rod((.30 * math.cos(a), -2.38, .30 * math.sin(a)), (.50 * math.cos(a), -2.38, .50 * math.sin(a)), .085, IRON)
    c.ball((0, -2.38, 0), (.24, .10, .24), BLACK); c.torus((0, .42, .58), .33, .055, LEATHER, flat=1.3); c.ball((0, .42, .56), (.31, .31, .08), 0x2E2420); pilot(c, .44, .90); c.box((0, -.02, .60), (.50, .05, .26), GLASS, .02)
    gear(c, -1.05, -.45, -1.30, .95, 0x9A6236); c.rod((0, 3.0, .05), (0, 3.3, -.30), .045, IRON); ski(c, 0, 3.3, -.38, .6); rego(c, 'N3 BEE', 1.45, -.07, .425, .28, CREAM)
def skier(c):   # a stubby low-wing with a bubble
    def col(x, y, z): q = wood(TEAL, TEAL2, 2, .3)(x, y, z); q = np.where((z < -.10 + .05 * y)[:, None], rgb(CREAM), q); q = np.where((np.abs(z + .10 - .05 * y) < .045)[:, None], rgb(0xE8813A), q); return np.where((y < -1.95)[:, None], rgb(0xE8813A), q)
    fuse(c, [(-2.35, -.04, .32, .32), (-2.1, -.02, .48, .46), (-1.4, .0, .58, .54), (0, .02, .60, .56), (1.0, .08, .50, .48), (3.0, .20, .11, .19)], col)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.05, .48), (.46, 1.05, .55)), .3 - z, .03), lambda x, y, z: np.where((np.abs(((y + .05) % .62) - .31) > .27)[:, None], rgb(CREAM), rgb(GLASS)), (-.5, .5, -1.15, 1.05, .28, 1.06), .02)
    wing(c, -.25, -.30, 8.0, 1.45, (TEAL, TEAL2), 0xE8813A, .09, .10); wing(c, 2.75, .24, 2.8, .85, (TEAL, TEAL2), 0xE8813A, .05, 0)
    fin(c, [(1.9, .30), (2.55, .98), (2.95, 1.22), (3.28, 1.12), (3.30, .14), (2.9, .06)], wood(0xE8813A, 0xB85A22, 3, .3)); gear(c, -.85, -.42, -1.15, 1.05, CREAM); c.rod((0, -2.0, -.35), (0, -2.0, -.85), .05, IRON); ski(c, 0, -2.0, -1.0, .8); rego(c, 'N77PT', 1.55, .17, .42, .27, CREAM, 11)
def prop(tipcol, nose, r=.95):
    def f(c):
        for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.abs(x - .02 * g) - .085 - .05 * bump(g * z, r * .62, r * .4), np.abs(y - .22 * (x) * g) - .018, np.abs(z - g * r * .5) - r * .5 + .04], .03), lambda x, y, z: np.where((np.abs(z) > r * .84)[:, None], rgb(tipcol), wood(0x8A5636, 0x5C3520, 9, .5)(x, y, z)), (-.2, .2, -.09, .09, min(0, g * r), max(0, g * r)), .02)
        c.ball((0, -.10, 0), (.17, .26, .17), nose, .02)
    return f
GLYPH = {**{chr(65 + i): chr(65 + i) for i in range(26)}, 'AND': '+', 'BANG': '!'}
def letter(ch):
    def f(c):
        with c.at((0, 0, 0), az=90): c.text(ch, (0, 0, 0), 1.75, wood(RED, RED2, 3, .25), .055, k=.02); w = .5; [c.rod((-w, .02, z), (w, .02, z), .022, CREAM) for z in (-.62, .62)]
    return f
PLANES = {'cub': (cub, (0, -2.46, -.02), prop(YEL, RED), (0, 3.75, -.05)), 'bipe': (bipe, (0, -2.52, 0), prop(CREAM, CREAM), (0, 3.6, -.05)), 'ski': (skier, (0, -2.40, -.04), prop(CREAM, 0xE8813A), (0, 3.2, .05))}
P = {}
for n, (f, at, pr, tow) in PLANES.items(): P['Plane_' + n] = (f, 9, .0030, 9000); P['Plane_%s_Prop' % n] = (pr, 3, .0030, 700)
for n, ch in GLYPH.items(): P['Let_' + n] = (letter(ch), 3, .0036, 420)
bpy.ops.wm.read_factory_settings(use_empty=True)
want = opt('--only'); his, tris, S_ = [], [], {}
for n, (f, S, vox, tr) in P.items():
    if want and not any(w in n for w in want.split(',')): continue
    c = Big(n, S, vox, tr); f(c); o = sculpt(c); his.append(o); tris.append(tr); S_[n] = (S, o['low'] * S); print('sculpted', n, len(o.data.polygons), flush=True)
def place(o, n, at): S, low = S_[n]; o.data.transform(Matrix.Translation((0, 0, low)) @ Matrix.Scale(S, 4)); o.location = at
if opt('--preview'):
    for k, o in enumerate(his): n = o.name; i = next((j for j, p in enumerate(PLANES) if n.startswith('Plane_' + p)), 0); place(o, n, (i * 11, 0, 0) if not n.endswith('_Prop') else tuple(a + b for a, b in zip((i * 11, 0, 0), PLANES[n.split('_')[1]][1])) if n.startswith('Plane') else (0, 0, 0)); o.location = o.location if n.startswith('Plane') else (-9, -6 + 1.6 * list(GLYPH).index(n[4:]) % 24, 4)
    preview(his, [], opt('--preview'), {**{p: ((i * 11 - 6.5, -7.5, 2.6), (i * 11, 0, .1)) for i, p in enumerate(PLANES)}, 'under': ((3, -3, -9), (11, 0, 0)), 'letters': ((-26, 6, 4), (-9, 6, 4))}); sys.exit()
los = bake(his, tris, 1024, 'Planes'); root = {}
for n, o in los.items():
    at = PLANES[n.split('_')[1]][1] if n.endswith('_Prop') else (0, 0, 0); place(o, n, at); o.name = o.data.name = n; root[n] = o
for n, (_, _, _, tow) in PLANES.items():
    root['Plane_%s_Prop' % n].parent = root['Plane_' + n]; e = bpy.data.objects.new('Plane_%s_Tow' % n, None); bpy.context.collection.objects.link(e); e.location = tow; e.parent = root['Plane_' + n]
n = 40; me = bpy.data.meshes.new('PropBlur'); me.from_pydata([(0, 0, 0)] + [(.95 * math.cos(i * tau / n), 0, .95 * math.sin(i * tau / n)) for i in range(n)], [], [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]); me.uv_layers.new(); m = bpy.data.materials.new('PropBlur'); m.use_nodes = True; b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.75, .72, .66, 1); b.inputs['Alpha'].default_value = .16; m.use_backface_culling = False; me.materials.append(m); o = bpy.data.objects.new('PropBlur', me); bpy.context.collection.objects.link(o)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_planes.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('PLANES OK', sum(len(o.data.polygons) for o in los.values()), 'triangles')
