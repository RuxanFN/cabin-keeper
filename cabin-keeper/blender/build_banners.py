"""
The cloth banners the little planes tow (Kevin, 2026-12-28: "better, more detailed, higher quality, cozier"), in clay. ad_plane.gd sews them together.

  blender.exe -b --factory-startup --python build_banners.py [-- --out <dir>] [--preview <prefix>] [--only a,b]

Writes clay_banners.glb (default godot/assets/models). Metres, laid out like the planes: the nose toward -Y (Godot's +Z), so a banner runs back along +Y:
  Ban_Head               the wooden pole the bridle holds, with the cloth's first seam; the pole on the origin
  Ban_Mid                2 m of quilted cloth, its middle on the origin; they butt into one long strip
  Ban_Tail               the swallowtail and its pompoms, from the origin back
  Let_A..Let_Z, Let_AND, Let_BANG    felt letters, and Pic_*, the round patches: one side only, their backs on x 0, read from +X
Cloth, letters and bulbs are painted in keys, not colours, and banner.gdshader dyes them for each advertisement: grey is the cloth (on a letter, the
felt), pure red the trim (on a letter, its stitches), pure green the bulbs along the hems.
"""
import bpy, math, os, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import clay_shop
from clay_front import *
from clay_shop import Big, opt, preview
OUT = clay_shop.OUT
CLOTH, TRIM, BULB = 0xF0F0F0, 0xF00000, 0x00F000
H = 2.15               # half the cloth's height
RED_, GOLD, WHITE, INK, PINE, SKY, BROWN, PINK = 0xC8382E, 0xEDB23C, 0xFBF5E8, 0x3A2A28, 0x2F6B4A, 0x7FB6D0, 0x8A5230, 0xEE9DA6
def stitch(u, v, at, w=.028, p=.25, duty=.62): return (np.abs(v - at) < w) & (np.abs((u / p) % 1 - .5) < duty / 2)
def cloth_col(x, y, z):   # a quilted middle, a knitted border of peaks and dots at each hem
    a = np.abs(z); q = mix(paint(len(x), CLOTH), 0xC8C8C8, .5 * ss(noise(x, y * pi, z, 2.0), -.2, 1)); g = lambda m, h: np.where(m[:, None], rgb(h), q)
    q = g((a > 1.60) & (a < 2.09), TRIM); tooth = 1.66 + .30 * np.abs((y / .5) % 1 - .5) * 2; q = g((a > 1.60) & (a < tooth), CLOTH)
    q = g(np.hypot((y / .5 % 1 - .5) * .5, a - 1.99) < .052, CLOTH); q = g((a > 1.46) & (a < 1.52), TRIM); return q
def cloth(c, y0, y1, end=None):   # end(y, z): cut outside it
    def d(x, y, z):
        a = np.abs(z); puff = .030 * np.abs(np.sin((y + z) * pi) * np.sin((y - z) * pi)) ** .6 * (a < 1.46); band = .022 * ss(a, 1.58, 1.62)
        th = .040 + puff + band + .012 * stitch(y, a, 2.12, .02); e = smax(np.abs(x) - th, a - H, .04)
        return e if end is None else smax(e, end(y, z), .04)
    c.P(d, cloth_col, (-.12, .12, y0, y1, -H - .02, H + .02), .004)
def bulbs(c, ys):
    for g in (-1, 1):
        for y in ys: c.cyl((0, y, g * (H + .05) - .06), .055, .12, INK, .01); c.ball((0, y, g * (H + .19)), (.105, .105, .125), BULB, .004)
def head(c):
    cloth(c, 0, 1.01); bulbs(c, (.5,))
    c.rod((0, 0, -H - .30), (0, 0, H + .30), .095, wood(0xA86C3C, 0x74431F, 5, .5))
    for g in (-1, 1): c.ball((0, 0, g * (H + .36)), .17, GOLD); c.torus((0, 0, g * (H + .12)), .10, .035, GOLD); [c.torus((0, 0, z * g), .10, .045, 0xD9B27A) for z in (.35, 1.05, 1.75)]   # lashed on
def tail(c):
    cloth(c, -.01, 2.9, lambda y, z: (y - 1.15 - .78 * np.abs(z)) * .79)
    for g in (-1, 1): c.line([(0, 2.72, g * 2.0), (0, 2.95, g * 2.05), (0, 3.15, g * 1.98)], .035, 0xD9B27A); c.ball((0, 3.30, g * 1.95), .24, TRIM, .01, .022, 34)
    c.line([(0, 1.12, 0), (0, 1.4, .03), (0, 1.62, -.03)], .035, 0xD9B27A); c.ball((0, 1.78, -.03), .21, TRIM, .01, .022, 34); bulbs(c, (.5, 1.5))
def letter(ch):   # stuffed felt, sewn on with a running stitch
    def f(c):
        w = word(ch, 2.35, os.path.join(HERE, 'fonts', FONTS['round']))
        with c.at((0, 0, 0), az=90):
            def d(x, y, z): e = w(x, z); return smax(e, np.abs(y) - .06 - .10 * ss(-e, 0, .16) + .035 * bump(e, -.105, .022), .05)
            def col(x, y, z): e = w(x, z); run = np.sin((x * .9 + z * 1.1) * 30) * np.sin((x * .9 - z * 1.1) * 30) > -.25; return np.where(((np.abs(e + .105) < .028) & run)[:, None], rgb(TRIM), shade(CLOTH, 0xD4D4D4, 3, .5)(x, y, z))
            c.P(d, col, (-w.w / 2 - .06, w.w / 2 + .06, -.17, .17, -w.h / 2 - .06, w.h / 2 + .06), .004)
    return f

# ---- the patches: drawn facing -Y, x to the right, z up, their art raised off a round of felt 3.1 m wide
def patch(bg, rim, art):
    def f(c):
        with c.at((0, 0, 0), az=90):
            c.P(lambda x, y, z: smax(np.hypot(x, z) - 1.50, np.abs(y) - .10, .05), shade(bg, bg, 2, 0) if isinstance(bg, int) else bg, (-1.52, 1.52, -.11, .11, -1.52, 1.52)); c.torus((0, 0, 0), 1.48, .105, rim, axis=1)
            for k in range(36): a = k * tau / 36; c.rod((1.33 * math.cos(a), -.10, 1.33 * math.sin(a)), (1.33 * math.cos(a + .10), -.10, 1.33 * math.sin(a + .10)), .030, WHITE if bg != WHITE else rim)
            art(c)
    return f
def F(c, pts, col, y=-.12, th=.14, r=.05): c.slab(pts, th, col, c=(0, y, 0), r=r, k=.01)
def disc(c, x, z, r, col, y=-.14, th=.07, rz=None): c.ball((x, y, z), (r, th, rz or r), col, .006)
def star(n, R, r, a0=pi / 2): return [((R if k % 2 == 0 else r) * math.cos(a0 + k * pi / n), (R if k % 2 == 0 else r) * math.sin(a0 + k * pi / n)) for k in range(2 * n)]
def peaks(c):
    disc(c, .55, .72, .30, GOLD); F(c, [(-1.18, -.35), (-.55, .75), (.05, -.10), (.45, .40), (1.18, -.35)], 0x6D7F96)
    F(c, [(-.86, .30), (-.55, .78), (-.24, .33), (-.42, .20), (-.56, .38), (-.70, .18)], WHITE, -.18); F(c, [(.24, .16), (.45, .43), (.70, .17), (.52, .08), (.42, .20)], WHITE, -.18)
    c.P(lambda x, y, z: smax(smax(np.hypot(x, z) - 1.27, z + .38 + .06 * np.sin(x * 4), .05), np.abs(y + .14) - .10, .04), WHITE, (-1.3, 1.3, -.26, 0, -1.3, -.2))
    for x, z, s in ((-.80, -.78, .62), (.78, -.72, .72), (.05, -.95, .95)):
        c.rod((x, -.24, z - .12 * s), (x, -.24, z + .2 * s), .07 * s, BROWN)
        for i, w in enumerate((.42, .33, .23)): F(c, [(x - w * s, z + (.12 + .30 * i) * s), (x, z + (.66 + .30 * i) * s), (x + w * s, z + (.12 + .30 * i) * s)], PINE, -.26 - .02 * i, .10, .03)
def pizza(c):
    F(c, [(-.82, .62), (.82, .62), (0, -1.10)], 0xF6CC5A, r=.08); c.line([(-.92, -.16, .66), (-.45, -.18, .86), (.45, -.18, .86), (.92, -.16, .66)], .17, 0xC98242)
    for x, z in ((-.36, .34), (.36, .30), (.02, -.12), (.02, .56), (-.06, -.62)): disc(c, x, z, .165, RED_, -.20)
    for x, z in ((-.12, .20), (.22, -.02), (-.62, .52), (.60, .50)): disc(c, x, z, .07, PINE, -.20)
    for x, z in ((-.42, -.36), (.30, -.62)): c.rod((x, -.12, z + .2), (x, -.14, z - .10), .075, 0xF6CC5A)
def steam(c, xs, z): [c.line([(x, -.14, z), (x + .11, -.14, z + .18), (x - .09, -.14, z + .38), (x + .04, -.14, z + .56)], .055, WHITE, .03) for x in xs]
def pie(c):
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.10, -.18), (1.00, .20, .62)), -.18 - z, .04), shade(0xE0A050, 0xB8742E, 3, .6), (-1.05, 1.05, -.35, .1, -.22, .5)); F(c, [(-.98, -.24), (.98, -.24), (.72, -.82), (-.72, -.82)], 0x8FB8C4)
    for k in range(9): disc(c, -1.0 + k * .25, -.20, .16, 0xCB8A3C, -.20, .10, .12)
    for x, t in ((-.36, .18), (0, 0), (.36, -.18)): c.line([(x + t * .3, -.30, .02), (x, -.29, .26)], .05, 0x8E3040)
    steam(c, (-.42, 0, .42), .52)
def burger(c):   # with the moose's antlers
    for g in (-1, 1): c.line([(g * .42, -.14, .46), (g * .78, -.14, .62), (g * 1.02, -.14, .98)], .085, 0xB98A58, .06); [c.line([(g * a, -.14, b), (g * (a - .05), -.14, b + .34)], .065, 0xB98A58, .04) for a, b in ((.62, .54), (.85, .72))]
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.12, .02), (.86, .24, .62)), .02 - z, .06), shade(0xD98F42, 0xB56C2A, 3, .5), (-.9, .9, -.4, .15, -.02, .68)); [disc(c, x, z, .045, WHITE, -.35, .02, .06) for x, z in ((-.40, .32), (-.12, .47), (.18, .38), (.44, .26), (.05, .24), (-.22, .20))]
    c.line([(-.90, -.16, -.10), (-.6, -.18, -.02), (-.3, -.18, -.13), (0, -.18, -.02), (.3, -.18, -.13), (.6, -.18, -.02), (.90, -.16, -.10)], .10, 0x7CB04A); F(c, [(-.80, -.36), (.80, -.36), (.80, -.20), (-.80, -.20)], 0x6A3A24, r=.09); F(c, [(-.72, -.20), (.72, -.20), (.50, -.34), (.34, -.20)], 0xF4BE3E, -.20, .10)
    F(c, [(-.74, -.72), (.74, -.72), (.82, -.50), (-.82, -.50)], 0xD98F42, r=.09)
def sweater(c):
    fair = lambda x, y, z: np.where((np.abs(z - .28 - .10 * np.abs((x / .22) % 1 - .5) * 2) < .06)[:, None], rgb(WHITE), np.where(((np.abs(z - .06) < .035) | (np.abs(z - .62) < .035) | (z < -.68))[:, None], rgb(GOLD), rgb(RED_)))
    F(c, [(-.56, .76), (.56, .76), (.62, -.86), (-.62, -.86)], fair, -.14, .20, .07)
    for g in (-1, 1): c.line([(g * .50, -.14, .62), (g * .84, -.14, .14), (g * .98, -.14, -.42)], .19, RED_, .16); c.ball((g * 1.0, -.14, -.52), (.18, .15, .13), GOLD)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.20, .80), (.36, .14, .17)), z - .84, .03), GOLD, (-.38, .38, -.36, 0, .62, .88)); disc(c, 0, .84, .22, 0x7A201C, -.20, .08, .05)
def paw(c):
    c.P(lambda x, y, z: smin(ell(x, y, z, (0, -.12, -.42), (.52, .16, .42)), smin(ell(x, y, z, (-.30, -.12, -.58), (.30, .15, .27)), ell(x, y, z, (.30, -.12, -.58), (.30, .15, .27)), .1), .12), INK, (-.7, .7, -.3, .06, -.9, .06)); [disc(c, x, z, r, INK, -.12, .15, r * 1.3) for x, z, r in ((-.74, .02, .20), (-.28, .46, .23), (.28, .46, .23), (.74, .02, .20))]
def stick(c):   # the arcade's
    F(c, [(-.90, -.80), (.90, -.80), (.74, -.30), (-.74, -.30)], 0x4A4F8C, -.16, .26, .07); c.rod((0, -.20, -.30), (.12, -.20, .42), .09, 0xD5DBDE); c.ball((.14, -.20, .58), .31, RED_); c.ball((.05, -.45, .68), (.07, .04, .06), WHITE); c.torus((0, -.18, -.28), .20, .07, INK, axis=2)
    for x, h in ((-.50, GOLD), (.42, 0x57B66B), (.66, SKY)): disc(c, x, -.54, .115, h, -.31, .06)
def cone(c):
    waf = lambda x, y, z: np.where(((np.abs(((x + z) / .2) % 1 - .5) > .42) | (np.abs(((x - z) / .2) % 1 - .5) > .42))[:, None], rgb(0xA8662C), rgb(0xE2A856))
    F(c, [(-.46, -.06), (.46, -.06), (0, -1.12)], waf, -.14, .22, .05); c.ball((-.24, -.16, .16), (.40, .20, .36), PINK, .02, .02, 9); c.ball((.26, -.16, .18), (.40, .20, .36), WHITE, .02, .02, 9); c.ball((0, -.18, .58), (.40, .21, .37), 0x7B4A2C, .02, .02, 9); c.ball((.02, -.20, 1.0), .13, RED_)
    for x, z, h in ((-.18, .72, GOLD), (.12, .78, SKY), (.24, .58, WHITE), (-.05, .52, PINK), (-.26, .50, 0x57B66B)): c.rod((x, -.385, z), (x + .07, -.385, z + .05), .025, h)
def guitar(c):
    with c.at((-.16, 0, -.18), ay=38):
        c.P(lambda x, y, z: smax(smin(np.hypot(x, z + .38) - .56, np.hypot(x, z - .26) - .41, .16), np.abs(y + .14) - .12, .05), lambda x, y, z: mix(paint(len(x), 0xE09A44), 0x9A4A22, ss(-smin(-(np.hypot(x, z + .38) - .56), -(np.hypot(x, z - .26) - .41), .1), -.16, -.02)), (-.6, .6, -.3, .02, -1.0, .72))
        disc(c, 0, .04, .17, INK, -.25, .03); F(c, [(-.085, .20), (.085, .20), (.07, 1.24), (-.07, 1.24)], 0x5C3520, -.26, .08, .02); F(c, [(-.13, 1.24), (.13, 1.24), (.16, 1.56), (-.16, 1.56)], 0x7A4526, -.24, .10, .03); F(c, [(-.25, -.52), (.25, -.52), (.25, -.44), (-.25, -.44)], 0x5C3520, -.27, .06, .02)
        for g in (-1, 1): [c.ball((g * .21, -.24, z), .05, 0xD5DBDE) for z in (1.32, 1.47)]
        for x in (-.045, 0, .045): c.rod((x, -.32, -.48), (x, -.32, 1.26), .011, WHITE)
def tape(c):
    F(c, [(-.96, -.56), (.96, -.56), (.96, .56), (-.96, .56)], 0x34323A, -.14, .24, .06); F(c, [(-.80, .06), (.80, .06), (.80, .44), (-.80, .44)], WHITE, -.25, .06, .02)
    [F(c, [(-.80, a), (.80, a), (.80, a + .07), (-.80, a + .07)], h, -.28, .04, .01) for a, h in ((.08, RED_), (.18, 0xE8813A), (.28, GOLD))]
    for g in (-1, 1): disc(c, g * .46, -.24, .22, WHITE, -.26, .04); disc(c, g * .46, -.24, .10, 0x34323A, -.30, .03); [disc(c, g * .46 + .16 * math.cos(a), -.24 + .16 * math.sin(a), .035, 0x34323A, -.30, .02) for a in np.arange(6) * tau / 6]
def daisy(c):
    c.line([(0, -.13, -.1), (.06, -.13, -.6), (-.04, -.13, -1.15)], .07, PINE); [c.ball((x, -.13, z), (.24, .06, .11), 0x57A062) for x, z in ((.28, -.72), (-.26, -.88))]
    for k in range(12):
        a = k * tau / 12
        with c.at((0, 0, .26), ay=math.degrees(a)): c.ball((0, -.15, .50), (.135, .08, .34), WHITE, .004)
    disc(c, 0, .26, .27, GOLD, -.20, .13)
def ring(c):
    c.torus((0, -.16, -.32), .56, .10, GOLD, axis=1); F(c, [(-.40, .60), (-.24, .82), (.24, .82), (.40, .60), (0, .14)], lambda x, y, z: np.where((np.abs(z - .60) < .022)[:, None], rgb(WHITE), np.where((np.abs(x) < (z - .10) * .36)[:, None], rgb(0xD8F2FA), rgb(0x8CCBE4))), -.20, .20, .03)
    for x, z in ((-.78, .62), (.78, .72), (.62, .22)): F(c, [(x + a, z + b) for a, b in star(4, .17, .05)], WHITE, -.12, .08, .01)
def flake(c):
    for k in range(6):
        with c.at((0, 0, 0), ay=60 * k): c.rod((0, -.15, 0), (0, -.15, 1.05), .075, WHITE); [c.rod((0, -.15, z), (g * w, -.15, z + w * .8), .06, WHITE) for g in (-1, 1) for z, w in ((.46, .30), (.74, .20))]
    disc(c, 0, 0, .17, WHITE, -.2)
def cocoa(c):
    F(c, [(-.62, .20), (.50, .20), (.42, -.88), (-.54, -.88)], lambda x, y, z: np.where((np.abs(z + .34 - .10 * np.abs((x / .28) % 1 - .5) * 2) < .06)[:, None], rgb(WHITE), rgb(RED_)), -.18, .26, .10); c.torus((.62, -.16, -.32), .28, .095, RED_, axis=1, arc=lambda a, b: -a - .12)
    c.ball((-.06, -.20, .24), (.60, .16, .12), 0x5E3420); [c.box((x, -.24, z), (.24, .20, .20), WHITE, .06) for x, z in ((-.36, .20), (-.04, .24), (.22, .20))]; steam(c, (-.34, -.02, .30), .56)
PICS = {'Peaks': (0x8CC0DC, RED_, peaks), 'Pizza': (0x3F7F62, GOLD, pizza), 'Pie': (0xC75B4A, GOLD, pie), 'Burger': (0x4B8FA0, GOLD, burger), 'Sweater': (0xE9D3A6, PINE, sweater), 'Paw': (0xF0B96A, BROWN, paw),
    'Stick': (0xF2C24E, RED_, stick), 'Cone': (0x8ED0C4, RED_, cone), 'Guitar': (0xF3E3BE, RED_, guitar), 'Tape': (0x6FA7C4, GOLD, tape), 'Daisy': (0x6FB0D8, GOLD, daisy), 'Ring': (0xD9838E, WHITE, ring), 'Flake': (0x4F86B8, WHITE, flake), 'Cocoa': (0xE6B66A, PINE, cocoa)}
GLYPH = {**{chr(65 + i): chr(65 + i) for i in range(26)}, 'AND': '+', 'BANG': '!'}
P = {'Ban_Head': (head, 5.2, .0034, 1100), 'Ban_Mid': (lambda c: (cloth(c, -1.01, 1.01), bulbs(c, (-.5, .5))), 4.6, .0034, 900), 'Ban_Tail': (tail, 5, .0034, 1300)}
for n, a in PICS.items(): P['Pic_' + n] = (patch(*a), 3.2, .0036, 3200)
for n, ch in GLYPH.items(): P['Let_' + n] = (letter(ch), 2.6, .0046, 460)
bpy.ops.wm.read_factory_settings(use_empty=True)
want = opt('--only'); his, tris, S_ = [], [], {}
for n, (f, S, vox, tr) in P.items():
    if want and not any(w in n for w in want.split(',')): continue
    c = Big(n, S, vox, tr); f(c); o = sculpt(c); his.append(o); tris.append(tr); S_[n] = (S, o['low'] * S); print('sculpted', n, len(o.data.polygons), flush=True)
def place(o, n, at): S, low = S_[n]; o.data.transform(Matrix.Translation((0, 0, low)) @ Matrix.Scale(S, 4)); o.location = at
if opt('--preview'):
    pic = [n for n in P if n.startswith('Pic_')]; let = [n for n in P if n.startswith('Let_')]
    for o in his: n = o.name; place(o, n, (0, pic.index(n) % 7 * 3.4, 3.4 * (pic.index(n) // 7)) if n in pic else (0, let.index(n) % 14 * 2.6, 8 + 3 * (let.index(n) // 14)) if n in let else (0, {'Ban_Head': 0, 'Ban_Mid': 2, 'Ban_Tail': 3}[n], -6))
    preview(his, [], opt('--preview'), {'pics': ((14.5, 10.2, 1.7), (0, 10.2, 1.7)), 'letters': ((20, 17, 9.5), (0, 17, 9.5)), 'cloth': ((6, 3, -5.4), (0, 3, -6))}); sys.exit()
los = bake(his, tris, 2048, 'Banner')
for n, o in los.items(): place(o, n, (0, 0, 0)); o.name = o.data.name = n
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_banners.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('BANNERS OK', sum(len(o.data.polygons) for o in los.values()), 'triangles')
