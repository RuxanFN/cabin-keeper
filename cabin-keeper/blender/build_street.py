"""
What stands along the town's streets, in clay: the utility-pole lamps (the town's and the road's taller one), the traffic light, the inn's for-sale
sign and the town sign. The game's markers and measurements are build_town.py's and town_map.py's; clay_shop.py explains the building.
    blender -b --factory-startup --python blender/build_street.py -- lamp|streetlight|signal|forsale|welcome [--out dir] [--preview prefix]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

KIND = next(a for a in sys.argv if a in ('lamp', 'streetlight', 'signal', 'forsale', 'welcome')); O = (0, 0, 0, 0); SIZE = 1024
SHOP = Shop(KIND.capitalize()); piece, glows = SHOP.piece, SHOP.glows
STEEL, STEEL2, HEAD, WHITE = 0x9AA0A4, 0x71787D, 0x6E7378, 0xEFE3C8
steel, cream = wood(STEEL, STEEL2, 12, .5), wood(WHITE, 0xD2C4A2, 7, .4)
stone = lambda c, x, y, z0, w, d, h: bricks(c, (x, y, z0), (w, d, h), STONES, 0xB8AE9C)

if KIND in ('lamp', 'streetlight'):   # util_lamp's: pole height, how far the head reaches (+Y), the lens's height
    H, OUTY, HZ = (7.2, 2.0, 6.85) if KIND == 'lamp' else (8.6, 2.95, 8.3)
    bark = lambda x, y, z: mix(mix(grain(0x7A6248, 0x5A4632, 2, 16, .6)(x, y, z), 0x453626, .85 * ss(-z, -1.25 - .1 * np.sin(np.arctan2(y, x) * 3), -.75)), 0x4A3A2A, .7 * ss(np.sin(np.arctan2(y, x) * 7 + 2 * np.sin(z * 2.1)), .86, .98))
    @piece('pole', H + .3, 1500, O, vox=.0016)
    def _(c): c.rod((0, 0, -.12), (0, 0, H), .140, bark, .098); c.ball((0, 0, H + .03), (.125, .125, .055), snowy, .02); c.ball((0, -.12, .02), (.30, .24, .10), snowy, .04)
    @piece('things', 1.6, 900, O)
    def _(c):   # new: a notice pinned to the pole and an old tin number
        c.box((0, -.148, 1.36), (.17, .016, .22), 0xF2EAD6, .006); c.box((0, -.158, 1.49), (.11, .006, .022), 0xB3382C, .002); [c.box((0, -.158, 1.455 - k * .022), (.12, .006, .006), 0x8A8070, .001) for k in range(3)]; c.ball((0, -.160, 1.565), .010, 0xC23A2E)
        c.box((0, -.142, 1.92), (.10, .014, .07), steel, .008); c.text('24' if KIND == 'lamp' else '87', (0, -.153, 1.955), .045, 0x2E3236, .006)
    @piece('arm', 3.4, 2600, O)
    def _(c):
        for z in (HZ - .78, HZ - .2): r = .140 - .042 * z / H; c.torus((0, 0, z), r + .008, .020, steel); c.ball((0, r + .05, z), .026, STEEL2)
        c.box((0, .125, HZ - .86), (.11, .05, .74), steel, .015)
        c.line([(0, .12, HZ - .25), (0, .4, HZ - .02), (0, .85, HZ + .14), (0, 1.4, HZ + .19), (0, OUTY - .35, HZ + .16)], .046, steel); c.rod((0, .12, HZ - .72), (0, .75, HZ + .10), .020, steel)
        c.ball((0, OUTY, HZ + .10), (.18, .44, .095), wood(HEAD, 0x54595E, 8, .5), .02); c.rod((0, OUTY - .55, HZ + .14), (0, OUTY - .30, HZ + .12), .066, HEAD, k=.03); c.torus((0, OUTY + .04, HZ + .045), .135, .018, 0x54595E)
        c.lathe([(0, 0), (.035, 0), (.030, .07), (0, .08)], 0x3E4347, (0, OUTY - .22, HZ + .17), .006); c.ball((0, OUTY + .06, HZ + .185), (.145, .34, .055), snowy, .03)
        c.P(lambda x, y, z: smax(np.hypot(x, z - HZ - .235) - .055 - .012 * noise(x, y, z, 5), np.abs(y - (.85 + OUTY - .3) / 2) - (OUTY - 1.15) / 2 - .05, .03), snowy, (-.08, .08, .7, OUTY - .2, HZ + .15, HZ + .32), .02)
    glows('LampGlass', 0xFFE6A8, .4, 1, 140, O)(lambda c: c.ball((0, OUTY + .04, HZ + .035), (.13, .30, .055), 0))
    VIEWS = {'far': ((-6, -5, 3), (0, 1, 4)), 'head': ((-1.6, OUTY - 2, HZ - .6), (0, OUTY - .6, HZ)), 'low': ((.7, -1.8, 1.6), (0, 0, 1.4))}

if KIND == 'signal':
    pole, hous = wood(0xA2A7AA, 0x7C8387, 10, .5), wood(0x35463A, 0x233028, 12, .5)
    @piece('pole', 6, 2600, O, vox=.0022)
    def _(c):
        c.rod((0, 0, -.1), (0, 0, 5.35), .105, pole, .080); c.lathe([(0, -.1), (.22, -.1), (.22, .06), (.16, .14), (.15, .26), (.115, .32), (0, .32)], pole, r=.01); [c.ball((.18 * math.cos(a), .18 * math.sin(a), .07), .030, STEEL2) for a in np.arange(4) * tau / 4 + .8]
        c.torus((0, 0, 5.1), .092, .030, pole); c.rod((0, 0, 5.1), (-3.08, 0, 5.1), .070, pole, .050); c.ball((-3.09, 0, 5.1), .058, pole); c.rod((-.06, 0, 4.50), (-1.35, 0, 5.06), .026, pole)
        c.ball((0, 0, 5.40), (.12, .12, .07), snowy, .02); c.P(lambda x, y, z: smax(np.hypot(y, z - 5.165) - .055 - .012 * noise(x, y, z, 5), np.abs(x + 1.55) - 1.42, .03), snowy, (-3.05, -.05, -.09, .09, 5.08, 5.26), .02)
        for z in (2.7, 3.3): c.rod((0, 0, z), (-.30, 0, z), .034, pole)
        c.rod((-2.7, 0, 5.08), (-2.7, 0, 4.96), .030, pole); c.box((.14, 0, 1.02), (.10, .13, .22), 0xE0B23A, .02); c.ball((.14, -.075, 1.14), (.030, .014, .030), 0xC9CDD0)   # new: the walk button
    HEADS = [(-2.7, 0, 4.5, 0), (-.32, 0, 3.0, 0)]
    @piece('head', 1.5, 3000, *HEADS)
    def _(c):
        c.box((0, .15, -.61), (.58, .035, 1.22), wood(0x1E211F, 0x141615, 9, .4), .03); c.box((0, .0, -.51), (.36, .27, 1.02), hous, .045)
        for z in (.31, 0, -.31):
            c.torus((0, -.135, z), .125, .020, hous, axis=1); c.P(lambda x, y, Z, z=z: np.maximum(np.maximum(np.abs(np.hypot(x, Z - z) - .138) - .014, np.abs(y + .25 + .05 * (Z - z) / .14) - .13), -.05 - (Z - z)), hous, (-.17, .17, -.45, -.08, z - .08, z + .17), .004); c.box((0, -.136, z - .155), (.30, .012, .012), 0x233028, .004)
        c.ball((0, .02, .535), (.19, .15, .055), snowy, .03); [c.ball((0, -.24, z + .155), (.10, .10, .025), snowy, .015) for z in (.31, 0, -.31)]
    for k, q in (('Red', 0x5A1410), ('Amber', 0x5A3E10), ('Green', 0x123E22)): glows('Lens' + k, q, .02, 1, 60, *HEADS)(lambda c, z={'Red': .31, 'Amber': 0, 'Green': -.31}[k]: c.ball((0, -.135, z), (.112, .034, .112), 0))
    VIEWS = {'far': ((-1.5, -9, 3), (-1.4, 0, 2.8)), 'head': ((-1.7, -2.6, 3.8), (-2.2, 0, 4.4)), 'low': ((.9, -3, 2.2), (-.1, 0, 2.4))}

if KIND == 'forsale':
    @piece('sign', 2.4, 5600, O)
    def _(c):   # an agent's board hung from a post's arm: FOR SALE in red
        red = 0xB8322E; c.box((-.62, 0, -.1), (.12, .12, 1.94), cream, .025); c.box((-.62, 0, 1.83), (.17, .17, .05), cream, .02); c.ball((-.62, 0, 1.93), .062, cream); c.box((-.02, 0, 1.66), (1.32, .09, .09), cream, .025); c.line([(-.56, 0, 1.36), (-.50, 0, 1.52), (-.34, 0, 1.66)], .028, cream); c.ball((.66, 0, 1.705), .055, cream)
        for x in (-.38, .38): c.torus((x, 0, 1.625), .032, .010, IRON, axis=1); c.torus((x, 0, 1.575), .032, .010, IRON, axis=0)
        c.box((0, 0, .89), (1.10, .07, .67), red, .035); c.box((0, 0, .94), (1.00, .095, .57), wood(0xF4EFE4, 0xDCD2BC, 7, .4), .03)
        for s in (-1, 1):
            with c.at((0, s * .050, 0), az=0 if s < 0 else 180): c.text('FOR', (0, 0, 1.375), .20, red, .024); c.text('SALE', (0, 0, 1.165), .24, red, .024); c.box((0, 0, 1.005), (.62, .016, .035), 0x3E5A44, .008); c.ball((-.40, 0, 1.38), (.045, .014, .045), 0x3E5A44); c.ball((.40, 0, 1.38), (.045, .014, .045), 0x3E5A44)
        c.P(lambda x, y, z: smax(np.hypot(y, z - 1.765) - .055 - .012 * noise(x, y, z, 6), np.abs(x - .05) - .54, .03), snowy, (-.52, .62, -.08, .08, 1.70, 1.85), .02); c.ball((-.62, 0, 1.985), (.055, .055, .025), snowy, .01)
        stone(c, -.62, 0, -.1, .42, .42, .50); c.ball((-.62, 0, .41), (.20, .20, .05), snowy, .03); c.ball((-.62, 0, -.02), (.42, .36, .13), snowy, .04); c.ball((.30, -.15, .05), (.18, .14, .11), stony(STONES[2], STONES[0], 9, .6), .02); c.ball((.30, -.14, .145), (.12, .10, .03), snowy, .02)
    VIEWS = {'front': ((.3, -2.8, 1.4), (0, 0, 1.0)), 'back': ((1.6, 2.4, 1.8), (0, 0, 1.0))}

if KIND == 'welcome':
    BW, BH, BZ, PX, F = 4.6, 2.3, .8, 2.42, -.055; dark = grain(0x55402C, 0x36271A, 0, 30, .5); darkz = grain(0x6A4E38, 0x463322, 2, 26, .6); SIZE = 2048
    poly = lambda c, pts, col, y, th=.03, r=.006: c.slab([(x, BZ + z) for x, z in pts], th, col, (0, y, 0), r)
    @piece('board', 5.2, 11500, O, vox=.0019)
    def _(c):
        for k in range(7): w = BW / 7; c.box((-BW / 2 + w * (k + .5), 0, BZ + .006 * ((k * 37) % 5 - 2)), (w - .008, .09, BH), wood(0xB4C4D0, 0x9DB0BF, 5, .5), .014)
        for z in (BZ - .09, BZ + BH - .02): c.box((0, -.01, z), (BW + .20, .16, .11), dark, .03)
        for g in (-1, 1): c.box((g * (BW / 2 + .035), -.01, BZ - .06), (.11, .16, BH + .12), dark, .03)
        for z in (BZ + .37, BZ + BH - .53): c.box((0, .085, z), (BW + .42, .07, .17), dark, .02)
        L, R = -BW / 2 + .04, BW / 2 - .04; PKL, PKR, SAD = (-.95, 2.02), (.70, 2.14), (-.18, 1.52)
        rock, shade_, snow_ = wood(0x7E7B98, 0x67647F, 6, .5), 0x5B5875, wood(0xF1F3F6, 0xD8E0EA, 5, .4)   # the painting, in low relief
        poly(c, [(L, .9), (R, .9), (R, 1.3), (1.45, 1.62), PKR, SAD, PKL, (-1.75, 1.5), (L, 1.2)], rock, F, .05, .02)
        poly(c, [(-.95, 1.0), (-.75, 1.0), (-.53, 1.75), PKL], shade_, F - .010, .05, .012); poly(c, [(.75, 1.0), (R, 1.0), (R, 1.28), (1.45, 1.60), PKR], shade_, F - .010, .05, .012)
        for (px, pz), a, b in ((PKL, (-1.75, 1.5), SAD), (PKR, SAD, (1.45, 1.62))):
            l, r = [(px + (q[0] - px) * .47, pz + (q[1] - pz) * .47) for q in (a, b)]; hem = [(l[0] + (r[0] - l[0]) * t, l[1] + (r[1] - l[1]) * t + d) for t, d in ((.17, -.08), (.33, .05), (.5, -.11), (.67, .04), (.83, -.07))]; poly(c, [l, *hem, r, (px, pz + .02)], snow_, F - .020, .05, .014)
        c.ball((1.75, F + .0, BZ + 1.95), (.17, .03, .17), 0xF3E2B0)
        poly(c, [(L, .03), (R, .03), (R, 1.0), (L, 1.0)], wood(0x2A4234, 0x1E3227, 5, .5), F - .030, .05, .015); rng = np.random.default_rng(11); x = L + .16
        while x < R - .16:
            h = rng.uniform(.34, .60); w = h * .34
            for t in range(3): z = .95 + h * t * .26; q = w * (1 - t * .25); poly(c, [(x - q, z), (x + q, z), (x, z + h * .42)], (0x35543F, 0x2F4B39, 0x3D5E47)[t], F - .034 - t * .003, .04, .012)
            x += rng.uniform(.15, .27)
        CR = 0xF6EDDA; c.text('WELCOME TO', (0, F - .058, BZ + 1.05), .20, CR, .022, 'slab'); c.text('MAPLEWOOD FALLS', (0, F - .060, BZ + .66), .262, CR, .030, 'slab'); c.text('POPULATION 1,887', (0, F - .058, BZ + .26), .115, CR, .018, 'slab')
        for g in (-1, 1): leaf(c, g * .98, BZ + .26, .10, g * 15)
        c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - BW / 2 - .02, np.abs(y + .01) - .085), np.abs(z - BZ - BH - .135) - .055 - .035 * noise(x, y, z * 0, 2.6), .05), snowy, (-BW / 2 - .05, BW / 2 + .05, -.13, .12, BZ + BH + .04, BZ + BH + .28), .03)
    def leaf(c, x, z, R, turn):
        pts = [(90, 1.0), (62, .46), (35, .9), (8, .48), (-20, .7), (-55, .38), (-90, .25), (-125, .38), (-160, .7), (172, .48), (145, .9), (118, .46)]
        c.slab([(x + R * r * math.cos(math.radians(a + turn)), z + R * r * math.sin(math.radians(a + turn))) for a, r in pts], .03, 0xD0592E, (0, F - .058, 0), .005); c.rod((x, F - .06, z), (x + .2 * R * math.sin(math.radians(turn)), F - .06, z - R * 1.05), .007, 0xD0592E)
    @piece('post', 4, 2100, (-PX, 0, 0, 0), (PX, 0, 0, 0), vox=.0024)
    def _(c):
        c.box((0, 0, -.15), (.26, .26, BZ + BH + .45), darkz, .04); c.box((0, 0, BZ + BH + .28), (.36, .36, .09), dark, .03); c.P(lambda x, y, z: ell(x, y, z, (0, 0, BZ + BH + .39), (.19, .19, .10)) - .02 * noise(x, y, z, 7), snowy, (-.24, .24, -.24, .24, BZ + BH + .3, BZ + BH + .54), .02)
        for z in (BZ + .45, BZ + BH - .45): c.box((0, -.135, z - .04), (.10, .03, .09), IRON, .01); c.ball((0, -.155, z), .022, IRON)
        stone(c, 0, 0, -.12, .62, .62, .60)
        for a, y, r in ((.27, 0, .10), (-.27, .05, .11), (0, -.27, .10), (.05, .27, .10)): c.ball((a, y, .49), (.10 + .1 * (a == 0), .10 + .1 * (a != 0), .04), snowy, .02)
        c.ball((0, 0, -.02), (.62, .55, .16), snowy, .05)
    @piece('shrub', 2, 1700, (-PX - .65, 0, 0, 0), (PX + .65, .05, 0, 70))
    def _(c): boxbush(c)
    @piece('foot', 6, 1900, O)
    def _(c):
        c.ball((0, .1, 0), (1.9, .55, .13), snowy, .04)
        for x, y, r in ((-1.0, -.6, .19), (1.15, -.55, .16)): c.ball((x, y, r * .3), (r * 1.3, r, r * .8), stony(STONES[2], STONES[0], 9, .6), .02); c.ball((x, y + .01, r * .98), (r * .95, r * .75, r * .28), snowy, .02)
    UP = [(g * 1.2, -1.35, .24, 0) for g in (-1, 1)]
    @piece('uplight', 1, 700, *UP)
    def _(c):
        c.rod((0, 0, -.34), (0, 0, -.06), .026, IRON)
        with c.at((0, 0, 0), ax=-35): c.lathe([(0, -.12), (.055, -.11), (.085, -.02), (.090, .11), (.074, .11), (.066, .07), (0, .07)], IRON, r=.008)
    @glows('UplightGlow', 0xFFE2B0, 3.0, 1, 60, *UP)
    def _(c):
        with c.at((0, 0, 0), ax=-35): c.ball((0, 0, .075), (.070, .070, .020), 0)
    VIEWS = {'front': ((0, -5.4, 1.7), (0, 0, 1.75)), 'side': ((-4.6, -3.2, 2.0), (-1.2, 0, 1.4)), 'back': ((3, 5, 2.4), (0, 0, 1.6))}
if __name__ == '__main__': SHOP.build('clay_' + KIND, views=VIEWS, size=SIZE)
