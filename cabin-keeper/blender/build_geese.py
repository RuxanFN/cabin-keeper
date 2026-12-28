"""
The wild geese that fly along with the train in the opening (Kevin, 2026-12-28), in clay. intro_sky.gd flies them.

  blender.exe -b --factory-startup --python build_geese.py [-- --out <dir>] [--preview <prefix>]

Writes clay_geese.glb (default godot/assets/models). Metres, the beak toward -Y (Godot's +Z), the body's middle on the origin:
  Goose_Body              head, neck, body and tail, feet tucked up
  Goose_WingL, Goose_WingR    from the shoulder, each with its hand Goose_TipL, Goose_TipR on the wrist, so a beat can fold
"""
import bpy, math, os, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import clay_shop
from clay_front import *
from clay_shop import Big, opt, preview
BROWN, BROWN2, CREAM_, BLACK, WHITE = 0x8E6B4C, 0x5E4330, 0xE9DDC8, 0x2A2628, 0xF7F1E4
SHOULDER, WRIST = (.085, -.10, .055), .40
def body(c):
    def col(x, y, z):
        q = mix(paint(len(x), BROWN), BROWN2, .8 * ss(np.sin(y * 62 + 5 * np.cos(x * 24)), .35, .9) * ss(z, -.05, .03)); q = mix(q, CREAM_, np.maximum(ss(-z, .0, .07), ss(-y, .14, .24)))
        return mix(mix(q, WHITE, ss(y, .27, .31)), BLACK, ss(y, .375, .39))
    c.P(lambda x, y, z: smin(ell(x, y, z, (0, 0, 0), (.150, .33, .135)), ell(x, y, z, (0, .30, .035), (.085, .20, .040)), .10), col, (-.17, .17, -.36, .54, -.16, .16), .03)
    c.line([(0, -.24, .03), (0, -.40, .055), (0, -.56, .085), (0, -.70, .10)], .062, lambda x, y, z: np.where((y > -.33)[:, None], rgb(CREAM_), rgb(BLACK)), .040, .035)
    def face(x, y, z): return np.where(((np.abs(x) > .022) & (np.hypot(y + .725, z - .085) < .036))[:, None], rgb(WHITE), rgb(BLACK))
    c.ball((0, -.735, .108), (.050, .072, .052), face, .012); c.ball((0, -.835, .094), (.024, .058, .020), 0x1E1B1D, .012)
    for g in (-1, 1): c.ball((g * .040, -.762, .126), (.010, .012, .012), 0x0C0A0B, .001); c.ball((g * .047, -.767, .130), .004, WHITE, .001); c.ball((g * .05, .20, -.105), (.022, .085, .018), 0x3A3230, .008)
def vane(g, hand):   # a wing's half, spread flat: x out, y back; its feathers drawn and pressed in
    L = .50 if hand else WRIST
    def d(x, y, z):
        u = np.clip(g * x / L, -.1, 1.08); front = (-.035 + .16 * u ** 1.7) if hand else (-.055 - .015 * np.sin(u * pi)); back = (.27 - .10 * u) if hand else (.30 - .03 * u); n = 6.0 if hand else 7.0
        back = back - (.050 if hand else .022) * np.abs((u * n) % 1 - .5) * 2; mid, half = (front + back) / 2, (back - front) / 2; th = .017 * (1 - .55 * u * hand) * (1 - .6 * ss(y, front + .05, back)) + .0035
        arch = .030 * (1 - ((y - mid) / half) ** 2) - (.035 * u ** 2 if hand else 0) - .003 * np.abs(np.sin(u * n * pi)) * ss(y, front + .10, back)
        return smax(smax(np.abs(y - mid) - half, np.maximum(-g * x - .02, g * x - L - .025) if not hand else np.maximum(-g * x - .03, g * x - L * (1.0 - .05 * np.abs((u * 4) % 1 - .5))), .02), np.abs(z - arch) - th, .010)
    def col(x, y, z):
        u = g * x / L; n = 6.0 if hand else 7.0; rib = np.abs((u * n) % 1 - .5) < .06; q = mix(paint(len(x), BROWN), BROWN2, .55 * ss(np.sin(y * 80 + 3 * np.sin(u * 20)), .2, .9)); q = mix(q, BLACK if hand else BROWN2, ss(y, .06, .16) * .85)
        q = np.where((rib & (y > .10))[:, None], rgb(CREAM_) * .55, q); under = z < .030 * (1 - ((y - .11) / .19) ** 2) - (.035 * u ** 2 if hand else 0) - .003; return np.where(under[:, None], mix(paint(len(x), 0xC3B4A2), 0x7E6C5C, ss(y, .10, .26)), q)
    return lambda c: c.P(d, col, (min(-.04 * g, g * (L + .04)), max(-.04 * g, g * (L + .04)), -.10, .33, -.08, .07), .004)
P = {'Goose_Body': (body, .0036, 1500)}
for s, g in (('L', 1), ('R', -1)): P['Goose_Wing' + s] = (vane(g, False), .0036, 420); P['Goose_Tip' + s] = (vane(g, True), .0036, 420)
bpy.ops.wm.read_factory_settings(use_empty=True)
his, tris, low = [], [], {}
for n, (f, vox, tr) in P.items(): c = Big(n, 1, vox, tr); f(c); o = sculpt(c); his.append(o); tris.append(tr); low[n] = o['low']; print('sculpted', n, len(o.data.polygons), flush=True)
def at(n): g = -1 if n.endswith('R') else 1; return (0, 0, 0) if n == 'Goose_Body' else (g * SHOULDER[0], *SHOULDER[1:]) if 'Wing' in n else (g * (SHOULDER[0] + WRIST), *SHOULDER[1:])
def place(o, n): o.data.transform(Matrix.Translation((0, 0, low[n]))); o.location = at(n)
if opt('--preview'):
    for o in his: place(o, o.name)
    preview(his, [], opt('--preview'), {'side': ((1.0, -.9, .5), (0, -.1, .02)), 'under': ((.7, -.4, -1.1), (.1, -.1, 0))}); sys.exit()
los = bake(his, tris, 512, 'Geese')
for n, o in los.items(): place(o, n); o.name = o.data.name = n
for s in 'LR':
    t, w = los['Goose_Tip' + s], los['Goose_Wing' + s]; t.location = Vector(t.location) - Vector(w.location); t.parent = w; w.parent = los['Goose_Body']
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(clay_shop.OUT, 'clay_geese.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('GEESE OK', sum(len(o.data.polygons) for o in los.values()), 'triangles')
