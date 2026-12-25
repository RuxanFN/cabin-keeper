"""
Inside Dr. Brandt's practice in clay: chairs and a pile of old magazines, the desk with its bell, and past a half-drawn curtain the couch, the scales,
the letters on the wall and Mr. Bones. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_doctor_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

E, SHOP, R = inside('doctor'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
SAGE, SAGE2, WH, WH2, BONE = 0x9DBBA4, 0x789880, 0xF1EDE2, 0xD4CCBA, 0xF0E8D2; wh = wood(WH, WH2, 6, .35); st = wood(STEEL, STEEL2)
R.checker(0xF2EEE2, 0xE0DAC8, 0xA9C4B4, 0x8EAC9B, .45); room_walls(R, SAGE, SAGE2, 0xF5EEDC, 0xE6DCC0, rail=wh); R.casings(wh); R.ceiling(0xF6F2E6, 0xE4DECC)
GL = [(x, y, CH, 0) for x in (-1.7, 1.7) for y in (2.1, 5.9)]
piece('rim', 1.3, 500, *GL)(lambda c: disc_light(c, .24, BRASS)); glows('DoctorGlobe', 0xFFEBC4, 1.9, 1.3, 160, *GL)(lambda c: c.ball((0, 0, -.045), (.20, .20, .10), 0))
# ---------------------------------------------------------------- waiting
piece('chair', 1.5, 1300, *[(-IX + .36, y, FL, 90) for y in (.75, 1.38)], *[(-IX + .36, y, FL, 90) for y in (2.75, 3.38)])(lambda c: side_chair(c, 0x4F7F92))
@piece('mags', 1.3, 1900, (-IX + .38, 2.07, FL, 90))
def _(c):
    q = wood(OAK, OAK2); c.box((0, 0, .44), (.60, .52, .04), q, .015); c.box((0, 0, .14), (.52, .44, .03), q, .01); [c.box((x, y, 0), (.05, .05, .45), q, .012) for x in (-.26, .26) for y in (-.22, .22)]; cols = (0xC8463A, 0x4E8FB8, 0xE9B53E, 0x5C8A5E, 0x8E5AA8)
    for k in range(5):
        with c.at((-.12, .02, .48 + k * .014), az=(-8, 12, 3, -15, 6)[k]): c.box((0, 0, 0), (.20, .27, .013), cols[k], .003)
    with c.at((.14, -.04, .48), az=18): c.box((0, 0, 0), (.20, .27, .012), 0x4E8FB8, .003); c.text('SNOW', (0, .09, .012), .05, CREAM, .003, up=True); c.ball((0, -.03, .012), (.06, .06, .005), CREAM)
@piece('teddy', .8, 1700, (-IX + .38, 3.40, FL + .505, 85, 1.0))
def _(c):
    f = wood(0xB07A48, 0x84552E, 34, .5); c.ball((0, .02, .09), (.075, .065, .085), f, .01); c.ball((0, 0, .21), (.066, .060, .058), f, .012); c.ball((0, -.052, .195), (.028, .020, .022), 0xE2C49A); c.ball((0, -.072, .202), .008, BLACK)
    for g in (-1, 1): c.ball((g * .048, .01, .262), (.024, .016, .024), f); c.ball((g * .025, -.055, .225), .007, BLACK, .001); c.ball((g * .055, -.055, .035), (.030, .060, .030), f); c.rod((g * .065, 0, .13), (g * .10, -.045, .08), .022, f, k=.01)
    c.box((-.01, -.050, .238), (.075, .02, .022), WH, .006); c.box((.0, -.052, .085), (.05, .012, .016), 0x55825A, .003); c.box((0, -.052, .068), (.016, .012, .05), 0x55825A, .003)
# ---------------------------------------------------------------- the desk
CX, CY = 2.05, 2.55
piece('counter', 2.8, 3800, (CX, CY, FL, -90))(lambda c: counter(c, 2.3, .66, 1.02, SAGE, SAGE2, wood(OAK, OAK2), 4))
@piece('deskthings', 1.8, 3600, (CX, CY, FL + 1.025, -90))
def _(c):
    c.cyl((-.55, -.10, 0), .07, .02, OAK2, .006); c.lathe([(0, .02), (.058, .02), (.05, .05), (.028, .07), (0, .074)], BRASS, (-.55, -.10, 0), .004); c.ball((-.55, -.10, .082), .010, BRASS)
    with c.at((.70, .06, 0), az=170): telephone(c, 0x3F6B4A)
    c.box((.10, .02, 0), (.44, .31, .03), 0x3F6B4A, .008); c.box((.10, .02, .025), (.40, .28, .025), 0xF6F0E0, .008); [c.box((.10 + g * .10, .12 - k * .035, .049), (.13, .007, .003), 0x4A5470, .001) for g in (-1, 1) for k in range(6)]
    c.cup((-.88, .02, 0), .075, .10, 0xDCEBEC, .010, .065); [c.ball((-.88 + .035 * math.cos(a), .02 + .035 * math.sin(a), .10), .030, q) for a, q in zip(np.arange(5) * tau / 5, (0xE8556A, 0xF2C53A, 0x6AA84F, 0xE8813A, 0x8E5AA8))]; [c.rod((-.88 + .03 * math.cos(a), .02 + .03 * math.sin(a), .10), (-.88 + .07 * math.cos(a), .02 + .07 * math.sin(a), .19), .005, CREAM) for a in np.arange(5) * tau / 5]
piece('ochair', 1.4, 1500, (CX + .78, CY + .15, FL, -75))(lambda c: office_chair(c, SAGE2))
piece('files', 1.5, 1500, *[(IX - .30, y, FL, -90) for y in (3.95, 1.02)])(lambda c: cabinet(c, 4, 0x8FA898))
@piece('diploma', 1.0, 2200, (IX - .036, 1.95, FL + 1.92, -90))
def _(c):
    def art(p):
        x, z = p.x, p.z; p.col = mix(paint(len(x), 0xF6EED8), 0xE2D2AA, ss(np.hypot(x / .4, z / .3), .5, 1.2)); e = np.minimum(.33 - np.abs(x), .24 - np.abs(z)); p.lay(np.abs(e - .022) - .004, 0x3F6B4A); p.lay(np.abs(e - .036) - .0015, 0xC99A48)
        [p.lay(np.maximum(np.abs(z - v) - .0035, np.abs(x) - w + .010 * np.sin(x * 160)), 0x6A6A74) for v, w in ((-.055, .20), (-.080, .17), (-.105, .19))]; [p.lay(seg(x, z, (.20, -.15), (.20 + g * .025, -.215), .011), 0x8E2F34) for g in (-1, 1)]; a = np.arctan2(z + .145, x - .20); p.lay(np.hypot(x - .20, z + .145) - .040 - .004 * np.sin(a * 14), RED); p.lay(blob(x, z, .20, -.145, .024), 0xD9564A); p.lay(np.abs(z + .165 - .012 * np.sin(x * 60) - .008 * np.sin(x * 140)) - .0022 + 9 * (np.abs(x + .13) > .09), INK)
    with painted(c, .66, .48, stroke=.3): canvas(c, .66, .48, art, .1); c.text('MOUNTAIN MEDICAL', (0, .05, .150), .040, 0x3F6B4A, .003); c.text('ILSE BRANDT', (0, .05, .075), .062, INK, .003); c.text('MAY SAY: STICK OUT YOUR TONGUE', (0, .05, .008), .023, INK, .003)
    moulded(c, .66, .48, OAK, OAK2, .05, carved=False)
def ilse(c):
    s = Sitter(c, z=.03, turn=8)
    with s.head(): s.face('fair', .95, brow=0x4A3428, lip=0x8A2C26); s.hair(0x5A3E30, 'bun'); s.glasses(0x6B4526)
    with s.body(): s.dressed(0xF4F2EC, 0xCFCCC0, shirt=0x4F7F92); s.c.line([tuple(v * s.k for v in p) for p in ((-.060, -.045, -.130), (-.070, -.080, -.200), (-.020, -.092, -.270), (.050, -.085, -.240), (.066, -.050, -.130))], .0085, 0x2A2A30); s.B((-.018, -.096, -.285), (.017, .010, .017), STEEL)
def oldbrandt(c):
    s = Sitter(c, z=.02, turn=-8)
    with s.head(): s.face('fair', 1.12, brow=0xB9B7B0, old=True, nose=1.15); s.hair(0xD2D0CA, 'bald'); s.tache(0xD2D0CA, 1.25); s.glasses(0xC99A48)
    with s.body(): s.dressed(0x5A4A3A, bowtie=0x8E3440, buttons=BRASS)
piece('ilse', .85, 3000, (IX - .036, 2.88, FL + 1.98, -90))(lambda c: portrait(c, .52, .62, ilse, (0x6E8E86, 0x34504A, 0xBCD8CC), (OAK, OAK2), 'DR. ILSE BRANDT', plate_w=.44))
piece('oldbrandt', .85, 3400, (-IX + .036, 2.07, FL + 2.02, 90))(lambda c: portrait(c, .52, .62, oldbrandt, (0x6E5A46, 0x35281F, 0xB99C74), name='OLD DR. BRANDT', plate_w=.44))
@piece('sampler', .8, 1800, (-IX + .036, 1.05, FL + 1.88, 90))
def _(c):   # stitched by a grateful patient
    def art(p):
        x, z = p.x, p.z; u, v = np.floor(x / .0085), np.floor(z / .0085); p.col = mix(paint(len(x), 0xF4ECD8), 0xDCCFB0, .5 * ((u + v) % 2)); X, Z = (u + .5) * .0085, (v + .5) * .0085; e = np.minimum(.20 - np.abs(X), .16 - np.abs(Z)); k = np.abs((np.where(.20 - np.abs(X) < .16 - np.abs(Z), Z, X) / .05) % 1 - .5) * 2
        m = (np.abs(e - .018 - .014 * k) < .005); p.col = np.where(m[:, None], rgb(0xB4472F), p.col); b = np.where(np.abs(X) < .055 - np.clip(-.055 - Z, 0, 1) * .6, 1, 0) * (Z < -.052) * (Z > -.105); p.col = np.where((b > 0)[:, None], rgb(0x4F7F92), p.col); s_ = (np.abs(X - .012 * np.sin(Z * 90) - .024 * np.round(X / .024)) < .004) * (np.abs(X) < .034) * (Z > -.045) * (Z < -.005); p.col = np.where(s_[:, None], rgb(0xA8B4B8), p.col)
    with painted(c, .40, .32, stroke=0): canvas(c, .40, .32, art, .1); c.text('SOUP', (0, .05, .085), .070, 0x3F6B4A, .003); c.text('FIRST', (0, .05, .025), .050, 0xB4472F, .003)
    moulded(c, .40, .32, OAK, OAK2, .038, carved=False)
@piece('sneezes', 1.1, 2200, (-IX + .036, 3.17, FL + 2.0, 90))
def _(c):
    F = (('fair', 0xE0B45A, 'bob', 'DAINTY'), ('tan', 0x4A2B17, 'short', 'HONKER'), ('brown', 0x2A1D18, 'curly', 'TRIPLE'), ('fair', 0xC9C6C0, 'bald', 'AVALANCHE'))
    with painted(c, .84, .94, stroke=.4):
        canvas(c, .84, .94, lambda p: (setattr(p, 'col', paint(len(p.x), 0xF4ECD4)), [p.lay(np.maximum(np.abs(p.x - u) - .180, np.abs(p.z - v) - .165), q) for u, v, q in ((-.20, .17, 0xCFE0DC), (.20, .17, 0xE8D3A8), (-.20, -.24, 0xD8E0B8), (.20, -.24, 0xE4C4B4))], [p.lay(blob(p.x, p.z, u + r_ * math.cos(a), v + r_ * .7 * math.sin(a), s_), 0xFFFFFF, a=.9) for u, v, n in ((-.20, .10, 3), (.20, .10, 9), (-.20, -.31, 14), (.20, -.31, 30)) for a, r_, s_ in [(i * 2.4, .13 + .004 * i, .007 + .0006 * i) for i in range(n)]]), .35); c.text('KNOW YOUR SNEEZE', (0, -.40, .410), .053, 0xB4472F, .003)
        for (sk, h, st, w), (u, v) in zip(F, ((-.20, .185), (.20, .185), (-.20, -.225), (.20, -.225))):
            s = Sitter(c, u, v, .50, turn=6 if u < 0 else -6, nod=5)
            with s.head(): s.face(sk, 1.0, brow=mixhex(h, .8), nose=1.35); s.hair(h, st); s.B((0, -.112, -.018), (.013, .006, .010), 0xE0564A, .004)
            c.text(w, (u, -.40, v - .150), .042, INK, .003)
    moulded(c, .84, .94, OAK, OAK2, .045, carved=False)
# ---------------------------------------------------------------- the curtain between
YC = 4.55
@piece('curtainrail', 7, 1500, (0, YC, FL + 2.28, 0))
def _(c): c.rod((-IX + .02, 0, 0), (IX - .02, 0, 0), .020, wood(BRASS, 0x9C7430)); [c.rod((x, 0, 0), (x, 0, CH - FL - 2.28), .012, BRASS) for x in (-1.2, 1.2)]
@piece('curtain', 3.2, 4200, (-2.38, YC, FL, 0), vox=.0022)
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(y - .055 * np.sin(x * 17) - .012 * np.sin(x * 39)) - .016, np.abs(x) - 1.36), np.maximum(.18 - z, z - 2.24)), lambda x, y, z: mix(mix(paint(len(x), 0xBFD8CC), 0x9ABDAC, .6 * ss(-np.sin(x * 17), -.3, 1)), WH, .8 * (np.abs((z / .30) % 1 - .5) < .07)), (-1.37, 1.37, -.09, .09, .18, 2.24), .003); [c.torus((x, 0, 2.27), .035, .008, BRASS, axis=0) for x in np.linspace(-1.28, 1.28, 9)]
# ---------------------------------------------------------------- the surgery
@piece('couch', 2.3, 3000, (-IX + .50, 6.25, FL, 90))
def _(c):
    c.box((0, 0, .10), (1.80, .60, .52), wh, .03); [c.box((x, -.31, .16), (.52, .03, .38), wood(SAGE, SAGE2), .02) for x in (-.58, 0, .58)]; [c.ball((x + .2, -.335, .35), .018, BRASS) for x in (-.58, 0, .58)]; c.box((0, 0, 0), (1.70, .52, .11), IRON, .02); c.box((.18, 0, .61), (1.46, .66, .12), 0x4F7F92, .045)
    with c.at((-.56, 0, .66), ay=24): c.box((-.20, 0, 0), (.62, .66, .11), 0x4F7F92, .045); c.box((-.24, 0, .10), (.36, .46, .09), 0xF8F5EC, .04)
    c.box((.30, 0, .728), (1.20, .50, .008), 0xF8F5EC, .003)
@piece('eyechart', 1.3, 1800, (-1.75, Y1 - .04, FL + 1.85, 0))
def _(c):
    [c.box((0, -.02, z), (.68, .04, .035), OAK2, .01) for z in (-.53, .50)]
    with painted(c, .62, 1.02, -.016, .3): c.box((0, .16, -.52), (.64, .01, 1.06), 0xF8F5EC, .001); [c.text(t, (0, .15, z), s, INK, .004) for t, z, s in (('M', .33, .20), ('O O', .12, .13), ('S E M', -.04, .10), ('A P L E', -.17, .075), ('F A L L S', -.28, .055), ('S N O W Y', -.37, .040))]
@piece('height', 1.7, 2200, (-2.72, Y1 - .085, FL + 1.32, 0))
def _(c):   # how tall is that in giraffes
    def art(p):
        x, z = p.x, p.z; p.tone((-.8, 0xBFDCC0), (-.55, 0xD8ECD8), (.8, 0xCFE4F0)); q = lambda d: (p.lay(d, 0xF0C466), p.lay(np.maximum(d + .004, .10 - np.abs(np.sin(x * 34 + 2 * np.sin(z * 9)) * np.sin(z * 27 + 1.5 * np.sin(x * 20))) + .22), 0xB4763A))
        q(np.minimum.reduce([blob(x, z, .02, -.44, .115, .085), seg(x, z, (-.045, -.45), (-.045, -.76), .022), seg(x, z, (.095, -.45), (.10, -.76), .022), seg(x, z, (-.05, -.40), (-.075, .50), .048, .034), blob(x, z, -.095, .555, .062, .044)])); [p.lay(seg(x, z, (-.075 + g * .018, .59), (-.075 + g * .024, .645), .007), 0xB4763A) for g in (-1, 1)]; [p.lay(blob(x, z, -.075 + g * .024, .650, .013), 0x7A4A2A) for g in (-1, 1)]; p.lay(blob(x, z, -.140, .540, .030, .024), 0xF6E2B0); p.lay(blob(x, z, -.098, .572, .0085, .011), 0x2A1812); p.lay(blob(x, z, -.095, .577, .003), 0xFFFFFF); p.lay(seg(x, z, (-.155, .528), (-.132, .524), .0025), 0x7A4A2A)
        [p.lay(np.maximum(np.abs(z - v) - .004, .17 - (.075 if k % 2 == 0 else .040) - x), 0x4A3A30) for k, v in enumerate(np.arange(-.72, .75, .10))]
    with painted(c, .34, 1.60, -.014, .4): canvas(c, .34, 1.60, art, .1); [c.text(str(n), (.065, .05, z), .040, 0x4A3A30, .003) for n, z in ((3, -.52), (4, -.12), (5, .28), (6, .68))]
    [c.box((x, -.012, -.82), (.022, .030, 1.64), OAK2, .006) for x in (-.18, .18)]; [c.box((0, -.012, z), (.38, .030, .022), OAK2, .006) for z in (-.82, .80)]
@piece('scale', 1.9, 1700, (-.55, Y1 - .42, FL, 0))
def _(c): c.box((0, 0, 0), (.42, .56, .08), wh, .025); c.box((0, -.03, .075), (.36, .42, .02), IRON, .008); c.box((0, .22, .06), (.08, .06, 1.36), wh, .02); c.box((0, .20, 1.40), (.52, .06, .04), CHROME, .01); c.box((0, .20, 1.33), (.50, .05, .03), CHROME, .008); [c.box((x, .175, z), (.06, .06, .075), BLACK, .01) for x, z in ((-.08, 1.385), (.11, 1.315))]; c.rod((0, .24, 1.4), (0, .24, 1.92), .012, CHROME); c.rod((0, .24, 1.90), (0, .02, 1.90), .012, CHROME)
@piece('counter2', 2.6, 3200, (1.15, Y1 - .34, FL, 0))
def _(c):
    counter(c, 2.1, .60, .90, SAGE, SAGE2, wood(0xEDE8DA, 0xCCC5B2), 4); c.box((-.55, -.02, .86), (.62, .42, .045), st, .015); c.box((-.55, -.02, .885), (.52, .32, .025), 0x7E878E, .02); c.line([(-.55, .22, .90), (-.55, .20, 1.14), (-.55, .08, 1.18), (-.55, .02, 1.10)], .018, CHROME); [c.ball((-.55 + g * .12, .21, .95), (.03, .02, .02), CHROME) for g in (-1, 1)]
    for k, (q, h) in enumerate(((0xF4F0E6, .15), (0xD9B27A, .18), (0xE8556A, .13))): x = .10 + k * .20; c.cyl((x, .08, .905), .065, h, 0xDCEBEC, .01); c.cyl((x, .08, .91), .058, h * .7, q, .01); c.cyl((x, .08, .905 + h), .05, .035, STEEL, .008)
    c.box((.80, .02, .905), (.32, .22, .17), 0x5A3A28, .04); c.box((.80, -.095, .985), (.05, .012, .05), BRASS, .008); c.line([(.72, .02, 1.07), (.76, .02, 1.13), (.84, .02, 1.13), (.88, .02, 1.07)], .013, 0x3E261A)
@piece('wallcab', 2.2, 2600, (1.15, Y1 - .16, FL + 1.55, 0))
def _(c): c.box((0, 0, 0), (1.9, .30, .74), wh, .02); [(c.box((-.63 + k * .63, -.155, .05), (.56, .025, .64), wood(SAGE, SAGE2), .015), c.ball((-.63 + k * .63 + .21, -.18, .30), .018, BRASS)) for k in (0, 2)]; c.box((0, -.145, .06), (.56, .03, .62), 0x9FB6B4, .01); [c.box((0, -.165, z), (.54, .03, .02), WH2, .005) for z in (.07, .36)]; [c.cyl((-.20 + k * .10, -.175, z), .034, .13 + .03 * (k % 2), q, .006) for z in (.09, .38) for k, q in enumerate((0x7A3A22, 0x3F6B4A, 0x4E8FB8, 0x7A3A22, 0xE9B53E))]; c.P(lambda x, y, z: np.maximum(((x / .10) ** 2 + ((z - .85) / .10 - .75 * np.sqrt(np.abs(x) / .10)) ** 2 - 1) * .04, np.abs(y + .10) - .02), 0x55825A, (-.12, .12, -.13, -.07, .73, 1.03), .004)
@piece('bones', 2.0, 5200, (3.22, 5.35, FL, -58), vox=.0022)
def _(c):   # Mr. Bones on his stand, in a scarf
    B = BONE; [c.rod((0, .12, .06), (.26 * math.cos(a), .12 + .26 * math.sin(a), .03), .018, IRON) for a in np.arange(4) * tau / 4 + .5]; c.rod((0, .12, .05), (0, .12, 1.62), .014, IRON); c.rod((0, .12, 1.62), (0, .02, 1.60), .012, IRON)
    c.ball((0, 0, 1.66), (.090, .105, .105), B, .01); c.box((0, -.045, 1.545), (.10, .09, .07), B, .025); [c.ball((g * .036, -.092, 1.655), (.025, .022, .028), 0x2E2822, .003) for g in (-1, 1)]; c.ball((0, -.100, 1.612), (.010, .012, .014), 0x2E2822, .002); [c.box((x, -.093, 1.567), (.014, .012, .024), WH, .003) for x in (-.030, -.010, .010, .030)]
    [c.ball((0, .025, .98 + k * .052), (.024, .026, .020), B) for k in range(11)]
    for k in range(5): z = 1.40 - k * .062; w = (.10, .125, .135, .13, .115)[k]; [c.line([(0, .035, z), (g * w * .85, .03, z - .01), (g * w, -.035, z - .025), (g * w * .55, -.090, z - .04), (g * .015, -.092, z - .035)], .0105, B, n=4) for g in (-1, 1)]
    c.rod((0, -.093, 1.38), (0, -.093, 1.17), .013, B); [c.rod((g * .02, -.05, 1.44), (g * .165, 0, 1.43), .013, B) for g in (-1, 1)]; [c.ball((g * .068, .01, .95), (.075, .035, .060), B, .01) for g in (-1, 1)]
    for g in (-1, 1):
        c.rod((g * .175, 0, 1.42), (g * .20, .01, 1.15), .016, B); c.rod((g * .20, .01, 1.14), (g * .22, -.04, .90), .014, B); c.ball((g * .222, -.045, .865), (.024, .018, .035), B); [c.rod((g * (.21 + .012 * k), -.048, .85), (g * (.205 + .017 * k), -.055, .785), .0065, B) for k in range(3)]
        c.rod((g * .085, 0, .92), (g * .095, -.01, .52), .020, B); c.ball((g * .095, -.012, .505), .030, B); c.rod((g * .095, -.01, .49), (g * .095, .01, .12), .017, B); c.ball((g * .095, -.035, .085), (.030, .075, .022), B)
    c.torus((0, .005, 1.495), .070, .026, wood(0xB9372F, 0x7E231F, 20, .5), flat=1.1); c.line([(.04, -.075, 1.49), (.06, -.12, 1.38), (.055, -.115, 1.24)], .028, wood(0xB9372F, 0x7E231F, 20, .5), .032)
@piece('stool', 1.1, 900, (-2.35, 6.75, FL, 0))
def _(c): [c.rod((0, 0, .12), (.22 * math.cos(a), .22 * math.sin(a), .03), .016, CHROME) for a in np.arange(5) * tau / 5]; c.rod((0, 0, .10), (0, 0, .48), .022, CHROME); c.cyl((0, 0, .46), .18, .08, 0x4F7F92, .03)
@piece('poster', 1.2, 2200, (IX - .036, 6.75, FL + 1.95, -90))
def _(c):
    def art(p): p.tone((-.52, 0xF4E4C0), (.52, 0xF6D9A0)); a = np.arctan2(p.z + .05, p.x); p.lay(np.sin(a * 14) * .02, 0xF2CB86, soft_=.004); p.lay(p.z + .23, 0xA9553A); p.lay(np.abs((p.x / .08) % 1 - .5) * .08 - .02 + 9 * (p.z > -.23), 0xC4704E, a=.6)
    with painted(c, .78, 1.03, stroke=.7):
        canvas(c, .78, 1.03, art, .5); q = wood(0x4F7F92, 0x34596A, 10, .4); c.lathe([(0, -.20), (.12, -.20), (.12, -.17), (.235, .02), (.250, .02), (0, .02)], q, (0, 0, 0), .010); c.torus((0, 0, .02), .238, .016, 0x6FA0B2)
        with c.at((0, 0, .02), ax=0): c.ball((0, 0, .0), (.225, .20, .040), 0xE8A24A, .003); [c.ball((x, -.14, .026), (.034, .03, .016), k_) for x, k_ in ((-.12, 0xE0702E), (-.03, 0x6AA84F), (.06, 0xE0702E), (.14, 0xF4EDDC))]
        [c.line([(x, .1, .10), (x + .03, .1, .17), (x - .02, .1, .24), (x + .015, .1, .31)], .013, 0xF8F4EA, .006) for x in (-.09, .02, .12)]; c.text('EAT SOUP', (0, -.40, .425), .105, 0xB4472F, .004); c.text('SLEEP LOTS', (0, -.40, -.335), .066, CREAM, .004); c.text('WEAR A HAT', (0, -.40, -.435), .066, CREAM, .004)
    moulded(c, .78, 1.03, OAK, OAK2, .045, carved=False)
@piece('lightbox', 1.1, 1700, (-IX + .055, 6.35, FL + 1.95, 90))
def _(c): c.box((0, -.02, -.36), (.62, .09, .72), wh, .02); c.box((0, -.066, -.31), (.52, .012, .62), 0x18242E, .004); [c.box((g * .17, -.072, .270), (.05, .02, .035), STEEL, .005) for g in (-1, 1)]; c.box((.24, -.068, -.345), (.05, .02, .02), RED, .004)
@glows('DoctorXray', 0xBFE4F4, 1.5, 1.1, 1500, (-IX + .055, 6.35, FL + 1.95, 90))
def _(c):   # the teddy's: nothing broken
    Y = -.0745; R_ = lambda pts, r: c.line([(x, Y, z) for x, z in pts], r, 0, n=4); c.P(lambda x, y, z: np.maximum(np.abs(np.hypot(x / 1.05, z - .135) - .086) - .008, np.abs(y - Y) - .004), 0, (-.11, .11, Y - .005, Y + .005, .03, .24), .002)
    for g in (-1, 1): c.P(lambda x, y, z, g=g: np.maximum(np.abs(np.hypot(x - g * .080, z - .215) - .030) - .006, np.abs(y - Y) - .004), 0, (min(g * .04, g * .12), max(g * .04, g * .12), Y - .005, Y + .005, .17, .26), .002); c.ball((g * .034, Y, .145), (.013, .004, .015), 0); R_([(g * .035, .008), (g * .120, -.050), (g * .165, -.105)], .011); R_([(g * .030, -.190), (g * .070, -.215), (g * .110, -.265)], .013); [R_([(0, -.020 - .034 * k), (g * (.066 - .006 * k), -.030 - .034 * k), (g * (.060 - .006 * k), -.050 - .034 * k)], .0055) for k in range(4)]
    R_([(0, .030), (0, -.180)], .010); c.ball((0, Y, .100), (.018, .004, .012), 0); c.P(lambda x, y, z: np.maximum(((x / .026) ** 2 + ((z + .075) / .026 - .75 * np.sqrt(np.abs(x) / .026)) ** 2 - 1) * .011, np.abs(y - Y + .002) - .005), 0, (.0 - .035, .035, Y - .008, Y + .004, -.115, -.030), .002)
@piece('trolley', 1.4, 5200, (-3.36, 4.02, FL, 90), vox=.0022)
def _(c):   # the actual medicine
    q = wood(OAK, OAK2); [c.box((0, 0, z), (.62, .40, .035), q, .012) for z in (.22, .74)]; [c.rod((x, y, .07), (x, y, .92 if y > 0 else .78), .016, BRASS) for x in (-.28, .28) for y in (-.17, .17)]; c.rod((-.28, .17, .91), (.28, .17, .91), .016, BRASS); [c.ball((x, y, .038), (.036, .018, .036), BLACK) for x in (-.28, .28) for y in (-.17, .17)]
    p = wood(0xC8463A, 0x8E2A22, 10, .4); c.lathe([(0, 0), (.125, 0), (.145, .03), (.145, .19), (0, .19)], p, (-.11, .0, .775), .010); c.lathe([(0, .185), (.150, .185), (.140, .205), (.05, .235), (0, .235)], p, (-.11, 0, .775), .006); c.ball((-.11, 0, 1.025), .018, BLACK); [c.torus((-.11 + g * .155, 0, .905), .024, .009, BLACK, 1) for g in (-1, 1)]; c.rod((-.02, -.05, .99), (.05, -.11, 1.09), .008, STEEL)
    for k in range(4): c.cup((.16, .02, .775 + k * .026), .070, .045, (0x4F7F92, CREAM, 0xE9B53E, CREAM)[k], .006, .036)
    c.cup((.05, -.13, .775), .056, .042, CREAM, .006, .034, fill=0xE8A24A); [c.box((x, 0, .255), (.20, .26, .10), w, .03) for x, w in ((-.16, wood(CREAM, 0xD2C6A8, 40, .5)), (.12, wood(0xBFD8CC, 0x8EB2A2, 40, .5)))]; c.box((0, -.208, .665), (.54, .014, .090), CREAM, .005); c.text('ONE BOWL PER SNIFFLE', (0, -.217, .706), .027, 0xB4472F, .004)
@piece('crutches', 1.7, 2600, (IX - .12, 4.62, FL, -90), vox=.0022)
def _(c):
    q = wood(PINE, PINE2)
    for x, a in ((-.10, 3), (.12, -4)):
        with c.at((x, 0, 0), ax=-4, ay=a): [c.line([(0, 0, .30), (g * .045, 0, .55), (g * .055, 0, 1.22)], .012, q) for g in (-1, 1)]; c.rod((0, 0, .03), (0, 0, .34), .014, q); c.rod((-.055, 0, .82), (.055, 0, .82), .015, OAK2); c.box((0, 0, 1.20), (.16, .045, .05), wood(0xC8B49A, 0x9A8468), .02); c.ball((0, 0, .025), (.022, .022, .025), BLACK)
@piece('cast', .8, 2600, (IX - .32, 3.95, FL + 1.325, -90), vox=.0021)
def _(c):   # somebody's old plaster, signed, and in flower
    w = wood(0xF6F2E8, 0xD6CEBC, 40, .5); c.rod((0, .03, .05), (0, .03, .22), .052, w, .060, .01); c.ball((0, -.025, .042), (.050, .105, .042), w, .02); [c.ball((x, -.118, .040), .014, 0xF0C4A0) for x in (-.024, 0, .024)]; [c.torus((0, .03, .075 + j * .032), .056 + .002 * j, .0035, 0xE4DCCA) for j in range(5)]; [c.line([(-.03 + j * .012, -.028, .16 - .02 * k), (-.024 + j * .012, -.030, .172 - .02 * k), (-.018 + j * .012, -.028, .16 - .02 * k)], .0022, (0xC8463A, 0x4E8FB8, 0x3F6B4A)[k]) for k in range(3) for j in range(4)]
    for x, y, h, k in ((-.03, .03, .40, 0), (.03, .05, .44, 1), (.0, .0, .36, 2)): c.line([(x * .6, .03, .20), (x * 1.4, y, h - .08), (x * 2, y, h)], .0055, GREEN3); [c.ball((x * 2 + .026 * math.cos(a), y - .004, h + .026 * math.sin(a)), (.016, .010, .016), (0xE9B53E, 0xE58AB0, 0xF6F2E8)[k], .002) for a in np.arange(6) * tau / 6]; c.ball((x * 2, y - .012, h), .012, 0x8A5C2A if k != 1 else 0xF2D25A)
@piece('rug', 1.9, 1500, (-2.05, 2.07, FL + .002, 0))
def _(c): c.P(lambda x, y, z: np.maximum((np.hypot(x / .66, y / .92) - 1) * .66, np.abs(z - .010) - .012 - .004 * np.sin(np.hypot(x / .66, y / .92) * 62 + .4 * np.sin(np.arctan2(y, x) * 40))), lambda x, y, z: pick((0x4F7F92, 0xF0E6CC, 0xB4472F, 0x789880, 0xE9C06A), (np.floor(np.hypot(x / .66, y / .92) * 9.8) % 5) / 5 + .1), (-.68, .68, -.94, .94, -.01, .03), .003)
@piece('screenlamp', 1.9, 1200, (-3.45, 5.10, FL, 40))
def _(c): c.cyl((0, 0, 0), .16, .04, IRON, .015); c.rod((0, 0, .03), (0, 0, 1.45), .016, wh); c.line([(0, 0, 1.44), (.04, -.06, 1.62), (.12, -.22, 1.66), (.18, -.34, 1.58)], .013, WH); c.lathe([(0, .10), (.05, .10), (.13, -.03), (.12, -.04), (.03, .05), (0, .05)], wood(SAGE, SAGE2), (.19, -.36, 1.50), .006)
glows('DoctorLamp', 0xFFE2A8, 2.2, 1, 60, (-3.45, 5.10, FL, 40))(lambda c: c.ball((.19, -.36, 1.475), .042, 0))
piece('clock', 1.2, 800, (0, Y1 - .04, FL + 2.45, 0))(lambda c: clock(c, .18, wh)); piece('plant', 1.5, 1500, (.95, .52, FL, 0, 1.25), (3.35, Y1 - .42, FL, 60, 1.2))(lambda c: pot_plant(c, 17, .16, 0xE8E0CC))
piece('bin', 1.4, 900, (2.52 - .05, Y1 - .30, FL, 0, .75))(lambda c: bin_(c, WH))
piece('mat', 1.8, 400, (0, .72, FL + .002, 0))(lambda c: (c.box((0, 0, 0), (1.10, .64, .018), 0x4F7560, .008), c.text('AH CHOO', (0, 0, .018), .11, CREAM, .003, up=True)))
def solids():
    return boxes('DoctorInside-colonly', [R.floor(), (-IX + .36, 2.07, FL, .58, 3.3, .9), (CX, CY, FL, .76, 2.4, 1.2), (CX + .78, CY + .15, FL, .5, .5, .9), (IX - .30, 3.95, FL, .60, .50, 1.35), (IX - .30, 1.02, FL, .60, .50, 1.35), (-2.38, YC, FL, 2.74, .14, 2.3), (-IX + .50, 6.25, FL, .72, 1.86, .85), (-.55, Y1 - .42, FL, .46, .60, 1.4), (1.15, Y1 - .34, FL, 2.15, .66, 1.2), (3.22, 5.35, FL, .5, .5, 1.75), (-2.35, 6.75, FL, .4, .4, .55), (-3.45, 5.10, FL, .34, .34, 1.5), (.95, .52, FL, .4, .4, .8), (3.35, Y1 - .42, FL, .4, .4, .8), (2.47, Y1 - .30, FL, .36, .36, .62), (-3.36, 4.02, FL, .44, .66, 1.0)])
VIEWS = {'in': ((.1, .45, 2.0), (-.2, 6, 1.4)), 'wait': ((1.2, 3.6, 2.0), (-3.6, 1.8, .9)), 'desk': ((-.2, 1.6, 2.0), (3.2, 2.9, 1.3)), 'surgery': ((.6, 4.9, 2.0), (-2.6, 7.0, 1.3)), 'bones': ((1.0, 5.1, 1.9), (3.4, 6.4, 1.3)), 'left': ((-1.6, 2.1, 2.0), (-3.8, 2.1, 2.1)), 'ilse': ((1.3, 2.5, 2.05), (3.8, 2.5, 2.2)), 'xray': ((-1.6, 5.9, 2.0), (-3.8, 6.4, 2.0)), 'soup': ((-1.6, 3.6, 1.9), (-3.5, 4.1, 1.0)), 'cast': ((2.0, 4.6, 2.0), (3.7, 4.2, 1.4)), 'back': ((-.4, 7.0, 2.0), (1.0, 1.0, 1.1))}
if __name__ == '__main__': SHOP.build('clay_doctor_in', None, solids, views=VIEWS, size=2048)
