"""
Inside Dr. Brandt's practice in clay: chairs and a pile of old magazines, the desk with its bell, and past a half-drawn curtain the couch, the scales,
the letters on the wall and Mr. Bones. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_doctor_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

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
@piece('diploma', 1.3, 1500, (IX - .045, 2.15, FL + 1.95, -90), (IX - .045, 3.0, FL + 1.95, -90, .85))
def _(c): frame(c, .72, .54, 0xF4ECD4); c.text('ILSE BRANDT', (0, -.022, .08), .055, INK, .004); [c.box((0, -.024, -.02 - .05 * k), (.44 - .1 * k, .006, .010), 0x6A6A74, .002) for k in range(3)]; c.ball((.20, -.024, -.15), (.045, .010, .045), RED); [c.rod((.20 + g * .012, -.024, -.18), (.20 + g * .03, -.024, -.235), .012, RED) for g in (-1, 1)]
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
@piece('eyechart', 1.4, 2600, (-1.75, Y1 - .04, FL + 1.85, 0))
def _(c): c.box((0, -.01, -.52), (.62, .025, 1.04), 0xF8F5EC, .01); [c.box((0, -.02, z), (.68, .04, .035), OAK2, .01) for z in (-.53, .50)]; [c.text(t, (0, -.026, z), s, INK, .005) for t, z, s in (('M', .33, .20), ('O O', .12, .13), ('S E M', -.04, .10), ('A P L E', -.17, .075), ('F A L L S', -.28, .055), ('S N O W Y', -.37, .040))]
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
@piece('poster', 1.6, 2400, (IX - .045, 6.75, FL + 1.95, -90))
def _(c): label(c, .80, 1.05, 0xF4ECD4, [('EAT SOUP', 0, .40, .085, 0xB4472F), ('SLEEP LOTS', 0, -.33, .062, 0x3F6B4A), ('WEAR A HAT', 0, -.43, .062, 0x3F6B4A)], wood(OAK, OAK2), .035, .015); c.lathe([(0, -.20), (.14, -.20), (.22, .04), (0, .04)], 0x4F7F92, (0, -.045, 0), .008, sq=.18); c.ball((0, -.05, .05), (.21, .030, .035), 0xE8A24A); [c.line([(x, -.05, .11), (x + .03, -.05, .17), (x - .02, -.05, .23), (x + .01, -.05, .29)], .011, 0xA8B4B8) for x in (-.09, .02, .12)]
@piece('screenlamp', 1.9, 1200, (-3.45, 5.10, FL, 40))
def _(c): c.cyl((0, 0, 0), .16, .04, IRON, .015); c.rod((0, 0, .03), (0, 0, 1.45), .016, wh); c.line([(0, 0, 1.44), (.04, -.06, 1.62), (.12, -.22, 1.66), (.18, -.34, 1.58)], .013, WH); c.lathe([(0, .10), (.05, .10), (.13, -.03), (.12, -.04), (.03, .05), (0, .05)], wood(SAGE, SAGE2), (.19, -.36, 1.50), .006)
glows('DoctorLamp', 0xFFE2A8, 2.2, 1, 60, (-3.45, 5.10, FL, 40))(lambda c: c.ball((.19, -.36, 1.475), .042, 0))
piece('clock', 1.2, 800, (0, Y1 - .04, FL + 2.45, 0))(lambda c: clock(c, .18, wh)); piece('plant', 1.5, 1500, (.95, .52, FL, 0, 1.25), (3.35, Y1 - .42, FL, 60, 1.2))(lambda c: pot_plant(c, 17, .16, 0xE8E0CC))
piece('bin', 1.4, 900, (2.52 - .05, Y1 - .30, FL, 0, .75))(lambda c: bin_(c, WH))
piece('mat', 1.8, 400, (0, .72, FL + .002, 0))(lambda c: (c.box((0, 0, 0), (1.10, .64, .018), 0x4F7560, .008), c.text('AH CHOO', (0, 0, .018), .11, CREAM, .003, up=True)))
def solids():
    return boxes('DoctorInside-colonly', [R.floor(), (-IX + .36, 2.07, FL, .58, 3.3, .9), (CX, CY, FL, .76, 2.4, 1.2), (CX + .78, CY + .15, FL, .5, .5, .9), (IX - .30, 3.95, FL, .60, .50, 1.35), (IX - .30, 1.02, FL, .60, .50, 1.35), (-2.38, YC, FL, 2.74, .14, 2.3), (-IX + .50, 6.25, FL, .72, 1.86, .85), (-.55, Y1 - .42, FL, .46, .60, 1.4), (1.15, Y1 - .34, FL, 2.15, .66, 1.2), (3.22, 5.35, FL, .5, .5, 1.75), (-2.35, 6.75, FL, .4, .4, .55), (-3.45, 5.10, FL, .34, .34, 1.5), (.95, .52, FL, .4, .4, .8), (3.35, Y1 - .42, FL, .4, .4, .8), (2.47, Y1 - .30, FL, .36, .36, .62)])
VIEWS = {'in': ((.1, .45, 2.0), (-.2, 6, 1.4)), 'wait': ((1.2, 3.6, 2.0), (-3.6, 1.8, .9)), 'desk': ((-.2, 1.6, 2.0), (3.2, 2.9, 1.3)), 'surgery': ((.6, 4.9, 2.0), (-2.6, 7.0, 1.3)), 'bones': ((1.0, 5.1, 1.9), (3.4, 6.4, 1.3)), 'back': ((-.4, 7.0, 2.0), (1.0, 1.0, 1.1))}
if __name__ == '__main__': SHOP.build('clay_doctor_in', None, solids, views=VIEWS, size=2048)
