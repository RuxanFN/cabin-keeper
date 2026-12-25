"""
Inside The Falls in clay: a lobby (starry carpet, the snack counter, the ticket booth behind its window, film posters, ropes) and, through the red
curtains, the seats, the stage and the screen (cinema.gd's shader plays the picture on it). Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_cinema_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from build_records_inside import moon, pines, cat, waves, heart, boot, sun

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
    for k, (t, p) in enumerate(MENU): z = .12 - k * .19; c.text(t, (-.42, -.105, z), .095, BLACK, .009); c.text(p, (.98, -.105, z), .10, RED, .009)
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
def _(c): c.text('TICKETS', (0, 0, 0), .16, CREAM, .012)
again(SHOP, DINER, 'register', 1.7, 2200, (-.50, .46, FL + .93, 0), as_='till')
again(SHOP, DINER, 'stool', 2.2, 900, (-.10, 1.00, FL, 0))
@piece('roll', 1, 700, (.12, .44, FL + .93, 0))
def _(c): c.cyl((0, 0, 0), .075, .05, 0xE58A5A, .006); c.cyl((0, 0, .045), .025, .008, CREAM, .002); c.box((-.13, -.04, 0), (.15, .045, .006), 0xE58A5A, .002)

# ---------------------------------------------------------------- posters, a bench, ropes, plants
FILMS = ((heart, 0xC2443E, 'SWEET THAW', 'BRING A HANKY'), (boot, 0x4E6E50, 'BIG BOOTS', 'NO SMALL FEET'), (sun, 0x4E9AC8, 'NOON', 'A LONG LUNCH'), (moon, 0x2E3A5E, 'SNOWED IN', 'A LOVE STORY'))
SPOT = [(-IX + .06, 1.35, FL + 1.95, 90), (-IX + .06, 2.80, FL + 1.95, 90), (-IX + .06, 4.25, FL + 1.95, 90), (3.2, L.Y1 - .06, FL + 1.95, 0)]
@piece('case', 2.0, 900, *SPOT)
def _(c): c.box((0, -.02, -.72), (1.06, .07, 1.44), gold, .03); c.box((0, -.045, -.64), (.92, .05, 1.28), BLACK, .02)
for k, (art, bg, t, u) in enumerate(FILMS): x, y, z, a = SPOT[k]; r = math.radians(a); piece('film%d' % k, 1, 900, (x + .075 * math.sin(r), y - .075 * math.cos(r), z, a, 2.5), hide=lambda x, y, z, n: n[:, 1] > .6)(lambda c, a=art, b=bg, t=t, u=u: poster(c, b, a, t, u))
piece('bench', 2.2, 1500, (-IX + .42, 2.05, FL, 90), (-IX + .42, 3.55, FL, 90))(lambda c: (c.box((0, 0, .30), (1.20, .52, .16), velvet, .06), [c.box((x, y, 0), (.07, .07, .32), gold, .015) for x in (-.5, .5) for y in (-.18, .18)], [c.ball((x, 0, .455), (.022, .022, .012), GOLD) for x in (-.36, 0, .36)]))
STP = [(g * 1.45, y) for g in (-1, 1) for y in (3.30, 4.75)]
piece('stanchion', 1.1, 800, *[(x, y, FL, 0) for x, y in STP])(stanchion); piece('rope', 1.6, 500, *[(g * 1.45, 4.025, FL, 90) for g in (-1, 1)])(lambda c: rope(c, 1.42, VELV))
piece('plant', 1.5, 1500, (-IX + .42, .72, FL, 0, 1.5), (-1.95 - 3.4, 4.90, FL, 80, 1.4), (2.0, 4.90, FL, 30, 1.4))(lambda c: pot_plant(c, 5, .17, GOLD2))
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
piece('exit', 1, 300, *EX)(exit_sign); glows('CinemaExit', 0xFF5A48, 2.2, 1, 260, *EX)(lambda c: c.text('EXIT', (0, -.084, 0), .125, 0, .008))
glows('CinemaAisle', 0xFFC070, 1.8, 1, 40, *[(g * .66, 7.10 + .96 * r, FL + .10, 0) for g in (-1, 1) for r in range(6)])(lambda c: c.ball((0, 0, 0), (.022, .03, .03), 0))
@piece('ticketbox', 1.4, 900, (1.62, 5.02, FL, 0))
def _(c): c.box((0, 0, 0), (.30, .28, .92), wine, .03); c.box((0, 0, .90), (.36, .34, .06), gold, .02); c.box((0, -.05, .955), (.16, .03, .012), BLACK, .003); c.text('STUBS', (0, -.142, .62), .06, CREAM, .006)

def glass():
    out = [(CX - .30, CY + g * 1.15, FL + .34, .006, .90, .66) for g in (-1, 1)]; pops = [(IX - .32 - .245, CY - .05, FL + 1.06, .006, .72, .72)] + [(IX - .32, CY - .05 + g * .375, FL + 1.06, .46, .006, .72) for g in (-1, 1)]
    return [boxes('case', out + pops)]
def solids():
    B = [R0.floor(), (CX, CY, FL, .80, CL + .06, 1.30), (IX - .30, CY, FL, .60, 3.5, 1.9), (0, 14.95, FL, 2 * IX, 1.75, .62), (0, Y1 - .4, FL, 2 * IX, .5, 3.5), (1.62, 5.02, FL, .36, .34, 1.0), (2.55, .62, FL, .5, .5, 1.0)]
    B += [(-.98, .85, FL, .11, 1.36, 1.15), (.58, .85, FL, .11, 1.36, 1.15), (-.62, 1.48, FL, .72, .11, 1.15), (-.20, .44, FL, 1.48, .38, 1.3)] + [(-IX + .42, y, FL, .56, 1.2, .48) for y in (2.05, 3.55)] + [(g * 1.45, 4.025, FL, .12, 1.75, 1.0) for g in (-1, 1)]
    B += [(g * 2.82, 7.10 + .96 * r + .08, FL, 4.2, .50, 1.0) for g in (-1, 1) for r in range(6)] + [(x, y, FL, .4, .4, 1.0) for x, y in ((-IX + .42, .72), (-5.35, 4.90), (2.0, 4.90))]
    return boxes('CinemaInside-colonly', B)
VIEWS = {'in': ((-2.6, .5, 1.75), (1.2, 4.2, 1.5)), 'snacks': ((1.6, 2.6, 1.8), (5.4, 3.0, 1.5)), 'left': ((1.0, 2.2, 1.8), (-6, 3.0, 1.7)), 'seats': ((0, 5.8, 1.75), (0, 14, 1.9)), 'back': ((-3.6, 13.6, 2.4), (1.0, 7, 1.0)), 'booth': ((-1.9, 3.4, 1.9), (-.2, .6, 1.2)), 'aisle': ((5.3, 6.2, 1.7), (-1.5, 11.5, 1.2))}
if __name__ == '__main__': SHOP.build('clay_cinema_in', glass, solids, views=VIEWS, size=2048)
