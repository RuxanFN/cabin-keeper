"""
Inside The Falls in clay: a lobby (starry carpet, the snack counter, the ticket booth behind its window, film posters, ropes) and, through the red
curtains, the seats, the stage and the screen (cinema.gd's shader plays the picture on it). Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_cinema_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

E, SHOP, R0 = inside('cinema'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R0.IX, E.FL, E.CH, R0.Y1; YP, DW, DH = 5.40, 1.1, 2.75   # the wall between, and the way through it
WINE, WINE2, GOLD, GOLD2, NAVY, NAVY2, VELV, VELV2 = 0x7E2A34, 0x561A24, 0xD9A441, 0x9C6E22, 0x2C3A54, 0x1E2A40, 0xA82A32, 0x6E161E
gold, wine, velvet = wood(GOLD, GOLD2, 14, .5), wood(WINE, WINE2, 6, .4), wood(VELV, VELV2, 7, .5)
class Lobby(Room):
    def cut(s, x, y, z, m=0): return np.maximum(Room.cut(s, x, y, z, m), np.minimum(np.minimum(DW + m - np.abs(x), DH + m - z), y - s.Y1 + .6))
L = Lobby(SHOP, IX, T, YP - .09, FL, CH, R0.holes); H = Room(SHOP, IX, YP + .09, Y1, FL, CH, [(-DW, DW, FL - .3, DH)])

# ---------------------------------------------------------------- the lobby's shell
bw = .22; j = lambda u: np.abs(u / bw % 1 - .5) * bw
L.skin('l_wains', FL, FL + 1.05, lambda u, z: .040 - .016 * (1 - ss(bw / 2 - j(u), .002, .018)), rows(lambda u, z: mix(paint(len(u), WINE), WINE2, .8 * (1 - ss(bw / 2 - j(u), .002, .014))), 0, bw, True), 7000)
L.skin('l_plaster', FL + 1.03, CH, lambda u, z: .028 + .004 * noise(u, z * 0, z, 3), lambda u, z: mix(mix(paint(len(u), 0xF0E0BC), 0xDCC494, .45 * ss(noise(u, z * 0, z, 2.4), -.1, 1)), 0xE2C88E, .55 * (np.abs((u / .5) % 1 - .5) < .12)), 7000)
H.skin('h_wall', FL, CH, lambda u, z: .034 + .020 * ss(np.abs((u / .62) % 1 - .5), .40, .47) * (z > 1.0), lambda u, z: np.where((z < 1.0)[:, None], rgb(WINE2), mix(mix(paint(len(u), NAVY), NAVY2, .5 * ss(noise(u, z * 0, z, 2), -.2, 1)), GOLD2, .30 * ss(np.abs((u / .62) % 1 - .5), .465, .485))), 12000)
@piece('rails', 14, 9000, (0, 0, 0, 0), vox=.0022, hide=lambda x, y, z, n: np.where(y < YP, L.inn(x, y), H.inn(x, y)) < .004)
def _(c): [r.band(c, z, h, t, gold if g else wine) for r in (L, H) for z, h, t, g in ((FL + 1.06, .035, .075, 1), (FL + .09, .09, .062, 0), (CH - .08, .07, .11, 1), (CH - .34, .025, .06, 1))]
@piece('jambs', 3.4, 1800, (0, YP, 0, 0))
def _(c):
    for g in (-1, 1): c.box((g * (DW + .06), 0, FL), (.16, .34, DH - FL + .10), gold, .03)
    c.box((0, 0, DH - .02), (2 * DW + .44, .36, .18), gold, .04); c.box((0, -.17, DH + .20), (2.0, .06, .36), wine, .03); c.text('SCREEN ONE', (0, -.205, DH + .38), .17, CREAM, .012)
@piece('drapes', 3.4, 2600, (0, YP, 0, 0))
def _(c):   # tied back either side of the way in, and a swag over it
    for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.abs(x - g * (.93 + .05 * bump(z, 1.2, .3))) - (.15 - .075 * bump(z, 1.2, .28)), np.abs(y) - .030 - .020 * np.sin(x * 70), np.abs(z - 1.38) - 1.30], .03), velvet, (g * .95 - .2, g * .95 + .2, -.09, .09, FL, 2.72), .006); c.box((g * 1.0, 0, 1.16), (.17, .16, .06), gold, .02)
    c.P(lambda x, y, z: soft([np.abs(x) - 1.08, np.abs(y) - .035 - .018 * np.sin(x * 60), np.abs(z - 2.62) - .13 - .07 * np.abs(np.sin(x * 4.4))], .03), velvet, (-1.12, 1.12, -.10, .10, 2.35, 2.85), .006)
def carpet(u, v):   # the lobby's: wine red, gold stars, teal swoops
    U, W = (u * 2 + .5 * (np.floor(v * 2) % 2)) % 1 - .5, (v * 2) % 1 - .5; r, a = np.hypot(U, W), np.arctan2(W, U); n = u * 0
    q = mix(paint(len(u), WINE), WINE2, .4 * ss(noise(u, v, n, 25), -.2, 1)); q = np.where(((np.abs(r - .37) < .024) & (np.sin(a * 3 + 1) > -.2))[:, None], rgb(0x3E8C94), q); q = np.where((r < .13 + .085 * np.cos(a * 5 + .6))[:, None], rgb(GOLD), q)
    return np.where((np.hypot((U + 1) % 1 - .5, (W + 1) % 1 - .5) < .075)[:, None], rgb(0xE58A5A), q)
patterned(L, carpet, 1.8, 1.8); H2 = Room(SHOP, IX, YP - .09, Y1, FL, CH, []); patterned(H2, lambda u, v: mix(paint(len(u), 0x4A1C26), 0x34121A, .5 * ss(noise(u, v, u * 0, 20), -.2, 1)), 2.4, 2.6, 'floor_h')
piece('aisle', 2.4, 60, *[(g * .62, 6.1 + 2.0 * k, FL, 0) for g in (-1, 1) for k in range(4)])(lambda c: c.box((0, 0, -.004), (.05, 2.0, .010), gold, .004))
@piece('ceiling', 15, 1600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c): c.box((0, 2.77, CH - .02), (2 * IX, 5.1, .05), shade(0xF4E8CC, 0xE0CDA2, 1.5, .5), .01); c.box((0, 10.6, CH - .02), (2 * IX, 10.4, .05), shade(0x1E2A48, 0x141C34, 1.2, .6), .01)
@piece('medallion', 2.6, 1500, *[(x, 2.8, CH, 0) for x in (-3.2, .6)])
def _(c): [c.torus((0, 0, -.03), r, t, q) for r, t, q in ((1.05, .045, gold), (.80, .03, 0xF4E8CC), (.28, .04, gold))]; [c.ball((.55 * math.cos(a), .55 * math.sin(a), -.02), (.17, .17, .045), 0xE9D9B0, .02) for a in np.arange(8) * tau / 8]
globes(SHOP, 'CinemaGlobe', [(x + .5 * math.cos(a), 2.8 + .5 * math.sin(a), CH - .03, 0) for x in (-3.2, .6) for a in np.arange(4) * tau / 4 + .4], .42)
rng = np.random.default_rng(8)
for k in range(2): glows('CinemaStar', 0xFFF0C8, 2.2, 1, 24, *[(rng.uniform(-5.6, 5.6), rng.uniform(5.9, 15.2), CH - .025, 0, rng.uniform(.5, 1.2)) for _ in range(45)])(lambda c: c.ball((0, 0, 0), (.026, .026, .018), 0))   # a night sky over the seats

# ---------------------------------------------------------------- the snack counter
CX, CY, CL = 3.75, 3.0, 3.3
@piece('counter', 3.8, 5200, (CX, CY, FL, -90))
def _(c):
    counter(c, 1.35, .72, 1.05, WINE, WINE2, wood(0xEDE2C8, 0xCDBE9C), 2)
    for g in (-1, 1):
        with c.at((g * 1.15, 0, 0)): c.box((0, 0, 0), (.98, .68, .34), wine, .02); c.box((0, 0, .32), (.96, .66, .03), CREAM, .008); c.box((0, .06, .66), (.94, .50, .02), CREAM, .006); c.box((0, 0, 1.00), (1.02, .80, .055), wood(0xEDE2C8, 0xCDBE9C), .022); [c.box((x, y, .3), (.045, .045, .72), gold, .01) for x in (-.47, .47) for y in (-.32, .32)]
    [c.box((0, -.40, z), (3.34, .03, .035), gold, .01) for z in (.10, .98)]
CANDY = (0xD9483A, 0x4E9AC8, 0xF0C24A, 0x6AA84F, 0xE58AB0, 0x8E5AA8, 0xE8813A)
@piece('candy', 1.3, 1500, *[(CX, CY + g * 1.15, FL + z, -90) for g in (-1, 1) for z in (.355, .685)])
def _(c):
    for r, y in enumerate((-.12, .08)):
        for k in range(8): q = CANDY[(k + r * 3) % 7]; c.box(((k - 3.5) * .108, y + .02, 0), (.092, .045, .15 + .02 * (k % 3)), q, .006); c.box(((k - 3.5) * .108, y - .004, .06), (.070, .006, .045), CREAM, .002)
again(SHOP, DINER, 'register', 1.7, 2200, (CX + .02, CY + .30, FL + 1.05, -90))
@piece('tub', 1, 700, (CX - .10, CY - .55, FL + 1.055, 0), (CX - .12, CY - .85, FL + 1.055, 40), (CX + .02, CY - 1.10, FL + 1.055, 80, .85), *[(5.62, 3.95 + .20 * k, FL + .93, 0) for k in range(4)])
def _(c): c.lathe([(0, 0), (.065, 0), (.090, .19), (0, .19)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 8) > 0)[:, None], rgb(RED), rgb(CREAM)), r=.004); rng = np.random.default_rng(3); [c.ball((.058 * math.cos(a) * r, .058 * math.sin(a) * r, .195 + rng.uniform(0, .035)), rng.uniform(.018, .026), (0xFBF0CC, 0xF6DE94)[i % 2], .004) for i in range(20) for a, r in ((rng.uniform(0, tau), rng.uniform(0, 1.2)),)]
@piece('cola', 1, 420, (CX - .12, CY + .80, FL + 1.055, 0), (CX - .06, CY + 1.05, FL + 1.055, 30))
def _(c): c.lathe([(0, 0), (.042, 0), (.056, .17), (0, .17)], wood(RED, RED2), r=.003); c.cyl((0, 0, .17), .058, .012, 0xF4F0E6, .003); c.rod((0, .01, .17), (.02, .02, .27), .006, CREAM)
@piece('backbar', 3.8, 3000, (IX - .30, CY, FL, -90))
def _(c): counter(c, 3.5, .56, .92, WINE, WINE2, wood(0xEDE2C8, 0xCDBE9C), 5)
piece('fountain', 1.4, 1700, (IX - .30, CY - 1.15, FL + .925, -90))(fountain)
@piece('popper', 1.9, 2400, (IX - .32, CY - .05, FL + .925, -90))
def _(c):   # the popcorn machine: a red box with four posts round a heap
    r = wood(RED, RED2, 6, .4); c.box((0, 0, 0), (.80, .50, .14), r, .02); c.box((0, 0, .84), (.84, .54, .13), r, .03); c.box((0, 0, .96), (.60, .36, .08), gold, .03); [c.box((x, y, .1), (.035, .035, .76), gold, .008) for x in (-.375, .375) for y in (-.23, .23)]; c.text('POPCORN', (0, -.272, .905), .075, CREAM, .008)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .14), (.36, .21, .30)) - .012 * noise(x, y, z, 95), .13 - z, .01), lambda x, y, z: mix(paint(len(x), 0xFBF0CC), 0xE9BE5A, .8 * ss(noise(x, y, z, 95), .0, .9)), (-.37, .37, -.22, .22, .13, .46), .006); c.lathe([(0, .60), (.10, .60), (.12, .74), (0, .74)], wood(STEEL, STEEL2), r=.008); c.rod((0, 0, .74), (0, 0, .86), .012, STEEL)
glows('CinemaWarm', 0xFFD590, 2.4, 2, 60, (IX - .32, CY - .05, FL + .925, -90))(lambda c: c.box((0, 0, .815), (.66, .38, .02), 0, .005))
MENU = [('POPCORN', '4'), ('COLA', '2'), ('CHOC BAR', '2'), ('GUMDROPS', '1')]
@piece('menu', 3.0, 5200, (IX - .035, CY, FL + 2.78, -90))
def _(c):
    c.box((0, -.02, -.62), (2.70, .10, 1.24), gold, .04); c.box((0, -.06, .30), (2.54, .05, .26), wine, .02); c.text('SNACKS', (0, -.092, .43), .16, CREAM, .010)
    for k, (t, p) in enumerate(MENU): z = .12 - k * .19; c.text(t, (-.42, -.105, z), .095, BLACK, .009, wall=-.100); c.text(p, (.98, -.105, z), .10, RED, .009, wall=-.100)
glows('CinemaBoard', 0xFFF0CC, .7, 3, 60, (IX - .035, CY, FL + 2.78, -90))(lambda c: c.box((0, -.075, -.56), (2.48, .05, .80), 0, .008))
MB = ring_of(2.60, 1.14, .20)
glows('CinemaBulb0', 0xFFD27A, 3.0, 1.1, 44, *[(IX - .115, CY - u, FL + 2.78 + v, 90, .55) for u, v in MB])(bulb)

# ---------------------------------------------------------------- the ticket booth behind its window
@piece('booth', 2.6, 3400, (-.20, 0, FL, 0))
def _(c):
    for g in (-1, 1): c.box((g * .78, .85, 0), (.07, 1.30, 1.10), wine, .02); c.box((g * .78, .85, 1.08), (.11, 1.36, .05), gold, .02); c.box((g * .78, 1.48, 0), (.10, .10, 2.30), gold, .02)
    c.box((-.42, 1.48, 0), (.70, .07, 1.10), wine, .02); c.box((-.42, 1.48, 1.08), (.72, .11, .05), gold, .02); c.box((0, 1.48, 2.18), (1.66, .12, .30), wine, .03)
    c.box((0, .44, .88), (1.48, .38, .05), wood(OAK, OAK2), .02)
@piece('boothsign', 1.8, 900, (-.20, 1.545, FL + 2.33, 180))
def _(c): c.text('TICKETS', (0, 0, 0), .16, CREAM, .012, wall=.005)
@piece('till', 1.1, 3600, (-.52, .46, FL + .93, 180), vox=.0022)
def _(c):   # the ticket machine, older than the building
    b, d = wood(0xD9A441, 0x8E6420, 16, .5), wood(OAK, OAK2); c.box((0, 0, 0), (.42, .32, .05), d, .015); c.box((0, 0, .05), (.36, .27, .16), b, .03); c.P(lambda x, y, z: smax(np.hypot(y / .135, (z - .21) / .16) * .14 - .14, np.abs(x) - .165, .02), b, (-.17, .17, -.14, .14, .18, .38), .01)
    for i in range(4):
        for j in range(3): c.cyl((-.105 + i * .07, -.145 + j * .012, .085 + j * .050), .018, .016, (CREAM, RED, CREAM)[j], .004)
    c.box((0, -.085, .275), (.24, .05, .06), CREAM, .008); c.text('ADMIT 1', (0, -.114, .318), .024, BLACK, .004); [c.line([(g * .10 - .04, -.13, .23), (g * .10, -.138, .255), (g * .10 + .04, -.13, .23)], .006, GOLD2) for g in (-1, 1)]
    c.rod((.17, 0, .16), (.23, 0, .16), .014, BRASS); c.rod((.225, 0, .16), (.225, -.07, .26), .010, BRASS); c.ball((.235, -.07, .265), .022, 0x3A2420); c.box((-.02, -.20, .052), (.10, .10, .006), 0xE58A5A, .002)
@piece('knitting', .9, 2600, (.30, 1.02, FL, 20), vox=.0021)
def _(c):   # what the ticket lady does between films
    c.lathe([(0, 0), (.13, 0), (.165, .17), (.15, .18), (0, .10)], wood(0xC99A5A, 0x8A5E2E, 40, .7), r=.01, ribs=22, rib=.006); [c.ball((x, y, .17), .062, stripes(a, b, .012, 2)) for x, y, a, b in ((-.05, .03, RED, RED2), (.06, .05, 0x4E9AC8, 0x2F6A94), (.02, -.06, 0xE9B53E, 0xB4801E))]; [c.rod((g * -.08, -.02, .16), (g * .10, .01, .36), .006, PINE) for g in (-1, 1)]; [c.ball((g * .10, .01, .365), .012, RED) for g in (-1, 1)]
    c.line([(-.10, -.04, .24), (.0, -.10, .23), (.05, -.17, .14), (.06, -.19, .02), (.08, -.30, .012), (.12, -.44, .012)], .030, stripes(RED, CREAM, .05, 1), n=4)
again(SHOP, DINER, 'stool', 2.2, 900, (-.10, 1.00, FL, 0))
@piece('roll', 1, 700, (.12, .44, FL + .93, 0))
def _(c): c.cyl((0, 0, 0), .075, .05, 0xE58A5A, .006); c.cyl((0, 0, .045), .025, .008, CREAM, .002); c.box((-.13, -.04, 0), (.15, .045, .006), 0xE58A5A, .002)

# ---------------------------------------------------------------- posters, a bench, ropes, plants
def sky(p, *h): p.tone(*h); return p
def snowed(p):   # a cabin up to its windows in snow, under the moon
    sky(p, (-.63, 0x2A3558), (0, 0x34466E), (.63, 0x161E3A)); x, z = p.x, p.z; rng = np.random.default_rng(4); [p.lay(blob(x, z, rng.uniform(-.43, .43), rng.uniform(.10, .60), .004), CREAM) for _ in range(38)]; p.lay(blob(x, z, .27, .46, .085), 0xF6EBC2); p.lay(blob(x, z, .235, .475, .07), 0x1E2846, a=.85)
    p.lay(z - ridge(x, .20, .22, 2.1, .3), 0x4A5C86); p.lay(z - .02 - .05 * np.sin(x * 5), 0xB9CBE2); firs(p, [(-.40, .0, .26), (-.31, -.02, .19), (.40, .02, .24)], 0x2C4A48); p.lay(np.maximum(np.abs(x + .16) - .13, np.abs(z - .06) - .07), 0x7A4A2E); p.lay(np.maximum(np.abs(x + .16) - .19 + (z - .12) * 1.1, .12 - z), 0xEFF4FA); p.lay(np.maximum(np.abs(x + .16) - .035, np.abs(z - .07) - .03), 0xFFD27A); p.lay(z + .06 - .03 * np.sin(x * 7 + 1), 0xE4EDF6)
def snowed_(c):
    s = Sitter(c, .04, -.06, 1.0, turn=-8)
    with s.head(): s.face('brown', .95, brow=0x1E1410, lip=0x7A2A22); s.hair(0x2A1D18, 'waves'); s.beanie(RED, CREAM, CREAM)
    with s.body(): s.dressed(0x3E5A7E, neck='brown', lapels=False, open_=False); s.scarf(0xE9B53E, CREAM)
def thaw(p):
    sky(p, (-.63, 0xE8806A), (-.1, 0xF2A88A), (.35, 0xF6CF9C), (.63, 0xE58AA0)); x, z = p.x, p.z; p.lay(blob(x, z, 0, .12, .33), 0xFBE3A6); p.lay(z - ridge(x, -.12, .20, 2.4, .7), 0xC46A78); p.lay(.52 + .10 * np.abs(np.sin(x * 11)) + .05 * np.sin(x * 4) - z, 0xEAF4FA); [p.lay(blob(x, z, u, v, .012, .020), 0xCFE6F4) for u, v in ((-.28, .40), (.0, .36), (.29, .42))]
def thaw_(c):
    s = Sitter(c, -.19, .0, .90, turn=24, tilt=6)
    with s.head(): s.face('fair', brow=0x9A6A30, lip=0x9A2C2C); s.hair(0xE0B45A, 'waves')
    with s.body(): s.dressed(0x3E8C94)
    s = Sitter(c, .20, .035, .90, turn=-24, tilt=-6)
    with s.head(): s.face('brown', 1.05, brow=0x1C130F); s.hair(0x241A15, 'back'); s.tache(0x241A15, .8)
    with s.body(): s.dressed(0x7E2A34, neck='brown', tie=GOLD)
def boots(p):
    sky(p, (-.63, 0x86AE8C), (.1, 0xCFE0B4), (.63, 0x4E8A78)); x, z = p.x, p.z; p.lay(z - ridge(x, .02, .26, 1.8, .2), 0x6E9C84); p.lay(z + .20 - .02 * np.sin(x * 9), 0xEFF4F2); firs(p, [(-.40, -.21, .16), (-.33, -.23, .12), (.41, -.22, .17)], 0x2F5C46)
def boots_(c):   # one very large boot, one very small man
    q = wood(0xA85E34, 0x74391E, 12, .5); c.rod((.10, 0, -.10), (.09, 0, .40), .125, q, .150, .03); c.ball((-.06, -.02, -.155), (.235, .14, .105), q, .05); c.box((-.035, 0, -.285), (.50, .30, .065), 0x3A2A24, .025); c.box((.16, 0, -.315), (.16, .28, .05), 0x3A2A24, .015); c.torus((.09, 0, .41), .135, .040, wood(0xF0E2C2, 0xCDB98E, 40, .6)); [c.rod((-.035 - .03 * (k == 0), -.10, -.04 + k * .085), (.10, -.155, -.02 + k * .085), .011, GOLD) for k in range(5)]
    with c.at((-.31, -.22, -.29)): c.rod((-.022, 0, 0), (-.022, 0, .07), .017, NAVY2); c.rod((.022, 0, 0), (.022, 0, .07), .017, NAVY2); c.ball((0, 0, .105), (.048, .04, .055), RED, .01); c.ball((0, -.005, .190), (.046, .043, .043), 0xF3CFB4); c.ball((0, 0, .222), (.050, .047, .030), 0x33527E); [c.ball((g * .015, -.046, .192), (.005, .004, .007), BLACK) for g in (-1, 1)]; c.line([(.04, -.01, .13), (.075, -.02, .18), (.085, -.02, .225)], .013, RED)
def noon(p):
    x, z = p.x, p.z; a = np.arctan2(z - .16, x); p.col = mix(paint(len(x), 0xF0A24A), 0xF6CE6A, ss(np.sin(a * 16), -.15, .15)); p.lay(blob(x, z, 0, .16, .27), 0xFBEBB0); p.lay(z - ridge(x, -.16, .12, 1.7, 1.2), 0xB4583A); p.lay(z + .22, 0xD98A4A)
    for u, h in ((-.36, .20), (.37, .15)): p.lay(np.minimum.reduce([seg(x, z, (u, -.24), (u, -.24 + h), .020), seg(x, z, (u, -.18), (u + .06, -.17), .013), seg(x, z, (u + .06, -.17), (u + .06, -.11), .013)]), 0x4E7A4E)
def noon_(c):
    s = Sitter(c, 0, .06, 1.12)
    with s.head(): s.face('tan', 1.08, brow=0x4A2E1E); s.hair(0x4A2E1E); s.tache(0x4A2E1E, 1.25); s.brimmed(0xB98A56, 0x6A3A20, 'cowboy')
    with s.body(): s.dressed(0x8A4A34, shirt=0xE8D8B0, neck='tan')
    with c.at((.02, -.34, -.235), ay=8): c.box((0, 0, -.052), (.30, .10, .040), 0xE2B064, .015); c.box((0, -.01, -.014), (.32, .11, .014), 0x6AA84F, .005); c.box((0, -.01, 0), (.31, .11, .014), RED, .004); c.box((0, -.01, .012), (.32, .11, .012), 0xF0C24A, .004); c.box((0, 0, .022), (.30, .10, .046), 0xE2B064, .018)
def feet(p):
    sky(p, (-.63, 0x6A8EB0), (0, 0xA9C8DC), (.63, 0x4A6A94)); x, z = p.x, p.z; p.lay(z - ridge(x, .16, .34, 1.9, .5), 0xE4EDF6); p.lay(z - ridge(x, .05, .20, 2.7, .1), 0xC3D5E6); rng = np.random.default_rng(6); [p.lay(blob(x, z, rng.uniform(-.44, .44), rng.uniform(-.2, .62), rng.uniform(.004, .009)), 0xFFFFFF) for _ in range(50)]
def feet_(c):   # his coat is thin, his hat is thick
    s = Sitter(c, 0, .06, 1.12, turn=6)
    with s.head(): s.face('fair', 1.08, brow=0x77746F, nose=1.2, old=True); s.beard(0xD8D6D0, .5); s.tache(0xD8D6D0, 1.1); s.hair(0xD8D6D0); s.beanie(0x3E7A6A, 0x2C5A4E, CREAM)
    with s.body(): s.dressed(0x8A4A34, lapels=False, open_=False); s.scarf(RED, CREAM)
FILMS = ((thaw, thaw_, 'SWEET THAW', 'BRING A HANKY'), (boots, boots_, 'BIG BOOTS', 'NO SMALL FEET'), (noon, noon_, 'NOON', 'A LONG LUNCH'), (snowed, snowed_, 'SNOWED IN', 'A LOVE STORY'), (feet, feet_, 'COLD FEET', 'ONE WARM HAT'))
SPOT = [(-IX + .06, 1.35, FL + 1.95, 90), (-IX + .06, 2.80, FL + 1.95, 90), (-IX + .06, 4.25, FL + 1.95, 90), (3.3, L.Y1 - .06, FL + 1.95, 0), (-2.12, L.Y1 - .06, FL + 1.95, 0)]
@piece('case', 2.0, 900, *SPOT)
def _(c): c.box((0, -.02, -.72), (1.06, .07, 1.44), gold, .03); c.box((0, -.045, -.64), (.92, .05, 1.28), BLACK, .02)
for k, (fn, sit, t, u) in enumerate(FILMS): x, y, z, a = SPOT[k]; r = math.radians(a); piece('film%d' % k, 1, 500, (x + .072 * math.sin(r), y - .072 * math.cos(r), z, a), hide=lambda x, y, z, n: n[:, 1] > .6)(lambda c, f=fn, s=sit, t=t, u=u, k=k: film(c, .90, 1.26, f, s, t, u, BLACK if k == 2 else 0x1E2A44 if k == 1 else CREAM, .125 if len(t) < 6 else .086, 'COMING SOON' if k == 4 else None, {3: 0x1E2A44, 4: 0x8E2F34}.get(k)))
def vera(c):
    s = Sitter(c, z=.02, turn=-12)
    with s.head(): s.face('fair', .92, brow=0xA88A50, lip=0xA02A30); s.hair(0xEAD9A0, 'waves')
    with s.body(): s.dressed(0x8FB6CC, lapels=False, open_=False); s.scarf(0xF6F4EE)
def rex(c):
    s = Sitter(c, turn=10)
    with s.head(): s.face('tan', 1.12, brow=0x241A15, bw=.0085); s.hair(0x2E211B, 'back'); s.tache(0x2E211B, .75, .6)
    with s.body(): s.dressed(0x26242A, bowtie=0x26242A)
def dottie(c):
    s = Sitter(c, z=.01, turn=-8)
    with s.head(): s.face('dark', .95, brow=0x1C130F, lip=0x7A1E22); s.hair(0x2A1D18, 'curly')
    with s.body(): s.dressed(0xD9A441, neck='dark', lapels=False, open_=False); [c.ball((.065 * s.k * math.sin(a), -.075 * s.k * math.cos(a) + .012, -.128 * s.k - .012 * math.cos(a)), .012, 0xF6F0E2) for a in np.linspace(-1.5, 1.5, 13)]
for k, (f, n) in enumerate(((vera, 'VERA FROST'), (rex, 'REX PINE'), (dottie, 'DOTTIE LARK'))): piece('star%d' % k, .85, 2600, (-5.10 + .90 * k, L.Y1 - .036, FL + 2.18, 0))(lambda c, f=f, n=n: portrait(c, .52, .64, f, (0x6E3A44, 0x34161E, 0xC08A7A), name=n, oval=True, plate_w=.40))
piece('stars', 1.4, 1500, (-4.20, L.Y1 - .04, FL + 2.86, 0))(lambda c: label(c, 1.35, .22, WINE, [('OUR STARS', 0, 0, .12, CREAM)], GOLD, .03))
@piece('projector', 1.7, 7500, (-4.20, 4.52, FL, 24), vox=.0022)
def _(c):   # the one that opened the place
    g, k = wood(0x3E4A44, 0x2A332F, 14, .4), wood(BRASS, 0x86622A, 16, .5); [c.rod((.36 * math.cos(a), .36 * math.sin(a), .01), (.05 * math.cos(a), .05 * math.sin(a), .92), .022, wood(OAK, OAK2)) for a in (pi / 2, pi / 2 + tau / 3, pi / 2 - tau / 3)]; c.torus((0, 0, .45), .19, .010, k); c.cyl((0, 0, .90), .10, .04, k, .01)
    c.box((0, 0, .94), (.24, .40, .30), g, .03); c.box((0, .29, .98), (.20, .22, .22), g, .03); [c.box((.0, .22 + j * .045, 1.19), (.14, .02, .02), BLACK, .005) for j in range(4)]; [c.rod((0, -.18, 1.09), (0, -.30, 1.09), .050, k), c.rod((0, -.29, 1.09), (0, -.36, 1.09), .066, k), c.ball((0, -.36, 1.09), (.050, .012, .050), 0x9FC4D6)]
    for y, z in ((-.16, 1.44), (.20, 1.40)):   # the reels
        c.rod((0, y, 1.22), (0, y, z), .018, g); [c.P(lambda X, Y, Z, x=x, y=y, z=z: np.maximum(np.maximum(np.hypot(Y - y, Z - z) - .165, np.abs(X - x) - .006), -np.minimum.reduce([np.hypot(Y - y - .095 * math.cos(a), Z - z - .095 * math.sin(a)) - .036 for a in np.arange(5) * tau / 5])), k, (x - .01, x + .01, y - .17, y + .17, z - .17, z + .17), .002) for x in (-.045, .045)]; c.rod((-.036, y, z), (.036, y, z), .070, 0x2A2422); c.rod((-.06, y, z), (.06, y, z), .020, k)
    c.rod((.12, .02, 1.08), (.17, .02, 1.08), .012, k); c.rod((.165, .02, 1.08), (.165, -.05, 1.00), .010, k); c.ball((.185, -.05, 1.00), .020, RED); c.box((0, -.205, .96), (.17, .012, .06), k, .004); c.text('NO. 1', (0, -.213, .99), .040, BLACK, .003)
@piece('faceboard', 1.7, 2600, (2.26, 4.98, FL, 0), vox=.0022)
def _(c):   # put your face through and be the cowboy from NOON
    hole = lambda x, z: .125 - np.hypot(x, (z - .26) * .92); c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(np.abs(x) - .42, np.abs(z - .80) - .80), np.abs(y) - .014), hole(x, z - .80)), wood(PINE, PINE2), (-.43, .43, -.02, .02, 0, 1.6), .003); [c.rod((g * .30, .0, 1.0), (g * .30, .36, .0), .016, wood(OAK, OAK2)) for g in (-1, 1)]
    def ground(p):
        a = np.arctan2(p.z - .26, p.x); p.col = mix(paint(len(p.x), 0xF0A24A), 0xF6CE6A, ss(np.sin(a * 16), -.15, .15)); p.lay(p.z + .40 - .02 * np.sin(p.x * 9), 0xD98A4A); u = .32; p.lay(np.minimum.reduce([seg(p.x, p.z, (u, -.45), (u, -.08), .032), seg(p.x, p.z, (u, -.30), (u + .08, -.28), .022), seg(p.x, p.z, (u + .08, -.28), (u + .08, -.18), .022)]), 0x4E7A4E)
    with c.at((0, -.012, .80)):
        with painted(c, .84, 1.60, -.008, cut=hole):
            canvas(c, .84, 1.60, ground, .4); q, d, h = wood(0x8A4A34, 0x5E2E20, 12, .5), wood(0x4A5A78, 0x2C3850, 14, .5), wood(0xB98A56, 0x7E5630, 12, .4)
            c.torus((0, -.03, .26), .150, .030, 0x4A2E1E, 1); [c.ball((g * .165, .0, .25), (.030, .025, .045), 0xE4B28D) for g in (-1, 1)]; c.ball((0, -.05, .415), (.335, .10, .038), h, .01); [c.ball((g * .28, -.06, .445), (.085, .06, .030), h, .02) for g in (-1, 1)]; c.box((0, -.03, .42), (.30, .16, .20), h, .07); c.box((0, -.05, .425), (.315, .16, .040), RED2, .012)
            for g in (-1, 1): c.rod((g * .085, .05, -.36), (g * .115, .05, -.64), .075, d); c.box((g * .125, .02, -.745), (.115, .14, .13), wood(0x6A3A20, 0x44240F), .03); c.ball((g * .150, -.05, -.725), (.080, .07, .035), wood(0x6A3A20, 0x44240F), .01); c.line([(g * .20, .02, -.02), (g * .315, -.02, -.17), (g * .215, -.10, -.27)], .060, q); c.ball((g * .185, -.12, -.285), (.050, .045, .048), 0xE4B28D)
            c.ball((0, .05, -.15), (.235, .14, .27), q, .03); c.box((0, -.03, -.375), (.36, .16, .055), 0x3A2420, .02); c.box((0, -.12, -.380), (.085, .02, .065), GOLD, .012); c.slab([(-.15, .08), (.15, .08), (0, -.09)][::-1], .05, dots(RED, CREAM, .036, .2), (0, -.115, .03), .02); c.text('STAR OF NOON', (0, -.3, .665), .076, WINE, .005)
@piece('forgot', 1.2, 3200, (-IX + .42, 3.62, FL + .455, 90), vox=.0022)
def _(c):   # somebody was in a hurry to get in
    c.line([(-.42, .08, .03), (-.25, .04, .035), (.02, .0, .035)], .030, wood(0x3E8C94, 0x26606A, 10, .5), .042); c.rod((.02, 0, .035), (.13, -.02, .035), .008, STEEL); c.line([(.10, -.015, .035), (.20, -.03, .035), (.25, .0, .035), (.22, .035, .035)], .013, OAK2); c.rod((-.42, .08, .03), (-.47, .092, .03), .007, STEEL)
    k = stripes(0xE9B53E, CREAM, .05, 1); c.box((.34, -.02, -.005), (.15, .40, .028), k, .012); c.box((.34, -.243, -.24), (.15, .026, .26), stripes(0xE9B53E, CREAM, .05, 2), .012); [c.rod((.28 + j * .03, -.243, -.23), (.28 + j * .03, -.245, -.28), .007, CREAM) for j in range(5)]
@piece('award', .7, 3000, (IX - .28, 3.63, FL + .925, -90), vox=.0021)
def _(c):   # a gold moose, for the popcorn
    g = wood(0xE0B04A, 0xA8782A, 26, .4); c.box((0, 0, 0), (.24, .18, .09), OAK2, .01); c.box((0, -.090, .022), (.20, .010, .046), CREAM, .003); c.text('BEST POPCORN', (0, -.096, .046), .0165, BLACK, .003); c.ball((.0, 0, .235), (.095, .050, .058), g, .02); [c.rod((x, y, .09), (x * .9, y * .8, .22), .013, g, .018, .01) for x in (-.060, .060) for y in (-.028, .028)]; c.line([(-.065, 0, .265), (-.105, 0, .315), (-.125, 0, .325)], .032, g, .026, .02); c.ball((-.155, 0, .310), (.040, .022, .022), g, .012)
    for s in (-1, 1): c.line([(-.115, s * .012, .350), (-.110, s * .045, .385), (-.105, s * .085, .400)], .010, g, k=.004); c.ball((-.105, s * .105, .420), (.030, .034, .018), g, .01); [c.rod((-.105, s * (.085 + .022 * j), .42), (-.105, s * (.082 + .030 * j), .458), .008, g, .005) for j in range(3)]
piece('sleeper', .9, 2200, (1.02, 7.06, FL + .505, 30), vox=.0022)(lambda c: sleeper(c, 0xD98F4A, 0xA8642A))
@piece('spill', 1, 1700, (-.40, 7.55, FL + .002, 0), vox=.0022)
def _(c):   # the tragedy of row two
    with c.at((0, 0, .080), ay=97, az=25): c.lathe([(0, 0), (.065, 0), (.090, .19), (.080, .19), (.058, .012), (0, .012)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 8) > 0)[:, None], rgb(RED), rgb(CREAM)), r=.003)
    rng = np.random.default_rng(5); [c.ball((.24 + abs(rng.normal(0, .12)), .09 + rng.normal(0, .075), .014), rng.uniform(.013, .019), (0xFBF0CC, 0xF6DE94)[i % 2], .004) for i in range(34)]
piece('bench', 2.2, 1500, (-IX + .42, 2.05, FL, 90), (-IX + .42, 3.55, FL, 90))(lambda c: (c.box((0, 0, .30), (1.20, .52, .16), velvet, .06), [c.box((x, y, 0), (.07, .07, .32), gold, .015) for x in (-.5, .5) for y in (-.18, .18)], [c.ball((x, 0, .455), (.022, .022, .012), GOLD) for x in (-.36, 0, .36)]))
STP = [(g * 1.45, y) for g in (-1, 1) for y in (3.30, 4.75)]
piece('stanchion', 1.1, 800, *[(x, y, FL, 0) for x, y in STP])(stanchion); piece('rope', 1.6, 500, *[(g * 1.45, 4.025, FL, 90) for g in (-1, 1)])(lambda c: rope(c, 1.42, VELV))
piece('plant', 1.5, 1500, (-IX + .42, .72, FL, 0, 1.5), (-1.95 - 3.4, 4.90, FL, 80, 1.4))(lambda c: pot_plant(c, 5, .17, GOLD2))
piece('bin', 1.4, 900, (2.55, .62, FL, 0))(lambda c: bin_(c, wine, gold))

# ---------------------------------------------------------------- the seats and the screen
SEATS = [(g * (1.02 + .60 * k), 7.10 + .96 * r) for r in range(6) for g in (-1, 1) for k in range(7)]
@piece('seat', 1.5, 420, *[(x, y, FL, 180) for x, y in SEATS], hide=lambda x, y, z, n: z < .01)
def _(c):   # sits facing the screen
    v = velvet; c.box((0, -.02, .38), (.48, .48, .13), v, .05); c.box((0, .22, .44), (.50, .12, .58), v, .055); c.box((0, .285, .46), (.46, .03, .50), WINE2, .012)
    for g in (-1, 1): c.box((g * .285, .02, 0), (.055, .42, .60), 0x3A2A28, .02); c.box((g * .285, -.02, .58), (.075, .46, .045), wood(OAK, OAK2), .02)
@piece('stage', 11, 2600, (0, 0, 0, 0))
def _(c): c.box((0, 14.95, FL), (2 * IX - .02, 1.66, .55), wine, .03); c.box((0, 14.92, FL + .53), (2 * IX, 1.80, .06), grain(OAK, OAK2, 0, 20, .5), .02); c.box((0, 14.12, FL + .02), (2 * IX, .05, .07), gold, .015)
SZ0, SZ1, SW = 1.10, 4.10, 6.6
@piece('screen', 8, 1600, (0, Y1 - .20, 0, 0))
def _(c): c.box((0, 0, SZ0 - .14), (SW + .28, .10, SZ1 - SZ0 + .28), BLACK, .03); c.box((0, -.05, SZ0), (SW, .03, SZ1 - SZ0), 0xE6E4DC, .008)
@piece('curtains', 5, 5200, *[(g * 4.62, Y1 - .42, 0, 0) for g in (-1, 1)])
def _(c): c.P(lambda x, y, z: soft([np.abs(x) - 1.22, np.abs(y) - .055 - .055 * np.sin(x * 21) - .012 * np.sin(x * 47), np.abs(z - 2.62) - 1.98], .04), velvet, (-1.3, 1.3, -.2, .2, .60, 4.66), .008); c.box((0, -.03, .68), (2.44, .20, .06), gold, .02)
@piece('pelmet', 11, 6000, (0, Y1 - .52, 0, 0))
def _(c): c.P(lambda x, y, z: soft([np.abs(x) - IX + .05, np.abs(y) - .05 - .035 * np.sin(x * 19), np.maximum(z - CH + .02, (CH - .44 - .20 * np.abs(np.sin(x * 1.58))) - z)], .04), velvet, (-IX, IX, -.17, .17, CH - .72, CH), .01); c.P(lambda x, y, z: np.maximum(np.abs(np.hypot(y + .02, z - (CH - .44 - .20 * np.abs(np.sin(x * 1.58))))) - .035, np.abs(x) - IX + .05), gold, (-IX, IX, -.10, .06, CH - .75, CH - .38), .006)
SCON = [(g * (IX - .05), y, 2.35, -90 * g) for g in (-1, 1) for y in (6.8, 9.2, 11.6, 13.4)]
@piece('sconce', 1.2, 700, *SCON)
def _(c): c.slab([(-.13, -.02), (.13, -.02), (.05, -.30), (-.05, -.30)], .05, gold, (0, -.02, 0), .02); [c.box((x, -.075, -.05 - .06 * k), (.24 - .05 * k, .07, .035), gold, .012) for k in range(3) for x in (0,)]
glows('CinemaSconce', 0xFFB060, 2.0, 1.2, 160, *SCON)(lambda c: c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .10) - .012, np.maximum(-z, z - .20 + np.abs(x) * .5), .01), 0, (-.12, .12, -.12, .005, 0, .21), .004))
EX = [(0, YP + .12, DH + .40, 180), (IX - .04, 14.0 - .45, 2.95, -90)]
piece('exit', 1, 300, *EX)(exit_sign); glows('CinemaExit', 0xFF5A48, 2.2, 1, 260, *EX)(lambda c: c.text('EXIT', (0, -.084, 0), .125, 0, .008, wall=-.080))
glows('CinemaAisle', 0xFFC070, 1.8, 1, 40, *[(g * .66, 7.10 + .96 * r, FL + .10, 0) for g in (-1, 1) for r in range(6)])(lambda c: c.ball((0, 0, 0), (.022, .03, .03), 0))
@piece('ticketbox', 1.4, 900, (1.62, 5.02, FL, 0))
def _(c): c.box((0, 0, 0), (.30, .28, .92), wine, .03); c.box((0, 0, .90), (.36, .34, .06), gold, .02); c.box((0, -.05, .955), (.16, .03, .012), BLACK, .003); c.text('STUBS', (0, -.142, .62), .06, CREAM, .006)

def glass():
    out = [(CX - .30, CY + g * 1.15, FL + .34, .006, .90, .66) for g in (-1, 1)]; pops = [(IX - .32 - .245, CY - .05, FL + 1.06, .006, .72, .72)] + [(IX - .32, CY - .05 + g * .375, FL + 1.06, .46, .006, .72) for g in (-1, 1)]
    return [boxes('case', out + pops)]
def solids():
    B = [R0.floor(), (CX, CY, FL, .80, CL + .06, 1.30), (IX - .30, CY, FL, .60, 3.5, 1.9), (0, 14.95, FL, 2 * IX, 1.75, .62), (0, Y1 - .4, FL, 2 * IX, .5, 3.5), (1.62, 5.02, FL, .36, .34, 1.0), (2.55, .62, FL, .5, .5, 1.0)]
    B += [(-.98, .85, FL, .11, 1.36, 1.15), (.58, .85, FL, .11, 1.36, 1.15), (-.62, 1.48, FL, .72, .11, 1.15), (-.20, .44, FL, 1.48, .38, 1.3)] + [(-IX + .42, y, FL, .56, 1.2, .48) for y in (2.05, 3.55)] + [(g * 1.45, 4.025, FL, .12, 1.75, 1.0) for g in (-1, 1)]
    B += [(g * 2.82, 7.10 + .96 * r + .08, FL, 4.2, .50, 1.0) for g in (-1, 1) for r in range(6)] + [(x, y, FL, .4, .4, 1.0) for x, y in ((-IX + .42, .72), (-5.35, 4.90))] + [(-4.20, 4.52, FL, .60, .70, 1.6), (2.26, 5.05, FL, .86, .46, 1.6)]
    return boxes('CinemaInside-colonly', B)
VIEWS = {'in': ((-2.6, .5, 1.75), (1.2, 4.2, 1.5)), 'snacks': ((1.6, 2.6, 1.8), (5.4, 3.0, 1.5)), 'left': ((1.0, 2.2, 1.8), (-6, 3.0, 1.7)), 'seats': ((0, 5.8, 1.75), (0, 14, 1.9)), 'back': ((-3.6, 13.6, 2.4), (1.0, 7, 1.0)), 'booth': ((-1.9, 3.4, 1.9), (-.2, .6, 1.2)), 'stars': ((-3.9, 1.9, 1.9), (-3.9, 5.3, 1.8)), 'films': ((-3.2, 2.8, 1.9), (-6, 2.8, 1.9)), 'moose': ((2.0, 2.6, 1.8), (2.6, 5.3, 1.5)), 'row': ((-.3, 6.0, 1.7), (.6, 7.5, .3)), 'aisle': ((5.3, 6.2, 1.7), (-1.5, 11.5, 1.2))}
if __name__ == '__main__': SHOP.build('clay_cinema_in', glass, solids, views=VIEWS, size=2048)
