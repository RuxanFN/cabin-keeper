"""
The yard round the mountain inn in clay (Christian's wish list, "Remodel in clay", the Yard row): fence and gate, porch rocker, boot mat, wind chimes,
doghouse, signpost, path stones, boulders, shrubs, fallen branches, barrel sauna, hot tub, fire pit, wood sled. Each stands in for the 1.0 model of the same name:
same origin, same size, the same names on the parts the game moves or looks for.

  blender.exe -b --factory-startup --python blender/build_clay_outside.py -- <set>[,<set>] [--out <dir>] [--only Prop_rocker] [--preview <png>]

Sets: fence, snap, rowan, porch, garden, nook, shore, stones, sauna, hottub. One glb and one map each, godot/assets/models/clay_<set>.glb; the build itself is build_clay_props.py's.
The snow on the fence is a mesh of its own (material FenceSnow): winter.gd heaps it up as the night goes on.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
from clay_rock import boulders
from clay_front import soft, hash2, pick, snowcap, slope, mixhex
RES.update(fence=2048, snap=512, rowan=1024, porch=2048, garden=2048, nook=2048, shore=2048, stones=2048, sauna=2048, hottub=2048, tubtowel=512)
FW, FWD, FEND = 0x8C6343, 0x5C3E2A, 0xC79566          # the fence's honey-brown pine
CED, CED2, CEDE = 0xC08A55, 0xA87040, 0xD7A873        # the sauna's cedar
OAKY, OAKY_D, LITE, LITE_D = 0x83512F, 0x54321D, 0xAE7D4C, 0x7B5230
iron = lumpy(0x3E3A40, 0x232126, .5, 40)
def drift(c, x, y, r, sx=1.0, sy=1.0, h=.45): c.P(lambda X, Y, Z: ell(X, Y, Z, (x, y, -.01), (r * sx, r * sy, r * h)) - .010 * noise(X, Y, Z * 0, 11), snow(), (x - r * sx - .03, x + r * sx + .03, y - r * sy - .03, y + r * sy + .03, -.03, r * h + .03), .03)
def pat(c, at, r, k=.012): c.P(lambda x, y, z: ell(x, y, z, at, r) - .004 * noise(x, y, z, 26), snow(), sum(((at[i] - r[i] - .008, at[i] + r[i] + .008) for i in range(3)), ()), k)   # a pat of snow
def own_snow(p, name, tris, shapes, mat='FenceSnow'):
    """Snow as a mesh of its own with a plain material: snow_look.gd and winter.gd find it by that name. (In a preview it is a part like any other.)"""
    if '--preview' in A: shapes(p.part(name, tris)); return
    def mk():
        c = Clay(p.name + '|' + name, p.vox, tris); shapes(c); o = sculpt(c); only(o)
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        while o.data.attributes.get('Col') or o.data.attributes.get('Dark'): o.data.attributes.remove(o.data.attributes.get('Col') or o.data.attributes.get('Dark'))
        o.data.transform(Matrix.Translation((0, 0, o['low']))); o.data.materials.clear()
        s = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); s.use_nodes = True; b = next(q for q in s.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(SNOW), 1); b.inputs['Roughness'].default_value = .95; o.data.materials.append(s); return o
    p.glass(name, mk, (1, 1, 1), 1.0, mat + 'Unused')


# ================================================================ the fence
@prop('fence', 'Prop_fencepost', .0042)
def fencepost(p):   # hewn round, a sawn and chamfered top
    c = p.part('FencePost', 320); T = 1.0
    def d(x, y, z):
        a = np.arctan2(y, x); r = np.hypot(x - .006 * np.sin(z * 4), y - .005 * np.sin(z * 5 + 1)); q = .098 - .012 * z + .0055 * np.abs(np.sin(a * 3.5 + .6 * np.sin(z * 5))) - .003 * noise(x, y, z, 16)
        return smax(smax(r - q, z - T, .008), (r + z - T - .066) * .7071, .010)
    kn = lambda x, y, z: np.min([np.sqrt(((np.arctan2(y, x) - a + pi) % tau - pi) ** 2 * .0053 + ((z - h) / 1.5) ** 2) for a, h in ((.6, .32), (-2.88, .66), (2.0, .84))], 0)
    def col(x, y, z): q = mix(grain(FW, FWD, 2, 70, .7)(x, y, z), 0x3A251A, .8 * (1 - ss(kn(x, y, z), .008, .017))); return mix2(q, rings(x, y, FEND, 0x855B38, .015, R=.09), z > T - .030)
    c.P(d, of(col, 'wood', 2), (-.12, .12, -.12, .12, -.06, T + .004))
    own_snow(p, 'FencePostSnow', 220, lambda s: [pat(s, (.002, -.002, 1.000), (.108, .106, .062)), pat(s, (.048, -.040, .985), (.046, .044, .044))])
RAIL = 1.8   # yard_fence.gd RAIL: how long the rail is; each is stretched a little to its gap
@prop('fence', 'Prop_fencerail', .0042)
def fencerail(p):   # split pine, lying along X, its ends sawn
    c = p.part('FenceRail', 220); H = RAIL / 2
    def d(x, y, z): a = np.arctan2(z, y); r = np.hypot(y - .006 * np.sin(x * 4 + 1), z); return smax(r - .055 - .004 * np.abs(np.sin(a * 2.5 + .5 * np.sin(x * 3))) + .0030 * noise(x, y, z, 15), np.abs(x) - H, .008)
    c.P(d, of(lambda x, y, z: mix2(grain(FW, FWD, 0, 70, .7)(x, y, z), rings(y, z, FEND, 0x855B38, .012, R=.056), np.abs(x) > H - .006), 'wood', 0), (-H, H, -.075, .075, -.075, .075))
    own_snow(p, 'FenceRailSnow', 140, lambda s: s.P(lambda x, y, z: smax(np.hypot(y / 1.05, (z - .048) / .62) - .041 - .007 * np.sin(x * 9 + 1) - .004 * np.sin(x * 23), np.abs(x) - H + .05 + .02 * np.sin(y * 60), .02), snow(), (-H + .02, H - .02, -.065, .065, .008, .092)))
def mini_wreath(c, r, seed=3):   # facing -Y, its middle on the origin
    rng = np.random.default_rng(seed); c.torus((0, 0, 0), r, .022, PINE_D, axis=1)
    for i in range(84):
        a = i * tau / 84; e = a + rng.uniform(.5, 1.2) * (1 if i % 2 else -1); q = rng.uniform(.030, .048); s = (r * math.cos(a), -.008, r * math.sin(a)); c.rod(s, (s[0] + q * math.cos(e), -.008 - rng.uniform(.004, .030), s[2] + q * math.sin(e)), .0085, (PINE, PINE_D, 0x55825A)[i % 3], .0036, k=.002)
    for i in range(7): a = i * tau / 7 + .3; c.ball((r * math.cos(a), -.032, r * math.sin(a)), .0115, 0xC2362C)
    for g in (-1, 1): c.torus((g * .034, -.040, -r + .004), .023, .0095, RED, axis=1); c.line([(g * .006, -.040, -r), (g * .022, -.042, -r - .035), (g * .034, -.038, -r - .080)], .010, RED, .013)
    c.ball((0, -.046, -r + .004), .016, RED)
@prop('fence', 'Prop_fencegarland', .0050)
def fencegarland(p):   # pine roping wound on the front fence's top rail, berries and cones in it, snow along its top; the bulbs are InnDress's
    c = p.part('Garland', 4600); rng = np.random.default_rng(11); H = RAIL / 2; mid = lambda x: (.010 * math.sin(x * 7), .012 + .012 * math.sin(x * 5 + 1))
    c.line([(x, *mid(x)) for x in np.linspace(-H, H, 9)], .066, lumpy(PINE_D, 0x1B3222, .6, 40), n=3)
    for i in range(330):
        x = -H + .02 + (i + rng.uniform(0, 1)) / 330 * (RAIL - .04); a = i * 2.4 + rng.uniform(-.3, .3); y, z = mid(x); q = rng.uniform(.105, .140); g = rng.choice((-1, 1)) * rng.uniform(.03, .08)
        c.rod((x, y + .05 * math.cos(a), z + .05 * math.sin(a)), (x + g, y + q * math.cos(a), z + q * .92 * math.sin(a)), .0125, (PINE, PINE_D, 0x4C7A52, PINE)[i % 4], .0050, k=.003)
    for i, x in enumerate(np.linspace(-H + .16, H - .16, 6)):
        y, z = mid(x); s = 1 if i % 2 else -1
        for b in range(3): c.ball((x + .026 * math.cos(b * 2.1 + i), y + s * .118, z + .03 + .026 * math.sin(b * 2.1 + i)), .0165, 0xC2362C, .001)
        c.ball((x + .13, y - s * .112, z - .01), (.026, .026, .038), lumpy(0x8A5C38, 0x4E3018, .7, 170), .002, .003, 150)
    for x, l in ((-.62, .17), (-.18, .21), (.30, .15), (.68, .14)): pat(c, (x, 0, mid(x)[1] + .098), (l, .060, .030), .016)
@prop('fence', 'Prop_gateleaf', .0042)
def gateleaf(p):   # hinged at its origin, reaching 1.5 m along X; the bars and the wreath on the road side (-Y)
    c = p.part('GateLeaf', 5200)
    for b in range(5):
        x = .17 + b * .29; a, e = (FW, FWD) if b % 2 else (0x6A4730, 0x432B1C); q = .004 * math.sin(b * 2.7); top = .765 + .006 * math.cos(b * 2)
        c.P(lambda X, Y, Z, x=x, q=q, top=top: smax(np.where(Z > top, np.hypot(X - x, Z - top) - .125, np.maximum(np.abs(X - x) - .125, .06 - Z)), np.abs(Y - q) - .020, .007) - .0015 * noise(X, Y, Z, 20), grain(a, e, 2, 60, .7), (x - .13, x + .13, -.026, .026, .055, .90))
        pat(c, (x, 0, top + .124), (.066, .026, .020))
    for z in (.25, .66):
        c.box((.75, -.045, z - .04), (1.46, .050, .080), grain(0x66442D, 0x40291B, 0, 60, .7), .012, .002, .002); c.P(lambda x, y, Z, z=z: smax(np.hypot((y + .046) / 1.0, (Z - z - .042) / .55) - .026 - .006 * np.sin(x * 11 + z * 9), np.abs(x - .75) - .69 + .02 * np.sin(y * 70), .015), snow(), (.04, 1.46, -.085, -.006, z + .02, z + .068), .006)
        [c.ball((.17 + b * .29 + s * .045, -.071, z + .003), (.0085, .005, .0085), iron, .001) for b in range(5) for s in (-1, 1)]
        c.box((.13, -.076, z - .018), (.22, .010, .036), iron, .004); c.torus((.018, -.050, z), .026, .010, iron, axis=0)
    with c.at((.75, -.042, .455), ay=-math.degrees(math.atan2(.41, 1.3))): c.box((0, 0, -.033), (1.33, .044, .066), grain(0x66442D, 0x40291B, 0, 60, .7), .010)
    c.torus((1.42, -.080, .500), .034, .0085, iron, axis=1); c.ball((1.42, -.074, .540), (.018, .012, .018), iron)
    with c.at((.75, -.090, .465)): mini_wreath(c, .108)


# ================================================================ the back fence on night 7 (yard_fence.gd), between two posts 1.64 m apart; +Y is out of the yard
FRESH, FRESH_D = 0xE6BF87, 0xB98750   # wood that broke tonight
@prop('snap', 'Prop_fencesnap', .0042)
def fencesnap(p):   # the low rail snapped off at its post, the top one hanging from the other, the rest of both out in the snow
    c = p.part('FenceSnap', 1500)
    def piece(a, b, ja, jb, s):   # split pine from a to b; ja, jb: how long that end's splinters are (0: sawn)
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); H = L / 2; yaw = math.degrees(math.atan2(d[1], d[0])); pitch = -math.degrees(math.asin(d[2] / L))
        jag = lambda y, z, j, q: j * (.55 + .30 * np.sin(y * 92 + q + 2 * np.sin(z * 60)) + .25 * np.sin(z * 118 + q * 2))
        def dist(x, y, z):
            t = np.arctan2(z, y); r = np.hypot(y - .006 * np.sin(x * 4 + s), z) - .055 - .004 * np.abs(np.sin(t * 2.5 + .5 * np.sin(x * 3 + s))) + .0030 * noise(x + s, y, z, 15)
            return smax(r, np.maximum(x - H + (jag(y, z, jb, s) if jb else 0), -x - H + (jag(y, z, ja, s + 2) if ja else 0)), .005)
        def col(x, y, z):
            w = grain(FW, FWD, 0, 70, .7)(x + s, y, z); f = np.maximum(ss(x, H - jb * 1.25, H - jb * .95) if jb else 0 * x, ss(-x, H - ja * 1.25, H - ja * .95) if ja else 0 * x); sawn = (np.abs(x) > H - .006) & ((x > 0) == (not jb)) & (np.hypot(y, z) < .07)
            deep = np.hypot(y, z) < .047; t = np.maximum(f * (.45 + .55 * deep), 0)[:, None]; return mix2(w, rings(y, z, FEND, 0x855B38, .012, R=.056), sawn & ((x > 0) if not jb else (x < 0) & (not ja))) * (1 - t) + grain(FRESH, FRESH_D, 0, 190, .8)(x, y, z) * t
        with c.at(tuple((a + b) / 2), az=yaw):
            with c.at((0, 0, 0), ay=pitch): c.P(dist, of(col, 'wood', 0), (-H - .01, H + .01, -.075, .075, -.075, .075))
    piece((-.87, 0, .385), (-.50, .035, .345), 0, .15, 1)          # the low rail's stub, still on the left post
    piece((-.66, .46, .035), (.52, .83, .060), .16, 0, 4)          # and the rest of it, flung out
    piece((.13, .30, .075), (.87, 0, .745), .17, 0, 7)             # the top rail hanging by its right end
    piece((-.95, .98, .050), (-.28, .60, .105), 0, .15, 11)        # its other half, lying over the first
    rng = np.random.default_rng(7)
    for i in range(9):   # splinters
        x, y = rng.uniform(-.62, .42), rng.uniform(-.05, .58); a = rng.uniform(0, tau); q = rng.uniform(.035, .075); c.rod((x, y, .012), (x + q * math.cos(a), y + q * math.sin(a), rng.uniform(.012, .035)), .0085, (FRESH, FRESH_D, FW)[i % 3], .003)
    for x, y, r in ((-.52, .56, .075), (.40, .70, .085), (.16, .34, .080), (-.86, .88, .07), (.02, .10, .05), (-.26, .24, .045), (.30, .52, .04)): c.P(lambda X, Y, Z, x=x, y=y, r=r: ell(X, Y, Z, (x, y, .005), (r * 1.3, r, r * .62)) - .012 * noise(X, Y, Z, 34), snow(), (x - r * 1.5, x + r * 1.5, y - r * 1.3, y + r * 1.3, -.03, r * .8), .012)   # the snow they ploughed up as they fell


# ================================================================ the rowans by the lane (driveway.gd): three stems from one foot, forking boughs, red berries in heavy bunches, snow in the forks
ROWBARK, ROWBARK_D = 0x8C7F74, 0x574B43
def rowan(p, seed, tall):
    rng = np.random.default_rng(seed); w = p.part('RowanWood', 5200); b = p.part('RowanBerries', 9500)
    def bark(x, y, z):   # smooth and grey, with the short dark bars a rowan has
        a = np.arctan2(y, x); q = lumpy(ROWBARK, ROWBARK_D, .55, 9)(x, y, z); bar = ss(np.sin(z * 62 + 2.2 * np.sin(a * 3 + z * 5)), .80, .97) * ss(np.sin(a * 5 + np.floor(z * 9.9) * 2.1), .1, .6); return mix(mix(q, 0x3E342E, .55 * bar), 0xA89C8E, .35 * ss(noise(x, y, z, 14), .2, 1))
    def unit(v): return np.array(v, float) / np.linalg.norm(v)
    tips, forks = [], []
    def bough(a, d, L, r, depth):   # an arching limb from a: it forks past its middle, and each end carries a bunch
        side = unit(np.cross(d, (0, 0, 1)) + 1e-6); sway = rng.uniform(-.10, .10) * L
        pts = [a, a + d * L * .35 + side * sway, a + d * L * .72 + side * sway * .6 + np.array((0, 0, .05 * L)), a + d * L + np.array((0, 0, -.02 * L))]
        w.line(pts, r, bark, max(r * .50, .0105), k=.02); end = pts[-1]
        if depth == 0: tips.append((end, unit(pts[-1] - pts[-2]))); return
        for s in (1, -1):
            n = unit(d + side * s * rng.uniform(.45, .75) + np.array((0, 0, rng.uniform(.05, .30)))); q = pts[2] if s > 0 else end
            bough(q, n, L * rng.uniform(.50, .66), max(r * .58, .0115), depth - 1)
        forks.append((pts[2], r)); tips.append((pts[1] * .35 + pts[2] * .65 + np.array((0, 0, -.045)), d))
    w.lathe([(0, -.10), (.215, -.10), (.185, .02), (.150, .16), (.132, .36), (.120, .52), (0, .52)], bark, r=.03, k=.06)
    for i in range(5): a = i * tau / 5 + .4; w.line([(.10 * math.cos(a), .10 * math.sin(a), .20), (.20 * math.cos(a), .20 * math.sin(a), .05), (.33 * math.cos(a + .2), .33 * math.sin(a + .2), -.07)], .062, bark, .03, k=.05)   # roots
    n = 3
    for i in range(n):
        a = i * tau / n + rng.uniform(-.25, .25); out = np.array((math.cos(a), math.sin(a), 0)); h = tall * (1.0, .86, .78)[i]; lean = (.20, .42, .50)[i]
        stem = [np.array((0, 0, .42)) + out * .03, out * lean * .45 + np.array((0, 0, h * .36)), out * lean * 1.05 + np.array((rng.uniform(-.06, .06), rng.uniform(-.06, .06), h * .62)), out * lean * 1.25 + np.array((0, 0, h * .84))]
        w.line(stem, (.092, .080, .074)[i], bark, .034, k=.05); C = curve(stem, 8); forks.append((C[3], .075))
        for j, t in enumerate((.50, .66, .82)):
            q = C[int(t * (len(C) - 1))]; e = a + (j - 1) * 2.1 + rng.uniform(-.3, .3); bough(q, unit((math.cos(e), math.sin(e), rng.uniform(.45, .75))), (.78, .66, .52)[j] * rng.uniform(.9, 1.1), (.040, .034, .028)[j], 1); forks.append((q, .05))
        bough(C[-1], unit(out * .35 + np.array((0, 0, 1))), .48, .030, 1)
    for end, d in tips:   # a bunch: little stalks fanning out under the twig's end, berries crowded on them, snow on its back
        hub = end + np.array((0, 0, -.018)); R = rng.uniform(.100, .128); m = 20
        for i in range(m):
            f = (i + .5) / m; a = i * 2.39996 + seed; z = .25 - 1.15 * f; q = math.sqrt(max(1 - (z * .8) ** 2, .05)); c = hub + np.array((R * q * math.cos(a), R * q * math.sin(a), -.040 + R * .72 * z)); s = rng.uniform(.0300, .0360)
            b.ball(c, s, lumpy((0xC92A1C, 0xB81F18, 0xDB3E22)[i % 3], 0x8A1510, .45, 55), .004)
        for i in range(4): a = i * tau / 4 + .5; w.rod(end, hub + np.array((R * .7 * math.cos(a), R * .7 * math.sin(a), -.03)), .0095, 0x6E4A34, .0075, k=.006)
        b.P(lambda x, y, z, h=hub, R=R: ell(x, y, z, (h[0], h[1], h[2] + .018), (R * .92, R * .86, .030)) - .006 * noise(x, y, z, 30), snow(), (hub[0] - R, hub[0] + R, hub[1] - R, hub[1] + R, hub[2] - .03, hub[2] + .06), .012)
    for q, r in forks: w.P(lambda x, y, z, q=q, r=r: ell(x, y, z, (q[0], q[1], q[2] + r * .95), (r * 1.5 + .025, r * 1.4 + .025, r * .55 + .018)) - .007 * noise(x, y, z, 24), snow(), (q[0] - r * 2 - .04, q[0] + r * 2 + .04, q[1] - r * 2 - .04, q[1] + r * 2 + .04, q[2] - .03, q[2] + r * 2 + .05), .02)
    drift(w, .05, -.03, .40, 1.15, 1.0, .30)
@prop('rowan', 'Drive_rowan1', .0072)
def rowan1(p): rowan(p, 5, 3.7)
@prop('rowan', 'Drive_rowan2', .0072)
def rowan2(p): rowan(p, 12, 3.25)


# ================================================================ the porch and what stands about
@prop('porch', 'Prop_rocker', .0036)
def rocker(p):   # turned posts, a slatted back, a red wool cushion tied to it
    c = p.part('Rocker', 5200); w, l = lambda a: grain(OAKY, OAKY_D, a, 80, .6), lambda a: grain(LITE, LITE_D, a, 80, .5); wool = lambda x, y, z: mix(lumpy(0xB04A3A, 0x7E2C22, .5, 90)(x, y, z), 0xEAD7AE, .9 * (np.abs(np.abs(x) - .165) < .011))
    for s in (-1, 1):
        c.line([(s * .27, t * .46, .038 + .08 * t * t) for t in (-1, -.6, -.2, .2, .6, 1)], .020, w(1), n=6)
        for y in (-.26, .26): c.rod((s * .26, y, .055), (s * .26, y * .96, .43), .021, w(2), .025); c.torus((s * .26, y * .975, .30), .024, .0065, w(2)); c.torus((s * .26, y, .16), .0225, .0065, w(2))
        c.rod((s * .26, -.26, .215), (s * .26, .26, .215), .012, l(1))
        c.rod((s * .26, .205, .45), (s * .26, .315, 1.075), .024, w(2), .021); c.ball((s * .26, .322, 1.105), (.021, .021, .020), w(2))
        c.rod((s * .29, -.20, .45), (s * .29, -.20, .675), .019, w(2)); c.torus((s * .29, -.20, .56), .021, .007, w(2)); c.P(lambda x, y, z, s=s: rbox(x, y, z, (s * .29, 0, .690), (.026 + .012 * bump(y, -.17, .07), .235, .019), .015), l(1), (s * .29 - .04, s * .29 + .04, -.24, .24, .668, .712))
    for y in (-.25, .25): c.rod((-.26, y, .25), (.26, y, .25), .012, l(0))
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .440), (.292, .262, .025), .016), .465 - .006 - z - 9 * (np.hypot(x / .9, y) > .2), .004) * 0 + rbox(x, y, z, (0, 0, .440), (.292, .262, .025), .016) - .0012 * noise(x, y, z, 30), l(0), (-.30, .30, -.27, .27, .41, .47))
    for k in range(4):
        z = .56 + k * .12; y = .24 + (z - .45) * .172
        with c.at((0, y - .012, z), ax=-10): c.P(lambda x, Y, Z: rbox(x, Y - .020 * (x / .25) ** 2 * -1, Z, (0, 0, 0), (.248, .0125, .038 + .004 * np.cos(x * 9)), .010), l(0), (-.255, .255, -.04, .03, -.046, .046))
    with c.at((0, .327, 1.075), ax=-10): c.P(lambda x, y, z: rbox(x, y, z - .012 * np.cos(x * 5.2) + .006, (0, 0, 0), (.292, .021, .042), .014), w(0), (-.30, .30, -.03, .03, -.05, .054)); c.ball((0, -.020, .004), (.030, .006, .020), l(0), .003)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.012, .496), (.248, .220, .034), .030) - .006 * (1 - ss(np.hypot(x, y + .012), .0, .22)) + .013 * np.exp(-(np.hypot((np.abs(x) - .105), np.abs(y + .012) - .095) / .012) ** 2) - .0018 * noise(x, y, z, 34), wool, (-.26, .26, -.24, .22, .455, .545), .003)
    [c.ball((i * .105, -.012 + j * .095, .524), (.011, .011, .006), 0xEAD7AE, .001) for i in (-1, 1) for j in (-1, 1)]
    for s in (-1, 1): [c.line([(s * .215, .190, .500), (s * .245, .215, .515 + .012 * j), (s * .283, .235, .510 + .016 * j), (s * .262, .262, .505)], .0055, 0xEAD7AE) for j in (0, 1)]; c.line([(s * .285, .225, .505), (s * .305, .215, .47), (s * .300, .220, .43)], .0055, 0xEAD7AE)
@prop('porch', 'Prop_bootmat', .0030)
def bootmat(p):   # coir, a braided border, a pine tree worked into it
    c = p.part('BootMat', 1500); D, L = 0x5E4528, 0x9A774A
    def tree(x, y): t = (y + .115) / .24; return np.where((t > 0) & (t < 1), np.abs(x) - .105 * (1 - t) * (.55 + .45 * ((t * 3) % 1 * -1 + 1)), 1.0)
    def pic(x, y): return np.minimum(tree(x, y), np.maximum(np.abs(x) - .012, np.abs(y + .135) - .024))
    edge = lambda x, y: np.maximum(np.abs(x) - .45, np.abs(y) - .26); tuft_ = lambda x, y: np.sin(x * 420 + 2 * np.sin(y * 130)) * np.sin(y * 420 + 2 * np.sin(x * 110))
    def col(x, y, z): q = mix(lumpy(L, 0x73552F, .6, 60)(x, y, z), D, .35 * (tuft_(x, y) > .25)); q = mix(q, D, .9 * ss(edge(x, y), -.052, -.046)); q = mix(q, 0xB08C5A, .6 * (edge(x, y) > -.046) * (np.sin((x + y) * 190) > .3)); q = mix(q, 0x35543A, .9 * (1 - ss(pic(x, y), -.003, .003))); s = np.min([np.maximum(np.abs(x - g * .28) + np.abs(y) - .06, .022 - np.abs(x - g * .28) - np.abs(y)) for g in (-1, 1)], 0); return mix(q, D, .85 * (1 - ss(s, -.003, .003)))
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .0165), (.45, .26, .0165), .010) - .0040 * ss(edge(x, y), -.052, -.044) - .0016 * tuft_(x, y) * (z > .02), col, (-.455, .455, -.265, .265, 0, .040))
@prop('porch', 'Prop_chimes', .0022)
def chimes(p):   # hung from the porch roof at its origin; every tube on a pivot of its own (outside_props.gd)
    c = p.part('ChimeTop', 2400); brass = lumpy(0xCBA24C, 0x8F6A28, .5, 60); cord = 0x3A3230
    c.cyl((0, 0, -.012), .022, .012, iron, .003); c.torus((0, 0, -.026), .014, .0042, iron, axis=1); c.line([(0, 0, -.036), (.005, 0, -.052), (0, 0, -.075), (0, 0, -.100)], .0042, iron); c.ball((0, 0, -.100), .0075, iron)
    for k in range(3): a = k / 3 * tau + .5; c.rod((0, 0, -.100), (math.cos(a) * .082, math.sin(a) * .082, -.118), .0024, cord)
    c.lathe([(0, -.146), (.112, -.146), (.121, -.136), (.112, -.122), (.090, -.114), (0, -.112)], lambda x, y, z: mix2(grain(OAKY, OAKY_D, 0, 110, .6)(x, y, z), rings(x, y, 0x9A6238, 0x5E3820, .018, R=.12), z > -.121), r=.003); c.torus((0, 0, -.146), .101, .0062, brass)
    c.rod((0, 0, -.140), (0, 0, -.405), .0026, cord); c.cyl((0, 0, -.340), .031, .020, grain(OAKY, OAKY_D, 0, 110, .6), .006)
    c.P(lambda x, y, z: smax(np.where(z > -.445, np.hypot(x, z + .445) - .043, np.maximum(np.abs(x) - .043 + .10 * np.maximum(-z - .49, 0), -.530 - z)), np.abs(y) - .0055, .004), grain(LITE, LITE_D, 2, 110, .5), (-.046, .046, -.008, .008, -.532, -.400)); c.slab([(0, -.022), (.017, 0), (0, .022), (-.017, 0)], .017, brass, (0, 0, -.462), .002)
    for k in range(5):
        a = k / 5 * tau; x, y = math.cos(a) * .07, math.sin(a) * .07; L = .26 + .09 * ((k * 3) % 5) / 4; t = p.part('ChimeTube%d' % k, 190, pivot=('Chime%d' % k, (x, y, -.145)))
        t.rod((x, y, -.143), (x, y, -.178), .0024, cord); t.cyl((x, y, -.17 - L), .0125, L, brass, .003); t.torus((x, y, -.182), .0122, .0030, brass); t.torus((x, y, -.166 - L), .0122, .0030, brass)
@prop('porch', 'Prop_doghouse', .0050)
def doghouse(p):   # a red clapboard kennel with an arched door, shingles under snow, Rex's bowl and bone
    c = p.part('DogBody', 5600); W, D, K0, KT = .39, .49, .10, .68; KP = math.radians(38); KR = KT + W * math.tan(KP); AR, AZ = .17, .44; red_, tr = (0xB0473A, 0x7E2A20), grain(0xF1DDAE, 0xCDB27C, 2, 50, .4); drk = grain(0x4F3020, 0x2E1B11, 1, 60, .5)
    top = lambda x: np.minimum(KT + 9 * 0, KR) * 0 + KR - np.abs(x) * math.tan(KP)
    door = lambda x, z: np.where(z > AZ, np.hypot(x, z - AZ) - AR, np.abs(x) - AR)
    def walls(x, y, z):
        t = ((z - K0) / .082) % 1; lap = .010 * (1 - t) - .007 * ss(t, .90, 1); o = np.maximum(np.abs(x) - W - lap, np.abs(y) - D - lap); inn = np.maximum(np.maximum(np.abs(x) - W + .035, np.abs(y) - D + .035), .115 - z)
        e = smax(np.maximum(o, np.maximum(K0 - z, (z - top(x) + .012) * .79)), -np.maximum(inn, (z - top(x) + .05) * .79), .004); return smax(e, -np.maximum(door(x, z), y + .2), .006)
    def wc(x, y, z): q = woody(mix(paint(len(x), red_[0]), red_[1], .45 * hash2(np.floor((z - K0) / .082), np.sign(y) + 2 * (np.abs(x) > W))), np.where(np.abs(x) > W - .004, y, x), z, np.floor((z - K0) / .082) * .3, .45); return mix(q, 0x2A1910, ((np.abs(x) < W - .012) & (np.abs(y) < D - .012)).astype(float) * .92)
    c.P(walls, wc, (-W - .02, W + .02, -D - .02, D + .02, K0 - .01, KR), .002); c.box((0, 0, .062), (2 * W + .03, 2 * D + .03, .045), drk, .010); [c.box((g * (W - .10), 0, 0), (.085, 2 * D + .12, .078), drk, .012) for g in (-1, 1)]
    for g in (-1, 1): [c.box((g * (W + .004), h * (D + .004), K0), (.056, .056, KT - K0 + .01), tr, .010) for h in (-1, 1)]
    y = -D - .012; c.P(lambda x, Y, z, y=y: smax(np.abs(door(x, z) - .025) - .020, np.maximum(np.abs(Y - y) - .016, K0 - z), .008), tr, (-AR - .06, AR + .06, y - .02, y + .02, K0, AZ + AR + .06)); c.box((0, y - .006, K0 - .004), (2 * AR + .13, .085, .028), tr, .008)
    b = p.part('DogBoard', 260, vox=.0026)
    with b.at((0, y - .010, .735), ay=-2): b.box((0, 0, -.046), (.31, .026, .092), tr, .012); b.text('REX', (0, -.013, 0), .060, 0x4A2C1A, .006)
    st = lambda x, y, z: mix(mix(paint(len(x), 0xD9B460), 0x9C7630, .6 * ss(np.sin(x * 160 + 5 * np.sin(y * 30)), .1, .9)), 0xF0D893, .4 * ss(np.sin(y * 170 + 4 * np.sin(x * 40)), .3, 1)); c.P(lambda x, y, z: smax(z - .150 - .020 * noise(x, y, z * 0, 13), np.maximum(np.abs(x) - W + .04, np.abs(y) - D + .02), .02), st, (-W + .03, W - .03, -D, D - .03, .10, .19), .006)
    for i in range(12): r = np.random.default_rng(i); x, q = r.uniform(-.13, .13), r.uniform(0, tau); c.rod((x, -D + .03, .145), (x + .05 * math.cos(q), -D - .045 + .02 * math.sin(q), .135), .0050, 0xDDBB6C, .003)
    plaid = lambda x, y, z: mix(mix(paint(len(x), 0x3F6C8E), 0x27465F, .55 * (np.sin(x * 70) > .3) + .35 * (np.sin(y * 70) > .3)), 0xE8D9B4, .8 * ((np.abs((x * 11.1) % 1 - .5) < .03) | (np.abs((y * 11.1) % 1 - .5) < .03))); c.P(lambda x, y, z: rbox(x, y, z, (.05, -.09, .185), (.20, .22, .034), .03) - .008 * noise(x, y, z, 17), plaid, (-.17, .27, -.33, .15, .13, .245), .006)
    r = p.part('DogRoof', 3400); RL = W / math.cos(KP) + .10; RD = D + .10
    for g in (-1, 1):   # down each slope: x is metres down from the ridge
        with r.at((0, 0, KR + .020), ay=math.degrees(KP) if g > 0 else 180 - math.degrees(KP), ax=0):
            s = 1 if g > 0 else -1; row, wide = .095, .118
            def d(x, y, z, s=s): n = np.floor(x / row); q = np.abs((y / wide + .5 * (n % 2)) % 1 - .5) * wide; return soft([np.abs(x - RL / 2) - RL / 2, np.abs(y) - RD, np.abs(s * z) - .012 - .018 * (x / row % 1) + .009 * (1 - ss(wide / 2 - q, .002, .010))], .008)
            r.P(d, lambda x, y, z: mix(pick((0x54423C, 0x463632, 0x62504A, 0x4C3C3A), hash2(np.floor(x / row), np.floor(y / wide + .5 * (np.floor(x / row) % 2)) + g)), 0x2E2420, .25 * ss(noise(x, y, z, 26), 0, 1)), (-.02, RL + .02, -RD - .02, RD + .02, -.06, .06), .002)
            [r.box((RL / 2, h * (RD + .004), -.030 - .012), (RL, .032, .062), grain(0xF1DDAE, 0xCDB27C, 0, 50, .4), .009) for h in (-1, 1)]
    def blanket(x, y, z): ax = np.sqrt(x * x + .0036); h = (z - KR - .035 + (ax - .06) * math.tan(KP)) * math.cos(KP); return smax(np.abs(h - .012) - .040 - .008 * noise(x, y, z * 0, 8), np.maximum(np.abs(y) - RD + .012, ax - .255 - .035 * np.sin(y * 7 + np.sign(x)) - .02 * np.sin(y * 16)), .03)
    r.P(blanket, snow(), (-.36, .36, -RD - .01, RD + .01, KR - .26, KR + .13), .010)
    o = p.part('DogYard', 1500, vox=.0036); bx, by = .34, -.69; steel = lumpy(0xAEB7C0, 0x7E8790, .5, 60)
    o.lathe([(0, 0), (.080, 0), (.098, .050), (.090, .055), (.074, .020), (0, .018)], steel, (bx, by, 0), .004); o.torus((bx, by, .054), .094, .0055, steel); pat(o, (bx, by, .028), (.070, .070, .018))
    o.rod((-.37, -.71, .020), (-.23, -.69, .020), .0135, lumpy(0xEFE6D2, 0xC9BB9C, .5, 60)); [o.ball((x + a, y + b, .021), .0195, lumpy(0xEFE6D2, 0xC9BB9C, .5, 60)) for x, y in ((-.375, -.71), (-.225, -.69)) for a, b in ((.004, .015), (-.004, -.015))]
    for x, y, s, e in ((-.2, .58, .40, .22), (.25, .56, .36, .20), (.46, .2, .22, .34), (-.46, -.12, .22, .34)): drift(o, x, y, 1, s, e, .085)
@prop('porch', 'Prop_signpost', .0048)
def signpost(p):   # two arrow boards, read from both sides
    c = p.part('SignPost', 3600)
    c.P(lambda x, y, z: smax(smax(np.maximum(np.abs(x), np.abs(y)) - .060 - .003 * np.sin(z * 8), (np.abs(x) + np.abs(y)) * .7071 - .073, .004), z - 2.10, .006) - .0015 * noise(x, y, z, 14), grain(OAKY, OAKY_D, 2, 60, .7), (-.07, .07, -.07, .07, 0, 2.10)); c.box((0, 0, 2.100), (.172, .172, .050), grain(OAKY_D, 0x331E12, 0, 60, .6), .014)
    pat(c, (0, 0, 2.165), (.094, .094, .056)); drift(c, 0, 0, .19, 1.05, 1.0, .5)
    for z, g, w in ((1.78, 1, 'POND'), (1.46, -1, 'WOODS')):
        O = [(g * .02, -.098), (g * .735, -.104), (g * .770, -.075), (g * .868, .002), (g * .770, .080), (g * .735, .106), (g * .02, .102)]
        c.slab(O if g > 0 else O[::-1], .046, grain(LITE, LITE_D, 0, 70, .6), (0, 0, z), .008); P2 = np.array(O)
        c.P(lambda x, y, Z, z=z, P2=P2: smax(np.abs(poly2(x, Z - z, P2) + .020) - .0035, np.abs(y) - .0275, .002), 0x6A4326, (min(P2[:, 0]) - .01, max(P2[:, 0]) + .01, -.029, .029, z - .12, z + .12), .001)
        for s in (0, 180):
            with c.at((g * .415, 0, z), az=s): c.text(w, (0, -.024, 0), .104, lumpy(0xF1DDAE, 0xD2B77F, .4, 40), .0075, 'slab')
            [c.ball((g * .035, (1 if s else -1) * .030, z + q), (.009, .006, .009), iron, .001) for q in (-.05, .05)]
        c.P(lambda x, y, Z, z=z, g=g: smax(np.hypot(y / 1.0, (Z - z - .104) / .75) - .027 - .008 * np.sin(x * 13 + z * 5), np.abs(x - g * .40) - .31, .02), snow(), (min(g * .07, g * .73), max(g * .07, g * .73), -.040, .040, z + .075, z + .140), .006)
@prop('porch', 'Prop_branch', .0034)
def branch(p):   # a pine bough down in the snow
    c = p.part('Branch', 2600); bark = lambda x, y, z: mix(lumpy(0x5E4430, 0x36251A, .7, 60)(x, y, z), 0x7F8A55, .35 * ss(noise(x, y, z, 23), .5, .9)); rng = np.random.default_rng(6)
    c.line([(-.55, 0, .022), (-.30, .024, .044), (-.05, .024, .050), (.25, -.018, .044), (.45, 0, .032), (.62, .022, .028)], .030, bark, .012, .006); c.ball((-.552, 0, .022), (.006, .024, .024), 0xC79A66, .002); c.rod((-.32, .02, .05), (-.36, -.05, .075), .011, bark, .007, .006); c.rod((.02, .01, .05), (.05, .07, .08), .010, bark, .006, .006)
    for a, b in (((-.20, .024, .045), (-.05, .28, .062)), ((.20, -.012, .045), (.42, -.24, .062)), ((.40, -.004, .036), (.52, .13, .05))):
        m = tuple((a[i] + b[i]) / 2 + (0, 0, .012)[i] for i in range(3)); c.line([a, m, b], .013, bark, .006, .005)
    for (x, y, z), a in (((-.05, .28, .062), 1.04), ((.42, -.24, .062), -.80), ((.62, .022, .030), .05), ((.52, .13, .05), .85), ((-.12, .16, .062), 1.2), ((.32, -.13, .062), -.6)):   # fans of needles
        for i in range(17): e = a + rng.uniform(-1.05, 1.05); L = rng.uniform(.075, .125); c.rod((x + rng.uniform(-.02, .02), y + rng.uniform(-.02, .02), z), (x + L * math.cos(e), y + L * math.sin(e), max(.008, z + rng.uniform(-.045, .035))), .0062, (PINE, PINE_D, 0x4C7A52)[i % 3], .0030, .003)
    c.P(lambda x, y, z: smax(np.hypot((y - .022 * np.cos(x * 5)) / 1.35, (z - .070) / .60) - .034 - .008 * np.sin(x * 14), np.abs(x + .08) - .25, .03), snow(), (-.36, .20, -.07, .10, .03, .105), .010); pat(c, (.36, -.006, .062), (.105, .040, .022)); c.ball((.10, .10, .024), (.024, .024, .030), lumpy(0x8A5C38, 0x4E3018, .7, 170), .002, .002, 150)
@prop('porch', 'Decor_woodsled', .0036)
def woodsled(p):   # curled iron-shod runners, a slatted deck, stakes for a load of logs (inn_dress.gd lays them), a rope to pull it by
    c = p.part('WoodSled', 5200); w, l = lambda a: grain(0x8A5A36, 0x5A3820, a, 80, .6), lambda a: grain(LITE, LITE_D, a, 80, .5); band = lumpy(0x4A4640, 0x2B2724, .5, 60)
    for s in (-1, 1):
        x = s * .24; q = [(x, .50, .030), (x, .10, .026), (x, -.25, .028), (x, -.38, .038), (x, -.462, .085), (x, -.488, .160), (x, -.455, .232), (x, -.385, .262), (x, -.330, .235)]
        c.line(q, .0165, band, n=6); c.line([(a, b + (.024 if i > 3 else 0), e + (.036 if i < 4 else (.020 if i == 4 else 0))) for i, (a, b, e) in enumerate(q[:7])], .0235, w(1), n=6)
        for y in (.38, .05, -.28): c.box((x, y, .080), (.046, .052, .088), w(2), .010); c.ball((x + s * .024, y, .125), (.004, .008, .008), band, .001)
        for y in (.32, -.30): c.rod((s * .28, y, .185), (s * .284, y, .470), .0215, w(2), .018); c.torus((s * .281, y, .262), .0215, .0065, band); c.ball((s * .284, y, .480), (.024, .024, .018), l(0))
        c.torus((s * .20, -.452, .190), .019, .0052, band, axis=1)
    c.box((0, -.436, .172), (.52, .030, .034), w(0), .010)
    for k in range(9): c.box((.003 * math.sin(k * 2.3), .42 - k * .1, .163 + .0012 * math.sin(k * 3)), (.566 + .008 * math.sin(k * 1.7), .086, .023), l(0) if k % 2 else w(0), .007); [c.ball((s * .24, .42 - k * .1, .187), (.006, .006, .003), band, .001) for s in (-1, 1)]
    for y in (.32, -.30): c.box((0, y, .184), (.60, .062, .051), w(0), .012)
    rope = lambda x, y, z: mix(paint(len(x), 0xCDB682), 0x8E7440, .65 * ss(np.sin((x - y + z) * 420), 0, .9)); c.line([(-.20, -.455, .182), (-.150, -.58, .10), (-.03, -.735, .022), (.13, -.80, .016), (.255, -.725, .016), (.245, -.585, .075), (.20, -.455, .182)], .0095, rope, n=9); [c.ball((s * .20, -.458, .178), .015, rope) for s in (-1, 1)]
    pat(c, (-.10, .30, .240), (.105, .024, .010), .004); pat(c, (.12, .42, .190), (.12, .035, .012), .004); pat(c, (.06, -.38, .190), (.15, .034, .012), .004)


# ================================================================ the garden: what makes the yard a place to be (Kevin, 2026-12-29)
OLDW, OLDW_D = 0x80583A, 0x523622
def post_(c, x, y, h, w=.062):   # a hewn square post, its edges taken off
    c.P(lambda X, Y, Z: smax(smax(np.maximum(np.abs(X - x), np.abs(Y - y)) - w - .003 * np.sin(Z * 7 + x * 9), (np.abs(X - x) + np.abs(Y - y)) * .7071 - w * 1.20, .005), np.abs(Z - h / 2 + .04) - h / 2 - .04, .008), grain(OLDW, OLDW_D, 2, 60, .7), (x - w - .01, x + w + .01, y - w - .01, y + w + .01, -.09, h + .01))
@prop('garden', 'Prop_gatearch', .0066)
def gatearch(p):   # a little roof over the gate, its gable to the road like the porch's; origin on the ground midway between the posts
    c = p.part('Frame', 7000); PX, EZ, RZ, DY = .86, 2.20, 2.86, .44; th = math.degrees(math.atan2(RZ - EZ, PX + .30)); L = math.hypot(RZ - EZ, PX + .30)
    for g in (-1, 1):
        post_(c, g * PX, 0, 2.20, .082)
        c.line([(g * PX, 0, 1.70), (g * (PX - .10), 0, 1.90), (g * (PX - .32), 0, 2.13)], .034, grain(OLDW, OLDW_D, 2), .030)   # curved braces to the tie beam
        c.box((g * PX, 0, 2.17), (.110, .86, .100), grain(OLDW, OLDW_D, 1), .016)   # the plates the rafters sit on
        for y in (-.40, .40):
            with c.at((g * PX / 2, y, 2.505), ay=g * th): c.box((0, 0, -.045), (PX * 1.24, .066, .080), grain(OLDW, OLDW_D, 0), .014)
        drift(c, g * PX, 0, .21, 1.0, 1.1, .52)
    c.box((0, 0, 2.14), (2 * PX + .22, .096, .105), grain(OLDW, OLDW_D, 0), .016)
    c.box((0, -.40, 2.66), (.060, .060, .14), grain(OLDW, OLDW_D, 2), .012); c.line([(0, -.40, 2.68), (0, -.40, 2.62), (.010, -.40, 2.598), (0, -.40, 2.580), (-.010, -.40, 2.590)], .0065, iron)
    r = p.part('Roof', 6000)
    for g in (-1, 1):
        with r.at((g * (PX + .30) / 2, 0, (EZ + RZ) / 2 + .075), ay=g * th):
            with r.at((0, 0, 0), az=g * 90): slope(r, DY + .10, L + .05, .10, row=.17, wide=.21, th=.016, snow=.056)
    r.P(lambda x, y, z: smax(np.hypot(x / 1.5, z - RZ - .125) - .062 - .010 * noise(x, y, z * 0, 6), np.abs(y) - DY - .07, .05), snow(), (-.13, .13, -DY - .10, DY + .10, RZ + .02, RZ + .21), .03)
    p.node('ArchLantern', (0, -.40, 2.585))
@prop('garden', 'Prop_planter', .0044)
def planter(p):   # half a barrel by the steps: a clipped juniper, red dogwood twigs, winterberries, snow on its shoulders
    c = p.part('Planter', 5200); R, H = .215, .345; G, GD = 0x3E6B48, 0x223F2C
    rad = lambda z: R * (.90 + .16 * np.sin(pi * np.clip(.18 + z / H * .55, 0, 1)))
    def d(x, y, z): a = np.arctan2(y, x); r = np.hypot(x, y); return smax(smax(r - rad(z) + .006 * (np.abs(np.sin(a * 9)) < .10), np.abs(z - H / 2) - H / 2, .008), -smax(r - rad(z) + .028, .27 - z, .004), .004)
    c.P(d, of(lambda x, y, z: mix(grain(0x8E6038, 0x5A3A20, 2, 60, .7)(x, y, z), 0x3A2416, .75 * (np.abs(np.sin(np.arctan2(y, x) * 9)) < .10)), 'wood', 2), (-.27, .27, -.27, .27, 0, H))
    for z in (.075, .262): c.P(lambda x, y, Z, z=z: smax(np.abs(np.hypot(x, y) - rad(Z) - .002) - .005, np.abs(Z - z) - .017, .003), iron, (-.27, .27, -.27, .27, z - .02, z + .02))
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .285), (.200, .200, .050)) - .008 * noise(x, y, z * 0, 17), snow(), (-.21, .21, -.21, .21, .23, .35), .01)
    f = lambda x, y, z: np.abs(np.sin(x * 62 + 3 * np.sin(z * 27)) * np.sin(y * 62 + 3 * np.sin(x * 25)) * np.sin(z * 56 + 2 * np.sin(y * 31))) ** .6
    c.P(lambda x, y, z: (ell(x, y, z, (0, 0, .490), (.205, .200, .195)) - .020 * f(x, y, z) - .012 * noise(x, y, z, 13)) * .75, lambda x, y, z: mix(mix(paint(len(x), G), GD, .85 * (1 - ss(f(x, y, z), .10, .42))), 0x5F8F5A, .7 * ss(f(x, y, z), .55, .9)), (-.25, .25, -.25, .25, .27, .72), .008)
    c.P(lambda x, y, z: ell(x, y, z, (.010, .012, .660), (.150, .142, .050)) - .010 * noise(x, y, z * 0, 19), snow(), (-.17, .18, -.16, .17, .60, .73), .016)
    rng = np.random.default_rng(8)
    for k in range(9):
        a = k / 9 * tau + rng.uniform(-.2, .2); h = .30 + rng.uniform(.27, .42); b = (.150 * math.cos(a), .150 * math.sin(a), .29); m = (.215 * math.cos(a), .215 * math.sin(a), .46); e = (.262 * math.cos(a + .15), .262 * math.sin(a + .15), h); c.line([b, m, e], .0062, 0xA23A2C, .0036)
        if k % 2 == 0: [c.ball((m[0] + (e[0] - m[0]) * t + .013 * math.cos(q * 2.1 + k), m[1] + (e[1] - m[1]) * t + .013 * math.sin(q * 2.1 + k), m[2] + (e[2] - m[2]) * t), .0125, 0xC2362C, .001) for q, t in enumerate((.25, .5, .72, .95))]
    drift(c, 0, 0, .29, 1.0, 1.0, .16)
@prop('garden', 'Prop_bench', .0050)
def bench(p):   # split-log seat on two stout rounds, a slatted back, a red plaid blanket over one end; you look at the fire and the pond from it
    c = p.part('Bench', 6500); W = .74
    for g in (-1, 1):
        c.P(lambda x, y, z, g=g: smax(np.hypot(y - .01, (z - .16)) - .165 - .008 * noise(x, y, z, 14), np.abs(x - g * .50) - .105, .014), lambda x, y, z, g=g: mix2(grain(OLDW, OLDW_D, 0, 60, .7)(x, y, z), rings(y - .01, z - .16, 0xCF9F66, 0x99693A, .020, R=.165), np.abs(x - g * .50) > .098), (g * .50 - .12, g * .50 + .12, -.18, .20, -.02, .35))
        c.P(lambda x, y, z, g=g: smax(rbox(x, y - .20 * (z - .40), z, (g * .56, .215, .62), (.042, .032, .34), .014), .28 - z, .01), grain(OLDW, OLDW_D, 2, 60, .7), (g * .56 - .05, g * .56 + .05, .12, .42, .26, .98))
    c.P(lambda x, y, z: smax(smax(np.hypot(y * .80, (z - .440) * 1.0) - .200 - .006 * noise(x * .5, y, z, 12), z - .445, .014), np.abs(x) - W, .014), lambda x, y, z: mix2(grain(0xA97443, 0x7A4E2A, 0, 60, .6)(x, y, z), grain(OLDW, OLDW_D, 0, 60, .7)(x, y, z), z < .425), (-W - .01, W + .01, -.27, .27, .22, .455))
    for z, w in ((.60, .052), (.79, .060)): c.P(lambda x, y, Z, z=z, w=w: rbox(x, y - .20 * (Z - .40), Z, (0, .172, z), (.72, .020, w), .016) - .004 * noise(x, y, Z, 9), grain(0x9A683C, 0x6A4324, 0, 60, .6), (-.74, .74, .12, .34, z - .08, z + .08))
    c.P(lambda x, y, z: smax(np.hypot((y - .262) / 1.1, (z - .862) / .75) - .034 - .006 * np.sin(x * 13 + 1), np.abs(x + .16) - .52 + .02 * np.sin(y * 60), .02), snow(), (-.72, .40, .20, .33, .83, .91), .008)
    def plaid(x, y, z):   # wool: a red ground, dark green bands both ways, a cream thread
        v = np.where(z > .47, z, .47 - (y + .3) * .9); q = paint(len(x), 0xA8382C)
        for t, s in ((x, 1), (v, 1.0)): u = (t / .125) % 1; q = mix(q, 0x2E4A36, .55 * ss(.20 - np.abs(u - .5), 0, .03)); q = mix(q, 0xF0E2C4, .8 * (np.abs(u - .08) < .035))
        return q
    BX, BW = .42, .20
    top = lambda y: .452 + .006 * np.cos(y * 24)
    def blanket(x, y, z):   # down the back, along the seat and over the front edge
        e = np.abs(x - BX - .010 * np.sin(z * 14 + y * 11)) - BW; f = .010 * np.sin(x * 34 + z * 5)
        back = np.maximum(np.abs(y - .20 * (z - .40) - .138 - f * .5) - .013, np.abs(z - .67) - .21); seat_ = np.maximum(np.abs(z - top(y) - f * .3) - .014, np.abs(y + .035) - .215)
        fr = np.maximum(np.abs(y + .258 - f) - .013, np.abs(z - .345) - .115); over = np.maximum(np.abs(y - .20 * (z - .40) - .172) - .050, np.abs(z - .868) - .014)
        return smax(smin(smin(back, seat_, .05), smin(fr, over, .001), .04), e, .010)
    c.P(blanket, plaid, (BX - BW - .02, BX + BW + .02, -.30, .34, .22, .90), .002)
    for i in range(12): x = BX - BW + .018 + i * (2 * BW - .036) / 11; c.rod((x, -.258 + .008 * math.sin(x * 34), .236), (x + .003, -.262, .196), .0062, 0xF0E2C4, .0045)
    for g in (-1, 1): drift(c, g * .50, -.02, .24, .9, 1.15, .30)
@prop('garden', 'Prop_lightpole', .0052)
def lightpole(p):   # the string lights by the fire hang from three of these
    c = p.part('Pole', 1500); post_(c, 0, 0, 2.30, .055); c.torus((0, -.068, 2.18), .020, .0060, iron, axis=0)
    pat(c, (.002, 0, 2.310), (.070, .068, .044)); drift(c, 0, 0, .20, 1.0, 1.0, .50)


# ================================================================ the nook: places to sit out, warm and soft (Kevin, 2026-12-29: "even cozier")
CREAM, CREAM_D, MUST = 0xEFE3C8, 0xCDBB95, 0xD9A03F
def tartan(ground, band, thread, at=lambda x, y, z: (x, z), s=.125):   # woven wool: dark bands both ways, one light thread
    def c(x, y, z):
        q = paint(len(x), ground)
        for t in at(x, y, z): u = (t / s) % 1; q = mix(q, band, .55 * ss(.20 - np.abs(u - .5), 0, .03)); q = mix(q, thread, .8 * (np.abs(u - .08) < .035))
        return q
    return c
def knit(h, dark, f=150): return lambda x, y, z: mix(paint(len(x), h), dark, .55 * ss(np.sin(x * f + 1.6 * np.abs(np.sin((y + z) * f * .5))), .1, 1))
def pillow(c, at, w, h, t, col, ax=0, ay=0, az=0):   # stuffed: thick in the middle, pinched at its corners; stands in its own x-z plane
    with c.at(at, ax=ax, ay=ay, az=az):
        def d(x, y, z): u, v = np.clip(np.abs(x) / w, 0, 1), np.clip(np.abs(z) / h, 0, 1); e = t * np.sqrt(np.maximum((1 - u ** 3) * (1 - v ** 3), .02)); return smax(np.abs(y) - e, np.maximum(np.abs(x) - w * (1 - .07 * (1 - v ** 2)), np.abs(z) - h * (1 - .07 * (1 - u ** 2))), .022) * .85
        c.P(d, col, (-w, w, -t - .01, t + .01, -h, h), .003)
@prop('nook', 'Prop_swing', .0064)
def swing(p):   # a swing seat under a little shingled roof; you look out over its front (-Y). SwingSeat hangs from the beam (outside_props.gd)
    c = p.part('Frame', 7600); X, Y, EZ, RZ = 1.04, .47, 2.08, 2.60; RY = Y + .30; th = math.degrees(math.atan2(RZ - EZ, RY)); L = math.hypot(RZ - EZ, RY); w = lambda a: grain(OLDW, OLDW_D, a, 60, .7)
    for g in (-1, 1):
        c.box((g * X, 0, 2.05), (.110, 2 * RY - .06, .100), w(1), .016); c.box((g * X, 0, .26), (.075, 2 * Y, .085), w(1), .014); c.box((g * X, 0, 2.12), (.085, .085, .40), w(2), .014)
        for h in (-1, 1):
            post_(c, g * X, h * Y, 2.08, .062); drift(c, g * X, h * Y, .19, 1.0, 1.0, .50)
            c.line([(g * X, h * Y, 1.62), (g * (X - .11), h * Y, 1.84), (g * (X - .36), h * Y, 2.07)], .032, w(2), .028)
            with c.at((g * X, h * RY / 2, (EZ + RZ) / 2 + .03), ax=-h * th): c.box((0, 0, -.045), (.070, L, .085), w(1), .014)
    for h in (-1, 1): c.box((0, h * Y, 2.055), (2 * X + .22, .090, .100), w(0), .016)
    c.box((0, 0, 2.015), (2 * X + .08, .105, .120), w(0), .018)
    r = p.part('SwingRoof', 6200)
    for h in (-1, 1):
        with r.at((0, h * RY / 2, (EZ + RZ) / 2 + .110), ax=th, az=0 if h < 0 else 180): slope(r, X + .27, L + .07, .10, row=.16, wide=.21, th=.016, snow=.056)
    r.P(lambda x, y, z: smax(np.hypot(y / 1.5, z - RZ - .150) - .062 - .010 * noise(x, y, z * 0, 6), np.abs(x) - X - .24, .05), snow(), (-X - .28, X + .28, -.13, .13, RZ + .04, RZ + .235), .03)
    s = p.part('SwingBench', 8200, vox=.0050, pivot=('SwingSeat', (0, 0, 2.03))); W = .78; pine = lambda a: grain(0xA97443, 0x7A4E2A, a, 60, .6); rope = lambda x, y, z: mix(paint(len(x), 0xD9C492), 0x94794A, .65 * ss(np.sin((x - y + z) * 300), 0, .9))
    for k in range(4): s.box((0, -.225 + k * .15, .440), (2 * W, .138, .038), pine(0), .012)
    for g in (-1, 0, 1): s.box((g * .62, 0, .385), (.070, .62, .060), w(1), .012)
    lean = lambda z: .285 + .20 * (z - .45)
    for g in (-1, 1):
        with s.at((g * (W - .035), lean(.70), .70), ax=-11.3): s.box((0, 0, -.30), (.062, .048, .64), w(2), .014)
        s.box((g * (W - .035), -.245, .47), (.052, .052, .235), w(2), .012); s.box((g * (W - .035), .010, .700), (.092, .58, .036), pine(1), .014)
        s.line([(g * W, -.20, .42), (g * W, -.12, .95), (g * (W + .005), 0, 1.40)], .0135, rope); s.line([(g * W, .30, .55), (g * W, .16, 1.0), (g * (W + .005), 0, 1.40)], .0135, rope); s.torus((g * (W + .005), 0, 1.425), .030, .0085, iron, axis=0); s.rod((g * (W + .005), 0, 1.45), (g * (W + .005), 0, 2.00), .0150, rope); s.torus((g * (W + .005), 0, 2.005), .032, .0090, iron, axis=0)
    for z in (.60, .74, .88): s.P(lambda x, y, Z, z=z: rbox(x, y - .20 * (Z - z), Z, (0, lean(z) - .012, z), (W - .02, .015, .054 + (.030 * np.cos(x * 1.9) - .018 if z > .8 else 0)), .012), pine(0), (-W, W, lean(z) - .06, lean(z) + .04, z - .08, z + .09))
    s.P(lambda x, y, z: rbox(x, y, z, (0, -.010, .522), (.695, .245, .046), .040) - .010 * (1 - ss(np.abs(np.abs(x) - .35), 0, .25)) + .010 * bump(x, 0, .012), knit(CREAM, CREAM_D, 120), (-.71, .71, -.27, .25, .47, .59), .003)
    red = tartan(0xA8382C, 0x2E4A36, 0xF0E2C4)
    pillow(s, (-.50, .165, .735), .195, .185, .085, red, ax=-16, ay=7, az=10); pillow(s, (-.20, .150, .715), .165, .155, .075, knit(MUST, 0xA8752A, 130), ax=-20, ay=-9, az=-6)
    BX, BW = .45, .205; grn = tartan(0x37614A, 0x1F3B2D, 0xF0E2C4, lambda x, y, z: (x, np.where(z > .60, z, .6 - (y + .3) * .9)))
    def throw(x, y, z):   # over the back, across the cushion and down the front
        f = .010 * np.sin(x * 34 + z * 5); b = lean(z) - .052; back = np.maximum(np.abs(y - b - f * .5) - .013, np.abs(z - .765) - .20); over = np.maximum(np.abs(y - lean(z) + .012) - .056, np.abs(z - .964) - .014); beh = np.maximum(np.abs(y - lean(z) - .026 - f * .4) - .011, np.abs(z - .84) - .125)
        seat_ = np.maximum(np.abs(z - .588 - f * .4) - .015, np.abs(y + .035) - .245); fr = np.maximum(np.abs(y + .275 - f) - .013, np.abs(z - .455) - .145)
        return smax(smin(smin(smin(back, seat_, .05), fr, .03), smin(over, beh, .01), .004), np.abs(x - BX - .010 * np.sin(z * 14 + y * 11)) - BW, .010)
    s.P(throw, grn, (BX - BW - .02, BX + BW + .02, -.31, .45, .30, .985), .002)
    for i in range(13): x = BX - BW + .018 + i * (2 * BW - .036) / 12; s.rod((x, -.275 + .008 * math.sin(x * 34), .315), (x + .003, -.279, .272), .0062, 0xF0E2C4, .0045)
    p.node('SwingLantern', (-X + .22, -Y, 2.045))
@prop('nook', 'Prop_firechair', .0050)
def firechair(p):   # a low, wide armchair of split pine: a fan of slats behind, a wool cushion, a throw over one side, cocoa on the arm
    c = p.part('Chair', 8200); a_, b_ = lambda a: grain(0xA97443, 0x7A4E2A, a, 60, .6), lambda a: grain(OLDW, OLDW_D, a, 60, .7); sz = lambda y: .325 - .20 * y; by = lambda z: .245 + .30 * (z - .30)
    for g in (-1, 1):
        c.box((g * .335, -.36, -.02), (.080, .070, .57), b_(2), .014); c.box((g * .335, .30, -.02), (.070, .070, .57), b_(2), .014)
        with c.at((g * .285, -.02, .275), ax=-11.3): c.box((0, 0, -.050), (.050, .82, .095), b_(1), .014)
        c.P(lambda x, y, z, g=g: rbox(x, y, z, (g * .375, -.045, .572), (.078 + .018 * bump(y, -.38, .14) - .018 * ss(y, .1, .4), .435, .021), .016), a_(1), (g * .375 - .10, g * .375 + .10, -.49, .40, .545, .60))
    for k in range(5):
        with c.at((0, -.36 + k * .125, sz(-.36 + k * .125)), ax=-11.3): c.box((0, 0, -.018), (.560, .115, .034), a_(0), .012)
    for k in range(-2, 3):
        t = 1.06 - .030 * k * k; q = .055
        def slat(x, y, z, k=k, t=t, q=q): X = k * (.108 + .034 * (z - .3)); w = q + .012 * (z - .3); return smax(np.where(z > t - w, np.hypot(x - X, z - t + w) - w, np.maximum(np.abs(x - X) - w, .26 - z)), np.abs(y - by(z)) - .016, .008)
        c.P(slat, a_(2), (k * .14 - .10, k * .14 + .10, .20, .52, .25, 1.07))
    for z in (.42, .80): c.box((0, by(z) + .034, z - .035), (.60 if z < .5 else .68, .040, .070), b_(0), .012)
    c.P(lambda x, y, z: rbox(x, y, z - sz(y), (0, -.075, .070), (.255, .270, .048), .042) + .010 * np.exp(-(np.hypot(np.abs(x) - .11, np.abs(y + .075) - .115) / .014) ** 2), knit(CREAM, CREAM_D, 120), (-.265, .265, -.355, .205, .30, .53), .003)
    pillow(c, (0, .148, .615), .200, .165, .075, tartan(0xA8382C, 0x2E4A36, 0xF0E2C4), ax=-20, ay=4)
    wool = knit(MUST, 0xA8752A, 130)
    def throw(x, y, z): f = .008 * np.sin(y * 36 + z * 6); return smax(smin(np.maximum(np.abs(z - .603 - f * .3) - .012, np.abs(x - .375) - .100), np.maximum(np.abs(x - .478 - f) - .012, np.abs(z - .455) - .150), .025), np.abs(y - .10 - .008 * np.sin(z * 15)) - .165, .010)
    c.P(throw, wool, (.26, .51, -.09, .29, .30, .63), .002)
    for i in range(11): y = -.045 + i * .029; c.rod((.478 + .008 * math.sin(y * 36), y, .312), (.482, y + .003, .270), .0062, CREAM, .0045)
    mug(c, (-.385, -.36, .592), 0xC24A38)
    for g in (-1, 1): drift(c, g * .335, -.36, .12, 1, 1, .5); drift(c, g * .335, .30, .13, 1, 1, .5)
def mug(c, at, col, r=.040, h=.082):   # cocoa with marshmallows
    x, y, z = at; c.cup((x, y, z), r, h, lumpy(col, mixhex(col, .72), .4, 60), .007, r * .92, fill=0x5A3420, level=.86); c.torus((x - r - .010, y, z + h * .50), .021, .0062, col, axis=1)
    for a in (.4, 2.5, 4.6): c.box((x + .017 * math.cos(a), y + .017 * math.sin(a), z + h * .78), (.019, .019, .017), 0xFFF6E6, .006)
    c.torus((x, y, z + h * .30), r * .965, .0035, 0xF6EBD2)
@prop('nook', 'Prop_sidetable', .0040)
def sidetable(p):   # a sawn round by the fire with a tray on it: the enamel kettle, two cocoas, a plate of cookies
    c = p.part('Table', 6200); T, R = .44, .270; roots = [(b, .06) for b in (.5, 2.6, 4.4)]
    def d(x, y, z): a = np.arctan2(y, x); r = np.hypot(x, y); low = ss(.14 - z, 0, .15); e = r - R - low * (.018 + sum(L * np.exp(-(np.angle(np.exp(1j * (a - b))) / .32) ** 2) for b, L in roots)) + .011 * ss(np.sin(a * 17 + 1.2 * np.sin(z * 11)), .1, .9) - .004 * noise(x, y, z, 9); return smax(e * .9, z - T, .012)
    c.P(d, lambda x, y, z: mix2(bark_tone('', z, x, y), rings(x, y, 0xCF9F66, 0x99693A, .026, ((.4, .9), (2.9, .75)), R), (z > T - .022) & (np.hypot(x, y) < R - .018)), (-.37, .37, -.37, .37, -.03, T))
    c.lathe([(0, 0), (.222, 0), (.236, .030), (.224, .030), (.214, .012), (0, .012)], grain(0x9A683C, 0x6A4324, 0, 60, .6), (0, 0, T), .003)
    z = T + .014; blue = lumpy(0x4F7C94, 0x365B70, .4, 40); kx, ky = -.075, .070
    c.lathe([(0, 0), (.078, 0), (.090, .030), (.082, .085), (.050, .118), (0, .122)], blue, (kx, ky, z), .004); c.lathe([(0, .118), (.046, .118), (.034, .134), (0, .138)], 0xF1E8D4, (kx, ky, z), .003); c.ball((kx, ky, z + .150), .0125, iron); c.torus((kx, ky, z + .032), .0905, .0040, 0xF1E8D4)
    c.line([(kx - .070, ky - .030, z + .048), (kx - .112, ky - .048, z + .080), (kx - .130, ky - .055, z + .112)], .0165, blue, .0095); c.line([(kx - .058, ky + .040, z + .095), (kx - .040, ky + .028, z + .185), (kx + .040, ky - .028, z + .185), (kx + .058, ky - .040, z + .095)], .0062, iron)
    mug(c, (.110, .085, z), 0xC24A38); mug(c, (.020, -.145, z), 0x3F6B52)
    c.lathe([(0, 0), (.045, 0), (.080, .013), (.078, .019), (.044, .008), (0, .008)], 0xF4EDDC, (.125, -.055, z), .002)
    for i, (x, y, h) in enumerate(((-.030, .012, .010), (.028, .022, .010), (.004, -.032, .010), (.004, .004, .024))):
        c.cyl((.125 + x, -.055 + y, z + h), .031, .014, lumpy(0xCB8F4E, 0x9C6430, .5, 90), .006); [c.ball((.125 + x + .015 * math.cos(b * 1.7 + i), -.055 + y + .015 * math.sin(b * 1.7 + i), z + h + .013), .0052, 0x4A2A1A, .001) for b in range(4)]
    for a in (1.0, 3.2, 5.0): drift(c, .30 * math.cos(a), .30 * math.sin(a), .13, 1, 1, .42)
@prop('nook', 'Prop_pathlantern', .0046)
def pathlantern(p):   # a waist-high post with an iron crook, for the lantern that hangs from PathLantern
    c = p.part('LanternPost', 1900); post_(c, 0, 0, 1.06, .048); c.line([(.040, 0, .84), (.085, 0, .97), (.150, 0, 1.045), (.215, 0, 1.030), (.228, 0, .985)], .0105, iron); c.ball((.228, 0, .980), .014, iron)
    for z in (.80, .90): c.torus((0, 0, z), .058, .0075, iron)
    pat(c, (.002, 0, 1.070), (.064, .062, .044)); drift(c, 0, 0, .19, 1.05, 1.0, .52); p.node('PathLantern', (.228, 0, .968))
@prop('nook', 'Prop_patio', .0085)
def patio(p):   # the floor swept clear round the fire: three rings of warm flagstones, snow still in the joints and over the rim
    c = p.part('Patio', 6500); rng = np.random.default_rng(31); COL = (0xB3A692, 0xA2998C, 0xC0B097, 0x968F88, 0xB99F82, 0xAAA49B)
    for ring_, (n, r0, r1) in enumerate(((9, .76, 1.14), (13, 1.17, 1.56), (17, 1.59, 1.98))):
        cut = (np.arange(n) + rng.uniform(-.16, .16, n)) * tau / n + ring_ * .3
        for i in range(n):
            a0, a1 = cut[i], cut[(i + 1) % n] + (tau if i == n - 1 else 0); m = (a0 + a1) / 2; ro = r1 + (rng.uniform(-.13, .06) if ring_ == 2 else 0); g = .018
            P = [(r0 * math.cos(a), r0 * math.sin(a)) for a in np.linspace(a0 + g / r0, a1 - g / r0, 4)] + [(ro * math.cos(a), ro * math.sin(a)) for a in np.linspace(a1 - g / ro, a0 + g / ro, 5)]; P = np.array(P); q = COL[(i * 5 + ring_ * 2) % 6]; top = .048 + rng.uniform(-.005, .005); mx, my = P.mean(0); tx, ty = rng.uniform(-.012, .012, 2)
            c.P(lambda x, y, z, P=P, top=top, mx=mx, my=my, tx=tx, ty=ty: smax(poly2(x, y, P) + .016 + .007 * noise(x, y, z * 0, 19), np.maximum(z - top - tx * (x - mx) - ty * (y - my) + .003 * noise(x, y, z * 0, 15), -.08 - z), .016), of(lumpy(q, mixhex(q, .74), .5, 12), 'stone'), (P[:, 0].min(), P[:, 0].max(), P[:, 1].min(), P[:, 1].max(), -.08, top + .012), .002)


# ================================================================ stones, bushes, the fire pit
FLAGS = [(-.300, -2.477, .155, .23), (.184, -2.433, .272, .25), (-.357, -1.982, .135, .175), (-.039, -2.008, .170, .178), (.318, -1.971, .160, .174), (.012, -1.548, .415, .19), (-.202, -1.047, .258, .235), (.282, -1.062, .192, .25), (-.201, -.467, .285, .26),
         (.284, -.413, .172, .174), (-.297, -.013, .145, .148), (.009, -.047, .134, .135), (.307, -.025, .146, .145), (-.199, .365, .280, .205), (.286, .414, .174, .153), (-.308, .829, .157, .173), (.176, .849, .283, .178), (.046, 1.271, .440, .255), (-.299, 1.775, .160, .182),
         (.185, 1.753, .276, .168), (.215, 2.223, .273, .195), (-.270, 2.273, .181, .130), (-.278, 2.716, .190, .232), (.206, 2.721, .260, .232)]   # x, z in the game's sense, half sizes: where 1.0's stones lay
SLATE = (0xA4A6B0, 0xB2AEA6, 0x8E929D, 0xBAB2A8, 0x9FA3AD, 0x8D8B90, 0xB9B9BE, 0xAA9D90)
# ================================================================ round the pond (pond.gd _build_shore)
def boulders(name, seed, rocks, tris):   # a family of rocks, the big one behind; each (x, y, half x, half y, height, turn), its own snow cap, a drift at its foot
    @prop('shore', name, .0062)
    def family(p):
        c = p.part('Rocks', tris); r = np.random.default_rng(seed)
        for i, (X, Y, sx, sy, sz, az) in enumerate(rocks):
            w = seed * 2.3 + i * 5.1; cuts = [(r.uniform(0, tau), r.uniform(.05, .95), r.uniform(.70, .86)) for _ in range(9)]
            def rock(x, y, z, w=w, cuts=cuts, sx=sx, sy=sy, sz=sz):
                u, v, t = x / sx, y / sy, z / sz; e = np.sqrt(u * u + v * v + t * t) - 1
                for a, b, o in cuts: e = smax(e, u * math.cos(a) * math.cos(b) + v * math.sin(a) * math.cos(b) + t * math.sin(b) - o, .07)
                return e * min(sx, sy, sz) * .9 - .007 * noise(x + w, y, z, 8) - .0025 * noise(x + w, y, z, 26)
            h, d = ((0x9A938C, 0x6B655F), (0x8B8E94, 0x5F6269), (0xA89B8A, 0x776A5C))[(seed + i) % 3]
            def tone(x, y, z, w=w, h=h, d=d, sz=sz): return mix(mix(lumpy(h, d, .6, 12)(x + w, y, z), 0xC9C2B6, .35 * ss(noise(x + w, y, z * 2.5, 16), .5, .9)), 0x74834A, .7 * ss(noise(x + w, y, z, 9) + .4 * noise(x, y, z, 32) + .6 * ss(sz * .5 - z, 0, sz * .5), .55, .85))
            with c.at((X, Y, 0), az=az):
                c.P(rock, tone, (-sx * 1.1, sx * 1.1, -sy * 1.1, sy * 1.1, -.12, sz * 1.1), .008)
                c.P(lambda x, y, z, w=w, sz=sz, rock=rock: smax(rock(x, y, z - .10 * sz) - .012, sz * .56 + .10 * sz * noise(x + w, y, z * 0, 7 / max(sx, .2) * .3) - z, .03), snow(), (-sx * 1.15, sx * 1.15, -sy * 1.15, sy * 1.15, sz * .35, sz * 1.25 + .03), .012)
            drift(c, X + sx * .35, Y - sy * .55, sx * .85, 1.0, .62, .34)
boulders('Pond_rocks1', 21, ((-.16, .12, .34, .27, .36, 12), (.30, .02, .24, .20, .22, -20), (.02, -.25, .17, .14, .13, 40), (-.50, -.10, .15, .13, .11, 5)), 3000)
boulders('Pond_rocks2', 22, ((.10, .06, .30, .23, .25, -15), (-.26, .02, .20, .18, .18, 30), (.33, -.17, .13, .11, .10, 0)), 2200)
@prop('shore', 'Pond_reedsC', .0040)
def bulrushes(p):   # a full stand of winter bulrushes: stout stems leaning out from the middle, fat velvet heads capped with snow, long blades bent over and broken
    c = p.part('Bulrushes', 5200); r = np.random.default_rng(14); dry, pale, dark = lumpy(0xC79F5C, 0x94703A, .5, 40), lumpy(0xDDBE82, 0xB08C50, .5, 40), lumpy(0xA17C44, 0x6C5029, .5, 40)
    for k in range(24):
        a, d = k * 2.4 + r.uniform(-.3, .3), .245 * (k / 24) ** .55; b = np.array([d * math.cos(a), d * .8 * math.sin(a), -.03]); out = np.array([math.cos(a), math.sin(a), 0]) * (.05 + d * r.uniform(.45, .95)); h = r.uniform(.70, 1.02) * (1 - .9 * d); up = np.array([0, 0, 1.0]); top = b + out + up * h
        if k % 2 == 0:
            m = b + out * .35 + up * h * .5; c.line([b, m, b + out * .75 + up * h * .82, top], .0092, dry, .0058, .003); e = top - m; e /= np.linalg.norm(e)
            c.rod(top - e * .190, top - e * .055, .0250, lumpy(0x7C4B27, 0x532F18, .55, 150), .0235, .008); c.ball(top - e * .036, (.0275, .0275, .0200), snow(), .006); c.rod(top - e * .030, top + e * .035, .0045, dark, .0030)
        else:
            s = np.array([math.cos(a + r.uniform(-.8, .8)), math.sin(a + r.uniform(-.8, .8)), 0]); col = (dry, pale, dark)[k % 3]; hh = h * r.uniform(.55, .85); q = b + out * .8 + up * hh
            c.line([b, b + out * .3 + up * hh * .6, q, q + s * .10 + up * .015, q + s * r.uniform(.17, .25) - up * r.uniform(.06, .20)], .0105, col, .0040, .004)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.04), (.40, .33, .115)) - .018 * noise(x, y, z * 0, 7), snow(), (-.44, .44, -.37, .37, -.07, .10), .03)
    for x, y in ((-.27, -.16), (.24, .19), (.29, -.12)): drift(c, x, y, .15, 1.1, .9, .45)
@prop('shore', 'Pond_log', .0060)
def snowlog(p):   # an old birch that came down by the water, along X: a snapped stub, shelf mushrooms, a long pillow of snow
    c = p.part('Log', 3200); L, R = .78, .135; bend = lambda x: .035 * np.sin(x * 2.1 + .4); cz = .105
    def d(x, y, z): a = np.arctan2(z - cz, y - bend(x)); rr = R * (1 - .10 * x / L); return smax(np.hypot(y - bend(x), z - cz) - rr + .004 * noise(x, y, z, 12) + furrow('birch', a * R, x, z * 0), np.abs(x) - L - .012 * np.sin(a * 5), .012)
    c.P(d, lambda x, y, z: mix2(bark_tone('birch', x, y - bend(x), z - cz), rings(y - bend(x), z - cz, 0xDDB37C, 0xA8763F, .022, (), R), (np.abs(x) > L - .02) & (np.hypot(y - bend(x), z - cz) < R * .86)), (-L - .03, L + .03, -.20, .20, -.06, cz + R + .03), .004)
    c.line([(.30, bend(.30) - .05, .16), (.34, bend(.3) - .14, .27), (.37, bend(.3) - .17, .33)], .040, lambda x, y, z: bark_tone('birch', z, x, y), .030, .02); c.ball((.372, bend(.3) - .172, .338), (.036, .036, .020), snow(), .01)
    c.P(lambda x, y, z: smax(np.hypot((y - bend(x) - .015) / 1.25, z - cz - .092) - .078 - .014 * noise(x, y * 0, z * 0, 6), np.abs(x) - L + .07 + .05 * noise(x * 0, y, z, 9), .045), snow(), (-L, L, -.18, .20, cz + .02, cz + .22), .02)
    for x, z, q in ((-.46, .085, .072), (-.36, .135, .058), (-.53, .150, .046)):
        y = bend(x) - math.sqrt(max(R * R - (z - cz) ** 2, 0)) + .012; c.P(lambda X, Y, Z, x=x, y=y, z=z, q=q: smax(ell(X, Y, Z, (x, y, z), (q, q * .85, .024)), z - .008 - Z, .008), lambda X, Y, Z, x=x, y=y, q=q: mix(mix(paint(len(X), 0xD98A3E), 0xA4551F, .6 * (np.sin(np.hypot(X - x, Y - y) * 210) > .2)), 0xF4E4C4, ss(np.hypot(X - x, (Y - y) / .85), q * .80, q * .90)), (x - q - .01, x + q + .01, y - q, y + .03, z - .02, z + .035), .004)
    for x, y, q in ((-.60, -.14, .20), (.10, -.16, .24), (.62, -.12, .22), (-.2, .18, .26), (.45, .17, .22)): drift(c, x, y + bend(x), q, 1.3, .7, .40)
@prop('shore', 'Pond_seat', .0050)
def fishseat(p):   # the fisher's seat by the brazier: a sawn round, a fat knitted cushion tied on, a plaid blanket down one side
    H, R = .36, .200; c = p.part('SeatRound', 2600); roots = ((.5, .10), (2.0, .08), (3.4, .11), (4.9, .09))
    def d(x, y, z): a = np.arctan2(y, x); low = ss(.17 - z, 0, .19); e = np.hypot(x, y) - R - low * (.02 + sum(l * np.exp(-(np.angle(np.exp(1j * (a - b))) / .33) ** 2) for b, l in roots)) + .010 * ss(np.sin(a * 13 + np.sin(z * 14) + 1.5 * noise(x, y, z * .4, 9)), .1, .9) - .005 * noise(x, y, z, 10); return smax(e * .9, z - H, .012)
    c.P(d, lambda x, y, z: mix2(bark_tone('', z, x, y), rings(x, y, 0xD3A56E, 0x9A683A, .024, ((.4, .9), (3.0, .75)), R), (z > H - .008) & (np.hypot(x, y) < R - .016)), (-.35, .35, -.35, .35, -.05, H + .01), .006)
    for a, q in ((.9, .20), (2.8, .22), (4.3, .18)): drift(c, .26 * math.cos(a), .26 * math.sin(a), q, 1.1, 1.0, .42)
    w = p.part('SeatWool', 3600, vox=.0042); red = knit(0xB23A2E, 0x7C2319, 130)
    w.P(lambda x, y, z: smax(np.hypot(x, y) - .205, np.abs(z - H - .044) - .047 * np.sqrt(np.maximum(1 - (np.hypot(x, y) / .225) ** 4, .02)), .030) + .010 * bump(x, y, .018), lambda x, y, z: mix(red(x, y, z), 0xF0E2C4, .85 * (np.abs(np.hypot(x, y) - .135) < .016)), (-.22, .22, -.22, .22, H - .01, H + .10), .003); w.ball((0, 0, H + .078), (.018, .018, .010), 0xF0E2C4, .003)
    grn = tartan(0x37614A, 0x1F3B2D, 0xF0E2C4, lambda x, y, z: (y, np.where(z > H + .06, x * 1.0, H + .06 - z)), .11)
    def throw(x, y, z): f = .010 * np.sin(y * 36); top = np.maximum(np.abs(z - H - .100 + 1.2 * np.maximum(x - .13, 0) ** 1.5) - .011, np.maximum(.045 - x, x - .235)); side = np.maximum(np.abs(x - .232 - f - .05 * (H - z)) - .011, np.maximum(.115 - z, z - H - .085)); return smax(smin(top, side, .03), np.abs(y + .01 + .008 * np.sin(z * 20)) - .130, .008)
    w.P(throw, grn, (.03, .29, -.16, .14, .10, H + .125), .002)
    for i in range(9): y = -.128 + i * .0295; x = .232 + .010 * math.sin(y * 36) + .05 * (H - .115); w.rod((x, y, .118), (x + .004, y, .078), .0062, 0xF0E2C4, .0045)
@prop('shore', 'Pond_creel', .0036)
def creel(p):   # what a long evening's fishing needs: a wicker creel with a leather strap, a green flask, cocoa on the lid
    c = p.part('Creel', 3800); W, D, H = .165, .110, .200
    def wick(x, y, z): a = np.arctan2(y / D, x / W); row = np.floor(z / .017); return mix(mix(paint(len(x), 0xC48F4E), 0x7C5227, .75 * ss(np.sin(a * 22 + row * pi), -.1, .8)), 0x5E3C1C, .7 * ss(np.abs((z / .017) % 1 - .5), .36, .5))
    def side(x, y, z): k = .90 + .14 * np.sin(np.clip(z / H, 0, 1) * 2.4); a = np.arctan2(y / D, x / W); return smax((np.sqrt((x / W) ** 2 + (y / D) ** 2) - k) * D - .0030 * np.sin(a * 22 + np.floor(z / .017) * pi) + .0025 * np.cos(z / .017 * tau), np.maximum(-z, z - H), .012)
    c.P(side, wick, (-W * 1.12, W * 1.12, -D * 1.12, D * 1.12, 0, H), .003)
    c.P(lambda x, y, z: smax((np.sqrt((x / W) ** 2 + (y / D) ** 2) - 1.04) * D, np.abs(z - H - .012) - .013, .010) - .0018 * np.sin(x * 260) * np.cos(y * 260), wick, (-W * 1.12, W * 1.12, -D * 1.12, D * 1.12, H - .005, H + .030), .002)
    lea = lumpy(0x7A4326, 0x51290F, .5, 40); c.box((-.045, -D * 1.02, .115), (.026, .014, .120), lea, .005); c.box((-.045, -D * 1.09, .150), (.036, .010, .026), 0xD8A441, .004)
    c.line([(-W * .98, 0, .17), (-W * 1.25, -.03, .07), (-W * 1.40, -.09, .014), (-W * 1.0, -.165, .012), (-.02, -.185, .012), (W * .8, -.150, .013), (W * 1.12, -.05, .07), (W * .98, 0, .17)], .0110, lea)
    grn = lumpy(0x3F6B50, 0x274536, .4, 30); X, Y = .262, .015; c.cyl((X, Y, 0), .048, .215, grn, .008); c.cyl((X, Y, .213), .040, .012, 0xC9C5BC, .003); c.cyl((X, Y, .223), .043, .052, 0xEFE3CB, .010); [c.torus((X, Y, z), .0480, .0040, 0xD8A441) for z in (.045, .178)]; c.line([(X + .046, Y, .175), (X + .088, Y, .155), (X + .088, Y, .085), (X + .046, Y, .065)], .0090, 0xEFE3CB)
    mug(c, (.050, .010, H + .024), 0xA8382C, .036, .070); pat(c, (-.095, .030, H + .026), (.060, .055, .014))
    for x, y, q in ((-.14, .09, .13), (.16, .10, .14), (.30, .06, .09)): drift(c, x, y, q, 1.2, .7, .38)


@prop('stones', 'Prop_pathstones', .0060)
def pathstones(p):   # every top at or under 3.5 cm: the path's snow covers them until it is shovelled
    c = p.part('PathStones', 5600); rng = np.random.default_rng(23)
    for i, (x, z, hx, hy) in enumerate(FLAGS):
        n = 7 + i % 2; a = (np.arange(n) + rng.uniform(-.20, .20, n) + rng.uniform()) * tau / n; q = 1 / np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a))) ** .62 * rng.uniform(.90, 1.0, n); P = np.stack([np.cos(a) * hx * q, np.sin(a) * hy * q], 1); tx, ty = rng.uniform(-.010, .010, 2); q = SLATE[i * 5 % 8]; top = .0315
        c.P(lambda X, Y, Z, x=x, y=-z, P=P, tx=tx, ty=ty, top=top: smax(poly2(X - x, Y - y, P) + .010 + .006 * noise(X, Y, Z * 0, 24), np.maximum(Z - top - tx * (X - x) - ty * (Y - y) + .0022 * noise(X, Y, Z * 0, 19), -.03 - Z), .012), of(lumpy(q, mixhex(q, .72), .5, 13), 'stone'), (x - hx * 1.2, x + hx * 1.2, -z - hy * 1.2, -z + hy * 1.2, -.03, .0345), .002)
    for k in range(60): x, y, r = rng.choice((-1, 1)) * rng.uniform(0, .50), rng.uniform(-2.8, 2.8), rng.uniform(.013, .025); c.ball((x, y, .004), (r * 1.3, r, r * .62), SLATE[k % 8], .003)
for name_, S_, tris_, seed_ in (('Prop_boulder1', [(0, 0, .22, .50, .86), (.42, .14, .13, .29, .80), (-.38, -.16, .11, .25, .78)], 1500, 3), ('Prop_boulder2', [(0, 0, .12, .32, .72), (.30, .08, .07, .17, .80)], 900, 7), ('Prop_boulder3', [(-.55, 0, .13, .30, .85), (.10, .10, .26, .54, .86), (.72, -.08, .10, .23, .82), (.05, -.42, .07, .19, .72)], 1900, 12)):
    @prop('stones', name_, .0085)
    def boulder(p, S=S_, tris=tris_, seed=seed_): boulders(p.part('Boulder', tris), S, seed, .52, .05)
@prop('stones', 'Prop_shrub', .0066)
def shrub(p):   # a snowed-on juniper with berries; the wood's edge has two dozen of them, so it is kept light
    c = p.part('Shrub', 3400); G, GD, GL = 0x3E6B48, 0x223F2C, 0x5F8F5A; f = lambda x, y, z: np.abs(np.sin(x * 38 + 3 * np.sin(z * 17)) * np.sin(y * 38 + 3 * np.sin(x * 15)) * np.sin(z * 34 + 2 * np.sin(y * 19))) ** .6
    LUMPS = ((0, .02, .30, .36), (.34, .06, .24, .28), (-.33, -.02, .25, .29), (.12, .22, .29, .27), (-.14, -.20, .23, .25), (.03, -.02, .44, .31), (.26, -.20, .19, .22), (-.20, .20, .28, .24))
    for i, (x, y, z, r) in enumerate(LUMPS):
        q = (G, GD, G, GL)[i % 4]; c.P(lambda X, Y, Z, x=x, y=y, z=z, r=r, i=i: (ell(X, Y, Z, (x, y, z), (r, r, r * .90)) - .036 * f(X + i, Y, Z) - .030 * noise(X, Y + i, Z, 8)) * .7, lambda X, Y, Z, q=q, z=z, i=i: mix(mix(mix(paint(len(X), q), GD, .85 * (1 - ss(f(X + i, Y, Z), .10, .42))), GL, .75 * ss(f(X + i, Y, Z), .55, .9)), GD, .5 * ss(.2 - Z, 0, .25)), (x - r - .07, x + r + .07, y - r - .07, y + r + .07, max(z - r - .06, -.05), z + r + .07), .012)
    for i, (x, y, z, r) in enumerate(LUMPS):
        if z > .22: c.P(lambda X, Y, Z, x=x, y=y, z=z, r=r, i=i: ell(X, Y, Z, (x * 1.03, y, z + r * .80), (r * .72, r * .68, r * .30)) - .018 * noise(X + i, Y, Z * 0, 11), snow(), (x - r, x + r, y - r, y + r, z + r * .4, z + r * 1.25), .02)
    for k, (x, y, z) in enumerate(((.16, -.335, .40), (-.22, -.40, .30), (.44, -.17, .27), (-.53, -.17, .24), (.03, -.36, .22), (.34, -.39, .19), (-.03, -.30, .54), (.60, .06, .28), (-.30, .44, .30), (.20, .50, .32))): [c.ball((x + math.cos(b * 2.1 + k) * .022, y - .008, z + math.sin(b * 2.1 + k) * .022), .021, 0xC2362C, .001) for b in range(3)]
    for x, y, r, s in ((0, -.30, .42, .8), (.40, -.10, .32, 1.0), (-.40, -.06, .34, 1.0), (.10, .30, .40, .7)): drift(c, x, y, r, 1.0, s, .17)
@prop('stones', 'Prop_firepit', .0052)
def firepit(p):   # two courses of fieldstone, a teepee of logs over old ash, spare wood; the seats round it are Prop_firechair and Prop_bench
    c = p.part('PitRing', 7600); rng = np.random.default_rng(5); STN = (0x7D8791, 0x626B76, 0x99A2AB, 0x8B8580); char = lumpy(0x2B2522, 0x141110, .6, 60)
    for course, (n, rad, z, s) in enumerate(((15, .61, .055, 1.0), (11, .565, .130, .74))):
        for i in range(n):
            a = (i + course * .5) / n * tau; r = rad + rng.uniform(-.02, .02); w, d, h = .118 * s * rng.uniform(.95, 1.12), .100 * s * rng.uniform(.9, 1.1), .070 * s * rng.uniform(.9, 1.15); q = STN[(i * 3 + course) % 4]
            with c.at((math.cos(a) * r, math.sin(a) * r, z), az=math.degrees(a) + 90 + rng.uniform(-10, 10), ay=rng.uniform(-8, 8)):
                c.P(lambda x, y, Z, w=w, d=d, h=h, i=i: rbox(x, y, Z, (0, 0, 0), (w, d, h), .045 * s) - .010 * noise(x + i, y, Z, 14), of(lambda x, y, Z, q=q: mix(lumpy(q, mixhex(q, .66), .6, 16)(x, y, Z), 0x2C2826, .75 * ss(y, .02, .09)), 'stone'), (-w - .015, w + .015, -d - .015, d + .015, -h - .015, h + .015), .004)   # sooty on the fire's side (+Y looks in)
                if course == 0 and i % 2 == 0 or course and i % 4 == 1: c.P(lambda x, y, Z, w=w, h=h, d=d: ell(x, y, Z, (0, -d * .45, h * .92), (w * .82, d * .62, .026)) - .005 * noise(x, y, Z * 0, 30), snow(), (-w, w, -d * 1.2, d * .3, h * .5, h + .04), .010)
    ash = lambda x, y, z: mix(mix(paint(len(x), 0x3A3431), 0x8B847D, .8 * ss(noise(x, y, z * 0, 11) + .5 * noise(x, y, z * 0, 31), -.1, .9) * (1 - ss(np.hypot(x, y), .20, .44))), 0x151211, ss(np.hypot(x, y), .36, .5)); c.P(lambda x, y, z: smax(z - .035 - .035 * (1 - ss(np.hypot(x, y), 0, .36)) - .006 * noise(x, y, z * 0, 24), np.hypot(x, y) - .54, .01), ash, (-.55, .55, -.55, .55, -.02, .09), .006)
    for k, g in enumerate((20, 80, 140)): a = math.radians(g); r = .050 - k * .004; c.rod((math.cos(a) * -.30, math.sin(a) * -.30, .072 + k * .03), (math.cos(a) * .30, math.sin(a) * .30, .072 + k * .03), r, char)
    for i in range(9): a = i * 2.4; r = .12 + rng.uniform(0, .25); c.ball((r * math.cos(a), r * math.sin(a), .060), (.040, .030, .022), lumpy(0x9A3A1C, 0x3A1A10, .8, 90) if i % 3 == 0 else char, .003, .004, 60)
    for k in range(6):   # the teepee: the logs cross below their tops and splay past each other
        a = k / 6 * tau + .2; r = .047 + rng.uniform(0, .012); hi = .84 + rng.uniform(-.03, .03); A_, B_ = np.array([math.cos(a) * .36, math.sin(a) * .36, .055]), np.array([-.10 * math.cos(a) - .075 * math.sin(a), -.10 * math.sin(a) + .075 * math.cos(a), hi]); ax = (B_ - A_) / np.linalg.norm(B_ - A_); u = np.cross(ax, (0, 0, 1)); u /= np.linalg.norm(u); v = np.cross(ax, u); L = np.linalg.norm(B_ - A_)
        def fr(x, y, z, A_=A_, ax=ax, u=u, v=v): q = [x - A_[0], y - A_[1], z - A_[2]]; return tuple(sum(q[i] * e[i] for i in range(3)) for e in (ax, u, v))
        def d(x, y, z, fr=fr, r=r, L=L): l, s, t = fr(x, y, z); return smax(np.hypot(s, t) - r * (1 - .25 * l / L) + 1.0 * furrow('', l, s, t), np.abs(l - L / 2) - L / 2, .006)
        def q(x, y, z, fr=fr, r=r, L=L): l, s, t = fr(x, y, z); return mix(mix2(bark_tone('', l, s, t), rings(s, t, R=r), ((l > L - .006) | (l < .006)) & (np.hypot(s, t) < r * .72)), 0x1B1614, .9 * (1 - ss(l, .02, .22)))
        lo, hi_ = np.minimum(A_, B_) - r, np.maximum(A_, B_) + r; c.P(d, q, tuple(np.stack([lo, hi_], 1).ravel()), .002)
    for k in range(7): a = k / 7 * tau + .7; c.rod((math.cos(a) * .30, math.sin(a) * .30, .055), (math.cos(a) * .10, math.sin(a) * .10, .185), .0125, 0xC59C68 if k % 2 else 0x7A5638, .009)
    for k in range(3): a = k / 3 * tau + 1.1; c.torus((math.cos(a) * .20, math.sin(a) * .20, .115), .034, .0085, 0xE6DCCB, axis=k % 2)
    sa = math.radians(60)
    with c.at((math.cos(sa) * .94, math.sin(sa) * .94, 0), az=60):   # the spare logs, stacked against the ring
        for k, (u, h) in enumerate(((-.075, .068), (.075, .070), (0, .192))):
            with c.at((u, .012 * (k - 1), h), az=90): c.P(lambda x, y, z, k=k: smax(np.hypot(y, z) - .069 + furrow('', x + k, y, z), np.abs(x) - .25, .006), lambda x, y, z, k=k: mix2(bark_tone('', x + k, y, z), rings(y, z, R=.07), (np.abs(x) > .246) & (np.hypot(y, z) < .058)), (-.255, .255, -.075, .075, -.075, .075), .003)
        pat(c, (0, 0, .262), (.060, .165, .024), .02)
    p.node('PitFlame', (0, 0, .3))


# ================================================================ the barrel sauna: cedar staves on two cradles, its door to -Y
BR, BZ, YF, YB, YH, FL, DW, DTP = 1.15, 1.45, -1.10, 1.15, -1.48, .55, .72, 2.45   # radius, axis height, front wall, back wall, the hood's tip, the floor, the door's width and top
def cedar(ax, a=CED, b=0x8A5A30): return grain(a, b, ax, 46, .5)
@prop('sauna', 'Prop_barrelsauna', .0075)
def barrelsauna(p):
    NS = 30; rad = lambda x, z: np.hypot(x, z - BZ); ang = lambda x, z: np.arctan2(z - BZ, x) / tau * NS; hoop = lumpy(0x35302D, 0x1E1B19, .5, 30)
    s = p.part('BarrelShell', 7600)
    def staves(x, y, z): a = ang(x, z); j = (.5 - np.abs(a % 1 - .5)) * tau * BR / NS; h = hash2(np.floor(a) % NS, 3.0); return smax(np.abs(rad(x, z) - BR - .008 * (h - .5)) - .032 + .016 * (1 - ss(j, .0, .020)) - .0015 * noise(x, y * .3, z, 12), np.abs(y - (YB + YH) / 2) - (YB - YH) / 2 - .015 - .018 * (h - .5), .012)
    def sc(x, y, z): a = np.floor(ang(x, z)) % NS; q = woody(pick((CED, CED2, 0xB57E4B, 0xC9955F), hash2(a, 1.0)), y, rad(x, z) + a * .37, a * .21, .6); return mix(q, 0x3A2416, .85 * ((rad(x, z) < BR - .012) & (y > YF)).astype(float))
    s.P(staves, sc, (-BR - .06, BR + .06, YH - .04, YB + .04, BZ - BR - .06, BZ + BR + .06), .002)
    for y in (YH + .18, (YF + YB) / 2, YB - .14): s.P(lambda x, Y, z, y=y: soft([np.abs(rad(x, z) - BR - .036) - .006, np.abs(Y - y) - .022], .005), hoop, (-BR - .06, BR + .06, y - .035, y + .035, BZ - BR - .06, BZ + BR + .06), .002); s.box((BR * math.cos(.35) + .036, y, BZ + BR * math.sin(.35) - .03), (.030, .060, .060), hoop, .008)
    for i in range(7): x = -.78 + i * .26; s.box((x, (YF + YB) / 2, FL - .035), (.245, YB - YF - .10, .035), cedar(1, CED2), .008)
    [s.box((0, YB - .22 - .15 * i, FL + .50), (1.62, .138, .045), cedar(0), .012) for i in range(3)]; s.box((0, YB - .57, FL + .06), (1.6, .035, .44), cedar(0, CED2), .010)
    for y in (YF + .25, YB - .25): s.P(lambda x, Y, z, y=y: smax(np.maximum(np.maximum(np.abs(x) - .95 + .10 * ss(z, .02, .3), -z), np.maximum(z - .62, np.abs(Y - y) - .062)), BR + .022 - rad(x, z), .010), grain(0x5A3824, 0x382115, 0, 46, .6), (-.96, .96, y - .07, y + .07, 0, .63), .003)
    PX, PY = .45, .60; s.cyl((PX, PY, 2.42), .070, 1.06, iron, .004); s.lathe([(0, 3.50), (.130, 3.50), (.060, 3.575), (0, 3.585)], iron, (PX, PY, 0), .008); [s.rod((PX + .06 * math.cos(a), PY + .06 * math.sin(a), 3.46), (PX + .075 * math.cos(a), PY + .075 * math.sin(a), 3.51), .008, iron) for a in (0, 2.1, 4.2)]; [s.torus((PX, PY, z), .070, .010, hoop) for z in (2.78, 3.22)]; s.lathe([(0, 2.43), (.155, 2.43), (.095, 2.54), (0, 2.54)], hoop, (PX, PY, 0), .010)
    def crown(x, y, z):   # the snow along its back: broad, broken by the pipe's warmth
        a = np.arctan2(x, z - BZ); w = .50 + .07 * np.sin(y * 3.1) + .05 * np.sin(y * 7.3 + 2 * np.sign(x)); return smax(rad(x, z) - BR - .115 - .022 * noise(x, y, z * 0, 3.4) + .07 * (np.abs(a) / .55) ** 2, np.maximum(np.maximum((np.abs(a) - w) * BR, BR - rad(x, z)), np.maximum(np.abs(y - (YB + YH) / 2) - (YB - YH) / 2 + .015, .20 + .02 * np.sin(np.arctan2(y - PY, x - PX) * 3) - np.hypot(x - PX, y - PY))), .06)
    s.P(crown, snow(), (-.76, .76, YH - .01, YB + .01, BZ + .8, BZ + BR + .17), .02)
    e = p.part('BarrelEnds', 5600, vox=.0068); IR = BR - .022; drk = lambda a: grain(0x5A3824, 0x382115, a, 46, .6)
    def end(y0, seed, hole):
        def d(x, y, z): u = x / .13 + 50; j = (.5 - np.abs(u % 1 - .5)) * .13; return smax(smax(rad(x, z) - IR, np.abs(y - y0) - .032 + .014 * (1 - ss(j, 0, .014)) - .003 * (hash2(np.floor(u), seed) - .5), .004), -hole(x, z), .006)
        e.P(d, lambda x, y, z: woody(pick((CEDE, 0xCB9A62, 0xDEB280), hash2(np.floor(x / .13 + 50), seed)), z, x, np.floor(x / .13 + 50) * .3, .6), (-IR, IR, y0 - .04, y0 + .04, BZ - IR, BZ + IR), .002)
    end(YF, 1.0, lambda x, z: np.maximum(np.abs(x) - DW / 2, np.maximum(FL - z, z - DTP))); end(YB, 5.0, lambda x, z: np.hypot(x, z - BZ - .25) - .19)
    e.torus((0, YB + .036, BZ + .25), .208, .030, drk(0), axis=1); e.box((0, YB + .028, BZ + .05), (.030, .035, .40), drk(2), .008); e.box((0, YB + .028, BZ + .235), (.40, .035, .030), drk(0), .008)
    for g in (-1, 1): e.box((g * (DW / 2 + .035), YF - .030, FL), (.074, .100, DTP - FL + .02), drk(2), .014); e.box((g * .70, YH + .08, 0), (.085, .085, FL - .04), drk(2), .014); e.box((g * .34, YH - .12, 0), (.062, .20, FL / 2 - .02), drk(2), .012)
    e.box((0, YF - .030, DTP), (DW + .22, .105, .085), drk(0), .016)
    for i in range(5): e.box((.006 * math.sin(i * 2), YF - .07 - i * .082, FL - .050), (1.50, .076, .048), cedar(0, CED if i % 2 else CED2), .012)
    for i in (0, 1): e.box((0, YH - .055 - i * .13, FL / 2 - .025), (.82, .122, .050), cedar(0, CED if i else CED2), .014)
    b = p.part('SaunaBoard', 420, vox=.0034)
    with b.at((.74, YF - .052, 1.55), ay=-2): b.box((0, 0, -.074), (.52, .036, .148), grain(LITE, LITE_D, 0, 60, .5), .016); b.text('SAUNA', (0, -.018, 0), .084, 0x3A2114, .007); [b.ball((q, -.019, .045), .009, iron) for q in (-.232, .232)]
    e.line([(-.62, YF - .02, 1.80), (-.62, YF - .10, 1.875), (-.62, YF - .165, 1.86), (-.62, YF - .160, 1.81)], .0125, iron); e.box((-.62, YF - .038, 1.76), (.05, .020, .13), iron, .008)
    pat(e, (-.50, YH + .06, FL + .004), (.20, .085, .026)); pat(e, (.56, YH + .10, FL + .004), (.14, .10, .024)); pat(e, (.30, YH - .19, FL / 2 + .03), (.10, .045, .020))
    dr = p.part('DoorLeaf', 1900, vox=.0046, pivot=('SaunaDoor', (DW / 2 - .01, YF - .01, 0))); pw = (DW - .02) / 4; y = YF - .010
    port = lambda x, z: np.hypot(x, z - DTP + .55)
    for j in range(4): x = -DW / 2 + .01 + pw / 2 + j * pw; dr.P(lambda X, Y, Z, x=x, y=y: smax(rbox(X, Y, Z, (x, y, (FL + DTP) / 2), (pw / 2 - .003, .023, (DTP - FL) / 2 - .015), .010), .105 - port(X, Z), .004), cedar(2, CED if j % 2 else CED2), (x - pw / 2, x + pw / 2, y - .03, y + .03, FL, DTP))
    for z in (FL + .30, DTP - .35): dr.box((0, y - .037, z - .046), (DW - .06, .032, .092), grain(LITE, LITE_D, 0, 60, .5), .012)
    with dr.at((0, y - .035, (FL + DTP) / 2 - .175), ay=math.degrees(math.atan2(DW - .20, 1.02))): dr.box((0, 0, -.54), (.074, .030, 1.08), grain(LITE, LITE_D, 2, 60, .5), .012)
    dr.torus((0, y - .034, DTP - .55), .122, .026, drk(0), axis=1); dr.torus((0, y + .026, DTP - .55), .118, .018, drk(0), axis=1); dr.box((0, y - .016, DTP - .66), (.020, .026, .22), drk(2), .006); dr.box((0, y - .016, DTP - .56), (.22, .026, .020), drk(0), .006)
    x = -DW / 2 + .10; dr.line([(x, y - .085, FL + .84), (x, y - .094, FL + 1.0), (x, y - .085, FL + 1.16)], .019, grain(LITE, LITE_D, 2, 60, .5)); [dr.rod((x, y - .01, z), (x, y - .085, z), .014, drk(2)) for z in (FL + .88, FL + 1.12)]; [dr.box((.24, y - .056, z - .02), (.22, .010, .040), iron, .004) for z in (FL + .30, DTP - .35)]
    pane = lambda x, y, z: mix(paint(len(x), 0xFFC878), 0xE8963E, .6 * ss(noise(x, y, z, 19), 0, 1))
    g = p.part('DoorPane', 90, vox=.004, mat='SaunaWindow', pivot=('SaunaDoor', (DW / 2 - .01, YF - .01, 0))); g.P(lambda x, Y, z, y=YF - .010: smax(port(x, z) - .112, np.abs(Y - y) - .009, .003), pane, (-.115, .115, YF - .022, YF + .002, DTP - .67, DTP - .43))
    g = p.part('BackPane', 90, vox=.004, mat='SaunaWindow'); g.P(lambda x, Y, z: smax(np.hypot(x, z - BZ - .25) - .200, np.abs(Y - YB) - .009, .003), pane, (-.205, .205, YB - .012, YB + .012, BZ + .04, BZ + .46))
    o = p.part('BarrelYard', 6200, vox=.0056); BX = -BR - .35; ben = lambda a: grain(LITE, LITE_D, a, 60, .5)
    for k in (0, 1): o.box((BX - .083 + k * .166, -.2, .395), (.155, .92, .050), ben(1), .016)
    [o.box((BX, y, 0), (.27, .075, .40), grain(OAKY, OAKY_D, 2, 60, .6), .014) for y in (-.55, .15)]; pat(o, (BX, .10, .450), (.12, .115, .024))
    bk = (BX, -.45, .445); o.lathe([(0, 0), (.100, 0), (.127, .200), (.112, .200), (.092, .022), (0, .020)], lambda x, y, z: mix(cedar(2, CED2)(x, y, z), 0x4E2F1A, .6 * (np.abs((np.arctan2(y - bk[1], x - bk[0]) / tau * 14) % 1 - .5) > .46)), bk, .004); [o.torus((bk[0], bk[1], bk[2] + z), .101 + z * .135, .0065, hoop) for z in (.045, .158)]; o.cyl((bk[0], bk[1], bk[2] + .160), .112, .012, lumpy(0x5D8297, 0x3E5F78, .6, 40), .003); o.line([(bk[0], bk[1] - .118, bk[2] + .19), (bk[0] + .02, bk[1] - .10, bk[2] + .30), (bk[0] + .03, bk[1], bk[2] + .335), (bk[0] + .02, bk[1] + .10, bk[2] + .30), (bk[0], bk[1] + .118, bk[2] + .19)], .008, hoop)
    o.line([(bk[0] - .03, bk[1] - .02, bk[2] + .15), (bk[0] - .04, bk[1] + .10, bk[2] + .30), (bk[0] - .05, bk[1] + .20, bk[2] + .41)], .0125, ben(1)); LX = BR + .30; n_ = 0
    for r, m in enumerate((6, 5, 4)):   # split logs along the right side
        for i in range(m):
            R = .088 + ((n_ * 7) % 5 - 2) * .003; L = .225 + (n_ % 3 - 1) * .010; bir = 'birch' if n_ % 5 == 3 else ''; y0, z0 = YF + .30 + i * .19 + r * .095, .088 + r * .160
            with o.at((LX + .012 * math.sin(n_ * 2.1), y0, z0)): o.P(lambda x, y, z, R=R, L=L, b=bir, n=n_: smax(np.hypot(y, z) - R + furrow(b, x + n, y, z), np.abs(x) - L, .007), lambda x, y, z, R=R, L=L, b=bir, n=n_: mix2(bark_tone(b, x + n, y, z), rings(y, z, R=R), (np.abs(x) > L - .004) & (np.hypot(y, z) < R - .012)), (-L, L, -R, R, -R, R), .003)
            n_ += 1
    o.P(lambda x, y, z: smax(np.abs(z - .515) - .026 - .010 * noise(x, y, z * 0, 9), np.maximum(np.abs(x - LX) - .17, np.abs(y - YF - .775) - .34), .03), snow(), (LX - .19, LX + .19, YF + .41, YF + 1.14, .46, .56), .02)
    for x, y, r, a, b in ((-.6, YB + .15, .30, 1.7, 1.0), (.4, YB + .15, .33, 1.7, 1.0), (-BR - .02, .72, .28, 1.0, 1.4), (BR - .05, YB - .15, .28, 1.0, 1.4), (BX, -.2, .24, .9, 2.2), (-.72, YH - .02, .24, 1.2, .9), (.76, YH, .22, 1.2, .9)): drift(o, x, y, r, a, b, .46)
    p.node('SaunaLamp', (-.62, YF - .16, 1.78)); p.node('SaunaSmoke', (PX, PY, 3.638)); p.node('SaunaSteam', (0, YF - .15, 2.30))


# ================================================================ the hot tub (2.0, docs/superpowers/specs/2027-01-02-hot-tub-design.md): cedar staves, its steps to -Y, its stove
# behind it to +Y. You sit at -X and look over to +X. Nothing under the water is modelled: the water is milky (tub_water.gdshader).
TR, TH, TW = 1.0, .95, .80   # radius, the rim's height, the water's
@prop('hottub', 'Prop_hottub', .0072)
def hottub(p):
    NS = 36; iro = lumpy(0x35302D, 0x1E1B19, .5, 30); cop = lumpy(0xB4683C, 0x7A4024, .5, 30); rad = lambda x, y: np.hypot(x, y); ang = lambda x, y: np.arctan2(y, x) / tau * NS
    s = p.part('TubShell', 7200)
    def staves(x, y, z): a = ang(x, y); j = (.5 - np.abs(a % 1 - .5)) * tau * TR / NS; h = hash2(np.floor(a) % NS, 4.0); return smax(np.abs(rad(x, y) - TR + .03 - .008 * (h - .5)) - .034 + .015 * (1 - ss(j, 0, .013)), np.abs(z - .43) - .48, .010)
    def sc(x, y, z):
        a = np.floor(ang(x, y)) % NS; q = woody(pick((CED, CED2, 0xB57E4B, 0xC9955F), hash2(a, 2.0)), z, rad(x, y) + a * .37, a * .21, .6)
        wet = np.where(rad(x, y) < TR - .03, 1 - ss(z, TW + .03, TW + .10), .55 * (1 - ss(z, .02, .30))); return mix(q, 0x4A2C18, .6 * wet)   # dark where the water laps inside, and by the snow
    s.P(staves, sc, (-TR - .05, TR + .05, -TR - .05, TR + .05, -.06, TH), .002)
    for z in (.16, .48, .78): s.P(lambda x, y, Z, z=z: soft([np.abs(rad(x, y) - TR - .016) - .007, np.abs(Z - z) - .022], .005), iro, (-TR - .04, TR + .04, -TR - .04, TR + .04, z - .035, z + .035), .002)
    for z in (.16, .48, .78): s.box((.70, -.735, z - .03), (.07, .05, .06), iro, .010)   # where each hoop is bolted
    r = p.part('TubRim', 3600, vox=.0062); NR = 14; ar = lambda x, y: np.arctan2(y, x) / tau * NR
    def rim(x, y, z): a = ar(x, y); j = (.5 - np.abs(a % 1 - .5)) * tau * TR / NR; return soft([np.abs(rad(x, y) - TR + .005) - .088, np.abs(z - TH - .012) - .016], .014) + .016 * (1 - ss(j, 0, .010))
    def rc(x, y, z): a = np.floor(ar(x, y)) % NR; return woody(pick((CEDE, 0xCB9A62, 0xDEB280), hash2(a, 7.0)), np.arctan2(y, x) * TR, rad(x, y), a * .3, .6)
    r.P(rim, rc, (-TR - .10, TR + .10, -TR - .10, TR + .10, TH - .03, TH + .06), .002)
    for a0, w, h in ((20, .34, .055), (62, .20, .04), (-38, .26, .05), (150, .16, .035)):   # snow left on the rim, away from the stove and the steps
        a = math.radians(a0); pat(r, (math.cos(a) * (TR + .01), math.sin(a) * (TR + .01), TH + .034), (.075 if abs(math.cos(a)) > .7 else w * .7, w * .7 if abs(math.cos(a)) > .7 else .075, h))
    e = p.part('TubSteps', 3800, vox=.006)
    for i, (z, y) in enumerate(((.30, -1.50), (.60, -1.22))):
        for k in (0, 1): e.box((0, y - .068 + k * .136, z - .045), (.92, .128, .045), cedar(0, CED if (i + k) % 2 else CEDE), .012)
        for g in (-1, 1): e.box((g * .40, y, 0), (.065, .24, z - .045), cedar(2, CED2), .012)
    e.box((0, -1.135, .30), (.80, .030, .25), cedar(0, CED2), .008); e.box((0, -1.415, .02), (.80, .030, .23), cedar(0, CED2), .008)
    for q, z in ((-1.56, 1.02), (-1.08, 1.50)): e.box((-.47, q, -.04), (.065, .065, z + .04), cedar(2), .016)
    e.line([(-.47, -1.72, .98), (-.47, -1.56, 1.06), (-.47, -1.08, 1.54), (-.47, -.94, 1.60)], .034, cedar(1, CEDE))
    pat(e, (.28, -1.53, .306), (.13, .07, .028)); pat(e, (-.20, -1.18, .604), (.11, .055, .022))
    v = p.part('TubStoveBody', 4200, vox=.0055); SX, SY = 0, 1.44
    v.lathe(turned([(0, .14), (.24, .14), (.275, .20), (.285, .50), (.270, .80), (.20, .88), (0, .90)]), iro, (SX, SY, 0), .008)
    for z in (.24, .76): v.torus((SX, SY, z), .284, .014, iro)
    for a in (45, 135, 225, 315): c_, s_ = math.cos(math.radians(a)), math.sin(math.radians(a)); v.line([(SX + .19 * c_, SY + .19 * s_, .18), (SX + .25 * c_, SY + .25 * s_, .09), (SX + .27 * c_, SY + .27 * s_, -.03)], .026, iro)
    def mouth(x, y, z): u, w = np.abs(x - SX), np.abs(z - .47); return soft([np.maximum(np.maximum(u - .155, w - .175), .125 - np.maximum(u, w - .020)), np.abs(y - SY - .290) - .055], .008)   # the door's frame, open in the middle
    v.P(mouth, iro, (SX - .17, SX + .17, SY + .22, SY + .36, .28, .66), .004)
    v.cyl((SX, SY, .86), .072, 1.66, iro, .004)
    for z in (1.30, 1.92): v.torus((SX, SY, z), .074, .010, iro)
    v.lathe([(0, 2.60), (.140, 2.60), (.062, 2.68), (0, 2.69)], iro, (SX, SY, 0), .008)
    for a in (0, 120, 240): c_, s_ = math.cos(math.radians(a)), math.sin(math.radians(a)); v.rod((SX + .060 * c_, SY + .060 * s_, 2.49), (SX + .085 * c_, SY + .085 * s_, 2.61), .009, iro)
    for x, z in ((-.13, .30), (.13, .66)): v.rod((x, TR - .03, z), (x, SY - .20, z), .034, cop); v.torus((x, TR + .035, z), .040, .013, cop, axis=1)   # cold water out below, hot water in above
    f = p.part('TubFire', 120, vox=.004, mat='TubFire'); f.box((SX, SY + .290, .33), (.25, .014, .28), lambda x, y, z: mix(paint(len(x), 0xFFC878), 0xE8763E, .7 * ss(noise(x, y, z, 24), 0, 1)), .003)
    hinge = ('TubDoor', (SX - .150, SY + .355, .47)); g = p.part('TubDoorLeaf', 900, vox=.004, pivot=hinge)   # the game swings it open for a log
    g.P(lambda x, y, z: soft([np.abs(x - SX) - .140, np.abs(z - .47) - .160, np.abs(y - SY - .366) - .010, -np.minimum.reduce([np.maximum(np.abs(x - SX + .075 - k * .050) - .014, np.abs(z - .47) - .090) for k in range(4)])], .003), iro, (SX - .145, SX + .145, SY + .35, SY + .38, .305, .635), .002)
    for z in (.36, .58): g.rod((SX - .152, SY + .366, z - .028), (SX - .152, SY + .366, z + .028), .014, iro)
    g.line([(SX + .115, SY + .375, .42), (SX + .115, SY + .415, .43), (SX + .115, SY + .415, .51), (SX + .115, SY + .375, .52)], .010, cop)
    o = p.part('TubThings', 4600, vox=.0048); PX, PY = .74, -1.22
    o.box((PX, PY, -.05), (.085, .085, 2.05), grain(OAKY, OAKY_D, 2, 60, .6), .018); o.box((PX - .15, PY, 1.84), (.40, .060, .060), grain(OAKY, OAKY_D, 0, 60, .6), .014); o.rod((PX - .02, PY, 1.62), (PX - .20, PY, 1.85), .022, grain(OAKY, OAKY_D, 0, 60, .6))
    o.line([(PX - .29, PY, 1.85), (PX - .29, PY, 1.79), (PX - .275, PY, 1.765), (PX - .30, PY, 1.75)], .009, iro); pat(o, (PX - .10, PY, 1.905), (.20, .038, .026))
    BX, BY = 1.16, -.86   # a stool with two rolled towels and one folded, and a bucket
    o.box((BX, BY, .395), (.42, .32, .045), cedar(0, CEDE), .016); [o.rod((BX + g * .15, BY + h * .10, .40), (BX + g * .18, BY + h * .13, -.03), .024, cedar(2, CED2)) for g in (-1, 1) for h in (-1, 1)]
    towel = lambda a, b: (lambda x, y, z: mix(lumpy(a, b, .4, 60)(x, y, z), 0xF6EFE0, .8 * (np.abs(np.abs(x - BX) - .115) < .014)))
    o.P(lambda x, y, z: rbox(x, y, z, (BX, BY, .470), (.170, .115, .034), .028) - .003 * noise(x, y, z, 50) + .006 * np.exp(-((z - .470) / .006) ** 2), towel(0xB4543C, 0x8A3A2A), (BX - .18, BX + .18, BY - .125, BY + .125, .43, .51), .002)
    for k, (a, b) in enumerate(((0xEFE3CC, 0xCDBB9A), (0x6F8F86, 0x4E6C64))):
        yy = BY - .055 + k * .112; o.P(lambda x, y, z, yy=yy: smax(np.hypot(y - yy, z - .556) - .052 + .004 * (np.sin(np.hypot(y - yy, z - .556) * 420) > .2) * (np.abs(x - BX) > .14) - .002 * noise(x, y, z, 60), np.abs(x - BX) - .150, .012), towel(a, b), (BX - .16, BX + .16, yy - .06, yy + .06, .50, .62), .001)
    bk = (1.06, -1.22, 0); o.lathe([(0, 0), (.110, 0), (.140, .230), (.124, .230), (.100, .024), (0, .022)], lambda x, y, z: mix(cedar(2, CED2)(x, y, z), 0x4E2F1A, .6 * (np.abs((np.arctan2(y - bk[1], x - bk[0]) / tau * 14) % 1 - .5) > .45)), bk, .004)
    for z, q in ((.05, .121), (.175, .137)): o.torus((bk[0], bk[1], z), q, .007, iro)
    o.line([(bk[0] - .13, bk[1], .215), (bk[0] - .10, bk[1], .33), (bk[0], bk[1], .375), (bk[0] + .10, bk[1], .33), (bk[0] + .13, bk[1], .215)], .009, iro)
    for a0, r_, sx, sy in ((35, .30, 1, 1.3), (-25, .24, .9, 1.2), (150, .30, 1, 1.3), (205, .26, 1, 1.2), (60, .22, 1.2, .9)): a = math.radians(a0); drift(o, math.cos(a) * (TR + .05), math.sin(a) * (TR + .05), r_, sx, sy, .42)
    p.node('TubWater', (0, 0, TW)); p.node('TubSeat', (-.62, 0, 0)); p.node('TubStep', (0, -1.95, 0)); p.node('TubStove', (SX, SY + .36, .47)); p.node('TubSmoke', (SX, SY, 2.72)); p.node('TubLamp', (PX - .29, PY, 1.75))


# a guest's towel round the neck in the tub (tub_guests.gd): the nape at the origin, the front to -Y, its ends down the chest
@prop('tubtowel', 'Prop_tubtowel', .004)
def tubtowel(p):
    half = [(0, .125, .035), (.060, .112, .040), (.110, .070, .040), (.140, .010, .020), (.140, -.060, -.020), (.122, -.120, -.090), (.108, -.150, -.170), (.100, -.160, -.245)]
    way = np.array([(-x, y, z) for x, y, z in half[:0:-1]] + half); t0 = np.linspace(0, 1, len(way)); tt = np.linspace(0, 1, 90)
    for _ in range(1): C = np.stack([np.interp(tt, t0, way[:, i]) for i in range(3)], 1)
    k = np.ones(9) / 9; C = np.stack([np.convolve(np.pad(C[:, i], 4, mode='edge'), k, 'valid') for i in range(3)], 1)
    N = C - np.array((0, -.01, -.16)); N /= np.linalg.norm(N, axis=1)[:, None]; S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); S -= S[-1] / 2; L = S[-1]
    def near(x, y, z):
        q = np.stack([x, y, z], -1); d = np.full(x.shape, 1e9); i = np.zeros(x.shape, int)
        for j in range(len(C)): e = ((q - C[j]) ** 2).sum(-1); i = np.where(e < d, j, i); d = np.minimum(d, e)
        v = q - C[i]; n = (v * N[i]).sum(-1); return n, np.linalg.norm(v - n[..., None] * N[i], axis=-1), S[i]
    def cloth(x, y, z): n, w, s_ = near(x, y, z); return soft([np.abs(n - .006 * np.sin(w * 46 + s_ * 9)) - .013, w - .052 - .004 * np.sin(s_ * 31)], .012) - .0022 * noise(x, y, z, 70)
    def col(x, y, z): n, w, s_ = near(x, y, z); return mix(lumpy(0xEFE3CC, 0xD3C2A2, .4, 60)(x, y, z), 0xB4543C, .9 * ((np.abs(np.abs(s_) - L + .060) < .011) | (np.abs(np.abs(s_) - L + .032) < .005)))
    p.part('TubTowel', 1400, vox=.004).P(cloth, col, (-.22, .22, -.24, .20, -.32, .09), .0015)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: build(k)
