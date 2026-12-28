"""
The inside of the station's taxi in clay (Christian, 2026-12-27): you ride in the back of it (godot/scripts/taxi.gd), so it is made as finely as a room.
The car itself is npc_taxi.glb (build_npc_cars.py, `bare`: no cabin of its own). Car space, Blender's axes: front +Y, z 0 the ground, the driver's side -X.
Writes clay_taxi_inside.glb: NoColTaxiInside (+Glow: TaxiDial, TaxiDome), and CardL/R/BL/BR, the four doors' linings, which hang on the car's own doors.
    blender -b --factory-startup --python blender/build_taxi_inside.py -- [--out dir] [--preview prefix --only a,b --views back]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

SHOP = Shop('TaxiInside'); piece, glows = SHOP.piece, SHOP.glows
HIDE, HIDE2, PIPE, CREAM_, CREAM2, MUST, MUST2, RUBBER, CHROME_, WALNUT, WALNUT2 = 0x8C4A2E, 0x5E2C1C, 0xEBD9B0, 0xEADFC6, 0xD2C2A0, 0xD9A23A, 0xA87420, 0x2E2A2C, 0xC9C6C0, 0x6E4326, 0x452615
hide_, cream, must, rubber, walnut = shade(HIDE, HIDE2, 14, .4), shade(CREAM_, CREAM2, 6, .4), shade(MUST, MUST2, 6, .35), shade(RUBBER, 0x1E1B1D, 12, .5), grain(WALNUT, WALNUT2, 0, 36, .55)
FLOOR, BELT, HALF = .400, 1.0, .765
WHEEL, HEAD = (-.34, .09, .965), 1.545          # the steering wheel (CarRider.CABBIE_GRIP is measured to it); the headlining's top
def seam(q, w=.012): return 1 - ss(np.abs(q), 0, w)

def bench(c, y, w, back, cols=hide_):   # a sprung bench in pleated hide, piped in cream, its cushion top .575 over the ground (npc_taxi's SeatL)
    n = max(3, round(w / .125)); pl = lambda x: .010 * np.abs(np.sin((x / w + .5) * n * math.pi)) ** .6
    paint_ = lambda x, y_, z: mix(cols(x, y_, z), HIDE2, .55 * seam((x / w + .5) * n % 1 - .0, .10) + .55 * seam(1 - (x / w + .5) * n % 1, .10))
    with c.at((0, y, 0), ax=4):
        c.P(lambda x, Y, z: soft([np.abs(x) - w / 2 + .045, np.abs(Y) - .205, np.abs(z - .495) - .028 - pl(x) * (z > .5) + .02 * ss(np.abs(Y), .16, .25)], .045), paint_, (-w / 2 - .01, w / 2 + .01, -.26, .26, .40, .61), .008)
        c.line([(-w / 2 + .04, .247, .525), (w / 2 - .04, .247, .525)], .009, PIPE)
    with c.at((0, y - .225, .49), ax=13):
        c.P(lambda x, Y, z: soft([np.abs(x) - w / 2 + .045, np.abs(Y) - .017 - pl(x) * (Y > 0) - .018 * bump(z, back - .05, .06), np.abs(z - back / 2) - back / 2 + .045], .045), paint_, (-w / 2 - .01, w / 2 + .01, -.09, .10, -.01, back + .01), .008)
        c.line([(-w / 2 + .03, .071, back - .135), (w / 2 - .03, .071, back - .135)], .009, PIPE); c.line([(-w / 2 + .04, -.01, back - .001), (w / 2 - .04, -.01, back - .001)], .009, PIPE)
    c.box((0, y - .02, FLOOR), (w - .06, .42, .07), rubber, .01)

@piece('front', 1.45, 9000, (0, 0, 0, 0), vox=.0026)
def _(c):   # the front bench, and what its back has for whoever rides behind: a robe rail and a map pocket
    bench(c, -.36, 1.40, .53)
    with c.at((0, -.585, .49), ax=13):
        c.box((0, -.078, .03), (1.28, .022, .44), cream, .03); c.line([(-.52, -.085, .40), (-.50, -.130, .405), (.50, -.130, .405), (.52, -.085, .40)], .011, CHROME_)
        c.box((.31, -.098, .07), (.40, .028, .20), hide_, .02); c.line([(.12, -.116, .268), (.50, -.116, .268)], .006, PIPE)
        with c.at((.24, -.106, .13), ay=-6): c.box((0, 0, .02), (.15, .012, .20), 0xE9DDBC, .004); c.box((0, -.003, .165), (.15, .012, .05), 0x3D6B4F, .004)   # a folded map, a paper
        with c.at((.38, -.104, .13), ay=5): c.box((0, 0, .02), (.13, .010, .17), 0xF3EEDF, .004); [c.box((0, -.004, .08 + .025 * i), (.10, .010, .006), 0x8A8378, .002) for i in range(4)]
@piece('licence', .5, 1900, (0, 0, 0, 0), vox=.0026)
def _(c):   # his licence, in a walnut frame
    with c.at((0, -.585, .49), ax=13):
        c.box((-.34, -.096, .14), (.27, .018, .19), walnut, .012); c.box((-.34, -.104, .155), (.235, .012, .16), 0xF2E9D0, .006); c.text('CAB 7', (-.34, -.110, .285), .040, 0x8E2F2C, .005); c.text('MAPLEWOOD', (-.34, -.110, .243), .024, 0x2A3B5C, .004); c.text('FALLS TAXI', (-.34, -.110, .213), .024, 0x2A3B5C, .004)
        c.text('MIND THE ICE', (-.34, -.110, .180), .020, 0x6E5A44, .003)
@piece('rear', 1.45, 7600, (0, 0, 0, 0), vox=.0026)
def _(c): bench(c, -1.36, 1.40, .48); c.box((0, -1.60, .52), (.07, .05, .02), hide_, .01)
def tartan(x, y, z): return mix(mix(mix(paint(len(x), 0x9E3029), 0x24463A, .6 * (np.sin(x * 62) > .35)), 0x24463A, .6 * (np.sin(y * 62 + z * 62) > .35)), 0xE9C15A, .9 * ((np.abs(np.sin(x * 31 + .4)) < .07) | (np.abs(np.sin((y + z) * 31 + .4)) < .07)))
@piece('rug', .8, 2600, (-.43, -1.38, .580, 0), vox=.0026)
def _(c):   # a tartan rug over the far seat, folded, for cold knees
    for i, (w, d) in enumerate(((.40, .30), (.39, .28), (.37, .27))): c.P(lambda x, y, z, i=i, w=w, d=d: soft([np.abs(x) - w / 2 - .008 * np.sin(y * 40 + i), np.abs(y - .01 * i) - d / 2 - .008 * np.sin(x * 35), np.abs(z - .022 - .034 * i - .006 * np.sin(x * 17 + i) * np.sin(y * 13)) - .015], .013), tartan, (-w / 2 - .02, w / 2 + .02, -d / 2 - .03, d / 2 + .04, -.005, .04 + .036 * i + .01), .003)
    for i in range(12): c.rod((-.19 + .034 * i, -.150, .020), (-.19 + .034 * i + .004 * (i % 3), -.172, .006), .0055, (0x9E3029, 0xE9C15A, 0x24463A)[i % 3])

@piece('floor', 2.2, 5200, (0, 0, 0, 0), vox=.0028)
def _(c):   # ribbed rubber over the hump, a snowy mat behind
    hump = lambda x: .075 * (1 - ss(np.abs(x), .06, .17))
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - FLOOR + .012 - hump(x)) - .014 - .004 * (np.abs(np.sin(x * 105)) > .55), np.abs(x) - HALF - .012), np.abs(y + .32) - .92), rubber, (-HALF - .015, HALF + .015, -1.24, .60, FLOOR - .03, FLOOR + .10), .004)
    for x in (-.42, .42): c.box((x, -.86, FLOOR), (.46, .34, .014), 0x4A3A30, .012); [c.box((x, -.86 - .13 + .043 * k, FLOOR + .010), (.40, .014, .010), 0x5E4C3E, .004) for k in range(7)]
    for g in (-1, 1): c.box((g * (HALF - .008), -.66, FLOOR), (.05, 1.15, .035), CHROME_, .008)

@piece('dash', 1.5, 8600, (0, 0, 0, 0), vox=.0024)
def _(c):   # mustard steel under a padded roll, two dials, the wireless, the heater, the glovebox
    face = lambda z: .425 - .10 * (z - .80)
    P = np.array([(.585, 1.005), (.47, 1.010), (.40, .985), (.375, .955), (.385, .925), (.415, .905), (.425, .80), (.445, .745), (.585, .735)])
    c.P(lambda x, y, z: np.maximum(poly2(y - .05 * (x / .75) ** 2 * 0, z, P) - .004, np.abs(x) - HALF + .015), lambda x, y, z: np.where((z > .915)[:, None], hide_(x, y, z), must(x, y, z)), (-HALF, HALF, .36, .60, .72, 1.03), .006)
    c.line([(-HALF + .03, .388, .912), (HALF - .03, .388, .912)], .007, CHROME_); c.line([(-HALF + .03, .425, .758), (HALF - .03, .425, .758)], .006, CHROME_)
    for x, r in ((-.42, .062), (-.26, .062)):
        with c.at((x, .413, .840), ax=90):
            c.lathe([(0, 0), (r, 0), (r, .014), (r - .008, .020), (r - .012, .012), (0, .010)], CHROME_, r=.003); c.cyl((0, 0, .010), r - .012, .004, 0xF4ECD2, .001)
            for k in range(9): a = math.radians(-120 + 30 * k); c.rod(((r - .020) * math.sin(a), (r - .020) * math.cos(a), .0145), ((r - .014) * math.sin(a), (r - .014) * math.cos(a), .0145), .0022, 0x33302C)
            a = -.9 if x < -.3 else .5; c.rod((0, 0, .017), ((r - .024) * math.sin(a), (r - .024) * math.cos(a), .017), .0026, 0xB9372F); c.ball((0, 0, .017), .006, 0x33302C)
    c.box((0, .405, .790), (.27, .030, .095), walnut, .012); [c.rod((-.10 + .025 * i, .389, .800), (-.10 + .025 * i, .389, .826), .005, CREAM_) for i in range(9)]   # the wireless
    for x in (-.108, .108):
        with c.at((x, .390, .858), ax=90): c.cyl((0, 0, 0), .017, .020, 0xE9DDBE, .004)
    c.box((.40, .408, .775), (.36, .016, .115), must, .012); c.box((.40, .398, .868), (.07, .014, .012), CHROME_, .004); c.text('CAB 7', (.40, .399, .820), .040, 0x5E2C1C, .005)
    for i in range(5): c.box((0, .418, .748 + .0085 * i - .006), (.20, .010, .004), 0x5A4A2A, .001)
    # what stands on it: the meter with its flag, a pine sprig, a little carved deer
    c.box((.13, .470, 1.000), (.19, .085, .105), 0x33302C, .014); c.box((.13, .424, 1.015), (.165, .010, .075), CHROME_, .008); c.box((.13, .420, 1.024), (.148, .010, .040), 0xF4ECD2, .004); c.text('0.00', (.13, .4135, 1.044), .030, 0x8E2F2C, .003)
    c.rod((.235, .47, 1.08), (.262, .47, 1.12), .006, CHROME_); c.box((.262, .47, 1.112), (.010, .070, .042), 0xB9372F, .005)
    with c.at((-.05, .445, 1.004), az=150): [c.ball(p, r, 0x9A6238) for p, r in (((0, 0, .046), (.018, .030, .017)), ((0, .032, .078), (.011, .013, .011)), ((0, .044, .075), (.007, .010, .007)))]; c.rod((0, .020, .055), (0, .030, .078), .009, 0x9A6238); [c.rod((g * .011, y, .040), (g * .012, y, .002), .0045, 0x7A4A28) for g in (-1, 1) for y in (-.018, .018)]; [c.line([(g * .006, .030, .086), (g * .018, .026, .104), (g * .013, .034, .118)], .0032, 0x5A3820) for g in (-1, 1)]; c.ball((0, .054, .076), .0045, 0xB9372F)
    # behind it the column, and the gear stick
    c.rod((WHEEL[0], WHEEL[1] + .01, WHEEL[2] - .012), (WHEEL[0], .43, .800), .022, 0x3A332E); c.line([(WHEEL[0] + .02, .17, .925), (WHEEL[0] + .10, .14, .945), (WHEEL[0] + .175, .11, .965)], .007, CHROME_); c.ball((WHEEL[0] + .180, .108, .967), .014, CREAM_)
    for x in (-.46, -.30, -.17): c.box((x, .43, .50), (.062, .014, .085), rubber, .006); c.rod((x, .44, .54), (x, .57, .60), .008, IRON)
@piece('wheel', .9, 3000, (WHEEL[0], WHEEL[1], WHEEL[2], 0), vox=.0026)
def _(c):
    with c.at((0, 0, 0), ax=63):
        c.torus((0, 0, 0), .172, .0125, lambda x, y, z: mix(paint(len(x), 0x3A2A22), 0x241A16, .5 * (np.abs(np.sin(np.arctan2(y, x) * 24)) < .3))); c.lathe([(0, -.014), (.044, -.014), (.044, .010), (.030, .022), (0, .026)], CREAM_, r=.004); c.lathe([(0, .024), (.018, .024), (.014, .032), (0, .033)], 0xB9372F, r=.002)
        [c.rod((.03 * math.sin(a), .03 * math.cos(a), 0), (.165 * math.sin(a), .165 * math.cos(a), 0), .008, CHROME_) for a in (math.pi, math.pi * 5 / 3, math.pi / 3)]; c.torus((0, 0, .012), .110, .0055, CHROME_)

@piece('lining', 2.2, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):   # the headlining, its listing seams, and the rail round it
    top = lambda x: HEAD - .010 - .070 * np.clip(np.abs(x) / .64, 0, 1.1) ** 4
    c.P(lambda x, y, z: smax(np.abs(z - top(x) + .006 * (1 - ss(np.abs((y / .30) % 1 - .5) * .30, 0, .05))) - .008, np.maximum(np.abs(x) - .620, np.abs(y + .72) - .73), .01), cream, (-.63, .63, -1.46, .02, HEAD - .12, HEAD + .01), .004)
@piece('visors', .8, 1100, (-.35, .075, 1.475, 0), (.35, .075, 1.475, 0), vox=.0026)
def _(c):
    with c.at((0, 0, 0), ax=-24): c.P(lambda x, y, z: soft([np.abs(x) - .20, np.abs(z + .045) - .062, np.abs(y) - .009], .008), hide_, (-.21, .21, -.02, .02, -.12, .03), .003); c.line([(-.185, -.011, -.092), (.185, -.011, -.092)], .004, PIPE)
    c.rod((-.19, 0, .016), (.19, 0, .016), .006, CHROME_)
@piece('mirror', .7, 1700, (0, .140, 1.432, 0), vox=.0026)
def _(c):   # the glass is the game's (taxi.gd): it faces back, 1 mm in front of this; a pair of felt dice and a pine tree hang from it
    c.P(lambda x, y, z: soft([np.abs(x) - .128, np.abs(z) - .038, np.abs(y - .010) - .012], .012), CHROME_, (-.135, .135, -.01, .03, -.045, .045), .002); c.line([(0, .02, .02), (0, .05, .06), (0, .03, .098)], .008, CHROME_)
    c.line([(-.035, -.004, -.036), (-.038, -.012, -.085), (-.036, -.010, -.128)], .0022, CREAM_); c.line([(-.030, -.004, -.036), (-.016, -.014, -.075), (-.010, -.012, -.100)], .0022, CREAM_)
    for (x, z, a), h in zip(((-.040, -.150, 14), (-.006, -.122, -20)), (0xB9372F, 0xB9372F)):
        with c.at((x, -.010, z), az=a, ay=a * .6): c.box((0, 0, -.021), (.042, .042, .042), h, .009); [c.ball((u, -.0215, v), (.0045, .0025, .0045), CREAM_, .001) for u, v in ((-.010, -.010), (.010, .010), (0, 0), (-.010, .010), (.010, -.010))]; [c.ball((.0215 * g, 0, 0), (.0025, .0045, .0045), CREAM_, .001) for g in (-1, 1)]
    c.line([(.045, -.004, -.034), (.047, -.010, -.070)], .0020, CREAM_)
    with c.at((.047, -.010, -.130), az=18): c.slab([(0, .062), (.020, .034), (.010, .034), (.028, .010), (.013, .010), (.034, -.020), (.006, -.020), (.006, -.034), (-.006, -.034), (-.006, -.020), (-.034, -.020), (-.013, .010), (-.028, .010), (-.010, .034), (-.020, .034)], .008, 0x3D6B4F, r=.002)
@piece('strap', .6, 700, (-.655, -.665, 1.335, 90), (.655, -.665, 1.335, -90), vox=.0026)
def _(c): c.line([(-.030, 0, .100), (-.040, -.012, .02), (-.030, -.020, -.050), (0, -.022, -.068), (.030, -.020, -.050), (.040, -.012, .02), (.030, 0, .100)], .0095, hide_); [c.ball((g * .030, 0, .104), (.014, .010, .014), CHROME_) for g in (-1, 1)]
@piece('dome', .6, 700, (0, -.62, HEAD - .020, 0), vox=.0026)
def _(c): c.lathe([(0, 0), (.066, 0), (.066, -.010), (.054, -.018), (0, -.018)], CHROME_, r=.003)
glows('TaxiDome', 0xFFDDA0, 1.5, 1, 200, (0, -.62, HEAD - .040, 0))(lambda c: c.ball((0, 0, 0), (.050, .050, .016), 0))
glows('TaxiDial', 0xFFC060, 1.1, 1, 60, (0, .388, .858, 0))(lambda c: c.box((0, 0, -.014), (.165, .004, .028), 0, .002))
glows('TaxiDial', 0xFFC060, .9, 1, 60, (.13, .4185, 1.026, 0))(lambda c: c.box((0, 0, -.004), (.142, .003, .004), 0, .001))

# ---------------------------------------------------------------- the doors' linings, each in its own door's space (the hinge at the origin, the ground z 0)
IN = lambda z: np.interp(z, [.37, .46, .80, .92, 1.0], [.770, .791, .791, .772, .742])   # the steel's inside, out from the car's middle
def card(name, node, sg, hinge, outline, y0, y1, crank, pull):
    @piece(name, 1.0, 2300, (sg * .83, hinge, 0, 0), vox=.0026)
    def _(c):
        P = np.array(outline, float) - (hinge, 0); X = lambda z: sg * (IN(z) - .83 * 1); a = y0 - hinge; b = y1 - hinge
        def col(x, y, z): q = np.where((z > .775)[:, None], cream(x, y, z), hide_(x, y, z)); return mix(q, HIDE2, .5 * seam((y / .105) % 1 - .5, .09) * (z < .70) * (z > .47))
        d = lambda x, y, z: soft([poly2(y, z, P), np.abs(x - X(z) + sg * .010) - .011 - .006 * np.abs(np.sin(y / .105 * math.pi)) * (z < .70) * (z > .47)], .006)
        c.P(d, col, (min(X(.4), X(1.0)) - .05, max(X(.4), X(.6)) + .05, a - .02, b + .02, .36, 1.01), .003)
        w = lambda z, o: X(z) - sg * o
        c.line([(w(.775, .026), a + .035, .775), (w(.775, .026), b - .035, .775)], .006, CHROME_); c.line([(w(.985, .020), a + .03, .985), (w(.985, .020), b - .03, .985)], .010, walnut)
        m = pull - hinge; c.P(lambda x, y, z: soft([np.abs(x - w(.70, .055)) - .034, np.abs(y - m) - .155, np.abs(z - .705) - .022], .018), hide_, (w(.70, .055) - .04, w(.70, .055) + .04, m - .17, m + .17, .67, .74), .004); c.line([(w(.70, .085), m - .13, .727), (w(.70, .085), m + .13, .727)], .0055, PIPE)   # the armrest
        k = crank - hinge; c.rod((w(.865, .020), k, .865), (w(.865, .050), k, .865), .013, CHROME_); c.line([(w(.865, .052), k, .865), (w(.865, .056), k + .030, .828), (w(.865, .056), k + .048, .800)], .007, CHROME_); c.rod((w(.80, .052), k + .048, .800), (w(.80, .088), k + .048, .800), .011, CREAM_)   # the window's crank
        h = crank - .17 - hinge if name in ('cardL', 'cardR') else crank + .19 - hinge; c.ball((w(.90, .022), h, .895), (.008, .024, .016), CHROME_); c.line([(w(.90, .040), h, .895), (w(.90, .044), h - .045, .888), (w(.90, .040), h - .085, .888)], .0075, CHROME_)   # the handle
FRONT = [(.105, .42), (.105, .975), (-.615, .975), (-.615, .42)]; BACK = [(-.715, .42), (-.715, .975), (-1.435, .975), (-1.430, .765), (-1.345, .685), (-1.275, .590), (-1.215, .42)]
for sg, s in ((-1, 'L'), (1, 'R')): card('card' + s, 'Card' + s, sg, .15, FRONT, -.62, .11, -.12, -.40); card('back' + s, 'CardB' + s, sg, -.69, BACK, -1.44, -.71, -.86, -1.05)

VIEWS = {'licence': ((-.15, -1.15, 1.05), (-.30, -.65, .72)), 'back': ((.24, -1.22, 1.20), (-.02, .4, 1.0)), 'driver': ((.05, -.95, 1.32), (-.30, .5, .90)), 'dash': ((-.02, -.35, 1.25), (0, .5, .90)), 'seats': ((0, .30, 1.35), (0, -1.4, .75)), 'rear': ((.0, -.62, 1.25), (0, -1.5, .60)), 'left': ((.40, -1.0, 1.15), (-.8, -.85, .75)), 'right': ((-.40, -.2, 1.15), (.8, -.35, .75)), 'roof': ((.1, -1.3, .95), (0, -.1, 1.55)), 'mirror': ((.10, -.30, 1.36), (0, .14, 1.36))}
MOVE = {'cardL': 'CardL', 'cardR': 'CardR', 'backL': 'CardBL', 'backR': 'CardBR'}
if __name__ == '__main__': SHOP.build('clay_taxi_inside', movers=MOVE, views=VIEWS, size=2048)
