"""
The yard round the mountain inn in clay (Christian's wish list, "Remodel in clay", the Yard row): fence and gate, porch rocker, boot mat, wind chimes,
doghouse, signpost, path stones, boulders, shrubs, fallen branches, barrel sauna, fire pit, wood sled. Each stands in for the 1.0 model of the same name:
same origin, same size, the same names on the parts the game moves or looks for.

  blender.exe -b --factory-startup --python blender/build_clay_outside.py -- <set>[,<set>] [--out <dir>] [--only Prop_rocker] [--preview <png>]

Sets: fence, porch, stones, sauna. One glb and one map each, godot/assets/models/clay_<set>.glb; the build itself is build_clay_props.py's.
The snow on the fence is a mesh of its own (material FenceSnow): winter.gd heaps it up as the night goes on.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
from clay_rock import boulders
from clay_front import soft, hash2, pick, snowcap, slope, mixhex
RES.update(fence=1024, porch=2048, stones=2048, sauna=2048)
FW, FWD, FEND = 0x7A553A, 0x4E3423, 0xB9875A          # the fence's weathered pine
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
        a = np.arctan2(y, x); r = np.hypot(x - .006 * np.sin(z * 4), y - .005 * np.sin(z * 5 + 1)); q = .073 - .007 * z + .0045 * np.abs(np.sin(a * 3.5 + .6 * np.sin(z * 5))) - .003 * noise(x, y, z, 16)
        return smax(smax(r - q, z - T, .008), (r + z - T - .048) * .7071, .006)
    kn = lambda x, y, z: np.min([np.sqrt(((np.arctan2(y, x) - a + pi) % tau - pi) ** 2 * .0053 + ((z - h) / 1.5) ** 2) for a, h in ((.6, .32), (-2.88, .66), (2.0, .84))], 0)
    def col(x, y, z): q = mix(grain(FW, FWD, 2, 70, .7)(x, y, z), 0x3A251A, .8 * (1 - ss(kn(x, y, z), .008, .017))); return mix2(q, rings(x, y, FEND, 0x855B38, .013, R=.07), z > T - .030)
    c.P(d, of(col, 'wood', 2), (-.09, .09, -.09, .09, -.06, T + .004))
    own_snow(p, 'FencePostSnow', 220, lambda s: [pat(s, (.002, -.002, .998), (.082, .080, .038)), pat(s, (.036, -.030, .985), (.036, .034, .036))])
RAIL = 1.8   # yard_fence.gd RAIL: how long the rail is; each is stretched a little to its gap
@prop('fence', 'Prop_fencerail', .0042)
def fencerail(p):   # split pine, lying along X, its ends sawn
    c = p.part('FenceRail', 220); H = RAIL / 2
    def d(x, y, z): a = np.arctan2(z, y); r = np.hypot(y - .006 * np.sin(x * 4 + 1), z); return smax(r - .043 - .004 * np.abs(np.sin(a * 2.5 + .5 * np.sin(x * 3))) + .0030 * noise(x, y, z, 15), np.abs(x) - H, .008)
    c.P(d, of(lambda x, y, z: mix2(grain(FW, FWD, 0, 70, .7)(x, y, z), rings(y, z, FEND, 0x855B38, .011, R=.045), np.abs(x) > H - .006), 'wood', 0), (-H, H, -.06, .06, -.06, .06))
    own_snow(p, 'FenceRailSnow', 140, lambda s: s.P(lambda x, y, z: smax(np.hypot(y / 1.05, (z - .037) / .62) - .031 - .007 * np.sin(x * 9 + 1) - .004 * np.sin(x * 23), np.abs(x) - H + .05 + .02 * np.sin(y * 60), .02), snow(), (-H + .02, H - .02, -.05, .05, .005, .07)))
def mini_wreath(c, r, seed=3):   # facing -Y, its middle on the origin
    rng = np.random.default_rng(seed); c.torus((0, 0, 0), r, .022, PINE_D, axis=1)
    for i in range(84):
        a = i * tau / 84; e = a + rng.uniform(.5, 1.2) * (1 if i % 2 else -1); q = rng.uniform(.030, .048); s = (r * math.cos(a), -.008, r * math.sin(a)); c.rod(s, (s[0] + q * math.cos(e), -.008 - rng.uniform(.004, .030), s[2] + q * math.sin(e)), .0085, (PINE, PINE_D, 0x55825A)[i % 3], .0036, k=.002)
    for i in range(7): a = i * tau / 7 + .3; c.ball((r * math.cos(a), -.032, r * math.sin(a)), .0115, 0xC2362C)
    for g in (-1, 1): c.torus((g * .034, -.040, -r + .004), .023, .0095, RED, axis=1); c.line([(g * .006, -.040, -r), (g * .022, -.042, -r - .035), (g * .034, -.038, -r - .080)], .010, RED, .013)
    c.ball((0, -.046, -r + .004), .016, RED)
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
    with b.at((0, y - .010, .735), ay=-2): b.box((0, 0, -.046), (.31, .026, .092), tr, .012); b.PRINTED = True; b.text('REX', (0, -.013, 0), .060, 0x4A2C1A, .006)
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


# ================================================================ stones, bushes, the fire pit
FLAGS = [(-.300, -2.477, .155, .23), (.184, -2.433, .272, .25), (-.357, -1.982, .135, .175), (-.039, -2.008, .170, .178), (.318, -1.971, .160, .174), (.012, -1.548, .415, .19), (-.202, -1.047, .258, .235), (.282, -1.062, .192, .25), (-.201, -.467, .285, .26),
         (.284, -.413, .172, .174), (-.297, -.013, .145, .148), (.009, -.047, .134, .135), (.307, -.025, .146, .145), (-.199, .365, .280, .205), (.286, .414, .174, .153), (-.308, .829, .157, .173), (.176, .849, .283, .178), (.046, 1.271, .440, .255), (-.299, 1.775, .160, .182),
         (.185, 1.753, .276, .168), (.215, 2.223, .273, .195), (-.270, 2.273, .181, .130), (-.278, 2.716, .190, .232), (.206, 2.721, .260, .232)]   # x, z in the game's sense, half sizes: where 1.0's stones lay
SLATE = (0xA4A6B0, 0xB2AEA6, 0x8E929D, 0xBAB2A8, 0x9FA3AD, 0x8D8B90, 0xB9B9BE, 0xAA9D90)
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
def seat(p, name, at, k):   # a round sawn from the same old pine as the chopping stump, sat smooth. The night's snow lies on it by itself (bonfire.gd)
    X, Y = at; T, R = .43, .205; c = p.part(name, 620, vox=.0052); roots = [(b + k, .055) for b in (.5, 2.6, 4.4)]
    def d(x, y, z): x, y = x - X, y - Y; a = np.arctan2(y, x); r = np.hypot(x, y); low = ss(.14 - z, 0, .15); e = r - R - low * (.018 + sum(L * np.exp(-(np.angle(np.exp(1j * (a - b))) / .32) ** 2) for b, L in roots)) + .011 * ss(np.sin(a * 15 + k + 1.2 * np.sin(z * 11)), .1, .9) - .004 * noise(x, y, z, 9); return smax(e * .9, z - T + .012 * (1 - np.clip(r / R, 0, 1) ** 2), .012)
    c.P(d, lambda x, y, z: mix2(bark_tone('', z, x - X, y - Y), rings(x - X, y - Y, 0xCF9F66, 0x99693A, .024, ((.4 + k, .9), (2.9 + k, .75)), R), (z > T - .022) & (np.hypot(x - X, y - Y) < R - .018)), (X - .30, X + .30, Y - .30, Y + .30, -.02, T))
    a = math.atan2(Y, X); [drift(c, X + math.cos(b) * .24, Y + math.sin(b) * .24, .11, 1.0, 1.0, .42) for b in (a + 2.4, a + 3.3, a + .3)]
@prop('stones', 'Prop_firepit', .0052)
def firepit(p):   # two courses of fieldstone, a teepee of logs over old ash, spare wood; three rounds to sit on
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
    for k in range(3): a = math.radians(120 + k * 120); seat(p, 'PitSeat%d' % k, (math.cos(a) * 1.5, math.sin(a) * 1.5), k)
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
    with b.at((.74, YF - .052, 1.55), ay=-2): b.box((0, 0, -.074), (.52, .036, .148), grain(LITE, LITE_D, 0, 60, .5), .016); b.PRINTED = True; b.text('SAUNA', (0, -.018, 0), .084, 0x3A2114, .007); [b.ball((q, -.019, .045), .009, iron) for q in (-.232, .232)]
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


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: build(k)
