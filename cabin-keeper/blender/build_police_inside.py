"""
Inside the police station in clay: pine panelling, the front desk with its bell, two desks, a map of the valley, the notice board (MISSING: one moose),
filing cabinets, coffee and doughnuts, and a cell nobody has slept in but the sergeant. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_police_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

E, SHOP, R = inside('police'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
KN, KN2, NAVY, NAVY2 = 0xB07A48, 0x84552E, 0x2F4A72, 0x203454; panel_ = grain(KN, KN2, 2, 34, .5)
R.checker(0xD8CDB4, 0xC2B596, 0x7E8C7A, 0x68766A, .60); room_walls(R, KN, KN2, 0xE6DCC0, 0xD2C49E, h=1.25, board=.22); R.casings(wood(0x9A4630, 0x6E2E1E)); R.ceiling(0xF0E8D4, 0xDDD2B8); R.beams((1.9, 4.5, 7.1), 0x7A5234, 0x4E3320)
tube_lights(SHOP, E, 'PoliceTube', [(x, y, CH, 0) for x in (-3.3, 3.3) for y in (3.2, 5.8)] + [(0, 5.8, CH, 0)], power=1.9)
# ---------------------------------------------------------------- the front desk
CX, CY = -.4, 3.15
piece('counter', 4.2, 5200, (CX, CY, FL, 0))(lambda c: (counter(c, 3.7, .70, 1.08, OAK, OAK2, grain(0x6A4228, 0x41261A, 0, 26, .5), 5), c.box((0, -.40, .97), (3.72, .03, .05), BRASS, .01)))
@piece('desksign', 1.8, 1400, (CX, CY - .20, FL + 1.09, 0))
def _(c): c.box((0, .03, 0), (.94, .09, .03), OAK2, .01); c.box((0, .02, .02), (.90, .05, .17), NAVY, .02); c.text('FRONT DESK', (0, -.008, .105), .088, CREAM, .008)
@piece('deskthings', 2, 3600, (CX, CY, FL + 1.085, 0))
def _(c):
    with c.at((1.25, .02, 0), az=180): telephone(c, BLACK)
    c.cyl((-.85, -.12, 0), .07, .02, OAK2, .006); c.lathe([(0, .02), (.058, .02), (.05, .05), (.028, .07), (0, .074)], BRASS, (-.85, -.12, 0), .004); c.ball((-.85, -.12, .082), .010, BRASS)
    with c.at((-1.35, .05, 0), az=12): paperstack(c, 2)
    c.box((.75, .05, 0), (.42, .30, .03), 0x6E2E26, .008); c.box((.75, .05, .025), (.38, .27, .025), 0xF6F0E0, .008); [c.box((.75 + g * .09, .14 - k * .035, .049), (.13, .007, .003), 0x4A5470, .001) for g in (-1, 1) for k in range(6)]
piece('mug', .9, 350, (CX + 1.55, CY - .10, FL + 1.085, 40), (-4.35, 5.30, FL + .75, 0), (-1.65, 7.02, FL + .75, 90))(lambda c: mug(c, NAVY))
piece('flag', 2.6, 2200, (-2.95, Y1 - .55, FL, 0), (2.02, 3.10, FL, 0))(lambda c: flag(c, 2.25, (0x2F6B45, 0xF1EDE2, 0x2F6B45)))
piece('waiting', 1.5, 1300, *[(IX - .42, y, FL, -90) for y in (.85, 1.50, 2.15)])(lambda c: side_chair(c, 0x7A3B2A))
# ---------------------------------------------------------------- the desks
DK = [(-3.75, 5.35), (-1.05, 7.05)]
piece('desk', 1.8, 2600, *[(x, y, FL, 0) for x, y in DK])(lambda c: desk(c, 1.55, .74)); piece('chair', 1.4, 1500, *[(x, y + .72, FL, a) for (x, y), a in zip(DK, (14, -20))])(lambda c: office_chair(c, 0x4A5A48))
piece('type', 1.1, 1700, *[(x - .05, y + .02, FL + .75, 180) for x, y in DK])(typewriter); piece('dlamp', 1, 900, *[(x + .60, y - .12, FL + .75, 180) for x, y in DK])(desk_lamp)
glows('PoliceDesk', 0xFFD890, 2.0, 1, 60, *[(x + .60, y - .12, FL + .75, 180) for x, y in DK])(lambda c: c.ball((0, -.03, .285), (.035, .035, .030), 0))
piece('phone', 1, 800, (DK[0][0] - .55, DK[0][1] + .08, FL + .75, 170), (DK[1][0] - .18 - .42, DK[1][1] - .20, FL + .75, 200))(lambda c: telephone(c, 0x7E231F)); piece('stack', 1, 500, (DK[0][0] + .42, DK[0][1] + .17, FL + .75, 10), (DK[1][0] + .38, DK[1][1] + .16, FL + .75, -8))(lambda c: paperstack(c, 3))
piece('files', 1.5, 1500, *[(x, Y1 - .34, FL, 0) for x in (-5.35, -4.85, -4.35, -3.85)])(lambda c: cabinet(c))
@piece('radio', 1.4, 1700, (-4.85, Y1 - .34, FL + 1.325, 0))
def _(c): c.box((0, 0, 0), (.72, .36, .36), wood(0x5A6A5C, 0x424E44), .03); c.box((-.16, -.185, .06), (.30, .02, .24), BLACK, .01); [c.box((-.16, -.198, .085 + k * .04), (.26, .01, .012), STEEL2, .003) for k in range(5)]; [c.ball((.12 + .13 * i, -.19, .11), (.035, .025, .035), CREAM) for i in range(2)]; c.box((.185, -.185, .20), (.24, .02, .09), 0xF2D27A, .008); c.rod((.30, .1, .34), (.34, .1, .95), .007, CHROME); c.box((-.48, -.05, 0), (.09, .09, .15), BLACK, .02)
# ---------------------------------------------------------------- the walls
VILL = [(x, z) for x in np.arange(-.02, .42, .085) for z in (-.02, .075, -.115)]
@piece('map', 2.2, 7000, (-1.05, Y1 - .04, FL + 2.08, 0), vox=.0022)
def _(c):   # the valley, painted by somebody who has walked all of it
    def paint_(p):
        x, z = p.x, p.z; p.col = mix(mix(paint(len(x), 0xC9D6A2), 0x8FAE74, ss(noise(x, x * 0, z, 5), -.3, .7)), 0xF1EFE2, .8 * ss(z + .20 * noise(x, x * 0, z, 4), .22, .42))
        for (X, Z, H) in ((-.98, .30, .24), (-.72, .38, .30), (-.42, .33, .26), (-.14, .42, .26), (.16, .36, .28), (.48, .41, .27), (.78, .33, .30), (1.0, .40, .22)):
            k = np.clip((Z + H * .5 - z) / H, 0, 1); d = np.maximum(np.abs(x - X) - .62 * H * k - .01 * noise(x, x * 0, z, 30), np.maximum(z - Z - H * .5, Z - H * .5 - z)); p.lay(d, mix(paint(len(x), 0x7E8E9C), 0x55647A, ss(x - X + .02 * noise(x, x * 0, z, 22), -.005, .010))); p.lay(np.maximum(d, Z + H * .16 + .02 * np.sin(x * 70) - z), 0xF7F6F0)
        p.lay(np.minimum(blob(x, z, .74, -.30, .25, .15), blob(x, z, .60, -.24, .14, .10)) + .010 * noise(x, x * 0, z, 12), 0x4E92BE); p.lay(np.abs(z - .10 - .13 * np.sin(x * 3.4 + .6)) - .013 + (x > .55) * 9, 0x4E92BE); p.lay(np.maximum(np.abs(x - .56 - .02 * np.sin(z * 30)) - .012, np.maximum(z - .20, -.20 - z)), 0x4E92BE)
        road = lambda pts, w, q: p.lay(np.minimum.reduce([seg(x, z, m, n, w) for m, n in zip(pts, pts[1:])]), q); R_ = [tuple(v) for v in curve([(-1.05, -.12, 0), (-.80, .02, 0), (-.62, -.16, 0), (-.40, -.06, 0), (-.18, -.20, 0), (.0, -.03, 0), (.22, .03, 0), (.50, .02, 0)], 6)[:, :2]]
        road(R_, .017, 0x8A5A3A); road(R_, .011, 0xF0D9A2); road([(.02, -.07), (.46, -.07)], .012, 0xF0D9A2); road([(.24, -.16), (.24, .12)], .012, 0xF0D9A2)
        firs(p, [(X, Z, .085 + .03 * ((i * 7) % 3)) for i, (X, Z) in enumerate(((-.96, -.38), (-.86, -.30), (-.78, -.42), (-.62, -.36), (-.50, -.30), (-.44, -.42), (-.30, -.36), (-.20, -.46), (-.08, -.38), (.10, -.42), (.20, -.33), (-.36, .06), (-.52, .10), (-.22, .02), (1.02, -.02), (.92, .02), (.80, -.04), (1.04, .10)))], 0x3E6A4A)
        for i, (X, Z) in enumerate(VILL):   # the town in little blocks, the inn up its road
            if (i * 5) % 7 < 5: p.lay(np.maximum(np.abs(x - X) - .020, np.abs(z - Z) - .013), (0xB4523E, 0xE0C89A, 0x5E7E8E, 0xC98A4A)[i % 4]); p.lay(np.maximum(np.abs(x - X) - .028 + (z - Z - .011) * 1.1, Z + .011 - z), 0x5A4038)
        p.lay(np.maximum(np.abs(x + .80) - .030, np.abs(z - .051) - .016), 0x9A6840); p.lay(np.maximum(np.abs(x + .80) - .042 + (z - .066) * 1.2, .066 - z), SNOW)
        for u, v in ((.014, .075), (.052, .012)): p.lay(np.abs(x + .90) / u * .012 + np.abs(z + .45) / v * .012 - .012, 0x7E3A2C)
    with painted(c, 2.2, 1.18): canvas(c, 2.2, 1.18, paint_); c.text('N', (-.90, -.012, -.350), .036, 0x7E3A2C, .004)
    moulded(c, 2.2, 1.18, OAK, OAK2, t=.06, carved=False)
    for x, z, q in ((-.80, .15, RED), (.30, .16, 0x2F5C8A), (.74, -.26, YEL), (-.44, -.18, RED), (.16, .40, YEL)): c.rod((x, -.015, z - .02), (x, -.060, z + .012), .0045, CHROME); c.ball((x, -.068, z + .018), .017, q)
    c.line([(-.80, -.066, .165), (-.60, -.050, .02), (-.44, -.066, -.165)], .004, RED)
    c.box((0, -.035, .620), (1.15, .045, .13), NAVY, .02); c.text('THE VALLEY', (0, -.060, .685), .078, CREAM, .007)
@piece('notice', 2.2, 4600, (-IX + .04, 3.1, FL + 1.98, 90))
def _(c):
    frame(c, 1.8, 1.15, lumpy(0xC99A62, 0x9A6E3C, .5, 40)); 
    with c.at((-.50, -.024, .02)):
        with painted(c, .56, .76): c.box((0, .16, -.4), (.6, .01, .8), 0xF3E9CC, .001); c.text('MISSING', (0, .15, .29), .075, RED); c.text('ONE MOOSE', (0, .15, -.26), .050, BLACK); c.text('LARGE', (0, .15, -.335), .040, BLACK); s = Sitter(c, k=.88, z=.0); s.head().__enter__(); s.moose(); c.R, c.t = np.eye(3), np.zeros(3)
    for x, z, w, h, q in ((.18, .20, .42, .52, 0xF6F0E0), (.62, .24, .34, .42, 0xE8D8A8), (.20, -.30, .36, .40, 0xCFE0E8), (.62, -.26, .38, .46, 0xF6F0E0)): c.box((x, -.028, z - h / 2), (w, .010, h), q, .003); c.ball((x, -.036, z + h / 2 - .03), .014, RED); [c.box((x, -.034, z + h / 2 - .10 - k * .055), (w - .08, .006, .014), 0x6A6A74, .002) for k in range(5)]
    c.ball((-.50, -.036, .385), .014, 0x2F5C8A)
piece('clock', 1.2, 800, (2.0, Y1 - .04, FL + 2.35, 0))(lambda c: clock(c, .19, wood(OAK, OAK2)))
@piece('fish', 1.5, 1900, (IX - .045, 3.55, FL + 2.0, -90))
def _(c): c.box((0, -.01, -.20), (1.10, .05, .40), wood(OAK, OAK2), .05); f = lambda x, y, z: mix(mix(paint(len(x), 0x7A9A8A), 0xE8DCC0, ss(-z, .0, .07)), 0x3E5448, .7 * ss(noise(x, y, z, 45), .3, .7) * (z > 0)); c.ball((0, -.07, 0), (.36, .055, .105), f, .01); c.slab([(0, 0), (.14, .13), (.10, 0), (.14, -.13)], .02, 0x5E7E6E, (.32, -.06, 0), .01); c.slab([(-.08, .08), (.10, .16), (.12, .07)], .016, 0x5E7E6E, (0, -.06, 0), .008); c.ball((-.26, -.112, .025), .014, BLACK); c.box((0, -.04, -.165), (.42, .02, .05), BRASS, .006)
def quill(c):
    s = Sitter(c, turn=-16)
    with s.head(): s.face('fair', 1.15, brow=0x8A8478, old=True); s.tache(0xB9B2A4, 1.3); s.hair(0xA8A296); s.cap(NAVY)
    with s.body(): s.dressed(NAVY, tie=0x1E2430, buttons=BRASS); s.medals()
piece('sheriff', .85, 3600, (1.05, Y1 - .036, FL + 2.04, 0), vox=.0022)(lambda c: portrait(c, .56, .66, quill, (0x6E5A46, 0x35281F, 0xB59A72), name='SGT. BARNABY QUILL', plate_w=.50))
def booth_(c):
    s = Sitter(c, turn=14)
    with s.head(): s.face('fair', 1.2, brow=0x5A3A22); s.beard(0x6A4028, .55); s.tache(0x6A4028, 1.1); s.brimmed(0xA88A5A, 0x5A3A22)
    with s.body(): s.dressed(0x6A5236, tie=RED2, buttons=BRASS); s.on([(.075, -.196), (.115, -.196), (.119, -.225), (.095, -.250), (.071, -.225)], .010, GILT)
def ada(c):
    s = Sitter(c, turn=-12, z=.02)
    with s.head(): s.face('brown', .9, brow=0x2A2020); s.hair(0x3A2A26, 'bun'); s.glasses(0xC99A48)
    with s.body(): s.dressed(0x33527E, neck='brown', tie=0x1E2430, buttons=BRASS); s.on([(.075, -.196), (.115, -.196), (.119, -.225), (.095, -.250), (.071, -.225)], .010, GILT)
def tully(c):
    s = Sitter(c, turn=10)
    with s.head(): s.face('tan', .95, brow=0x7A3A1E); s.hair(0xA4522A, 'curly')
    with s.body(): s.dressed(0x33527E, neck='tan', tie=0x1E2430, buttons=BRASS); s.on([(.075, -.196), (.115, -.196), (.119, -.225), (.095, -.250), (.071, -.225)], .010, GILT)
for k, (y, f, n) in enumerate(((4.62, booth_, 'CHIEF BOOTH'), (5.34, ada, 'CHIEF ADA LOWE'), (6.06, tully, 'DEPUTY TULLY'))): piece('chief%d' % k, .78, 3000, (-IX + .036, y, FL + 2.12, 90, .86), vox=.0023)(lambda c, f=f, n=n: portrait(c, .50, .60, f, (0x5E6A52, 0x2E342A, 0x9AA27C), (OAK, OAK2), n))
piece('chiefs', 1.3, 1500, (-IX + .04, 5.34, FL + 2.72, 90))(lambda c: label(c, 1.5, .20, NAVY, [('THEY KEPT THE PEACE', 0, 0, .080, CREAM)], OAK2, .03))
# ---------------------------------------------------------------- the lost and found: eleven left mittens and a trombone
@piece('mittens', 2.6, 5200, (-IX + .055, 5.32, FL + 1.56, 90), vox=.0022)
def _(c):
    P = [(x, -.030, -.05 * (1 - (x / 1.25) ** 2)) for x in np.linspace(-1.25, 1.25, 12)]; c.line(P, .006, 0xD9BE8C, n=3); [c.ball((g * 1.25, -.030, 0), .016, BRASS) for g in (-1, 1)]
    for k, x in enumerate(np.linspace(-1.12, 1.12, 11)): z = -.05 * (1 - (x / 1.25) ** 2); mitten(c, x, z + .012, (0xC9453A, 0x33527E, 0x5C8A62, 0xE0A23E, 0x7B5A80, 0xD98F6A)[(k * 5) % 6], (CREAM, 0xC9453A, 0xE0A23E)[k % 3], (k * 37) % 13 - 6, 1.0 + .22 * (k % 3 == 1)); c.box((x, -.040, z - .018), (.014, .040, .050), PINE, .004)
@piece('lost', 1.8, 5200, (-IX + .25, 4.62, FL, 90), vox=.0022)
def _(c):
    shelves(c, 1.45, .40, (.10, .50), .92, 3, PINE, PINE2); c.box((0, -.215, .84), (1.02, .03, .13), NAVY, .012); c.text('LOST AND FOUND', (0, -.233, .905), .072, CREAM, .006)
    c.ball((-.50, -.02, .18), (.13, .12, .085), wood(0xC9453A, 0x8E2A24, 30, .5), .01, lump=.008, f=20); c.ball((-.24, 0, .16), (.12, .11, .06), wood(0x5C8A62, 0x3A5E42, 30, .5), .01, lump=.008, f=20); [c.box((.20 + k * .012, 0, .10 + k * .055), (.22, .28, .052), (0x7E3A2C, 0x33527E, 0xE0A23E)[k], .008) for k in range(3)]
    for x in (.46, .58): c.cyl((x, .02, .10), .050, .20, 0x4A5A48, .015); c.ball((x, -.06, .135), (.048, .100, .040), 0x4A5A48, .02)   # a pair of rubber boots
    c.ball((-.52, 0, .58), (.10, .10, .085), 0x8E5AA8, .01); c.ball((-.52, 0, .675), .030, CREAM); c.torus((-.52, 0, .535), .094, .024, CREAM); c.lathe([(0, 0), (.13, 0), (.13, .010), (.075, .014), (.07, .11), (0, .11)], 0x6A4A34, (-.18, 0, .50), .006); c.torus((-.18, 0, .53), .073, .010, RED); c.box((.20, 0, .50), (.24, .20, .16), wood(0x8A5C3A, 0x5E3A22), .02); c.ball((.20, -.105, .59), .016, BRASS)
    c.ball((.54, .02, .565), (.055, .050, .065), 0xC9966A); c.ball((.54, .0, .655), (.048, .045, .042), 0xC9966A); [c.ball((.54 + g * .036, .01, .692), .017, 0xC9966A) for g in (-1, 1)]; c.ball((.54, -.040, .645), (.020, .014, .014), CREAM); [c.ball((.54 + g * .017, -.040, .665), .0055, BLACK) for g in (-1, 1)]
@piece('trombone', 1.5, 3000, (-IX + .25, 4.62, FL + .925, 90), vox=.0021)
def _(c):
    b = wood(0xE0B04A, 0x9C6E22, 20, .4); c.box((0, 0, 0), (.60, .22, .035), OAK2, .01); [c.box((x, 0, .03), (.03, .06, .085), OAK2, .008) for x in (-.22, .18)]
    with c.at((0, 0, .14), ay=-3): c.line([(-.62, -.045, 0), (.30, -.045, 0)], .012, b, n=1); c.line([(-.62, .030, 0), (.30, .030, 0)], .012, b, n=1); c.line([(-.62, -.045, 0), (-.655, -.008, 0), (-.62, .030, 0)], .012, b); c.line([(.30, .030, 0), (.40, .030, .02), (.42, .030, .09), (.34, .030, .13), (.10, .030, .13)], .014, b, .020); c.rod((-.30, -.045, 0), (-.30, .030, 0), .008, b); c.rod((.10, -.045, 0), (.10, .030, .13), .008, b); c.P(lambda x, y, z: np.maximum(np.abs(np.hypot(y - .030, z - .13) - .020 - .105 * np.clip((.12 - x) / .36, 0, 1) ** 3) - .006, np.maximum(x - .12, -.24 - x)) * .6, b, (-.25, .13, -.11, .17, -.01, .27), .004); c.cyl((.33, -.045, -.018), .018, .030, STEEL)
# ---------------------------------------------------------------- the big case: who keeps putting scarves on the statues
CB = (1.05, 5.95)
@piece('caseboard', 1.9, 9000, (*CB, FL, 0), vox=.0021)
def _(c):
    [c.box((g * .76, .02, .10), (.05, .05, 1.92), wood(OAK, OAK2), .012) for g in (-1, 1)]; [c.box((g * .76, .02, .045), (.07, .56, .055), wood(OAK, OAK2), .015) for g in (-1, 1)]; [c.ball((g * .76, y, .032), .032, BLACK) for g in (-1, 1) for y in (-.22, .26)]; c.box((0, .02, .32), (1.50, .04, .06), wood(OAK, OAK2), .012); c.box((0, .045, .90), (1.50, .03, 1.06), wood(OAK, OAK2), .01)
    with c.at((0, .035, 1.43)):
        frame(c, 1.52, 1.10, lumpy(0xC99A62, 0x9A6E3C, .5, 40)); c.box((0, -.034, .33), (.74, .010, .15), 0xF7F3E8, .003); c.text('SCARF CASE', (0, -.042, .405), .072, RED, .005)
        S5 = ((-.52, .18, -4, 'st'), (-.50, -.20, 5, 'yarn'), (.52, .20, 4, 'st2'), (.50, -.22, -5, 'boot'), (0, -.02, 2, 'who'), (-.06, -.36, -6, 'moose'))
        def shot(k):
            def f(c):
                if k in ('st', 'st2'): q, r_ = shade(0x9A9A92, 0x7E7E78, 30, .5), (RED, 0xE0A23E)[k == 'st2']; c.box((0, 0, -.105), (.13, .04, .045), 0x77776F, .004); c.ball((0, 0, -.025), (.042, .03, .052), q, .008); c.ball((0, 0, .055), (.028, .024, .032), q, .004); c.torus((0, 0, .022), .024, .012, r_); c.box((.018, -.030, -.045), (.020, .012, .065), r_, .004)
                elif k == 'yarn': c.ball((0, 0, .005), .058, stripes(0xC9453A, 0x8E2A24, .012, 2)); c.line([(.04, -.03, -.03), (.07, -.03, -.055), (.0, -.03, -.078), (-.07, -.03, -.06)], .005, 0xC9453A); [c.rod((g * -.06, .02, -.05), (g * .060, .02, .090), .0045, PINE) for g in (-1, 1)]
                elif k == 'boot': c.ball((0, .1, .028), (.030, .05, .050), 0x6A7A8A); c.ball((0, .1, -.058), (.024, .05, .026), 0x6A7A8A); [c.box((0, .045, .0 + j * .018), (.045, .01, .006), 0xDCE8EE, .001) for j in range(4)]
                elif k == 'moose':
                    s = Sitter(c, k=.44, z=-.006)
                    with s.head(): s.moose()
                else: c.ball((0, 0, -.095), (.090, .03, .070), 0x141A2A); c.ball((0, 0, .015), (.048, .03, .056), 0x141A2A); c.text('?', (0, -.05, .015), .080, CREAM, .005)
            return f
        for x, z, a, k in S5: snap(c, x, z, shot(k), {'st': 0x9CC4D8, 'st2': 0xB9C8B0, 'yarn': 0xE8D8A8, 'boot': 0xDCE8EE, 'who': 0x2E3A5E, 'moose': 0xA9C4A0}[k], a, .30 if k == 'who' else .25, -.030, None)
        PN = [(x, z + .125) for x, z, _, _ in S5]; [c.ball((x, -.046, z), .013, YEL) for x, z in PN]; [c.rod((PN[i][0], -.047, PN[i][1]), (PN[j][0], -.047, PN[j][1]), .0042, RED) for i, j in ((0, 4), (1, 4), (2, 4), (3, 4), (5, 4), (0, 1), (2, 3))]
@piece('exhibit', 1.4, 5500, (1.98, Y1 - .42, FL, 8), vox=.0022)
def _(c):   # one of the victims
    crate(c, .56, .50, .52, PINE, PINE2, 4); c.box((0, 0, .50), (.60, .54, .035), wood(PINE, PINE2), .01); c.box((0, 0, .535), (.34, .28, .08), stony(0x9A9A92, 0x77776F), .015); n = len(c.parts); s = Sitter(c, z=1.17, k=1.55, up=0)
    with s.head(): s.face('fair', 1.1, old=True); s.beard(0x999990, .6); s.tache(0x999990); s.hair(0x999990)
    with s.body(): s.dressed(0x999990, open_=False)
    for i in range(n, len(c.parts)): f, _q, b, k = c.parts[i]; S = c.S; c.parts[i] = (f, lambda x, y, z: shade(0xAFAFA6, 0x82827A, 7, .6)(x * S, y * S, z * S), b, k)
    with s.body(): s.scarf(RED, CREAM)
    c.box((0, -.285, .20), (.36, .012, .15), 0xF3E9CC, .004); c.text('EXHIBIT A', (0, -.294, .275), .052, BLACK, .004)
# ---------------------------------------------------------------- coffee
piece('coffeetable', 1.8, 1500, (-IX + .38, 7.0, FL, 90))(lambda c: counter(c, 1.3, .56, .84, 0x6E7B6E, 0x55604F, wood(0xE2DCCB, 0xC2BAA6), 2))
again(SHOP, DINER, 'brewer', 1.6, 1900, (-IX + .36, 7.35, FL + .845, 90)); piece('donuts', 1, 1700, (-IX + .42, 6.72, FL + .845, 82))(donuts)
piece('bin', 1.4, 900, (-IX + .30, 6.05, FL, 0, .8), (IX - .32, 2.80, FL, 0, .8))(lambda c: bin_(c, 0x5A6A5C)); piece('plant', 1.5, 1500, (-IX + .42, .70, FL, 10, 1.35), (IX - .4, 5.0, FL, 60, 1.2))(lambda c: pot_plant(c, 9, .16))
# ---------------------------------------------------------------- the cell
X0, YC = 2.55, 5.75   # its corner; its door stands open
BARS = [(x, YC) for x in np.arange(X0, 3.35, .125)] + [(x, YC) for x in np.arange(4.35, IX, .125)] + [(X0, y) for y in np.arange(YC + .125, Y1, .125)]
@piece('bars', 3.6, 6400, (0, 0, FL, 0), vox=.0022)
def _(c):
    q = wood(0x4A4E54, 0x34373C, 9, .3); [c.rod((x, y, 0), (x, y, 2.45), .017, q) for x, y in BARS]
    for z in (.03, 1.15, 2.42): c.box(((X0 + 3.35) / 2, YC, z), (.86, .05, .06), q, .01); c.box(((4.35 + IX) / 2, YC, z), (IX - 4.35, .05, .06), q, .01); c.box((X0, (YC + Y1) / 2, z), (.05, Y1 - YC, .06), q, .01)
    for x in (3.35, 4.35): c.box((x, YC, 0), (.07, .07, 2.48), q, .012)
    c.box((3.85, YC, 2.42), (1.0, .05, .06), q, .01)
    with c.at((4.33, YC - .02, 0), az=-105): [c.rod((-x, 0, .06), (-x, 0, 2.36), .017, q) for x in np.linspace(.06, .92, 8)]; [c.box((-.49, 0, z), (.92, .045, .06), q, .01) for z in (.05, 1.12, 2.33)]; c.box((-.86, 0, 1.0), (.14, .07, .22), BRASS, .02)
piece('cot', 2.2, 1900, (IX - .40, 7.65, FL, 90))(lambda c: cot(c)); piece('pillowcat', 1, 1500, (IX - .38, 7.35, FL + .55, -60, .8))(lambda c: creature(c, 0x8A8E96, None, ears='point', s=.7, collar=NAVY, muzzle=.026))
@piece('cellthings', 1.3, 1400, (3.0, Y1 - .30, FL, 0))
def _(c): c.box((0, .08, .42), (.44, .36, .10), 0xF1EDE2, .04); c.box((0, .22, .46), (.44, .06, .20), 0xF1EDE2, .02); c.rod((0, .10, 0), (0, .10, .45), .06, 0xE2DCCE); c.line([(0, .20, .56), (0, .14, .68), (0, .05, .62)], .014, CHROME)
@piece('tally', 1.3, 900, (4.2, Y1 - .045, FL + 1.75, 0))
def _(c): [(c.rod((-.3 + k * .3 + j * .045, -.004, 0), (-.3 + k * .3 + j * .045 + .005, -.004, .16), .007, 0x6A5A48), c.rod((-.32 + k * .3, -.005, .03), (-.12 + k * .3, -.005, .13), .007, 0x6A5A48) if j == 0 else None) for k in range(3) for j in range(4)]
def patches(x, y, z): u, v = np.floor(x / .175), np.floor((y + z) / .175); e = np.minimum(.5 - np.abs((x / .175) % 1 - .5), .5 - np.abs(((y + z) / .175) % 1 - .5)); return mix(pick((0xC9453A, 0xF0E2C2, 0x33527E, 0xE0A23E, 0x5C8A62, 0xD98F6A), hash2(u, v + 9)), CREAM, .8 * (1 - ss(e, .04, .10)))
@piece('quilt', 1.7, 1500, (IX - .40, 7.65, FL, 90))
def _(c): c.box((.24, 0, .385), (1.36, .76, .19), patches, .06, sag=.006); c.box((.24, -.375, .16), (1.30, .030, .30), patches, .012)
@piece('cellrug', 1.5, 1200, (3.95, 7.25, FL + .002, 90))
def _(c): c.P(lambda x, y, z: np.maximum((np.hypot(x / .70, y / .46) - 1) * .46, np.abs(z - .010) - .012 - .004 * np.sin(np.hypot(x / .70, y / .46) * 60)), lambda x, y, z: pick((0xC9453A, 0xF0E2C2, 0x33527E, 0xE0A23E), (np.floor(np.hypot(x / .70, y / .46) * 9.5) % 4) / 4 + .1), (-.72, .72, -.48, .48, -.01, .03), .003)
@piece('nap', 1.1, 2600, (4.72, 7.02, FL, 0))
def _(c):   # his slippers, his mystery novels, his cocoa
    for x, a in ((-.13, 8), (-.01, -6)):
        with c.at((x, .30, 0), az=a): c.ball((0, 0, .030), (.042, .095, .030), wood(0x8E4438, 0x5E2A22, 30, .5), .01); c.ball((0, .035, .052), (.030, .045, .018), 0xF0E2C2)
    [c.box((.02 + .012 * (k % 2), -.10, k * .034), (.17, .23, .032), (0x33527E, 0xE0A23E, 0x7E3A2C, 0x5C8A62, 0xF0E2C2)[k], .005) for k in range(5)]
    with c.at((.02, -.10, .172)): mug(c, RED)
@piece('napsign', .9, 1300, (5.05, YC - .045, FL + 1.52, 0))
def _(c): c.line([(-.20, 0, .10), (0, .01, .26), (.20, 0, .10)], .006, 0xD9BE8C); label(c, .54, .26, 0xF3E9CC, [('NAPPING', 0, .035, .080, NAVY), ('KNOCK SOFTLY', 0, -.060, .040, RED)], None, .02)
@piece('keys', 1.0, 2000, (IX - .04, 4.72, FL + 1.80, -90))
def _(c):
    c.box((0, -.01, -.14), (.62, .035, .34), wood(OAK, OAK2), .015)
    for k, x in enumerate((-.21, 0, .21)): c.rod((x, -.02, .10), (x, -.075, .115), .008, BRASS); q = wood((BRASS, 0x5A5E62, 0xB4694A)[k], 0x4A3A26, 20, .4); c.torus((x, -.060, .050), .048, .010, q, axis=1); c.rod((x, -.060, .0), (x, -.060, -.15 - .03 * k), .010, q); [c.box((x + .022, -.060, -.13 - .03 * k + j * .030), (.034, .012, .016), q, .003) for j in range(2)]
piece('mat', 1.8, 400, (0, .80, FL + .002, 0))(lambda c: (c.box((0, 0, 0), (1.30, .74, .018), NAVY2, .008), c.text('WIPE BOOTS', (0, 0, .018), .11, 0xC9B26A, .003, up=True)))
def solids():
    return boxes('PoliceInside-colonly', [R.floor(), (CX, CY, FL, 3.78, .80, 1.3), (IX - .42, 1.5, FL, .56, 1.9, .95), (-4.6, Y1 - .34, FL, 2.0, .62, 1.9), (-IX + .38, 7.0, FL, .64, 1.36, 1.4), (-IX + .30, 6.05, FL, .4, .4, .7), (IX - .32, 2.80, FL, .4, .4, .7), (-IX + .42, .70, FL, .42, .42, .9), (IX - .4, 5.0, FL, .42, .42, .9), (-2.95, Y1 - .55, FL, .3, .3, 2.2), (2.02, 3.1, FL, .3, .3, 2.2),
        ((X0 + 3.35) / 2, YC, FL, .86, .08, 2.5), ((4.35 + IX) / 2, YC, FL, IX - 4.35, .08, 2.5), (X0, (YC + Y1) / 2, FL, .08, Y1 - YC, 2.5), (IX - .40, 7.65, FL, .74, 1.96, .55), (3.0, Y1 - .25, FL, .46, .5, .7), (4.46, YC - .49, FL, .28, .92, 2.4), (*CB, FL, 1.62, .60, 2.0), (1.98, Y1 - .42, FL, .62, .56, 1.6), (-IX + .25, 4.62, FL, .46, 1.5, 1.2), (4.74, 6.92, FL, .22, .28, .3)] + [(x, y, FL, 1.6, .78, .9) for x, y in DK] + [(x, y + .74, FL, .5, .5, .9) for x, y in DK])
VIEWS = {'in': ((.1, .45, 2.05), (-.6, 6, 1.5)), 'left': ((.9, 1.9, 2.0), (-5.6, 5.0, 1.3)), 'cell': ((2.4, 3.9, 2.0), (4.6, 7.6, 1.2)), 'desks': ((-2.2, 4.0, 2.0), (-3.6, 8.4, 1.3)), 'notice': ((-4.0, 3.0, 2.0), (-5.8, 3.0, 2.2)), 'case': ((.6, 4.2, 2.0), (1.4, 7.6, 1.5)), 'chiefs': ((-3.0, 4.6, 2.0), (-5.8, 5.2, 1.6)), 'cot': ((3.6, 6.2, 2.0), (5.2, 7.8, .8)), 'map': ((-1.0, 6.0, 2.1), (-.6, 8.8, 2.3)), 'back': ((1.6, 8.0, 2.1), (-2.5, 2.5, 1.2))}
if __name__ == '__main__': SHOP.build('clay_police_in', None, solids, views=VIEWS, size=2048)
