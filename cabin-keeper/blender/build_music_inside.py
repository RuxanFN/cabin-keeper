"""
Inside Loose Strings Music in clay: a wall of electrics over a row of amps, acoustics on the back wall, the drum riser, keyboards, brass and strings in a
case, sheet music, a rug with a stool where anybody may try the shop's guitar, and the till. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_music_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
import clay_music as M
from build_records_inside import moon, disc, cat, bars, guitar as gtr_art, sun

E, SHOP, R = inside('music'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
PLUM, PLUM2, MUST, MUST2, TEAL, TEAL2, PINK = 0x6B4670, 0x452C4A, 0xE3A83A, 0xB47A22, 0x3A9292, 0x246468, 0xE0628E; pine = wood(0xB98350, 0x8A5A30, 5, .5); teal, must = wood(TEAL, TEAL2, 6, .4), wood(MUST, MUST2, 5, .3)
def carpet(u, v):   # the paper cup everybody had: a teal brush stroke, a purple scribble through it, on plum
    q = mix(paint(len(u), 0x3B2C48), 0x2C2038, .5 * ss(noise(u, v, u * 0, 24), -.2, 1))
    for ox, oy, a in ((.28, .30, .5), (.76, .74, -.6), (.74, .22, 2.3), (.24, .78, 2.0)):
        U, W = u - ox, v - oy; X, Y = U * math.cos(a) + W * math.sin(a), -U * math.sin(a) + W * math.cos(a); e = np.abs(X) < .185
        q = np.where((e & (np.abs(Y - .030 * np.sin(X * 24)) < .050 - .10 * np.abs(X) + .008 * np.sin(X * 160)))[:, None], rgb(0x3FA7A6), q); q = np.where((e & (np.abs(Y - .012 - .050 * np.sin(X * 42 + 1)) < .011))[:, None], rgb(0xB070C8), q)
    for ox, oy in ((.50, .50), (.02, .50), (.50, .02), (.98, .50), (.50, .98)): q = np.where((np.abs(u - ox) + np.abs(v - oy) < .024)[:, None], rgb(0xE8B04A), q)
    return q
patterned(R, carpet, 1.9, 1.7); room_walls(R, 0xA8703E, 0x7E4E28, 0xEFD9A8, 0xDDBF84, h=1.0, board=.19, rail=wood(0x8A5A30, 0x5E3A1E)); R.casings(teal, sill=False); R.ceiling(0xEDE3CC, 0xD8CAA8)
TUBES = [(x, y, CH, 0) for x in (-2.6, 1.4) for y in (2.6, 5.4)]; tube_lights(SHOP, E, 'MusicTube', TUBES, power=1.7, col=0xFFF0D6)
# ---------------------------------------------------------------- the electrics, on slatted board along the left wall
SW = (1.75, 7.35); SM, SL = sum(SW) / 2, SW[1] - SW[0]; WX = -IX + .04
@piece('slats', 6, 3600, (WX, SM, 0, 90))
def _(c):
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - SL / 2, np.abs(z - 2.10) - .82), np.abs(y) - .035 + .016 * (1 - ss(np.abs((z / .16) % 1 - .5) * .16, .006, .018)), .006), lambda x, y, z: mix(pine(x, y, z), 0x3E2616, .8 * (1 - ss(np.abs((z / .16) % 1 - .5) * .16, .006, .014))), (-SL / 2, SL / 2, -.05, .04, 1.26, 2.94), .003)
    c.box((0, -.02, 2.92), (SL + .1, .09, .08), must, .02); c.box((0, -.02, 1.22), (SL + .1, .09, .07), must, .02)
EL = (('strat', (0xD23B32, 0x9A2420), CREAM), ('single', (0xE8B24A, 0x8E3A20), None), ('vee', 0xF1EDE2, None), ('strat', (0x4FB0AC, 0x2F7F80), CREAM), ('bass', (0xD98A3A, 0x5A2A1A), BLACK), ('single', (0x2C2A32, 0x1E1C22), CREAM), ('strat', (0xF0C64A, 0xD29A2A), CREAM), ('vee', (0xC03A6A, 0x8A2448), None))
for k, (kind, q, g) in enumerate(EL):
    y = SW[0] + .42 + k * (SL - .84) / 7
    @piece('el%d' % k, 1.9, 3000, (WX + .085, y, 1.42 if kind != 'bass' else 1.36, 90), vox=.0017)
    def _(c, kind=kind, q=q, g=g): M.electric(c, kind, q, g); c.box((0, .060, .84), (.05, .07, .05), IRON, .010); [c.rod((s * .030, .04, .865), (s * .030, -.055, .865), .008, BLACK) for s in (-1, 1)]
TAGS = [(WX + .06, SW[0] + .42 + k * (SL - .84) / 7 + .25, 1.36, 90) for k in range(7)]; piece('tag', 1, 160, *TAGS)(lambda c: (c.box((0, 0, 0), (.10, .010, .065), CREAM, .003), c.box((0, -.006, .030), (.06, .006, .012), 0xC8322A, .001)))
piece('loud', 2.4, 1700, (WX + .02, SM, 3.08, 90))(lambda c: label(c, 2.6, .24, PLUM, [('ELECTRICS', 0, 0, .16, 0xF2C53A)], CREAM, .05, .03))
AMPS = ((2.05, .52, .27, .46, 0x3A3234, 0xB89E6C), (2.78, .62, .30, .56, 0x2C2A30, 0x6E6E74), (4.70, .74, .36, .74, 0x26242A, 0x4A484E), (5.62, .52, .27, .44, 0xC9A66A, 0x7A4A30), (6.32, .56, .28, .50, 0x3E6E72, 0xD0C29C), (7.0, .44, .24, .38, 0x8E2E2A, 0xD8C8A0))
for k, (y, w, d, h, b, q) in enumerate(AMPS): piece('amp%d' % k, 1.4, 1700, (-IX + .06 + d / 2 + .04, y, FL, 90))(lambda c, w=w, d=d, h=h, b=b, q=q: M.amp(c, w, d, h, b, q))
piece('head', 1.4, 1100, (-IX + .06 + .22, 4.70, FL + .78, 90))(lambda c: M.amp(c, .70, .26, .25, 0x26242A, 0x4A484E, 0xE0B04A, 7))
piece('small', 1.2, 1000, (-IX + .06 + .19, 2.78, FL + .60, 90))(lambda c: M.amp(c, .34, .20, .28, 0xE3A83A, 0x7A4A30, CREAM, 3))
# ---------------------------------------------------------------- the acoustics on the back wall, more on the floor under them
AC = ((0xE8B874, 0x8A4A24, 0xC07A34, 0x5A2A1C), (0xD98A42, 0x5E2E1A, 0x7A2E16, 0x1E1410), (0xF0D8A6, 0xA86A38, 0xD8A860, 0x8A3A22), (0x3A2A2C, 0x241A1C, 0x1C1416, CREAM), (0xC8743A, 0x6E3A1E, 0x5E2412, 0x2A1812))
for k, (t, s_, e, g) in enumerate(AC): piece('ac%d' % k, 1.9, 3200, (-4.02 + k * .78, Y1 - .13, 1.42 + .05 * (k % 2), 0), vox=.0017)(lambda c, t=t, s_=s_, e=e, g=g: (M.acoustic(c, t, s_, e, g), c.box((0, .075, .90), (.05, .11, .05), IRON, .010), [c.rod((s * .034, .05, .915), (s * .034, -.075, .915), .008, BLACK) for s in (-1, 1)]))
piece('acsign', 2.6, 1700, (-2.46, Y1 - .035, 2.93, 0))(lambda c: label(c, 2.7, .27, 0x7A4A28, [('ACOUSTICS', 0, 0, .17, CREAM)], MUST, .05, .03))
FLOOR_G = ((-4.10, 0, 12), (-3.28, 3, 4), (-2.46, 1, -6), (-1.64, 4, -10))
for k, (x, a, r) in enumerate(FLOOR_G): t, s_, e, g = AC[a]; piece('flg%d' % k, 1.9, 3600, (x, Y1 - .62, FL, r), vox=.0018)(lambda c, t=t, s_=s_, e=e, g=g: M.on_stand(c, lambda c: M.acoustic(c, t, s_, e, g)))
UK = [(x, Y1 - .07, z, 0) for x, z in ((-.18, 2.45), (.12, 2.45), (.42, 2.45))]
for k, q in enumerate((0xE0628E, 0x3FA7A6, 0xF0C64A)):
    @piece('uke%d' % k, 1.2, 1500, UK[k])
    def _(c, q=q):
        f = M.body2([(0, .085, .078), (0, .180, .058)], .03); M.plank(c, f, .05, q, mixhex(q, .7), mixhex(q, .85), None, .008); c.cyl_y((0, -.024, .155), .024, .004, 0x1C120D); c.box((0, -.030, .20), (.034, .012, .29), M.EBONY, .003); c.box((0, -.020, .48), (.050, .016, .075), 0x8A5636, .006); c.box((0, -.030, .062), (.055, .010, .014), M.EBONY, .002); [c.rod((-.011 + i * .0073, -.038, .07), (-.011 + i * .0073, -.037, .49), .0012, CREAM, k=.0004) for i in range(4)]; c.box((0, .035, .44), (.03, .04, .03), IRON, .006)
# ---------------------------------------------------------------- the drums on their riser
DX, DY = 1.62, 7.42
@piece('riser', 3.4, 2600, (DX, DY, FL, 0))
def _(c): c.box((0, 0, 0), (2.55, 2.10, .20), wood(0x2C2A32, 0x1C1A20), .02); c.box((0, -1.055, .02), (2.50, .02, .16), must, .008); c.box((0, 0, .195), (2.45, 2.0, .03), lumpy(0xA8322C, 0x7A2220, .5, 30), .012); [c.torus((0, 0, .222), r, .012, MUST, k=.001) for r in (.55, .72)]
piece('kit', 2.2, 11000, (DX, DY + .02, FL + .222, 0), vox=.0018)(lambda c: M.drumkit(c, 0x3A9292, 'HOWLERS'))
piece('stick', 1, 500, (DX - 1.02, DY - .72, FL + .225, 20))(lambda c: (c.cup((0, 0, 0), .07, .22, 0xD9534F, .008), [c.rod((.03 * math.cos(a), .03 * math.sin(a), .02), (.055 * math.cos(a), .055 * math.sin(a), .40), .008, M.MAPLE, .006) for a in np.arange(7) * .9]))
SNARES = ((3.42, 0, .19, .14, 0xE0B04A), (3.42, .145, .17, .14, 0xB9372F), (3.42, .29, .18, .16, 0xF1EDE2), (3.42, .455, .155, .13, 0x6B4670))
piece('snares', 1.6, 2600, (3.30, Y1 - .34, FL, 0))(lambda c: [M.drum(c, (0, 0, z + h / 2 + .012), r, h - .02, q) for _, z, r, h, q in SNARES])
@piece('cymwall', 2.2, 1900, (1.62, Y1 - .03, 2.36, 0))
def _(c):
    for x, z, r in ((-.52, 0, .20), (0, .06, .27), (.54, -.02, .22)):
        with c.at((x, -.04, z), ax=90): c.lathe([(0, 0), (r, .006), (r, .012), (.05, .024), (.035, .040), (0, .044)], lambda X, Y, Z: mix(paint(len(X), 0xE0B04A), 0xA97A28, .5 * ss(np.sin(np.hypot(X, Y) * 260), -.1, 1)), r=.003); c.cyl((0, 0, .03), .014, .035, BLACK)
# ---------------------------------------------------------------- brass and strings in their case, back right corner
KX, KY = 4.28, 7.72
piece('case', 2.4, 2600, (KX, KY, FL, -90))(lambda c: (c.box((0, 0, 0), (1.70, .56, .34), teal, .02), c.box((0, 0, .335), (1.66, .52, .025), wood(0xA8322C, 0x7A2220, 9, .4), .006), case_frame(c, 1.70, .56, 1.42, TEAL, TEAL2), c.box((0, .255, .34), (1.62, .02, 1.05), wood(0xA8322C, 0x7A2220, 9, .4), .004), c.box((0, 0, 1.40), (1.76, .62, .05), teal, .015)))
piece('sax', 1.4, 2400, (KX + .02, KY + .52, FL + .365, -75))(M.sax); piece('trumpet', 1.2, 2000, (KX, KY - .28, FL + .475, -80), (KX + .08, KY - .24, FL + .80, -95))(lambda c: (M.trumpet(c), [c.rod((x, 0, -.115), (x, 0, -.06), .008, CHROME) for x in (-.03, .12)], c.box((.045, 0, -.12), (.22, .06, .012), BLACK, .004)))
piece('tptshelf', 1, 260, (KX + .10, KY - .24, FL + .665, -90))(lambda c: c.box((0, 0, 0), (.70, .26, .018), 0xCFE3EA, .004))
VI = [(IX - .055, 6.98 - k * .31, FL + 1.62 + .06 * (k % 2), -90) for k in range(4)]
for k, (s_, q) in enumerate(((1.0, 0xA8542A), (.92, 0xC8743A), (1.06, 0x7E3A1E), (.84, 0xB8642E))): piece('viol%d' % k, 1.2, 1500, VI[k])(lambda c, s_=s_, q=q: (M.violin(c, s_, q), c.box((0, .035, .535 * s_), (.03, .05, .03), IRON, .006)))
# ---------------------------------------------------------------- keyboards by the window end, sheet music and tapes in the middle
piece('kstand', 1.8, 1500, (-.62, 3.05, FL, 180), (-2.05, 2.62, FL, 168))(lambda c: M.xstand(c, .82, .78))
piece('keys', 1.8, 3400, (-.62, 3.05, FL + .785, 180), vox=.0018)(lambda c: M.keyboard(c, 1.15, .32)); piece('keys2', 1.8, 3200, (-2.05, 2.62, FL + .785, 168), vox=.0018)(lambda c: M.keyboard(c, .98, .28, 0xD8D0C0))
SX, SYY = 1.55, 3.55
@piece('sheets', 2.4, 4200, (SX, SYY, FL, 0))
def _(c):   # two sided bin of songbooks
    c.box((0, 0, 0), (1.50, .96, .10), BLACK, .02); c.box((0, 0, .08), (1.54, 1.0, .58), pine, .02)
    for g in (-1, 1):
        panels(c, -.72, .72, 3, g * .505, .14, .44, 0xB98350, 0x8A5A30, g)
        with c.at((0, g * .26, .64), ax=g * 16):
            for i in range(4):
                for j in range(6): q = (0xD9534F, 0xE8AE44, 0x4FA3A5, CREAM, 0x6B4670, 0x34587E, 0xE68038)[(i * 5 + j * 3 + (g > 0)) % 7]; c.box((-.555 + i * .37, g * (-.15 + j * .058), .0), (.30, .012, .33 - .010 * j), q, .003); c.box((-.555 + i * .37, g * (-.142 + j * .058), .23 - .01 * j), (.20, .010, .035), CREAM if q != CREAM else PLUM, .002)
    [c.box((g * .755, 0, .10), (.03, 1.0, .80), pine, .012) for g in (-1, 1)]; [c.box((x, 0, .62), (.018, .96, .22), pine, .006) for x in (-.37, 0, .37)]
piece('sheetsign', 1.5, 900, (SX, SYY, FL + 1.16, 0), (SX, SYY, FL + 1.16, 180))(lambda c: label(c, .84, .19, MUST, [('SONGBOOKS', 0, 0, .092, 0x3E2742)], CREAM, .02)); piece('sheetpost', 1.4, 200, (SX, SYY, FL, 0))(lambda c: [c.rod((x, 0, .5), (x, 0, 1.10), .014, CHROME) for x in (-.35, .35)])
# ---------------------------------------------------------------- the rug, a stool, the shop's own guitar (its strings wait for the keeper: shop.gd)
RX, RY = -1.55, 5.35
@piece('rug', 3, 700, (RX, RY, FL, 0), hide=lambda x, y, z, n: n[:, 2] < -.5)
def _(c): c.P(lambda x, y, z: smax(smax(np.abs(x) - 1.25, np.abs(y) - .95, .02), np.abs(z - .008) - .010, .006), lambda x, y, z: (lambda m, d: np.where((m < .07)[:, None], rgb(CREAM), np.where((m < .16)[:, None], rgb(0x7E2A34), np.where((m < .20)[:, None], rgb(MUST), np.where((np.abs(d - .30) < .05)[:, None], rgb(MUST), np.where((d < .16)[:, None], rgb(TEAL), rgb(0xA8322C)))))))(np.minimum(1.25 - np.abs(x), .95 - np.abs(y)), np.abs((x / .70 + .5) % 1 - .5) * .70 + np.abs((y / .70 + .5) % 1 - .5) * .70), (-1.27, 1.27, -.97, .97, -.004, .022), .003)
again(SHOP, DINER, 'stool', 2.2, 900, (RX - .05, RY + .30, FL + .016, 0, .82), (RX + .85, RY + .42, FL + .016, 0, .82))
piece('demo', 1.9, 4200, (RX - .78, RY + .10, FL + .016, 38), vox=.0017)(lambda c: M.on_stand(c, lambda c: M.acoustic(c, 0xE3AE66, 0x8A4A24, 0xB06A2C, 0x5A2A1C)))
piece('trysign', 1.2, 900, (RX - .80, RY - .56, FL + .016, 30))(lambda c: (c.cyl((0, 0, 0), .12, .02, BLACK), c.rod((0, 0, .01), (0, 0, .72), .010, CHROME), label(c.at((0, 0, .84)).__enter__(), .40, .26, CREAM, [('TRY ME', 0, .04, .065, 0xC8322A), ('GO ON', 0, -.06, .050, 0x3E2742)], TEAL, .02)))
piece('mic', 1.8, 900, (RX + .10, RY - .52, FL + .016, 180, .92))(M.micstand); piece('pract', 1.2, 1100, (RX + .92, RY - .50, FL + .016, -140))(lambda c: M.amp(c, .40, .24, .36, 0xC9A66A, 0x7A4A30, CREAM, 4))
piece('lead', 2.6, 700, (0, 0, FL + .022, 0))(lambda c: c.line([(RX + .92, RY - .44, .06), (RX + .80, RY - .15, .008), (RX + .45, RY - .30, .008), (RX + .20, RY - .02, .008), (RX - .20, RY - .20, .008), (RX - .55, RY - .10, .008)], .009, BLACK, n=8))
# ---------------------------------------------------------------- the till, the strings and straps on the wall behind it
CX, CY, CT = 3.42, 4.95, 1.0
piece('counter', 2.8, 4000, (CX, CY, FL, -90))(lambda c: (c.box((0, 0, 0), (2.34, .60, .10), BLACK, .02), c.box((0, 0, .08), (2.4, .66, .40), pine, .02), panels(c, -1.15, 1.15, 5, -.335, .12, .30, 0xB98350, 0x8A5A30), case_frame(c, 2.4, .66, .98, 0xB98350, 0x8A5A30), c.box((0, 0, .47), (2.34, .60, .02), wood(PLUM, PLUM2, 9, .4), .004), c.box((.72, 0, .95), (.96, .70, .055), pine, .015)))
again(SHOP, DINER, 'register', 1.7, 2200, (CX, CY + .66, FL + CT, -90, .92))
@piece('goods', 2.6, 5200, (CX, CY, FL + .49, -90))
def _(c):   # pedals, picks, tuners, harmonicas, under the glass
    for i, q in enumerate((0xE68038, 0x4FA35A, 0x3F7FB8, 0xE8D04A, 0xB9372F, 0x9A60B0)): x = -1.02 + i * .185; c.box((x, -.10, 0), (.115, .17, .055), q, .012); c.cyl((x, -.145, .052), .020, .018, CHROME); [c.cyl((x + g * .028, -.055, .052), .011, .016, BLACK) for g in (-1, 1)]; c.ball((x, -.03, .056), .006, 0xFF4030, .001)
    for i in range(24): x = -1.04 + (i % 8) * .13; y = .08 + (i // 8) * .072; c.flat([(-.018, .012), (.018, .012), (.004, -.022), (-.004, -.022)], .006, (0xD9534F, 0xE8AE44, 0x4FA3A5, CREAM, 0x6B4670, PINK)[i % 6], (x, y, .002), .006)
    for i in range(3): x = .22 + i * .30; c.box((x, -.10, 0), (.24, .10, .015), 0x7E2A34, .004); c.box((x, -.10, .014), (.18, .042, .034), CHROME, .008); c.box((x, -.122, .024), (.16, .004, .012), BLACK, .001)
    [c.box((.16 + i * .17, .12, 0), (.12, .10, .14 + .02 * (i % 2)), (0x3F7FB8, MUST, 0xB9372F, 0x4FA35A, PLUM)[i % 5], .006) for i in range(5)]
piece('jar', 1, 1300, (CX - .10, CY - .30, FL + CT + .004, -90))(lambda c: (c.cup((0, 0, 0), .085, .16, 0xDCEBEC, .010, .085, fill=PINK, level=.7), [c.flat([(-.016, .012), (.016, .012), (.003, -.020), (-.003, -.020)], .006, (0xE8AE44, 0x4FA3A5, 0xD9534F, CREAM)[i % 4], (.045 * math.cos(i * 1.3), .045 * math.sin(i * 1.3), .112), .005) for i in range(9)], c.box((0, -.088, .04), (.11, .010, .06), CREAM, .003), c.text('PICKS', (0, -.095, .070), .0215, 0xC8322A, .004)))
piece('flyers', 1, 500, (CX - .08, CY - .78, FL + CT, -80))(lambda c: [c.box((.004 * (k % 3), .003 * k, k * .006), (.20, .27, .006), (MUST, CREAM)[k % 2], .001) for k in range(6)])
piece('phone', 1.0, 900, (CX + .16, CY + .12, FL + CT, -90))(lambda c: telephone(c, 0x9A2A2E)); again(SHOP, DINER, 'stool', 2.2, 900, (4.30, CY + .75, FL, 0, .92))
piece('peg', 2.8, 700, (IX - .03, CY - .1, FL + 1.76, -90))(lambda c: (c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 1.0, np.abs(z) - .56), np.abs(y) - .02 + .014 * (np.hypot((x / .08) % 1 - .5, (z / .08) % 1 - .5) < .14)), lambda x, y, z: mix(paint(len(x), 0xD9B884), 0x5E4026, 1.0 * (np.hypot((x / .08) % 1 - .5, (z / .08) % 1 - .5) < .15)), (-1.0, 1.0, -.03, .02, -.56, .56), .002), [c.box((0, -.01, z), (2.06, .05, .05), must, .012) for z in (-.60, .55)]))
@piece('strings', 2.4, 4200, (IX - .055, CY - .1, FL + 1.76, -90))
def _(c):
    for i in range(18): x, z = -.86 + (i % 6) * .165, .30 - (i // 6) * .22; q = (0xD9534F, 0x4FA3A5, 0xE8AE44, 0x34587E, 0x6B4670, 0xE68038)[(i // 6 * 2 + i) % 6]; c.box((x, -.025, z), (.125, .030, .135), q, .005); c.torus((x, -.042, z + .068), .038, .0045, CREAM, axis=1); c.rod((x, .0, z + .15), (x, -.05, z + .15), .005, CHROME)
    for i in range(5): x = .24 + i * .16; q = (0xB9372F, 0x3A9292, 0xE3A83A, 0x6B4670, 0x4F7A4A)[i]; c.rod((x, 0, .44), (x, -.05, .44), .006, CHROME); c.P(lambda X, y, z, x=x: soft([np.abs(np.abs(X - x) - .030) - .022, np.abs(y + .035) - .006, np.abs(z + .02) - .44], .004), lambda X, y, z, q=q: mix(paint(len(X), q), CREAM, 1.0 * (np.abs((z / .10) % 1 - .5) + np.abs(np.abs(X - x) - .030) / .05 < .32)), (x - .06, x + .06, -.05, -.02, -.47, .43), .002)
# ---------------------------------------------------------------- walls: bills, the notice board, the telly, neon
BX = 2.25
@piece('notice', 2, 3800, (IX - .035, BX, FL + 1.72, -90))
def _(c):
    frame(c, 1.5, .96, lumpy(0xC09058, 0x8E6234, .7, 60)); rng = np.random.default_rng(4)
    for i in range(13): x, z = -.56 + (i % 5) * .28 + rng.uniform(-.03, .03), .20 - (i // 5) * .28 + rng.uniform(-.02, .02); q = (CREAM, MUST, 0x9FD0D0, 0xF0A8B8, 0xF6F2EA)[i % 5]; c.box((x, -.034, z - .10), (.20, .008, .22), q, .002); c.box((x, -.040, z + .055), (.13, .005, .024), 0xA8322C, .001); [c.box((x, -.040, z + .015 - j * .032), (.13 - .02 * j, .005, .008), INK, .001) for j in range(3)]; c.ball((x, -.044, z + .100), .010, (0xD9534F, 0x4FA3A5, 0xE8AE44)[i % 3], .001)
    c.box((0, -.03, .50), (.86, .05, .16), 0xA8322C, .02); c.text('BANDMATES', (0, -.06, .58), .095, CREAM, .008)
for k, (y, z, a, bg, t, u) in enumerate(((.95, 1.95, moon, 0x34587E, 'NIGHT OWLS', 'ON TOUR 1994'), (3.42, 1.98, bars, 0x2C2A32, 'HOWLERS', 'AT THE BARN'))): piece('bill%d' % k, 1, 1000, (IX - .034, y, FL + z, -90, 1.7))(lambda c, a=a, bg=bg, t=t, u=u: poster(c, bg, a, t, u))
for k, (x, z, a, bg, t, u) in enumerate(((2.55, 1.98, gtr_art, 0xB9372F, 'LOOSE', 'BUT IN TUNE'),)): piece('bbill%d' % k, 1, 1000, (2.92, Y1 - .034, FL + z, 0, 1.6))(lambda c, a=a, bg=bg, t=t, u=u: poster(c, bg, a, t, u))
for k, (y, a, bg, t, u) in enumerate(((.92, disc, 0xE3A83A, 'SPIN IT', 'MARSH RECORDS'), (8.12, sun, 0x4FA3A5, 'SUMMER', 'LAKE STAGE 93'))): piece('lbill%d' % k, 1, 1000, (-IX + .034, y, FL + 1.95, 90, 1.7))(lambda c, a=a, bg=bg, t=t, u=u: poster(c, bg, a, t, u))
TV = (4.30, .72, FL + 2.30, 152)
@piece('tv', 1.5, 1600, TV)
def _(c): c.box((0, .06, 0), (.62, .46, .50), 0x2A282E, .04); c.box((0, .02, .03), (.56, .42, .44), 0x3A383E, .03); c.box((.235, -.195, .06), (.07, .02, .36), 0x1E1C22, .008); [c.cyl_y((.235, -.20, .34 - i * .07), .016, .016, CHROME) for i in range(2)]; c.box((0, .06, -.05), (.66, .50, .05), IRON, .012); c.rod((0, .10, 0), (0, .30, .55), .020, IRON); c.rod((0, .30, .50), (0, .30, .92), .020, IRON); [c.rod((g * .02, .10, .48), (g * .22, .10, .78), .006, CHROME) for g in (-1, 1)]
glows('MusicScreen', 0x7FC8F0, 1.3, 1.5, 200, TV)(lambda c: c.box((-.045, -.186, .065), (.44, .016, .36), 0, .03))
NX, NZ = 1.62, 2.98
glows('MusicNeonIn', 0xFF5A9A, 2.4, 2.2, 1700, (NX, Y1 - .09, NZ, 0))(lambda c: c.text('LOUD', (-.56, 0, 0), .22, 0, .015, wall=.020)); glows('MusicNeonIn2', 0x4FE0E0, 2.2, 2.2, 1500, (NX, Y1 - .09, NZ, 0))(lambda c: c.text('ENOUGH', (.40, 0, 0), .17, 0, .015, wall=.020))
piece('neonwall', 2.4, 400, (NX, Y1 - .045, NZ, 0))(lambda c: c.box((0, 0, -.19), (2.0, .05, .38), 0x2C2038, .02))
BU = [(-IX + .30 + i * (2 * IX - .60) / 22, .22 + .05, 3.10 - .055 * abs(math.sin(i * math.pi / 3.67)), 0) for i in range(23)]
piece('wire', 11, 900, (0, .27, 0, 0), vox=.0022)(lambda c: c.line([(x, 0, z + .055) for x, _, z, _ in BU], .020, 0x2A3A2E, n=3))
for k, q in enumerate((0xFF6A4A, 0xFFD060, 0x58D0B0, 0xF07AC0)): glows('MusicBulb%d' % k, q, 2.0, 1, 40, *BU[k::4])(lambda c: c.ball((0, 0, 0), (.030, .030, .042), 0))
# ---------------------------------------------------------------- the window's stage, seen from the street
@piece('stage', 7, 2600, (-1.56, .66, FL, 0))
def _(c): c.box((0, 0, 0), (6.1, .82, .40), pine, .02); c.box((0, 0, .39), (6.14, .86, .035), lumpy(0xA8322C, 0x7A2220, .5, 30), .012)
ST = FL + .425
piece('w_el', 1.9, 3400, (-3.95, .66, ST, 14), vox=.0018)(lambda c: M.on_stand(c, lambda c: M.electric(c, 'strat', (0xF08AA8, 0xD05A80), CREAM))); piece('w_vee', 1.9, 3000, (-3.10, .72, ST, -8), vox=.0018)(lambda c: M.on_stand(c, lambda c: M.electric(c, 'vee', (0x8E6AC8, 0x5A3E96), None)))
piece('w_drum', 1.6, 2400, (-2.10, .70, ST, 0))(lambda c: (M.drum(c, (0, .0, .29), .28, .34, 0xE3A83A, 90, lugs=8), c.text('LOOSE', (0, -.182, .33), .10, 0xA8322C, .008), c.text('STRINGS', (0, -.182, .22), .076, 0x3E2742, .008), [c.rod((g * .25, 0, .2), (g * .30, -.12, .012), .012, CHROME) for g in (-1, 1)]))
piece('w_ac', 1.9, 3600, (-1.12, .70, ST, 6), vox=.0018)(lambda c: M.on_stand(c, lambda c: M.acoustic(c, 0xF0D8A6, 0xA86A38, 0xD8A860, 0x8A3A22)))
@piece('accordion', 1.3, 2600, (-.18, .66, ST, -10))
def _(c):
    red = wood(0xB9372F, 0x7E231F, 7, .4); [c.box((g * .20, 0, 0), (.13, .20, .36), red, .025) for g in (-1, 1)]; c.P(lambda x, y, z: smax(np.abs(x) - .145, np.maximum(np.abs(y) - .085 + .014 * np.sin(x * 210), np.abs(z - .18) - .155 + .014 * np.sin(x * 210)), .006), lambda x, y, z: mix(paint(len(x), 0x2C2A32), 0xD9A441, .8 * (np.sin(x * 210) > .72)), (-.15, .15, -.10, .10, .01, .35), .003)
    [c.box((.262, -.02, .03 + i * .022), (.02, .13, .018), 0xF6F1E4, .003, k=.0006) for i in range(14)]; [c.ball((-.20 + (i % 3) * .03 - .03, -.102, .06 + (i // 3) * .042), .009, CREAM, .001) for i in range(18)]
piece('w_uke', 1.2, 900, (.62, .66, ST, 0))(lambda c: [M.drum(c, (g * .11, 0, .13), .105 - .012 * (g > 0), .25, (0x3A9292, 0xE68038)[g > 0]) for g in (-1, 1)]); piece('w_plant', 1.4, 1400, (1.20, .72, ST, 30, .9))(lambda c: pot_plant(c, 4, .13, 0x4FA3A5))
piece('plant', 1.5, 1500, (IX - .40, 1.28, FL, 20, 1.15))(lambda c: pot_plant(c, 9, .17, MUST)); piece('mat', 1.8, 300, (3.45, .85, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.2, .74, .018), checks(PLUM2, 0x2C2A32, .16, MUST, .010), .008))
def glass(): return [boxes('cases', [(CX - .32, CY, FL + .49, .006, 2.32, .46), (CX, CY - .24, FL + .975, .62, 1.9, .006), (KX - .265, KY, FL + .36, .006, 1.62, 1.02), (KX, KY - .835, FL + .36, .50, .006, 1.02)])]
def solids():
    return boxes('MusicInside-colonly', [R.floor(), (-1.56, .66, FL, 6.14, .86, 1.5), (-IX + .24, 4.5, FL, .50, 5.7, .85), (-2.85, Y1 - .52, FL, 3.35, .85, 1.3), (DX, DY, FL, 2.55, 2.10, 1.3), (3.30, Y1 - .34, FL, .42, .42, .65), (KX, KY, FL, .60, 1.76, 1.5), (-.62, 3.05, FL, 1.2, .56, .95), (-2.05, 2.62, FL, 1.1, .62, .95),
        (SX, SYY, FL, 1.56, 1.04, 1.4), (RX - .05, RY + .30, FL, .36, .36, .7), (RX + .85, RY + .42, FL, .36, .36, .7), (RX - .78, RY + .15, FL, .46, .46, 1.2), (RX + .10, RY - .52, FL, .28, .28, 1.5), (RX + .92, RY - .50, FL, .44, .36, .5), (CX, CY, FL, .72, 2.44, 1.3), (4.30, CY + .75, FL, .36, .36, .7), (IX - .40, 1.28, FL, .42, .42, .9)])
VIEWS = {'in': ((3.4, .5, 1.75), (-1.4, 5.4, 1.25)), 'left': ((.2, 4.4, 1.7), (-4.7, 4.6, 1.6)), 'back': ((-.8, 4.2, 1.75), (-1.2, 8.7, 1.5)), 'drums': ((1.2, 4.7, 1.7), (2.2, 8.4, 1.3)), 'till': ((1.6, 5.9, 1.7), (4.6, 4.6, 1.3)), 'rug': ((-.2, 4.0, 1.7), (-1.9, 5.6, .6)), 'window': ((-1.0, 3.9, 1.7), (-1.6, .3, 1.2)), 'front': ((-.2, 5.0, 1.8), (3.6, .6, 1.6))}
if __name__ == '__main__': SHOP.build('clay_music_in', glass, solids, views=VIEWS, size=2048)
