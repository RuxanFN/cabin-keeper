"""
The church's inside in clay: the vestibule, the ribbed vault on its white columns, stained glass in oak, pews with their
hymnals, the chancel with pulpit, lectern and altar, side altars, hanging lanterns and the rack of votive candles. The layout
and measurements are the ones the plain one had (church.py keeps the walls' and ceilings' colliders); see clay_shop.py, clay_room.py.
    blender -b --factory-startup --python blender/build_church_inside.py -- [--out dir] [--preview prefix --only a,b --views nave]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
import build_church as B   # its stained glass

FL, PL, IX, IY0, IY1, CX, CZ, VZ, VR = .8, 1.14, 5.28, 3.62, 21.18, 3.55, 4.5, 5.8, 4.0   # the floor, the chancel's floor, the nave, the columns' line and top, the vault's spring and rise
PY, AW, AY, AH, DZ = 18.0, 2.2, 23.78, 6.46, 1.32                                            # the chancel's edge; the apse's half width, back wall, ceiling, dais
COLY = [4.8 + 2.4 * k for k in range(7)]; WINY = [6.0 + 2.4 * k for k in range(5)]
WHITE, WHITE2, PLA, PLA2, OAK, OAK2, RED, RED2, GOLD, GOLD2, BLUE = 0xF6F1E6, 0xD9CFBC, 0xF1E8D6, 0xDCCDB0, 0x8A5A36, 0x54321E, 0x9A2A2E, 0x6A181E, 0xD9A83E, 0x9C6E22, 0x33487E
SHOP = Shop('ChurchIn'); piece, glows = SHOP.piece, SHOP.glows
white, gold, red = wood(WHITE, WHITE2, 5, .35), wood(GOLD, GOLD2, 14, .5), wood(RED, RED2, 6, .45)
oak = lambda ax=0: grain(OAK, OAK2, ax, 26, .5)
sides = lambda ys, x=IX: [(g * x, y, 0, -90 * g) for g in (-1, 1) for y in ys]   # against the side walls, facing in

# ---------------------------------------------------------------- the floor and the carpets
Room(SHOP, IX, IY0, PY, FL, VZ, []).planks((0xA87848, 0x9A6A3E, 0xB48552), 0x6A4426, 36, 8)
Room(SHOP, 1.58, .20, IY0 + .02, FL, 3.82, []).planks((0xA87848, 0x9A6A3E, 0xB48552), 0x6A4426, 11, 2, 'v_')
def carpet(c, w, L, ends=False):
    def col(x, y, z):
        e = w / 2 - np.abs(x); e = np.minimum(e, L / 2 - np.abs(y)) if ends else e; q = red(x, y, z); q = np.where(((e > .07) & (e < .10))[:, None], rgb(GOLD), q)
        return np.where(((np.abs(np.abs(x) / .13 + np.abs((y / .6 + .5) % 1 - .5) * .6 / .13) < .55) & (e > .2))[:, None], mix(q, GOLD, .75), q)
    c.P(lambda x, y, z: soft([np.abs(x) - w / 2 + .010, np.abs(y) - L / 2 + (.010 if ends else -.02), np.abs(z - .008) - .002], .010) + .0015 * noise(x, y, z, 14), col, (-w / 2, w / 2, -L / 2, L / 2, -.006, .022), .003)
@piece('runner', 2.6, 260, *[(0, 4.8 + 2.4 * k, FL, 0) for k in range(6)], hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c): carpet(c, 1.6, 2.4)
@piece('runner_across', 7.5, 260, (0, 17.12, FL + .006, 90), hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c): carpet(c, 1.16, 7.4, True)
@piece('runner_vest', 3.2, 260, (0, 1.95, FL, 0), hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c): carpet(c, 1.4, 3.2, True)

# ---------------------------------------------------------------- the walls
def nave_wall(c, L):
    beading(c, L, FL, 1.10, OAK, OAK2); plastering(c, L, FL + 1.08, VZ, PLA, PLA2); c.box((0, -.03, VZ - .16), (L, .10, .14), white, .035)
    for g in (-1, 1): c.P(lambda x, y, z, g=g: np.maximum(soft([np.abs(x - g * L / 2) - .07, np.abs(y) - .035, np.maximum(FL + 1.12 - z, z - VZ + .1)], .02), np.abs(x) - L / 2), white, (g * L / 2 - .1, g * L / 2 + .1, -.06, .03, FL + 1.1, VZ), .006)   # half a pilaster at each end
back = lambda x, y, z, n: y > -.002
for n, L, ys in (('wall', 2.4, WINY), ('wall_end', 2.19, (17.895, 20.085)), ('wall_front', 1.18, (4.21,))):
    piece(n, 4.6, 1700 if L > 2 else 900, *sides(ys), vox=.0026, hide=back)(lambda c, L=L: nave_wall(c, L))
nave = lambda x, z: np.minimum(np.maximum(np.abs(x) - IX, z - VZ), np.maximum(ptd(x, z - VZ, 3.71, VR), VZ - .1 - z))   # what the nave's end walls show
@piece('front', 10.6, 1300, (0, IY0, 0, 180), vox=.0026, hide=back)
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(-y - .02 - .005 * noise(x, y * 0, z, 3), y - .14), nave(x, z)), np.maximum(np.minimum(1.0 - np.abs(x), 3.7 - z), FL + 1.08 - z)), shade(PLA, PLA2, 2.4, .45), (-IX, IX, -.035, .15, FL, VZ + VR), .004)
@piece('back', 10.6, 2400, (0, IY1, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > .30)
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(-y - .02 - .005 * noise(x, y * 0, z, 3), y - .33), nave(x, z)), np.maximum(-ptd(x, z - FL - 4.2, AW, 1.4), np.minimum(FL + 1.08 - z, np.abs(x) - AW - .25))), shade(PLA, PLA2, 2.4, .45), (-IX, IX, -.035, .35, FL, VZ + VR), .004)
@piece('wains_front', 2.3, 800, *[(g * u, IY0, 0, 180) for g in (-1, 1) for u in (2.17, 4.24)], hide=back)
def _(c): beading(c, 2.07, FL, 1.10, OAK, OAK2)
@piece('wains_back', 3.2, 900, *[(g * 3.84, IY1, 0, 0) for g in (-1, 1)], hide=back)
def _(c): beading(c, 2.86, FL, 1.10, OAK, OAK2)
@piece('apse_arch', 6.4, 2000, (0, IY1, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > .02)
def _(c):   # the wood round the apse's opening, a gilt line in it
    q = lambda x, z: ptd(x, z - FL - 4.2, AW, 1.4); c.P(lambda x, y, z: np.maximum(soft([np.abs(q(x, z) - .10) - .09, np.abs(y + .03) - .05], .03), PL - z), oak(2), (-AW - .3, AW + .3, -.13, .04, PL, 6.8), .006); c.P(lambda x, y, z: np.maximum(np.hypot(q(x, z) - .10, y + .105) - .022, PL + .3 - z), gold, (-AW - .3, AW + .3, -.14, -.07, PL, 6.7), .004)
    for g in (-1, 1): c.box((g * (AW + .10), -.05, PL), (.30, .16, .32), oak(2), .03); c.box((g * (AW + .10), -.05, FL + 4.10), (.30, .17, .15), oak(0), .03)
@piece('casing', 3.4, 1800, (0, IY0, 0, 180))
def _(c):   # the doorway between the vestibule and the nave, both faces and its lining
    for g in (-1, 1): c.box((g * 1.0, .11, FL), (.05, .26, 2.9), oak(2), .015); [c.box((g * 1.07, y, FL), (.15, .08, 2.95), oak(2), .025) for y in (-.03, .25)]
    c.box((0, .11, FL + 2.88), (2.05, .26, .05), oak(0), .015); [c.box((0, y, FL + 2.88), (2.34, .09, .17), oak(0), .03) for y in (-.035, .255)]; c.box((0, -.05, FL + 3.04), (2.46, .14, .06), oak(0), .02)
    c.box((0, -.045, FL + 3.25), (2.1, .05, .30), wood(OAK2, 0x38200F), .03); c.text('PEACE BE WITH YOU', (0, -.072, FL + 3.40), .125, GOLD, .012, 'slab')
@piece('wreath', 1.8, 2200, (0, IY0 + .03, FL + 4.05, 180))
def _(c): leaf_wreath(c, .30, 4)
# the vestibule
vend = lambda a, top: (lambda x, z: np.minimum(a - np.abs(x), top - z))
def vest(c, L, cut=None): beading(c, L, FL, 1.10, OAK, OAK2, cut=cut); plastering(c, L, FL + 1.08, 3.80, PLA, PLA2, cut, False); c.box((0, -.03, 3.70), (L, .09, .10), white, .03)
piece('vest_side', 3.5, 1300, (-1.58, 1.81, 0, 90), (1.58, 1.81, 0, -90), hide=back)(lambda c: vest(c, 3.18))
piece('vest_front', 3.5, 900, (0, .22, 0, 180), hide=back)(lambda c: vest(c, 3.16, vend(.94, 3.40)))
piece('vest_back', 3.5, 900, (0, 3.40, 0, 0), hide=back)(lambda c: vest(c, 3.16, vend(1.0, 3.70)))
@piece('ceiling_vest', 3.6, 500, (0, 1.81, 3.80, 0), hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 1.6, np.abs(y) - 1.6), np.abs(z) - .012 + .010 * (1 - ss(.15 - np.abs(x / .3 % 1 - .5) * .3, .003, .014))), white, (-1.6, 1.6, -1.6, 1.6, -.02, .02), .004)
@piece('hooks', 1.6, 2200, (-1.56, 2.45, 0, 90))
def _(c):   # new: coats left on their hooks
    c.box((0, -.03, FL + 1.55), (1.1, .035, .13), oak(0), .012)
    for x in (-.42, -.14, .14, .42): c.line([(x, -.04, FL + 1.61), (x, -.11, FL + 1.58), (x, -.12, FL + 1.65)], .010, BRASS)
    for x, q, q2, h in ((-.42, 0x3F5E7E, 0x2A4056, .84), (.14, 0xA8483A, 0x7A3026, .72)): c.P(lambda X, Y, Z, x=x, h=h: soft([np.abs(X - x) - .06 - .10 * ss(FL + 1.60 - Z, 0, h), np.abs(Y + .10) - .03 - .010 * np.sin((X - x) * 60), np.abs(Z - FL - 1.60 + h / 2) - h / 2 + .04], .035), wood(q, q2, 9, .5), (x - .24, x + .24, -.19, -.02, FL + 1.55 - h, FL + 1.66), .008); [c.ball((x, -.175, FL + 1.35 - .16 * k), .013, CREAM, .002) for k in range(3)]
    c.line([(.42, -.13, FL + 1.62), (.36, -.12, FL + 1.35), (.38, -.12, FL + 1.02)], .032, 0xE0B04A, n=5); c.line([(.42, -.13, FL + 1.62), (.48, -.12, FL + 1.40), (.47, -.12, FL + 1.16)], .032, 0xE0B04A, n=5)
@piece('leaflets', 1.4, 1500, (1.36, 2.75, FL, -90))
def _(c):   # new: this week's leaflets on a narrow table, a collection box
    c.box((0, 0, .78), (.80, .34, .045), oak(0), .015); [c.box((x, y, 0), (.05, .05, .78), oak(2), .012) for x in (-.35, .35) for y in (-.12, .12)]; c.box((0, 0, .68), (.72, .26, .10), oak(0), .01)
    for x, q in ((-.26, CREAM), (-.06, 0xE6D4A0)): [c.box((x + .004 * (k % 3), 0, .826 + .010 * k), (.16, .22, .010), q, .002) for k in range(5)]; c.box((x, -.03, .877), (.09, .006, .004), RED, .001); c.box((x, .02, .877), (.09, .05, .004), 0x7A8A9A, .001)
    c.box((.22, .02, .825), (.20, .18, .17), oak(0), .015); c.box((.22, .02, .993), (.09, .014, .006), INK, .002); c.text('ALMS', (.22, -.072, .91), .036, GOLD, .006, 'slab')

# ---------------------------------------------------------------- stained glass in oak
def stained(name, w, h, r, places, tris, mz, mr):
    f = B.panes(w, h, r, mz, mr)
    @piece(name, 2.7, tris, *places, hide=back)
    def _(c):
        c.slab(B.arch(w, h, r), .04, B.LEAD, (0, -.03, 0), .01); P, Q = np.asarray(B.arch(w + .02, h, r)), np.asarray(B.arch(w + .30, h, r + .18))
        c.P(lambda x, y, z: smax(np.maximum(poly2(x, z + .06, Q), -poly2(x, z, P)), np.abs(y + .04) - .055, .025), oak(2), (-w / 2 - .2, w / 2 + .2, -.11, .02, -.08, h + r + .16), .005); c.box((0, -.08, -.13), (w + .46, .20, .075), oak(0), .025)
    for i, (n, q) in enumerate((('Red', 0xD9382E), ('Blue', 0x2E5CC8), ('Gold', 0xF0B83A), ('Green', 0x37A05A))):
        @glows('ChurchGlass' + n, q, .9, 2.7, 700, *places)
        def _(c, i=i): c.P(lambda x, y, z: np.maximum(np.where(f(x, z)[1] == i, f(x, z)[0], .05) - .004, np.abs(y + .053) - .012), 0, (-w / 2, w / 2, -.075, -.03, 0, h + r), .004)
stained('window', B.WW, B.WS, B.WR, [(x, y, B.WB, a) for x, y, _, a in sides(WINY, IX - .015)] + [(g * 4.42, IY0 + .015, B.WB, 180) for g in (-1, 1)], 1500, 1.80, .30)

def glass_light(path, N=512):   # what the sun throws through a nave window: the panes' colours, their leads' shadows gone soft; the window fills the picture's height (church.gd shines it in)
    f = B.panes(B.WW, B.WS, B.WR, 1.80, .30); H = B.WS + B.WR; g = (np.arange(N) + .5) / N * H * 1.08 - H * .04; x, z = np.meshgrid(g - H / 2, g); d, i = f(x.ravel(), z.ravel())
    p = np.stack([rgb(q) for q in (0xD9382E, 0x2E5CC8, 0xF0B83A, 0x37A05A)])[i] * ss(-d, -.012, .016)[:, None]; px = np.ones((N * N, 4), np.float32); px[:, :3] = p ** (1 / 2.2)
    im = bpy.data.images.new('light', N, N); im.pixels.foreach_set(px.ravel()); im.filepath_raw = path; im.file_format = 'PNG'; im.save()
# ---------------------------------------------------------------- columns, arches, vault
@piece('column', 3.9, 1000, *[(g * CX, y, FL, 0) for g in (-1, 1) for y in COLY], vox=.0026)
def _(c):
    H = CZ - FL; c.box((0, 0, 0), (.56, .56, .13), white, .03); c.lathe([(0, .10), (.23, .12), (.24, .19), (.18, .26), (.19, .30), (.15, .36), (.135, H - .60), (.15, H - .50), (.17, H - .40), (.24, H - .18), (0, H - .18)], white, r=.012, ribs=16, rib=.007); c.box((0, 0, H - .19), (.54, .54, .19), white, .035)
    c.torus((0, 0, H - .52), .155, .026, gold); c.torus((0, 0, .33), .170, .020, gold)
    for k in range(8): a = k * tau / 8; c.line([(.15 * math.cos(a), .15 * math.sin(a), H - .47), (.21 * math.cos(a), .21 * math.sin(a), H - .30), (.27 * math.cos(a), .27 * math.sin(a), H - .24)], .030, white, .022, n=3)
def arcade(name, L, u0, u1, places):   # the wall over two columns, a pointed arch in it from u0 to u1
    a, m, h = (u1 - u0) / 2, (u0 + u1) / 2, min(1.05, (u1 - u0) * .55)
    @piece(name, 3, 900 if L > 2 else 600, *places, vox=.0026)
    def _(c): q = lambda x, z: ptd(x - m, z - CZ, a, h); c.P(lambda x, y, z: np.maximum(np.maximum(smax(np.abs(y) - .16 - .035 * (1 - ss(q(x, z), .09, .11)), -q(x, z), .02), np.abs(x) - L / 2), np.maximum(CZ - z, z - VZ - .03)), white, (-L / 2, L / 2, -.21, .21, CZ, VZ + .03), .005)
arcade('arch', 2.4, -.94, .94, [(g * CX, y, 0, 90) for g in (-1, 1) for y in WINY + [18.0]])
arcade('arch_front', 1.18, -.59, .33, [(g * CX, 4.21, 0, 90) for g in (-1, 1)]); arcade('arch_back', 1.98, -.73, .99, [(g * CX, 20.19, 0, 90) for g in (-1, 1)])
under = lambda x, y, z, n: n[:, 2] > .3
def aisle(c, L):
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - .80, np.abs(y) - L / 2 - .012), np.maximum(z - .05, -z - .013 + .010 * (1 - ss(.10 - np.abs(y / .2 % 1 - .5) * .2, .003, .014)))), white, (-.80, .80, -L / 2 - .02, L / 2 + .02, -.02, .06), .004); [c.box((g * .74, 0, -.10), (.10, L, .10), white, .03) for g in (-1, 1)]
    if L > 1: c.box((0, 0, -.14), (1.6, .17, .14), white, .035)
piece('aisle', 2.8, 700, *[(g * 4.495, y, VZ - .02, 0) for g in (-1, 1) for y in COLY], hide=under)(lambda c: aisle(c, 2.4))
piece('aisle_end', 2, 300, *[(g * 4.495, 20.80, VZ - .02, 0) for g in (-1, 1)], hide=under)(lambda c: aisle(c, .8))
def vault(c, L):
    q = lambda x, z: ptd(x, z, 3.71, VR); t = lambda x, z: np.arctan2(z, np.abs(x) + .30)
    c.P(lambda x, y, z: np.maximum(np.abs(q(x, z) - .035) - .035 - .004 * noise(x, y * 0, z, 2), np.maximum(np.abs(y) - L / 2 - .04, -z)), shade(PLA, PLA2, 1.6, .35), (-3.8, 3.8, -L / 2 - .05, L / 2 + .05, 0, 4.1), .004)
    c.box((0, 0, VR - .15), (.17, L, .20), white, .045)
    for a in (.42, .84): c.P(lambda x, y, z, a=a: np.maximum(np.hypot(q(x, z), (t(x, z) - a) * 4.0) - .045, np.abs(y) - L / 2), white, (-3.8, 3.8, -L / 2, L / 2, .5, 3.6), .008)
    if L > 1: c.P(lambda x, y, z: np.maximum(soft([np.abs(q(x, z) + .055) - .075, np.abs(y) - .055], .035), -z), white, (-3.8, 3.8, -.10, .10, 0, 4.05), .008); c.ball((0, 0, VR - .19), (.17, .17, .07), gold, .01); [c.ball((.19 * math.cos(k * tau / 8), .19 * math.sin(k * tau / 8), VR - .15), (.07, .07, .045), gold, .01) for k in range(8)]
out_ = lambda x, y, z, n: (ptd(x, z, 3.71, VR) > .03) | (np.abs(n[:, 1]) > .9) & (np.abs(y) > .2)
piece('vault', 7.6, 1700, *[(0, y, VZ, 0) for y in COLY], vox=.0026, hide=out_)(lambda c: vault(c, 2.4))
piece('vault_end', 7.6, 600, (0, 20.79, VZ, 0), vox=.0026, hide=out_)(lambda c: vault(c, .80))

# ---------------------------------------------------------------- the pews
def pew(c, k):   # the sitter looks to -Y
    L = 2.39; rng = np.random.default_rng(k + 2); c.box((0, 0, FL + .42), (L - .06, .46, .055), oak(0), .02); c.box((0, .46, FL + .60), (L - .08, .14, .028), oak(0), .01); c.box((0, .515, FL + .60), (L - .08, .022, .085), oak(0), .008)
    with c.at((0, .29, FL + .47), ax=-9): c.box((0, 0, 0), (L - .06, .045, .48), oak(0), .018); c.box((0, 0, .46), (L - .04, .085, .065), oak(0), .028); [c.box((-L / 2 + (i + .5) * L / 4, -.018, .07), (L / 4 - .10, .035, .32), oak(0), .015) for i in range(4)]
    c.box((0, -.46, FL + .10), (L - .1, .20, .06), red, .028); [c.box((x, -.46, FL), (.05, .16, .11), oak(2), .01) for x in (-.9, .9)]
    for g in (-1, 1):
        x = g * (L / 2 - .035)
        with c.at((x, 0, FL), az=90): c.slab([(-.30, 0), (.30, 0), (.30, .06), (.27, .10), (.27, .44), (.20, .52), (-.16, .54), (-.22, .90), (-.30, 1.0), (-.40, .97), (-.37, .55), (-.30, .10)][::-1] if 0 else [(-.30, 0), (.30, 0), (.38, .55), (.42, .95), (.34, 1.02), (.25, .95), (.19, .56), (-.18, .53), (-.27, .45), (-.27, .10)], .055, oak(2), (0, 0, 0), .014); c.P(lambda X, Y, Z: soft([np.hypot(X - .33, Z - .95) - .035, np.abs(Y) - .025], .02), oak(2), (.25, .41, -.06, .06, .87, 1.03), .01)
    for i in range(5):
        if rng.random() < .68: x = -.86 + .43 * i + rng.uniform(-.07, .07); q = (0x2C4C7E, 0x7A2A2E, 0x2C4C7E)[int(rng.integers(3))]; c.box((x, .465, FL + .627), (.15, .050, .185), q, .008); c.box((x, .463, FL + .632), (.140, .040, .185), CREAM, .004); c.box((x, .4385, FL + .72), (.07, .006, .012), GOLD, .002)
    if k == 1: c.ball((-.55, .03, FL + .49), (.25, .19, .045), wood(0x4E6E58, 0x35503E, 8, .5), .01); c.ball((.60, .03, FL + .49), (.25, .19, .045), wood(0xB8862E, 0x8A5E1C, 8, .5), .01)
    if k == 2: c.line([(.3, -.05, FL + .50), (.45, .05, FL + .50), (.62, -.02, FL + .50), (.70, -.20, FL + .47), (.70, -.24, FL + .28)], .035, stripes(0xC0392B, CREAM, .08, 0), n=5); c.ball((-.25, .02, FL + .50), (.05, .07, .025), 0x3F6E9A, .02); c.ball((-.20, .0, FL + .50), (.02, .035, .018), 0x3F6E9A, .015)
PEWS = [5.22 + .98 * k for k in range(12)]
for k in range(3): piece('pew%d' % k, 2.8, 1500, *[(g * 2.095, y, 0, 180) for i, (y, g) in enumerate((y, g) for y in PEWS for g in (-1, 1)) if (0, 1, 0, 2, 1, 0, 0)[i % 7] == k], vox=.0027)(lambda c, k=k: pew(c, k))
@piece('sprig', 1, 620, *[(g * .885, y + .02, FL + .80, -90 * g) for g in (-1, 1) for y in PEWS[::2]])
def _(c):   # new: evergreen and a red bow on every other pew's end
    rng = np.random.default_rng(3); c.ball((0, -.02, .02), (.06, .03, .05), GREEN2, .01)
    for i in range(34): a = rng.uniform(math.pi * .9, math.pi * 2.1); q = rng.uniform(.10, .20); c.rod((0, -.03, .02), (q * math.cos(a) * .7, -.03 - rng.uniform(0, .04), .02 + q * math.sin(a)), .013, (GREEN, GREEN2, GREEN3)[i % 3], .005, k=.003)
    for g in (-1, 1): c.ball((g * .05, -.07, .035), (.05, .020, .034), RED, .006); c.rod((g * .01, -.065, .02), (g * .05, -.065, -.12), .015, RED, .020)
    c.ball((0, -.08, .03), .022, RED); [c.ball((x, -.07, z), .013, BERRY) for x, z in ((-.07, -.05), (.06, -.07), (.01, -.10))]

# ---------------------------------------------------------------- the chancel
@piece('chancel', 10.6, 1500, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < -.3)
def _(c):
    def rug(x, y, z): e = np.minimum(IX - np.abs(x), y - PY); return np.where((np.abs(e - .22) < .025)[:, None], rgb(GOLD), red(x, y, z))
    c.box((0, 19.62, FL - .02), (2 * IX, 3.30, .345), rug, .02); c.box((0, 17.85, FL - .02), (2 * IX, .32, .19), oak(0), .025); c.box((0, 17.99, FL + .28), (2 * IX, .10, .065), oak(0), .025); c.box((0, 17.98, FL + .10), (2 * IX, .06, .20), oak(0), .01)
@piece('dais', 5, 900, (0, 0, 0, 0), hide=lambda x, y, z, n: n[:, 2] < -.3)
def _(c): c.box((0, 22.45, FL), (2 * AW + .02, 2.72, .335), red, .012); c.box((0, 23.10, PL - .02), (2 * AW, 1.24, .20), red, .02); c.box((0, 22.49, DZ - .06), (2 * AW, .08, .065), oak(0), .025)
@piece('apse', 5.6, 3600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: np.minimum(AW - np.abs(x), AY - y) < .002)
def _(c):   # oak boards round the altar, a rail, a coffered ceiling
    inn = lambda x, y: np.minimum(AW - np.abs(x), AY - y); u = lambda x, y: np.where(AW - np.abs(x) < AY - y, y, x); j = lambda x, y: .11 - np.abs(u(x, y) / .22 % 1 - .5) * .22; bx = (-AW - .13, AW + .13, 21.28, AY + .13)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(inn(x, y) - .030, -inn(x, y) - .12) + .016 * (1 - ss(j(x, y), .003, .016)), 21.30 - y), np.maximum(PL - .02 - z, z - AH)), lambda x, y, z: mix(mix(oak(2)(x, y, z), OAK2, .4 * hash2(np.floor(u(x, y) / .22), 7)), OAK2, .8 * (1 - ss(j(x, y), .003, .014))), (*bx, PL - .02, AH), .004)
    for z, h, t in ((PL + 1.15, .045, .075), (PL + .08, .08, .06), (AH - .14, .10, .10)): c.P(lambda x, y, zz, z=z, h=h, t=t: np.maximum(soft([inn(x, y) - t + .02, np.abs(zz - z) - h + .02], .02), 21.30 - y), oak(0), (*bx, z - h - .01, z + h + .01), .006)
    c.box((0, 22.54, AH - .05), (2 * AW, 2.5, .04), oak(0), .005); [c.box((x, 22.54, AH - .15), (.12, 2.5, .12), oak(1), .03) for x in (-1.32, -.44, .44, 1.32)]; [c.box((0, y, AH - .15), (2 * AW, .12, .12), oak(0), .03) for y in (21.95, 22.80)]
@piece('rail', 2.8, 2600, *[(g * 2.03, PY + .20, PL, 0) for g in (-1, 1)])
def _(c):
    c.box((0, 0, 0), (2.46, .17, .08), oak(0), .025); c.box((0, 0, .74), (2.50, .15, .075), oak(0), .032)
    for x in np.linspace(-1.08, 1.08, 10): c.lathe([(0, .07), (.030, .08), (.020, .16), (.042, .30), (.022, .46), (.034, .54), (.022, .60), (.034, .745), (0, .745)], white, (x, 0, 0), .006)
    for g in (-1, 1): c.box((g * 1.17, 0, .06), (.10, .13, .70), oak(2), .02); c.ball((g * 1.17, 0, .87), .065, oak(2)); c.box((g * 1.17, 0, .80), (.10, .12, .03), gold, .01)
@piece('pulpit', 2, 3200, (-2.6, 19.3, PL, 0))
def _(c):
    oct_ = lambda x, y: np.max(np.stack([x * math.cos(k * tau / 8 + pi / 8) + y * math.sin(k * tau / 8 + pi / 8) for k in range(8)]), 0)
    prof = np.array([(0, 0), (.24, 0), (.24, .06), (.16, .12), (.16, .28), (.44, .42), (.49, .48), (.47, .54), (.47, 1.14), (.53, 1.20), (.53, 1.28), (.45, 1.28), (.43, 1.10), (0, 1.10)]); c.P(lambda x, y, z: poly2(oct_(x, y), z, prof) - .012, oak(2), (-.62, .62, -.62, .62, -.01, 1.30), .006)
    for k in range(8):
        with c.at((0, 0, 0), az=45 * k): c.slab([(-.115, 0), (.115, 0), (.115, .30), (.06, .41), (0, .47), (-.06, .41), (-.115, .30)], .030, oak(2), (0, -.478, .60), .012); c.box((0, -.545, 1.215), (.40, .012, .028), gold, .004); c.box((0, -.482, .515), (.37, .012, .022), gold, .004)
        a = math.radians(45 * k + 22.5); c.rod((.505 * math.cos(a), .505 * math.sin(a), .55), (.505 * math.cos(a), .505 * math.sin(a), 1.15), .020, gold)
    c.box((0, -.515, .74), (.30, .020, .56), red, .008); c.box((0, -.530, .92), (.030, .010, .22), gold, .003); c.box((0, -.530, 1.045), (.13, .010, .030), gold, .003); c.box((0, -.530, .755), (.30, .010, .025), gold, .003)
    with c.at((0, -.38, 1.29), ax=20): c.box((0, 0, 0), (.42, .30, .028), oak(0), .01); [c.box((g * .095, .0, .028), (.185, .25, .030), CREAM, .010) for g in (-1, 1)]; c.box((.03, -.06, .056), (.018, .20, .004), RED, .001)
@piece('lectern', 1.6, 2000, (2.6, 19.3, PL, 0))
def _(c):
    c.box((0, 0, 0), (.52, .46, .07), oak(0), .025); c.lathe([(0, .06), (.12, .07), (.07, .16), (.09, .50), (.06, .80), (.10, 1.02), (0, 1.02)], oak(2), r=.01); c.torus((0, 0, .80), .062, .016, gold)
    with c.at((0, -.04, 1.05), ax=22): c.box((0, 0, 0), (.62, .46, .04), oak(0), .016); c.box((0, -.225, .02), (.60, .03, .05), oak(0), .01); [c.box((g * .125, .01, .04), (.245, .32, .035), CREAM, .012) for g in (-1, 1)]; c.box((0, .01, .035), (.52, .35, .012), RED, .004); [c.box((g * .125, .11 - .045 * i, .0745), (.17, .010, .002), 0x8A8274, .001) for g in (-1, 1) for i in range(6)]; c.box((.03, -.12, .073), (.022, .22, .004), 0x33487E, .001)
@piece('altar', 2.4, 4200, (0, AY - .70, DZ, 0))
def _(c):
    c.box((0, 0, 0), (1.94, .80, .10), white, .025); c.box((0, 0, .06), (1.84, .74, .92), white, .02); c.box((0, 0, .97), (2.08, .92, .075), white, .025); c.box((0, -.385, .90), (1.86, .03, .045), gold, .01)
    for u in (-.60, 0, .60): c.slab(B.arch(.46, .46, .20), .03, wood(BLUE, 0x22325A), (u, -.365, .20), .01); c.P(lambda x, y, z, u=u: np.maximum(np.abs(poly2(x - u, z - .20, np.asarray(B.arch(.46, .46, .20)))) - .016, np.abs(y + .385) - .018), gold, (u - .27, u + .27, -.41, -.36, .17, .90), .005)
    c.box((0, -.39, .40), (.035, .02, .34), gold, .006); c.box((0, -.39, .58), (.17, .02, .035), gold, .006); [c.ball((u, -.385, .47), (.075, .016, .075), gold, .006) for u in (-.60, .60)]
    c.box((0, -.02, 1.04), (2.12, .60, .022), CREAM, .010); [c.box((g * 1.06, -.02, .66), (.018, .60, .40), CREAM, .008) for g in (-1, 1)]; c.box((0, -.02, 1.052), (.42, .97, .022), red, .010); c.box((0, -.475, .74), (.42, .018, .33), red, .008); c.box((0, -.487, .76), (.42, .010, .025), gold, .003)
    for x in (-.75, -.40, .40, .75): h = .34 - abs(x) * .1; c.lathe([(0, 0), (.065, 0), (.050, .02), (.018, .035), (.026, .08), (.040, .09), (0, .09)], BRASS, (x, .15, 1.062), .004); c.cyl((x, .15, 1.145), .032, h, CREAM, .008)
    c.lathe([(0, 0), (.06, 0), (.02, .03), (.02, .10), (.07, .15), (.075, .24), (.06, .24), (.055, .16), (0, .14)], gold, (.16, .02, 1.075), .004); c.box((-.13, .0, 1.075), (.24, .18, .035), RED2, .008); [c.box((-.13 + g * .055, .0, 1.105), (.105, .16, .018), CREAM, .006) for g in (-1, 1)]
flames = lambda c, P, r=.022: [c.ball(p, (r, r, r * 1.9), 0) for p in P]
@glows('ChurchFlame', 0xFFC860, 4.0, 2.2, 260, (0, AY - .70, DZ, 0))
def _(c): flames(c, [(x, .15, 1.145 + .34 - abs(x) * .1 + .035) for x in (-.75, -.40, .40, .75)])
def spire(c, x, y, z, r, h): c.P(lambda X, Y, Z: smax((np.maximum(np.abs(X - x), np.abs(Y - y)) - r * (1 - (Z - z) / h) - .006) * .9, z - Z, .01), white, (x - r - .01, x + r + .01, y - r - .01, y + r + .01, z, z + h), .006); c.ball((x, y, z + h), .030 + r * .10, gold)
def niche(c, x, y, z, w, h, r): P = np.asarray(B.arch(w, h, r)); c.slab(B.arch(w, h, r), .03, wood(BLUE, 0x22325A, 7), (x, y, z), .01); c.P(lambda X, Y, Z: np.maximum(np.abs(poly2(X - x, Z - z, P)) - .020, np.abs(Y - y + .02) - .025), gold, (x - w / 2 - .03, x + w / 2 + .03, y - .05, y + .01, z - .03, z + h + r + .03), .005)
def angel(c, x, y, z, k=1.0):   # a small white figure with gilt wings
    with c.at((x, y, z)):
        c.lathe([(0, 0), (.115 * k, 0), (.075 * k, .26 * k), (.050 * k, .36 * k), (0, .38 * k)], white, r=.006, ribs=9, rib=.008); c.ball((0, 0, .44 * k), .055 * k, 0xF0D6B8); c.ball((0, .012 * k, .462 * k), (.058 * k, .055 * k, .048 * k), 0xB88444, .008); c.torus((0, .01, .54 * k), .050 * k, .008, gold)
        for g in (-1, 1): c.ball((g * .10 * k, .035, .36 * k), (.055 * k, .018, .13 * k), gold, .01); c.rod((g * .055 * k, -.01, .33 * k), (g * .012, -.075 * k, .30 * k), .022 * k, white)
@piece('reredos', 4.8, 6200, (0, AY - .20, DZ, 0), vox=.0026, hide=lambda x, y, z, n: y > .14)
def _(c):
    c.box((0, 0, 0), (2.42, .30, 1.50), white, .02); c.box((0, -.02, 1.44), (2.52, .36, .08), white, .025); c.box((0, -.165, 1.40), (2.44, .03, .035), gold, .008)
    for x, w, top in ((0, .42, 3.6), (-.88, .3, 2.6), (.88, .3, 2.6)):
        c.box((x, 0, 1.5), (2 * w, .26, top - 1.5), white, .02); c.box((x, -.01, top - .05), (2 * w + .08, .32, .09), white, .03); c.box((x, -.15, top - .08), (2 * w + .04, .03, .035), gold, .008); niche(c, x, -.125, 1.62, 2 * w - .18, top - 2.42, w * .9)
        spire(c, x, 0, top + .03, w * .50, 1.0 if x == 0 else .7)
        for g in (-1, 1): c.box((x + g * w, -.10, 1.5), (.10, .10, top - 1.42), white, .02); spire(c, x + g * w, -.10, top + .06, .055, .42)
    c.box((0, -.17, 2.02), (.075, .04, .92), gold, .014); c.box((0, -.17, 2.60), (.44, .04, .075), gold, .014); [angel(c, g * .88, -.21, 1.52, 1.05) for g in (-1, 1)]
@piece('side_altar', 3.2, 3200, *[(g * 4.25, 20.83, PL, 0) for g in (-1, 1)], hide=lambda x, y, z, n: y > .28)
def _(c):
    c.box((0, 0, 0), (1.30, .60, .97), white, .025); c.box((0, 0, .95), (1.40, .68, .065), white, .022); c.box((0, -.31, .90), (1.31, .025, .04), gold, .008); [c.box((u, -.305, .16), (.34, .03, .62), white, .02) for u in (-.40, 0, .40)]; c.box((0, -.05, 1.005), (.40, .60, .020), wood(BLUE, 0x22325A), .008); c.box((0, -.352, .72), (.40, .016, .30), wood(BLUE, 0x22325A), .007); c.box((0, -.362, .74), (.40, .010, .025), gold, .003)
    c.box((0, .15, 1.0), (1.0, .26, 1.80), white, .02); c.box((0, .13, 2.74), (1.10, .34, .09), white, .03); niche(c, 0, .018, 1.28, .66, .90, .34); spire(c, 0, .12, 2.82, .24, .80); [spire(c, g * .46, .08, 2.82, .06, .40) for g in (-1, 1)]; angel(c, 0, -.05, 1.30, 1.55); c.box((0, -.02, 1.02), (.30, .22, .28), white, .03)
    for g in (-1, 1): c.lathe([(0, 0), (.055, 0), (.018, .03), (.035, .07), (0, .07)], BRASS, (g * .40, -.10, 1.01), .004); c.cyl((g * .40, -.10, 1.075), .030, .20, CREAM, .008); c.lathe([(0, 0), (.045, 0), (.065, .09), (.045, .15), (.055, .17), (0, .17)], 0x8FB0C0, (g * .22, -.20, 1.02), .005); [c.ball((g * .22 + .06 * math.cos(i * 2.4), -.20 + .05 * math.sin(i * 2.4), 1.24 + .03 * (i % 3)), .035, (0xF4EEE0, 0xE8A0A8, 0xF4EEE0)[i % 3], .004) for i in range(7)]; [c.rod((g * .22, -.20, 1.17), (g * .22 + .10 * math.cos(i * 1.6), -.20 + .08 * math.sin(i * 1.6), 1.24), .014, GREEN, .006) for i in range(4)]
@glows('ChurchFlame', 0xFFC860, 4.0, 1.4, 120, *[(g * 4.25, 20.83, PL, 0) for g in (-1, 1)])
def _(c): flames(c, [(g * .40, -.10, 1.31) for g in (-1, 1)])
@piece('poinsettia', 1.2, 1500, (-1.62, 22.86, DZ, 0), (1.62, 22.86, DZ, 40), (-1.45, 21.80, PL, 80, .9), (1.45, 21.80, PL, 120, .9), (-3.05, 18.62, PL, 200, .85), (3.05, 18.62, PL, 10, .85))
def _(c):   # new: pots of poinsettias about the altar
    pot(c, GOLD, GOLD2, .12, .26); rng = np.random.default_rng(6)
    for f in range(7):
        X, Y, Z = (0, 0, .50) if f == 0 else (.17 * math.cos(f * 1.05), .17 * math.sin(f * 1.05), .40 + .03 * (f % 2)); c.rod((0, 0, .22), (X, Y, Z), .014, GREEN2)
        for n, q, l, z in ((6, GREEN, .13, -.035), (7, 0xC8252C, .11, 0)):
            for i in range(n): a = i * tau / n + f + z * 9; c.P(lambda x, y, zz, a=a, l=l, X=X, Y=Y, Z=Z, z=z: ell((x - X) * math.cos(a) + (y - Y) * math.sin(a), -(x - X) * math.sin(a) + (y - Y) * math.cos(a), zz - Z - z, (l * .55, 0, 0), (l * .55, .034, .013)), q, (X - l * 1.2, X + l * 1.2, Y - l * 1.2, Y + l * 1.2, Z + z - .02, Z + z + .02), .003)
        [c.ball((X + .014 * math.cos(i * 2.1), Y + .014 * math.sin(i * 2.1), Z + .014), .010, 0xF0C848) for i in range(3)]
@piece('advent', 1.4, 2200, (-1.15, 18.75, PL, 0))
def _(c):   # new: the advent wreath on its stand
    c.lathe([(0, 0), (.20, 0), (.05, .05), (.022, .10), (.022, .80), (.09, .86), (0, .86)], BRASS, r=.006); c.torus((0, 0, .90), .23, .045, GREEN2); rng = np.random.default_rng(4)
    for i in range(110): a = i * tau / 110; p = (.23 * math.cos(a), .23 * math.sin(a), .90); e = rng.uniform(0, tau); q = rng.uniform(.05, .08); c.rod(p, (p[0] + q * math.cos(e), p[1] + q * math.sin(e), .91 + rng.uniform(.0, .055)), .013, (GREEN, GREEN2, GREEN3)[i % 3], .005, k=.003)
    for k, q in enumerate((0x6A4A8E, 0x6A4A8E, 0xE79AB0, 0x6A4A8E)): a = k * tau / 4 + .6; c.cyl((.22 * math.cos(a), .22 * math.sin(a), .92), .030, (.20, .22, .25, .27)[k], q, .006)
    c.cyl((0, 0, .85), .036, .30, CREAM, .006); [c.ball((.23 * math.cos(a), .23 * math.sin(a), .955), .018, BERRY) for a in np.arange(0, 6.2, .7)]
@glows('ChurchFlame', 0xFFC860, 4.0, 1.4, 160, (-1.15, 18.75, PL, 0))
def _(c): flames(c, [(.22 * math.cos(k * tau / 4 + .6), .22 * math.sin(k * tau / 4 + .6), .955 + (.20, .22, .25)[k]) for k in range(3)] + [(0, 0, 1.185)], .018)

# ---------------------------------------------------------------- down the aisles
@piece('organ', 3.4, 5200, (-IX + .03, 16.98, FL, 90))
def _(c):   # new: a small pipe organ against the wall
    q = oak(2); c.box((0, -.24, 0), (1.32, .44, .80), q, .02); c.box((0, -.13, .78), (1.32, .26, .62), q, .02); c.box((0, -.42, .70), (1.20, .30, .055), oak(0), .015); [c.box((g * .625, -.34, 0), (.07, .50, .92), q, .02) for g in (-1, 1)]; c.box((0, -.14, 1.38), (1.42, .34, .08), oak(0), .03)
    c.box((0, -.45, .752), (1.04, .17, .022), CREAM, .004); [c.box((-.52 + 1.04 * k / 28, -.535, .765), (.004, .02, .012), 0x9A9080, .001) for k in range(1, 28)]; [c.box((-.52 + 1.04 * (k + 1) / 28, -.425, .770), (.021, .10, .018), INK, .004) for k in range(27) if k % 7 not in (2, 6)]
    for z in (.98, 1.08): [c.cyl((x, -.285, z), .001, .001, CREAM) or c.ball((x, -.275, z), (.024, .020, .024), CREAM, .004) for x in (-.52, -.44, -.36, .36, .44, .52)]
    with c.at((0, -.275, .90), ax=-14): c.box((0, 0, 0), (.56, .022, .30), oak(0), .008); [c.box((g * .105, -.016, .02), (.20, .010, .25), CREAM, .003) for g in (-1, 1)]; [c.box((g * .105, -.022, .06 + .038 * i), (.15, .004, .006), 0x6A6258, .001) for g in (-1, 1) for i in range(5)]
    for k in range(11): u = k - 5; h = 1.25 - .13 * abs(u) + .10 * (abs(u) == 5); x = u * .118; c.cyl((x, -.15, 1.44), .046, h, wood(0xE0B85A, 0xA87C2C, 9, .4), .012); c.box((x, -.195, 1.60), (.050, .012, .035), INK, .006); c.lathe([(0, 0), (.022, 0), (.046, .06), (0, .06)], gold, (x, -.15, 1.44), .003)
    c.box((0, -.20, 1.94), (1.36, .035, .06), oak(0), .015); [c.box((g * .66, -.15, 1.42), (.09, .20, 1.10), q, .025) for g in (-1, 1)]; [c.ball((g * .66, -.15, 2.57), .060, gold) for g in (-1, 1)]; [c.box((x, -.30, .07), (.10, .22, .02), INK, .005) for x in (-.10, .10)]
@piece('stool', 1.2, 700, (-IX + .92, 16.98, FL, 90))
def _(c): c.box((0, 0, .50), (.62, .30, .05), oak(0), .018); c.box((0, 0, .54), (.56, .26, .045), red, .022); [c.rod((g * .24, y, 0), (g * .22, y * .8, .50), .026, oak(2)) for g in (-1, 1) for y in (-.11, .11)]; c.rod((-.24, 0, .20), (.24, 0, .20), .016, oak(0))
@piece('font', 1.6, 1800, (-4.42, 4.55, FL, 0))
def _(c):   # new: the font by the door
    st = wood(0xD6D0C4, 0xA9A296, 9, .5); c.box((0, 0, 0), (.62, .62, .10), st, .03); c.lathe([(0, .08), (.20, .08), (.12, .20), (.12, .58), (.30, .74), (.34, .80), (.34, .96), (.28, .96), (.24, .84), (0, .82)], st, r=.012, ribs=8, rib=.012); c.cyl((0, 0, .84), .27, .06, 0x8FC4D8, .006); c.torus((0, 0, .88), .345, .014, gold)
@piece('welcome', 1.6, 2000, (4.45, 4.20, FL, 180))
def _(c):   # new: a table by the door with the guest book and a cake tin for the roof
    c.box((0, 0, .74), (1.0, .46, .045), oak(0), .016); [c.box((x, y, 0), (.055, .055, .75), oak(2), .012) for x in (-.43, .43) for y in (-.17, .17)]; c.box((0, 0, .785), (.46, .56, .014), CREAM, .006); [c.box((0, g * .285, .62), (.46, .012, .17), CREAM, .005) for g in (-1, 1)]
    [c.box((g * .10, -.04, .797), (.195, .26, .022), 0xFBF6E8, .008) for g in (-1, 1)]; [c.box((g * .10, .04 - .035 * i, .8195), (.14, .007, .002), 0x5A6A8A, .001) for g in (-1, 1) for i in range(5)]; c.rod((.16, -.10, .83), (.26, .02, .84), .006, INK)
    c.cyl((-.36, .02, .785), .085, .13, RED, .010); c.box((-.36, .02, .914), (.07, .012, .005), INK, .001); c.box((-.36, -.066, .82), (.10, .006, .06), CREAM, .002); c.text('ROOF', (-.36, -.070, .85), .0235, RED2, .003)
    c.lathe([(0, 0), (.04, 0), (.055, .10), (.035, .16), (0, .16)], 0x6E9AB0, (.37, .06, .785), .005); [c.rod((.37, .06, .92), (.37 + .10 * math.cos(i * 1.26), .06 + .08 * math.sin(i * 1.26), 1.12), .008, GREEN) or c.ball((.37 + .10 * math.cos(i * 1.26), .06 + .08 * math.sin(i * 1.26), 1.13), .032, BERRY if i % 2 else CREAM, .004) for i in range(5)]
@piece('hymns', 1.6, 1900, (IX - .02, 17.10, FL + 2.30, -90))
def _(c):
    c.box((0, -.03, -.52), (.74, .055, 1.04), oak(2), .02); c.slab([(-.40, 0), (.40, 0), (0, .20)], .06, oak(0), (0, -.03, .50), .015); c.box((0, -.055, -.45), (.60, .02, .88), 0x2E2A28, .008); c.text('HYMNS', (0, -.062, .33), .085, GOLD, .010, 'slab')
    for k, t in enumerate(('214', '87', '305')): c.box((0, -.065, .005 - .22 * k - .02), (.50, .012, .022), oak(0), .004); c.text(t, (0, -.066, .115 - .22 * k), .125, CREAM, .010, 'slab')
@piece('votives', 1.7, 3600, (4.515, 17.4, FL, 0))
def _(c):
    c.lathe([(0, 0), (.20, 0), (.05, .05), (.026, .10), (.026, .82), (0, .82)], IRON, r=.006); [c.line([(0, 0, .55), (g * .20, 0, .66), (g * .40, 0, .80)], .016, IRON) for g in (-1, 1)]
    for k in range(3):
        y, z = k * .12 - .12, .81 + k * .12; c.box((0, y, z), (.94, .125, .022), IRON, .008); c.torus((0, y - .065, z + .035), .001, .001, IRON); c.rod((-.47, y - .06, z + .035), (.47, y - .06, z + .035), .009, BRASS); c.box((0, .14, .80), (.05, .03, .30), IRON, .006)
        for j in range(7): x = -.38 + j * .126; c.lathe([(0, 0), (.026, 0), (.034, .055), (.028, .055), (.024, .02), (0, .02)], (0xB0302A, 0xB0302A, 0x2E5CA8, 0xD89A2A)[(j * 3 + k) % 4], (x, y, z + .022), .003); c.cyl((x, y, z + .035), .024, .030, CREAM, .004)
    c.box((0, -.30, .36), (.24, .16, .26), IRON, .018); c.box((0, -.30, .617), (.10, .016, .008), 0x0E0C0C, .002); c.rod((0, -.22, .45), (0, 0, .45), .018, IRON); c.box((0, -.383, .43), (.17, .010, .09), BRASS, .003); c.text('1 COIN', (0, -.388, .475), .032, INK, .003)
@glows('ChurchFlame', 0xFFC860, 4.0, 1.4, 700, (4.515, 17.4, FL, 0))
def _(c): flames(c, [(-.38 + j * .126, k * .12 - .12, .81 + k * .12 + .112) for k in range(3) for j in range(7) if (j + k) % 3 != 1], .014)
BIG = [(0, y, FL + 3.4, 0) for y in WINY]; LITTLE = [(g * 4.415, y, FL + 3.0, 0, .7) for g in (-1, 1) for y in WINY]
@piece('lantern', 1.5, 1300, *BIG, *LITTLE)
def _(c):
    brass = wood(BRASS, 0x86622A, 12, .5); c.lathe([(0, 0), (.035, .02), (.05, .08), (.17, .20), (.19, .23), (0, .24)], brass, r=.008); c.lathe([(0, .70), (.20, .70), (.19, .75), (.09, .84), (.05, .90), (0, .90)], brass, r=.008); c.torus((0, 0, .925), .035, .010, brass, axis=1); c.ball((0, 0, -.01), .032, brass)
    for k in range(6): a = k * tau / 6; c.rod((.165 * math.cos(a), .165 * math.sin(a), .22), (.165 * math.cos(a), .165 * math.sin(a), .72), .014, brass); c.ball((.185 * math.cos(a), .185 * math.sin(a), .755), .022, brass)
    c.torus((0, 0, .47), .160, .010, brass)
@glows('ChurchLantern', 0xFFD596, 2.4, 1.5, 120, *BIG, *LITTLE)
def _(c): c.cyl((0, 0, .24), .135, .46, 0, .03)
@piece('chain', 2, 420, *[(0, y, FL + 4.34 + 1.50 * k, 0) for y in WINY for k in range(3)], *[(g * 4.415, y, FL + 3.65, 0, .89) for g in (-1, 1) for y in WINY])
def _(c): [c.ball((0, 0, .03 + .0625 * k), (.022 if k % 2 else .011, .011 if k % 2 else .022, .038), IRON, .004) for k in range(24)]

def solids():
    b = [(0, 10.81, FL - .3, 2 * IX, 14.40, .3), (0, 1.81, FL - .3, 3.2, 3.62, .3), (0, 17.85, FL, 2 * IX, .30, .17), (0, 19.59, FL, 2 * IX, 3.18, .34), (0, 22.45, FL, 2 * AW, 2.70, .34), (0, 23.13, PL, 2 * AW, 1.30, .18)]
    b += [(g * CX, y, FL, .42, .42, CZ - FL) for g in (-1, 1) for y in COLY] + [(g * 2.095, y - .08, FL, 2.39, .78, .98) for g in (-1, 1) for y in PEWS] + [(g * 2.03, PY + .20, PL, 2.50, .16, .84) for g in (-1, 1)]
    b += [(-2.6, 19.3, PL, .95, .95, 1.3), (2.6, 19.3, PL, .55, .50, 1.2), (0, AY - .70, DZ, 2.08, .92, 1.05), (0, AY - .20, DZ, 2.5, .34, 3.6), *[(g * 4.25, 20.83, PL, 1.40, .68, 2.8) for g in (-1, 1)], (4.515, 17.35, FL, .94, .50, 1.1), (-IX + .30, 16.98, FL, .60, 1.36, 2.4), (-IX + .92, 16.98, FL, .30, .62, .6), (-4.42, 4.55, FL, .60, .60, .96), (4.45, 4.20, FL, 1.0, .46, .8), (1.36, 2.75, FL, .34, .80, .95), (-1.15, 18.75, PL, .50, .50, 1.0)]
    return boxes('ChurchInside-colonly', b)
VIEWS = {'nave': ((.2, 4.2, 2.5), (0, 20, 3.6)), 'vault': ((0, 8, 2.5), (0, 15, 9.0)), 'chancel': ((.3, 15.4, 2.7), (0, 22, 2.8)), 'altar': ((.5, 19.6, 2.8), (0, 23.4, 2.9)), 'candles': ((3.0, 15.7, 2.5), (4.8, 17.6, 1.9)), 'organ': ((-2.9, 15.2, 2.5), (-5.0, 17.2, 2.1)), 'pews': ((-4.4, 6.0, 2.6), (-1.5, 12, 1.6)), 'pew': ((0, 7.4, 2.2), (2.2, 9.0, 1.2)),
    'window': ((-2.0, 10.8, 3.0), (-5.3, 10.9, 3.2)), 'doors': ((.4, 11, 2.6), (0, 3.6, 3.2)), 'rear': ((-1.0, 7.4, 2.5), (-4.8, 4.0, 1.8)), 'vest': ((.3, .5, 2.4), (-.4, 3.6, 2.0)), 'side_altar': ((3.0, 18.4, 2.7), (4.3, 21, 2.6)), 'top': ((0, 12, 5.4), (.4, 17.8, 1.0))}
if __name__ == '__main__': SHOP.build('clay_church_in', solids=solids, views=VIEWS)
