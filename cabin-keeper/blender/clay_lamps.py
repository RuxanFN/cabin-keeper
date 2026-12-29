"""
Three little lamps from the shop (`lamps`, 2026-12-28), for
build_cabin_clay.py -- --set lamps (clay_lamps.glb). As clay_inside.py: metres, front facing -Y, z 0 what it stands on.
What is lit is 'ShadeGlow': InnDress gives it a light and lets it go out with the power.
"""
from build_cabin_clay import *
from build_cabin_clay import PIECES as _ALL
import clay_inside
from clay_inside import W, many, cloth, knob
_before = set(_ALL)
def slot_colours(): return clay_inside.slot_colours()
def glow(f=9, amt=.30): return ('ShadeGlow', lambda x, y, z: tone(len(x), (.90, .60, .36), amt * (1 + noise(x, y, z, f)) * .5))

@piece('lamps', 'globe', 6500, [('Lamp_globe', Matrix.Identity(4), None)], S=1.6, vox=.0032, hide=lambda x, y, z, n: z < .002)
def _(c):   # a paper globe over three peeled sticks
    top = 1.02
    for i in range(3):
        a = math.radians(90 + i * 120); f = lambda r, a=a: (math.cos(a) * r, math.sin(a) * r)
        c.line([(*f(.215), .016), (*f(.150), .36), (*f(.062), .74), (*f(-.030), top)], .017, W('oak:WoodLight', 2, i), .013); c.ball((*f(.216), .016), (.024, .024, .016), W('oak:Wood', 2))
        for h, r in ((.30, .164), (.58, .104)): c.ball((*f(r), h), (.021, .021, .012), W('oak:WoodLight', 2, i + h))   # a knot in the stick
    c.P(lambda x, y, z: np.hypot(np.hypot(x, y) - .056, (z - .748) * .6) - .018 - .003 * np.sin(np.arctan2(y, x) * 9 + z * 260), ('Jute', mottle(60, .5)), (-.085, .085, -.085, .085, .71, .79))   # bound with cord
    c.cyl((0, 0, top - .014), .066, .026, W('oak:Wood'), .008)
    def paper(x, y, z):   # thin ribs of cane round it, the paper drawn in between them
        u = np.clip((z - 1.225) / .197, -1, 1); return ell(x, y, z, (0, 0, 1.225), (.215, .215, .197)) + .0052 * (1 - np.abs(np.cos(np.arcsin(u) * 7.5)))
    rib = lambda x, y, z: tone(len(x), (.74, .44, .24), .85 * ss(np.abs(np.cos(np.arcsin(np.clip((z - 1.225) / .197, -1, 1)) * 7.5)), .955, .995) + .16 * (1 + noise(x, y, z, 12)) * .5 + .30 * ss(np.abs(z - 1.225), .12, .20))
    c.P(paper, ('ShadeGlow', rib), (-.23, .23, -.23, .23, 1.02, 1.43)); c.cyl((0, 0, 1.408), .058, .022, W('oak:Wood'), .008); c.ball((0, 0, 1.440), (.020, .020, .017), W('oak:WoodLight'))

@piece('lamps', 'cottage', 5200, [('Lamp_cottage', Matrix.Identity(4), None)], S=.7, vox=.0021, hide=lambda x, y, z, n: z < .002)
def _(c):   # a little cottage with a light on inside: a thick snowy roof, a round door, a leaning chimney
    c.cyl((0, 0, 0), .148, .022, W('oak:Wood', 0), .010); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .018), (.140, .140, .017)) - .003 * noise(x, y, z, 40), 'Snow', (-.15, .15, -.15, .15, .008, .042))
    wall = lambda x, y, z: mix(paint(len(x), 0xE9D9BC), 0xBFA27C, .35 * ss(noise(x, y, z, 45), .1, 1))
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .105), (.092, .070, .100), .012), (z - .235 + np.abs(x) * 1.0) * .707, .008) - .0016 * noise(x, y, z, 55), many(wall), (-.10, .10, -.08, .08, .02, .24))
    roof = lambda x, y, z: smax(np.abs((z - .238 + np.abs(x) * .96) * .72) - .013, np.maximum(np.abs(y) - .092, np.abs(x) - .128), .012)
    c.P(lambda x, y, z: roof(x, y, z) - .0022 * np.sin(y * 170) * (np.abs(x) > .01), many(lambda x, y, z: mix(paint(len(x), 0x9A3A30), 0x5E211D, .55 * ss(np.sin(y * 170), -.2, -.95))), (-.14, .14, -.105, .105, .09, .26))
    c.P(lambda x, y, z: smax(np.abs((z - .264 + np.abs(x) * .90) * .74) - .016 - .004 * noise(x, y, z, 32), np.maximum(np.abs(y + .004) - .090, np.abs(x) - .092 - .016 * np.sin(y * 48 + (x > 0) * 2)), .014), 'Snow', (-.13, .13, -.11, .11, .13, .30), .006)
    with c.at((.058, .034, .205), ay=5):
        c.box((0, 0, 0), (.040, .040, .092), many(lambda x, y, z: mix(paint(len(x), 0x8C6A54), 0x5A4136, ss(np.sin(z * 300), .55, .95))), .007); c.ball((0, 0, .097), (.027, .027, .013), 'Snow')
    c.P(lambda x, y, z: smax(np.where(z < .092, np.abs(x) - .025, np.hypot(x, z - .092) - .025), np.abs(y + .071) - .008, .003), many(lambda x, y, z: mix(paint(len(x), 0x4F6A4C), 0x2F4431, ss(np.sin(x * 420), .5, .95))), (-.03, .03, -.083, -.06, .034, .12)); c.ball((.014, -.081, .078), .0042, 'Brass')
    def pane(at, az, r=.019, hw=.017):
        with c.at(at, az=az):
            c.box((0, 0, -r - .005), (hw * 2 + .011, .010, r * 2 + .010), W('oak:Wood', 2), .004); c.box((0, -.0045, -r), (hw * 2, .008, r * 2), glow(30, .25), .003)
            c.box((0, -.0085, -r), (.0045, .005, r * 2), W('oak:Wood', 2), .002); c.box((0, -.0085, -.002), (hw * 2, .005, .0045), W('oak:Wood'), .002); c.box((0, -.007, -r - .010), (hw * 2 + .022, .017, .008), 'Snow', .004)
    for x in (-.060, .060): pane((x, -.070, .100), 0)
    for y in (-.030, .030): pane((-.092, y, .100), -90); pane((.092, y, .100), 90)
    for x in (-.045, .045): pane((x, .070, .100), 180)
    with c.at((0, -.071, .170), ax=90): c.cyl((0, 0, -.004), .020, .010, W('oak:Wood'), .003); c.cyl((0, 0, .003), .014, .007, glow(30, .2), .003)   # the round one in the gable
    for x, y, h in ((-.118, -.030, .075), (.116, .052, .062)):   # two firs beside it
        for i in range(3): c.lathe([(0, 0), (.027 - i * .006, 0), (.005, h * .5), (0, h * .5)], many(lambda x, y, z: mix(paint(len(x), 0x3E5A3C), 0x2A4030, ss(noise(x, y, z, 120), 0, 1))), (x, y, .026 + i * h * .30), .003)
        c.ball((x, y, .026 + h * 1.10), (.007, .007, .010), 'Snow')

@piece('lamps', 'acorn', 4200, [('Lamp_acorn', Matrix.Identity(4), None)], S=.6, vox=.0021, hide=lambda x, y, z, n: z < .002)
def _(c):   # a glowing acorn in its cup, sitting on a slice of log
    bark = lambda x, y, z: tone(len(x), (.42, .34, .30), ss(np.sin(np.arctan2(y, x) * 17 + 2 * np.sin(z * 90)), -.3, .8) * .85); rings = lambda x, y, z: tone(len(x), (.62, .48, .36), .6 * ss(np.sin(np.hypot(x + .008, y) * 420), .1, .9))
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .090 - .004 * np.abs(np.sin(np.arctan2(y, x) * 8.5)), np.abs(z - .019) - .019, .007), ('Wood', bark), (-.10, .10, -.10, .10, 0, .040)); c.cyl((0, 0, .032), .083, .010, ('oak:WoodLight', rings), .003)
    def nut(x, y, z): r = np.hypot(x, y); return smin(ell(x, y, z, (0, 0, .118), (.068, .068, .076)), ell(x, y, z, (0, 0, .070), (.030, .030, .034)), .02)
    c.P(nut, ('ShadeGlow', lambda x, y, z: tone(len(x), (.84, .50, .26), .5 * ss(np.sin(np.arctan2(y, x) * 14), .3, 1) * ss(z, .05, .12) + .35 * ss(z, .13, .165))), (-.075, .075, -.075, .075, .036, .20))
    def cap(x, y, z):   # its scaly cap, pressed row by row
        a, t = np.arctan2(y, x), (z - .148) / .017; row = np.floor(t); sc = np.abs(np.sin(a * 11 + row * pi / 2)) * (1 - (t - row) * .75)
        return smax(ell(x, y, z, (0, 0, .150), (.079, .079, .060)) - .0055 * sc, .146 - z, .008)
    c.P(cap, ('oak:Wood', lambda x, y, z: tone(len(x), (.50, .38, .30), .75 * ss((z - .148) / .017 - np.floor((z - .148) / .017), .55, 1))), (-.09, .09, -.09, .09, .138, .222)); c.line([(0, 0, .203), (.004, 0, .222), (.017, -.003, .238)], .0095, W('oak:Wood', 2), .012)
    for s, a in ((1, 24), (-1, -30)):   # two oak leaves laid against its foot
        with c.at((s * .044, -.046, .043), az=a, ax=-6):
            c.P(lambda x, y, z: smax(np.hypot(x / (.62 + .20 * np.cos(y * 210)), y * .82) - .030, np.abs(z - .004 - 2.2 * x * x) - .0032, .002), many(lambda x, y, z: mix(paint(len(x), 0xA9632F), 0x74401F, ss(-np.abs(x), -.0035, -.0005))), (-.03, .03, -.04, .04, -.004, .013))

def pieces_of(room): return {k: v for k, v in _ALL.items() if k not in _before}
sheet = clay_inside.sheet
