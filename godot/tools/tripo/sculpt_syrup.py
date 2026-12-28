# The old man who plays guitar in the square's bandstand (town_busker.gd) and the two who run the syrup mill (syrup_mill.gd),
# one function each like sculpt_guests.py, whose pieces they are made from:
#   bash conv.sh syrup_amos --sculpt '{"neck": 0.075, "face": 3000, "h": 1.0}'
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt_guests import *
from sculpt_guests import _hands, hands   # _hands: bare; hands: with a wrist

def syrup_amos():   # a soft felt hat with a blue jay's feather, white hair to his collar, a big moustache, a patched rust corduroy jacket, a mustard scarf
    H, G = who(0xE3B28E, 0xE2DED6, seed=51, brow=0xC9C4BA, nose=(.0205, .0240, .0165), bw=.0098, brows=((.0170, .8740), (.0365, .8800), (.0590, .8710)))
    combed(H, G, thick=.0110)
    for s in (1, -1):   # to the collar, under the hat
        for a_, zb, w in ((72, .768, .0170), (96, .752, .0230), (122, .744, .0260), (150, .740, .0270), (176, .738, .0270)):
            q = H.on(s * a_, -14, .008); G.lock([H.on(s * a_, 24, .000), H.on(s * a_, 4, .006), q, (q[0] * 1.03, q[1] * 1.03 + .004, zb)], [w * .8, w, w, w * .5], .42, groove=.16, n=4)
    tache(G, 1.30, 1.30)
    fedora(cl(0x6E6A4C, .4, 45), cl(0x3E3A2C), .1680, .1560, .1080)
    p = np.array([.1150, -.0140, .9200]); strip([p, p + (.012, .012, .040), p + (.010, .034, .078)], [.0060, .0130, .0030], .26, lambda x, y, z: mix(paint(len(x), 0x4E7FB4), WHITE, 1.0 * ((z / .0120) % 1 < .28)), lambda q: (1, -.3, 0), k=.001)
    lift(0, .95)
    B = body(1.02, .330, 1.03); RUST, DARK = 0x9C5432, 0x5E3020
    cord = lambda x, y, z: mix(cl(RUST, .35, 42)(x, y, z), DARK, .30 * (np.abs((np.where(np.abs(x) > .135, ang(y, z) * .054, np.arctan2(x, -y) * .125) / .0085) % 1 - .5) < .17))
    shirt(lambda x, y, z: mix(paint(len(x), 0xE9DEC4), 0x7C94A6, .8 * (np.abs((x / .0160) % 1 - .5) < .10)), 1.02)
    C = open_coat(B, cord, [(.28, .0560), (.42, .0440), (.56, .0400), (.66, .0480), (.74, .0560)], hem=.3450, rs=(.0660, .0620, .0590, .0580, .0610, .0590))
    lapels(C, cl(0x7A4028, .4, 45), z0=.6150, w=.0235, x0=.045); cuffs(0x7A4028, .3400, .0540, .0150)
    vest = [(z, a - .004, b - .003, c) for z, a, b, c in B]
    P(lambda x, y, z: smax(smax(loft(x, y, z, vest), np.where(y < 0, z - .655 + 1.1 * np.maximum(.0420 - np.abs(x), 0), z - .60), .004), np.maximum(.395 - z, np.where(y < 0, -.05, .05)), .006), cl(0x4C5A48, .4, 45), (-.17, .17, -.16, .02, .38, .67), .002)
    buttons(lambda x, y, z: loft(x, y, z, vest), (.5850, .5350, .4850, .4350), 0xC29A54, r=.0068)
    for u, zc in ((.2350, .0),):   # elbow patches
        P(lambda x, y, z: smax(np.hypot((np.abs(x) - u) / .0290, ang(y, z) / .62 - .2) * .03 - .03, np.abs(np.hypot(y - .002, z - AZ) - .0600) - .0050, .003), cl(0x6B4A34, .4, 60), (-.28, .28, -.01, .09, .59, .74), .001)
    for s in (1, -1): pouch(C, s * .0960, .4250, .0270, .0270, cord)
    MU = cl(0xD29A34, .36, 60); scarf(MU, fold=.0205)
    skin = 0xE3B28E; hands(lambda x, y, z: mix(cl(0x4A5560, .38, 60)(x, y, z), skin, 1.0 * ss(np.abs(x), .4060, .4090)), bumps=lambda u, y, z: .4 * knit(z + .3 * y, u, .0130, .0105, .0022) * (u < .4060)); ring(.3700, .0390, .0085, cl(0x4A5560), long=1.3, rib=13)
    ring(.4080, .0425, .0042, cl(0x3A434C), long=1.0, rib=0, amp=0)   # fingerless, or he could not play
    trousers(cl(0x4E5566, .42, 42), nap=lambda x, y, z: 0); shoes(0x6E4A30, lace=0xC9A45E); build(room=True)

def syrup_odile():   # the sugar maker: a red checked shirt with the sleeves shoved up, a leather apron with a maple leaf, silver plait under a green headscarf, round cheeks
    H, G = who(0xE8B492, 0x8E8A88, her=1, seed=52, brow=0x6E6A68, jaw=(.1000, .0900, .0780), mouth=(.7780, .0260, 14)); combed(H, G, thick=.0120); fringe(H, G, 2)
    plait(G, [(-.0700, .0720, .7700), (-.0980, .0250, .7360), (-.0960, -.0600, .6980), (-.0860, -.1080, .6450), (-.0800, -.1240, .5850)], 0xB4332C)
    GR = cl(0x3E6B4A, .4, 60); spot = lambda x, y, z: mix(GR(x, y, z), CREAM, 1.0 * (np.hypot((np.arctan2(x, -y + .01) * .11 / .0230 + .5 * (np.floor(z / .0200) % 2)) % 1 - .5, (z / .0200) % 1 - .5) < .17))
    P(lambda x, y, z: smax(ell(x, y, z, (0, .010, .890), (.1160, .1140, .0900)), np.interp(y, [-.11, -.05, .0, .06, .12], [.905, .900, .880, .835, .800]) - z, .008), spot, (-.14, .14, -.13, .15, .78, 1.0), .002)
    k0 = np.array([0, .1190, .8150])
    for s in (1, -1): strip([k0, k0 + (s * .022, .012, -.028), k0 + (s * .030, .010, -.060)], [.0090, .0170, .0050], .4, spot, lambda p: (0, 1, .1), k=.002)
    blob(k0, (.0130, .0110, .0120), GR, .002)
    lift(0, .95); B = body(1.10, .400, 1.0)[1:]; B = [(z, a, b, c) for z, a, b, c in B if z >= .33]
    chk = on_cloth(plaid(0xB03A34, 0x6A1E20, 0xE6C9A0, .038)); C = coat(B, chk, hem=.385, rs=(.0680, .0640, .0610, .0620, .0660, .0640), end=.3000); lapels(C, cl(0xA03430), z0=.6550, w=.0200)
    skin = cl(0xE8B492, .0); rod((.29, .002, AZ), (.392, .002, AZ), .0385, skin, .0340); rod((-.29, .002, AZ), (-.392, .002, AZ), .0385, skin, .0340); ring(.3020, .0480, .0150, chk, long=1.5, rib=0, amp=0)
    LEAF = ('.....#.....', '....###....', '.#..###..#.', '.##.###.##.', '###########', '.#########.', '..#######..', '.#########.', '...#####...', '.....#.....', '.....#.....')
    hide = cl(0x8A5A34, .42, 40); A = apron(B, lambda x, y, z: mix(hide(x, y, z), 0xE8D3A4, 1.0 * bitmap(LEAF, x, z, 0, .5650, .0062)), cl(0x5E3A20, .35, 50), hem=.2450, half=.1160, bib=.0700, top=.6300)
    pouch(A, .0, .4050, .0640, .0330, hide)
    _hands(lambda x, y, z: mix(paint(len(x), 0xE8B492), 0xD9705C, .22 * ss(np.abs(x), .435, .48)))
    trousers(cl(0x4C5B74, .42, 42), w=1.08, rs=(.0600, .0590, .0570, .0590, .0610), bottom=.215); tall(0x57613E, .225, .0550, .0580, sole=0x2E2A22); build(room=True)

def syrup_percy():   # behind the counter: a lanky young person, a maple-red bobble hat over ginger curls, round spectacles, a cream jumper with a band of leaves, an amber apron
    H, G = who(0xF1C6A4, 0xC8642C, seed=53, brow=0xA04E22, mouth=(.7775, .0250, 15), tint=lambda c, x, y, z: freckle(c, x, y, z)); combed(H, G, thick=.0110)
    for a_, b_, z_ in ((-52, 20, .017), (-30, 25, .018), (-8, 27, .018), (14, 26, .018), (36, 23, .017), (56, 17, .016)): q = H.on(a_, b_, .006); blob(q, (z_, .0135, z_ * .9), cl(0xC8642C, .4, 80), .005)
    for s in (1, -1):
        for az, el in ((76, 14), (80, -2), (100, -14), (124, -20), (150, -22), (174, -22)): blob(H.on(s * az, el, .008), (.0210, .0200, .0190), cl(0xC8642C, .4, 80), .006)
    beanie(cl(0xA62E28, .36, 60), cl(0xA62E28, .55, 60), top=.1000, h=.0240); pompom((0, .010, 1.0050), .0300, cl(CREAM, .3, 120)); glasses(H, 0x4A3226)
    lift(0, .95)
    B = torso(.93); knit_ = cl(0xEADFC6, .3, 60); C = jumper(B, fairisle(knit_, 0, .640, ((0, 0xA62E28, 'line'), (.0160, 0xD07A2C, 'diamond'), (.0330, 0xA62E28, 'line'))), knit_, rs=(.0610, .0575, .0545, .0525, .0555, .0540))
    am = cl(0xC47A2A, .36, 45); A = apron(B, am, cl(0x7A4418, .35, 50), hem=.2600, half=.1060, bib=.0600, top=.5850)
    pouch(A, .0, .4150, .0560, .0300, am); yb = front(A, .03, .45) - .010; rod((.0280, yb, .4300), (.0330, yb - .002, .4820), .0048, 0x3E6B4A, .0044, k=.001)   # a pencil
    _hands(lambda x, y, z: mix(paint(len(x), 0xF1C6A4), 0xDE6C58, .22 * ss(np.abs(x), .435, .48)))
    trousers(cl(0x5A4636, .42, 42), w=.92, rs=(.0520, .0515, .0505, .0530, .0560)); shoes(0x3E5A4C, lace=CREAM); build(room=True)

def freckle(c, x, y, z):
    for fx, fz in ((.050, .822), (.061, .818), (.070, .824), (.057, .810), (.040, .812)): c = mix(c, 0xB4643C, .5 * (1 - ss(np.hypot(np.abs(x) - fx, z - fz), .0012, .0025)) * (y < 0))
    return c

if __name__ == '__main__': globals()[os.path.splitext(os.path.basename(OUT))[0]]()
