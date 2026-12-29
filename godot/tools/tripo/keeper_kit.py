# What the keeper's grandson and granddaughter share (sculpt_grandson.py, sculpt_granddaughter.py): the jeans and wheat work
# boots they have always worn, and a hip-length coat. Looking down in first person you see only the legs (KeeperBody), cut
# from the model at the coat's hem, so nothing of theirs may hang below HEM.
import os
from clay import *
HAT = os.environ.get("HAT", "own")   # the wardrobe's other hats: conv.sh grandson_muffs --sculpt; 'bare': her hair off her shoulders, the coat whole under it, for your own eyes on skis (ski_run.gd)
HEM = .3920
CREAM, SHADE, BRASS = 0xF3E8D0, 0xD2C09C, 0xD6A548
JEAN, JDARK, JLIGHT, THREAD = 0x4F6480, 0x33445C, 0x7E92AC, 0xD9A24C

def denim(x, y, z):   # worn pale down the front of the thighs and at the knees, darker behind
    u = np.abs(x) - LX; f = ss(-y, -.02, .05)
    c = mix(paint(len(x), JEAN), JDARK, .45 * ss(noise(x, y, z, 42), -.1, 1) + .25 * (1 - f))
    c = mix(c, JLIGHT, f * np.exp(-(u / .034) ** 2) * (.34 * bump(z, .335, .060) + .42 * bump(z, .238, .030)))
    side = (u > 0) & (z > .172); c = mix(c, JDARK, .55 * side * bump(y, .0120, .0022))
    return mix(c, THREAD, .85 * side * (np.abs(y - .0165) < .0012) * (np.sin(z * 620) > -.2))   # the outseam, stitched in gold
def jeans(w=.90):
    d = trousers(denim, rs=(.0555, .0545, .0530, .0555, .0580), w=w)
    turn = lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX, (y - .010) / 1.17) - .0560, (z - .1560) / 2.0) - .0088 - .0010 * np.sin(leg_a(x, y) * 3 + 1)
    P(turn, lambda x, y, z: mix(lumpy(JLIGHT, 0x5E7490, .4, 60)(x, y, z), THREAD, .9 * (np.abs(z - .1660) < .0016) * (np.sin(leg_a(x, y) * 46) > -.3)), (-.16, .16, -.10, .11, .12, .20), .002)   # turned up once, stitched in gold
    return d
def workboots(lace):   # wheat nubuck on a gum sole
    boots(lumpy(0xBE8A4E, 0x8F6232, .42, 40), lumpy(0xE6D3AC, 0xBFA678, .4, 60), 0x6E4722, lace=lace, eye=BRASS)
def pine_pin(d0, x, z):   # the inn's own brass pine, pinned on
    y = front(d0, x, z) - .0030
    for i, (w, dz) in enumerate(((.0150, 0), (.0118, .0095), (.0080, .0185))):
        P(lambda X, Y, Z, w=w, dz=dz: smax(smax(np.abs(X - x) - w * np.clip(1 - (Z - z - dz) / .0140, 0, 1), z + dz - Z, .001), np.abs(Y - y + .0004 * dz / .01) - .0028, .0015), 0x4E8A5C, (x - .02, x + .02, y - .02, y + .02, z - .01, z + .04), .0006)
    rod((x, y, z - .0050), (x, y, z + .001), .0024, BRASS, k=.0005); blob((x, y - .0002, z + .0335), (.0030, .0030, .0030), BRASS, .0005)
INK, INKD, LEATHER = 0x4B4A4C, 0x2E2D30, 0x7A4A2A
def trapper():   # charcoal wool, a fleece brim turned up, its flaps down over the ears
    wool = lambda x, y, z: .0030 * noise(x, y, z, 190) + .0016 * noise(x, y, z, 330)
    fleece, felt = lumpy(0xEBDDC2, 0xC2AC86, .50, 170), lumpy(INK, INKD, .45, 55)
    P(lambda x, y, z: smax(ell(x, y, z, (0, .008, .893), (.1130, .1110, .1010)), .890 - z, .006) + .0028 * bump(np.abs(x), .052, .0024) - .0006 * noise(x, y, z, 260), felt, (-.14, .14, -.13, .15, .87, 1.01), .002)
    def turnup(x, y, z):
        t = np.arctan2(np.abs(x), -y); hi = np.interp(t, [0, .75, 1.15, pi], [.9620, .9560, .9140, .9080]); lo = np.interp(t, [0, 1.1, pi], [.9010, .8820, .8540])
        return smax(np.abs((np.hypot(x / .1170, (y - .006) / .1140) - 1) * .115) - .0110 - .0120 * bump(t, 1.62, .40), np.maximum(z - hi, lo - z), .012) - wool(x, y, z)
    P(turnup, fleece, (-.15, .15, -.15, .15, .84, .98), .002)
    def flap(x, y, z):
        u = np.abs(x); q = np.hypot((y - .004) / np.interp(z, [.76, .82, .89], [.030, .043, .052]), np.maximum(.822 - z, 0) / .050)
        return smax(smax(np.abs(u - .1290 - .10 * (z - .84)) - .0160, (q - 1) * .040, .014), z - .892, .016), q
    P(lambda x, y, z: flap(x, y, z)[0] - np.where(flap(x, y, z)[1] > .78, wool(x, y, z), 0), lambda x, y, z: np.where(((flap(x, y, z)[1] > .80) | (np.abs(x) < .134))[:, None], fleece(x, y, z), felt(x, y, z)), (-.17, .17, -.07, .08, .75, .91), .003)
    bx = np.array([0, -.1270, .9330]); box(bx, (.0135, .0030, .0100), 0, LEATHER, r=.0025)   # a leather tab stitched on the brim
    for i in range(-1, 2): rod(bx + (i * .0075, -.0034, -.0060), bx + (i * .0075, -.0034, .0060), .0009, BRASS, k=.0004)
DYE, DYED = 0x3A5276, 0x22334E   # the wardrobe's own wool: a blue nothing near a head has, so tools/tripo/dye_masks.py finds it
def bobble():
    c = lumpy(CREAM, SHADE, .50, 170); beanie(lumpy(DYE, DYED, .38, 60), lumpy(CREAM, SHADE, .40, 60), top=.0960, h=.0245); pompom((0, .0100, 1.0050), .0320, c)
def ski():   # a plain knitted hat, ski goggles pushed up on its cuff: won on the ski hill (ski_run.gd), never sold
    beanie(lumpy(DYE, DYED, .38, 60), lumpy(CREAM, SHADE, .40, 60), top=.0930, h=.0250)
    zc = lambda y: .8955 - .13 * y; out = lambda x, y: (np.hypot(x / .1125, (y - .004) / .1085) - 1) * .111; box_ = (-.15, .15, -.15, .15, .86, .96)
    P(lambda x, y, z: smax(np.abs(out(x, y) - .0135) - .0032, np.abs(z - zc(y)) - .0100, .003), lambda x, y, z: mix(paint(len(x), INKD), 0xE2A63A, 1.0 * (np.abs(np.abs(z - zc(y)) - .0052) < .0013)), box_, .001)   # the strap, two gold lines round it
    def pane(x, y, z, w, h):   # a rounded pane bent round the brow, notched over the nose
        u, v = np.arctan2(x, -y) * .118, z - zc(y) - .0010; q = np.hypot(np.maximum(np.abs(u) - w + .016, 0), np.maximum(np.abs(v) - h + .016, 0)) - .016
        return smax(np.where(y < .02, q, .1), .0110 - np.hypot(u, (v + h + .0040) * 1.0), .006)
    P(lambda x, y, z: smax(np.abs(out(x, y) - .0170) - .0085, pane(x, y, z, .0720, .0265), .005), lumpy(CREAM, SHADE, .15, 60), box_, .001)
    def lens(x, y, z):   # amber, lighter to the top, with a pale glint across
        v = z - zc(y); u = np.arctan2(x, -y) * .118; c = mix(paint(len(x), 0xB9482A), 0xF0B040, ss(v, -.022, .020)); return mix(c, 0xFFF1C8, .85 * ((np.abs(u - v * .7 + .034) < .0050) | (np.abs(u - v * .7 + .022) < .0018)))
    P(lambda x, y, z: smax(np.abs(out(x, y) - .0215) - .0070, pane(x, y, z, .0640, .0190), .004), lens, box_, .0006)
def hat(H, out=0): {'trapper': trapper, 'bobble': bobble, 'ski': ski, 'muffs': lambda: muffs(H, lumpy(DYE, DYED, .50, 170), CREAM, out)}[HAT]()
