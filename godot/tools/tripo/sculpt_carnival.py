# The people of the carnival and the balloon field (scripts/fair_people.gd), one function each: conv.sh carnival_<name> --sculpt.
# Made with sculpt_guests.py's heads, hats and clothes, so they belong with everyone else in town.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt_guests import *

def bands(a, b, w=.030, up=0):   # striped cloth: upright round the body and along the sleeves, or level
    def c(x, y, z):
        sl = np.abs(x) > .135; u = np.where(sl, np.abs(x) if up else ang(y, z) * .054, z if up else np.arctan2(x, -y) * .125); return mix(paint(len(x), a), b, 1.0 * (np.abs((u / w) % 1 - .5) < .25))
    return c
def bowtie(C, col, z=.6780, w=.0300):
    y = front(C, 0, z) - .010; blob((0, y - .003, z), (.0095, .0090, .0100), col, .001)
    for s in (1, -1): strip([(s * .004, y, z), (s * w * .7, y - .002, z), (s * w, y + .002, z)], [.0060, .0150, .0165], .42, col, fwd, k=.001)
def star(C, x, z, r, col):
    y = front(C, x, z) - .002; a = lambda u, v: np.abs((np.arctan2(u, v) + pi / 5) % (2 * pi / 5) - pi / 5)
    P(lambda X, Y, Z: smax(np.hypot(X - x, Z - z) * (np.cos(a(X - x, Z - z)) + .9 * np.sin(a(X - x, Z - z))) - r * .8, np.abs(Y - y) - .0050, .002), col, bx((x, y, z), r + .01), .001)
def newsboy(col, z0=.900, button=None):   # a soft cap, full over a short peak
    c = cl(col, .42, 45); P(lambda x, y, z: smax(ell(x, y - .002, z, (0, .004, z0 + .020), (.1310, .1290, .0560)) - .0022 * np.abs(np.sin(np.arctan2(x, y) * 4)), z0 - .012 - z, .008), c, (-.15, .15, -.15, .16, z0 - .03, z0 + .09), .004)
    P(lambda x, y, z: smax(cyl(x, y + .058, .0820, .0900), np.maximum(np.abs(z - z0 + .002 - .20 * (y + .10)) - .0060, y + .050), .005), c, (-.10, .10, -.17, -.03, z0 - .04, z0 + .04), .004); blob((0, .004, z0 + .078), (.0120, .0120, .0070), button or c, .002)
def waistcoat(prof, col, z0=.405, neck=.600):
    f = lambda x, y, z: smax(smax(loft(x, y, z, prof) - .0100, np.maximum(z0 - z, z - .700), .006), np.maximum(np.abs(x) - .1130, .62 * (z - neck) - np.abs(x) - .4 * (y > -.02)), .006); P(f, col, (-.17, .17, -.15, .15, z0 - .01, .71), .002); return f
def goggles(y=None, z=.912, col=0x8A5A38, lens=0x8FC4D4):   # pushed up on the brow
    rx, ry = fit(z); band(cl(col), z, rx, h=.0100, ry=ry, out=.0050)
    for s in (1, -1): c = (s * .0330, -ry - .004, z + .004); round_(c, (s * .25, -1, .22), .0265, .0100, cl(col, .3)); n = len(PARTS); hoop((c[0] + s * .002, c[1] - .010, c[2] + .002), (s * .25, -1, .22), .0225, .0042, GOLD); metal(n, .35); round_((c[0] + s * .002, c[1] - .009, c[2] + .002), (s * .25, -1, .22), .0205, .0028, lens)

def clementine():   # the wheel: teal newsboy cap, a copper plait, a red coat with brass buttons
    H, G = who(0xF0BE98, 0xB4562A, her=1, seed=21, brow=0x8A3E1C); combed(H, G, thick=.0125); fringe(H, G); burns(H, G, -12); newsboy(0x2F6F76, button=GOLD); lift(0, .96)
    plait(G, [(-.0900, .0200, .7650), (-.1050, -.0400, .7150), (-.0860, -.1080, .6500), (-.0780, -.1220, .5650)], 0x2F6F76, .0190)
    B = body(1.0, .340, 1.08); c = cl(0xB23028, .38, 45); C = coat(B, c, hem=.355, flap=.0240); lapels(C, cl(0x2F6F76), z0=.6200, w=.0240); [buttons(C, (.5700, .5100, .4500), GOLD, x=s * .0290, r=.0085) for s in (1, -1)]; ring(.3420, .0505, .0125, cl(0x2F6F76), long=1.6, rib=0)
    mitts(0xE8D9B8, 1); trousers(cl(0x34384A, .42, 42), bottom=.24); tall(0x6E4028, .260, .0560, .0620); build(room=True)
def percival():   # the carousel: a straw boater, a curled white moustache, a striped waistcoat
    H, G = who(0xEDB592, 0xD8D2C8, seed=22, brow=0xB0A89C); short(H, G, thick=.0105, hat=1); tache(G, 1.15, 1.05, curl=1)
    straw = lumpy(0xE6CC8C, 0xC2A05A, .5, 120); crown(straw, .902, ((0, .1130, .1100), (.062, .1120, .1090)), top_r=.008); brim(straw, .904, .1720, .1660, thick=.0062); band(0xB23028, .926, .1145, ry=.1115, h=.0150); lift(0, .95)
    white = cl(0xF2EEE4, .2, 40); B = torso(1.05); C = jumper(B, white, white, rs=(.0640, .0600, .0575, .0560, .0590, .0575), amp=.0004); waistcoat(B, bands(0xB23028, 0xF2E6CC, .0260)); buttons(lambda x, y, z: loft(x, y, z, B) - .010, (.5650, .5150, .4650), GOLD, r=.0075); bowtie(C, cl(0x2F6F76), z=.6900)
    for s in (1, -1): P(lambda x, y, z, s=s: np.hypot(np.hypot(y - .002, z - AZ) - .0575, s * x - .2150) - .0085, cl(0x2F6F76), (min(s * .19, s * .24), max(s * .19, s * .24), -.08, .08, .58, .75), .001)
    mitts(0xF2EEE4); trousers(cl(0x3C3A44, .4, 42)); shoes(0x2A2424, sole=0x4A3A30); build(room=True)
def zeke():   # the chair swing: short curls, a navy varsity jacket with a gold star
    H, G = who(0x8A5A3C, 0x241A18, seed=23, brow=0x1A1210); rng = np.random.default_rng(5); pts = [np.array(H.on(a, e, .010)) for a in range(-180, 180, 24) for e in (34, 52, 72)] + [np.array(H.on(a, 12, .008)) for a in list(range(84, 180, 22)) + list(range(-180, -83, 22))]
    combed(H, G, thick=.0100); curls(pts, .0230, lumpy(0x2C201C, 0x140E0C, .5, 70), (-.15, .15, -.14, .15, .80, 1.0)); burns(H, G)
    B = torso(1.03); nv = cl(0x2C4468, .38, 45); cr = cl(0xEADFC6, .3, 50); col = lambda x, y, z: np.where((np.abs(x) > .138)[:, None], cr(x, y, z), nv(x, y, z)); C = jumper(B, col, cl(0xB23028), rs=(.0660, .0630, .0610, .0600, .0620, .0590), amp=.0003, roll=.0170); zs = np.linspace(.415, .660, 7); strip([(0, front(C, 0, z) - .0012, z) for z in zs], [.0055] * 7, .5, 0xE8D9B8, fwd, rib=.0050, k=.001); star(C, .0600, .5950, .0260, GOLD)
    scarf(cl(0xB23028, .36, 60), tail=False, fold=.0200); mitts(0x3A3230, 1); trousers(cl(0x4C5870, .45, 42)); shoes(0xC9A05A, lace=CREAM); build(room=True)
def bertie():   # the food stand: broad, a ginger beard, a paper cap, a striped apron
    H, G = who(0xEEB48E, 0xC26A2E, seed=24, brow=0x9A4E1E); short(H, G, thick=.0100, hat=1); burns(H, G, -16); beard(H, G, mz=.7780, chin=(.0660, .0480, .0450), cz=.7420, full=.0040, tache=1.25, n=14, gap=1.16)
    pc = cl(0xF4EEDF, .18, 40); P(lambda x, y, z: smax(cyl(x, y - .004, .1080 - .30 * np.maximum(z - .90, 0), .1130), np.maximum(.888 - .10 * y - z, z - .965 - .012 * np.cos(y * 20)), .010), pc, (-.13, .13, -.13, .13, .86, .99), .003); P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .1100, .1150)) - .0050, np.maximum(.884 - .10 * y - z, z - .922 + .10 * y), .004), lambda x, y, z: mix(paint(len(x), 0xF4EEDF), 0xB23028, 1.0 * (np.abs(z - .908 + .10 * y) < .0050)), (-.14, .14, -.14, .14, .86, .95), .001); lift(0, .95)
    B = torso(1.13); C = jumper(B, cl(0x3E7A72, .4, 50), cl(0x2A5650), rs=(.0690, .0660, .0630, .0600, .0590, .0560)); AP = drape(B); apron(AP, bands(0xF2E6CC, 0xB23028, .0300), cl(0xB23028)); bowtie(C, cl(0xB23028), z=.6930)
    mitts(0xE8D9B8); trousers(cl(0x4A3C34, .42, 42)); shoes(0x5A3626); build(room=True)
def milo():   # the popcorn cart: glasses, a red pillbox cap, a red and cream striped jacket
    H, G = who(0xC98A62, 0x3A241A, seed=25, brow=0x2A1A14); short(H, G, thick=.0115, hat=1); fringe(H, G, 2, -1); glasses(H, 0x2C2624, r=.0350)
    r_ = cl(0xB23028, .3, 45); crown(r_, .912, ((0, .1060, .1030), (.052, .1050, .1020)), top_r=.010); band(GOLD, .924, .1070, ry=.1040, h=.0090); blob((0, .004, .968), (.0110, .0110, .0080), GOLD, .001); lift(0, .97)
    B = torso(1.0); C = coat(B, bands(0xF2E6CC, 0xB23028, .0280), hem=.398, flap=.0120); lapels(C, r_, z0=.600, w=.0200); buttons(C, (.5450, .4850, .4300), GOLD, r=.0080); bowtie(C, cl(0x2C2A34), z=.6860); cuffs(0xB23028); mitts(0xF2EEE4); trousers(cl(0x2C2A34, .4, 42)); shoes(0x2A2424, sole=0x4A3A30); build(room=True)
def delphine():   # the water game: a yellow slicker and sou'wester, two dark plaits
    H, G = who(0xA8704C, 0x2A1C1A, her=1, seed=26, brow=0x1E1412); combed(H, G, thick=.0120); fringe(H, G, 2)
    yl = 0xE8B02E; y_ = cl(yl, .30, 40); dome(y_, .900, .1150, .088); brim(y_, .900, .1580, .1780, lambda u, v: -.020 * u * u - .030 * np.maximum(v, 0) ** 2 + .012 * np.maximum(-v, 0) ** 2, thick=.0060); band(cl(0xC48A1C), .908, .1165, ry=.1140, h=.0070); lift(0, .96)
    for s in (1, -1): plait(G, [(s * .0960, .0060, .7600), (s * .1040, -.0460, .7080), (s * .0880, -.1020, .6500), (s * .0820, -.1160, .5900)], 0x3F86AC, .0175)
    B = body(1.0, .270, 1.14); C = coat(B, y_, hem=.285, flap=.0200, folds=.0030); P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .003) - .0620, (z - .7180 + .18 * (y + .03)) / 1.5) - .0130, y_, (-.11, .11, -.11, .10, .66, .78), .002); toggles(C, (.6100, .5450, .4800, .4150), 0x5A3A28); [pouch(C, s * .0840, .4100, .0310, .0290, y_) for s in (1, -1)]; cuffs(0xC48A1C)
    mitts(0x3F86AC, 1); trousers(cl(0x34506A, .42, 42), bottom=.24); tall(0x3F86AC, .270, .0580, .0640, sole=0xE8DCC0, roll=0xE8DCC0); build(room=True)
def amelie():   # the balloons' captain: leather helmet, goggles, a cream scarf, a flying jacket
    H, G = who(0xEDB692, 0x4A2C20, her=1, seed=27, brow=0x3A2018); combed(H, G, thick=.0110); fringe(H, G, 4)
    lt_ = cl(0x7A4A2C, .45, 45); P(lambda x, y, z: smax(smax(ell(x, y, z, (0, .010, .850), (.1210, .1200, .1160)), .050 * (z < .84) + (.895 - z) * .8 - .9 * (y + .062), .010), .775 - z, .008), lt_, (-.14, .14, -.13, .15, .76, .98), .004)
    for s in (1, -1): strip([(s * .1160, -.0040, .8400), (s * .1120, -.0160, .7950), (s * .1020, -.0220, .7550)], [.0230, .0220, .0120], .45, lt_, lambda p: (p[0], p[1], 0), k=.003); blob((s * .1250, .0060, .8380), (.0100, .0240, .0240), cl(0x5E3820), .002)
    goggles(z=.914); lift(0, .97)
    B = torso(1.03); C = coat(B, lt_, hem=.398, flap=.0180, rs=(.0660, .0630, .0600, .0580, .0600, .0580)); fr = lumpy(0xEADBB4, 0xC2A878, .55, 170); furcollar(fr, r=.0670, w=.0260, z0=.7180); zs = np.linspace(.415, .640, 7); strip([(0, front(C, 0, z) - .0012, z) for z in zs], [.0055] * 7, .5, GOLD, fwd, rib=.0050, k=.001)
    ring(.3420, .0530, .0140, fr, long=1.5, rib=0); belt(B, .4060, cl(0x4E2E1C), GOLD, .0130, .0130, .0200); star(C, .0640, .5950, .0200, GOLD); cs = cl(0xF0E6D0, .3, 60); scarf_tail(C, -.0360, cs, z1=.4900, w=.0260, sway=-.010); blob((-.030, front(C, -.03, .665) - .014, .672), (.0230, .0160, .0190), cs, .003)
    mitts(0x5E3820); trousers(cl(0xB89A68, .42, 42), bottom=.25); tall(0x5E3820, .290, .0570, .0665); build(room=True)
def rufus():   # a pilot: a great auburn beard, a green beanie, a sheepskin coat
    H, G = who(0xEBAE88, 0x9A4A26, seed=28, brow=0x6E3018); short(H, G, thick=.0100, hat=1); burns(H, G, -18); beard(H, G, mz=.7780, chin=(.0680, .0500, .0480), cz=.7390, full=.0050, tache=1.35, n=14, gap=1.18); g_ = cl(0x4A7A50, .4, 60); beanie(g_, cl(0x35593A, .4, 60), top=.0930, h=.0240)
    B = body(1.10, .330, 1.04); tn = cl(0xA8713E, .42, 42); fr = lumpy(0xEFE2C0, 0xC8B080, .55, 170); C = coat(B, tn, hem=.345, flap=.0220, rs=(.0690, .0660, .0640, .0620, .0640, .0610)); furcollar(fr, r=.0680, w=.0270, z0=.7120); ring(.3420, .0560, .0150, fr, long=1.5, rib=0)
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0090 - fuzz(x, y, z, .0035), np.abs(z - .3500) - .0140, .010), fr, (-.21, .21, -.18, .18, .32, .39), .002); strip([(.004, front(C, 0, z) - .003, z) for z in np.linspace(.36, .655, 7)], [.0120] * 7, .6, fr, fwd, k=.002); toggles(C, (.6000, .5300, .4600), 0x5A3A28)
    mitts(0x4A7A50, 1); trousers(cl(0x4A4438, .42, 42)); boots(cl(0x5A3A28, .45, 40), cl(0xDCCBA6, .3, 60), 0x2E1C14, lace=0xC24A3A); build(room=True)
def tamsin():   # a pilot: a straw-fair bob, a teal and gold quilted jacket, cream earmuffs
    H, G = who(0xF2C6A4, 0xE0B862, her=1, seed=29, brow=0xB08A3E); combed(H, G, thick=.0140); parted(H, G); [G.lock([H.on(s * 70, 26, .003), H.on(s * 78, 6, .010), H.on(s * 82, -12, .013), H.on(s * 74, -28, .008)], [.0140, .0210, .0220, .0090], .6, groove=.14, n=3) for s in (1, -1)]; muffs(H, lumpy(0xF2E6CC, 0xCDB98C, .55, 170), 0xB23028, .012)
    B = torso(1.03); q_ = lambda x, y, z: np.where(((np.abs(x) < .135) & (z > .590) | (np.abs(x) > .235))[:, None], rgb(0xE2A63A), cl(0x2F6F76, .38, 45)(x, y, z)); C0 = coat(B, q_, hem=.385); PARTS.pop()
    def C(x, y, z): u = np.abs(x); q = ss(u, .115, .145); return C0(x, y, z) - .0105 * (np.sqrt(np.abs(np.sin((z - .385) / .0520 * pi))) * (1 - q) + np.sqrt(np.abs(np.sin((u - .1300) / .0440 * pi))) * q) * ss(.735 - z, 0, .03) + .0060
    P(C, q_, (-.36, .36, -.20, .20, .355, .77), .002); P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .003) - .0620, (z - .7180 + .18 * (y + .03)) / 1.75) - .0165, q_, (-.11, .11, -.11, .10, .66, .78), .002); zs = np.linspace(.393, .690, 9); strip([(0, front(C, 0, z) - .0015, z) for z in zs], [.0065] * 9, .5, CREAM, fwd, rib=.0060, k=.001)
    ring(.3420, .0505, .0125, cl(0x2F6F76), long=1.6, rib=0); mitts(0xB23028, 1); trousers(cl(0x3A3E52, .42, 42), bottom=.24); tall(0xE6D6B4, .260, .0580, .0640, roll=0xEFE2C0); build(room=True)

# ---------------------------------------------------------------- out for the evening
def hugo():   # a father of two: a flat moustache, a mustard duffle coat, a green scarf
    H, G = who(0xD29A72, 0x4A3226, seed=31); short(H, G, thick=.0130, sweep=-1); tache(G, 1.0, .95); B = body(1.06, .320); C = coat(B, cl(0xCF9A34, .38, 45), hem=.320, flap=.0170, folds=.0028); hood(cl(0xCF9A34, .38, 45), cl(0x8E6620)); toggles(C, (.6000, .5300, .4600, .3900)); s_ = cl(0x4A7A50, .36, 60); scarf(s_, fold=.0220); scarf_tail(C, -.0340, s_, z1=.5300, w=.0245, sway=-.008); mitts(0x4A7A50, 1); trousers(cl(0x3C4256, .42, 42)); shoes(0x6B4630, lace=CREAM); build(room=True)
def georgie():   # his little one: a plum coat, a cream bobble hat, curls
    H, G = who(0xDCA680, 0x5E3A28, her=1, seed=32); combed(H, G, thick=.0120); fringe(H, G, 2, -1); [curls([np.array(H.on(s * a, e, .012)) for a, e in ((76, -4), (84, -18), (100, -10), (96, -28))], .0230, lumpy(0x5E3A28, 0x3E241A, .5, 70), (min(s * .04, s * .17), max(s * .04, s * .17), -.10, .10, .70, .88)) for s in (1, -1)]; beanie(cl(0xF0E4CA, .3, 60), cl(0xB65A78, .35, 60), top=.0930, h=.0240); pompom((0, .0090, 1.0000), .0310, lumpy(0xB65A78, 0x8E3E5A, .5, 150))
    B = body(1.0, .270, 1.16); pl = cl(0x8A4468, .36, 45); C = coat(B, pl, hem=.285, flap=.0170, folds=.0040); buttons(C, (.6000, .5400, .4800, .4200), CREAM, r=.0085); P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .003) - .0630, (z - .7150 + .18 * (y + .03)) / 1.4) - .0150, cl(0xF0E4CA, .3), (-.11, .11, -.11, .10, .66, .78), .002); cuffs(0xF0E4CA); mitts(0xB65A78, 1); tights(cl(0xF0E4CA, .25, 60), 1.05); tall(0x7A4A34, .220, .0560, .0600, roll=0xF0E4CA); build(room=True)
def sunny():   # a coral puffer, dark hair in a high bun, round gold glasses
    H, G = who(0x7A4C34, 0x201614, her=1, seed=33, brow=0x181010); KN = np.array([0, .25, 1.0]); KN /= np.linalg.norm(KN); KNOT = HC + KN * .100; combed(H, G, line=(.905, .895, .872, .868, .768), n=26, thick=.0125, knot=KNOT); P(lambda x, y, z: ell(x, y, z, KNOT + KN * .028, (.0440, .0440, .0400)) - .0020 * np.sin(np.arctan2(y - KNOT[1], x - KNOT[0]) * 5 + 60 * (z - .1)), cl(0x2A1E1A, .4, 60), bx(KNOT + KN * .03, .058), .004); glasses(H, GOLD, r=.0360)
    B = torso(1.02); cr = cl(0xDE6E50, .34, 45); C0 = coat(B, cr, hem=.385); PARTS.pop()
    def C(x, y, z): u = np.abs(x); q = ss(u, .115, .145); return C0(x, y, z) - .0105 * (np.sqrt(np.abs(np.sin((z - .385) / .0520 * pi))) * (1 - q) + np.sqrt(np.abs(np.sin((u - .1300) / .0440 * pi))) * q) * ss(.735 - z, 0, .03) + .0060
    P(C, cr, (-.36, .36, -.20, .20, .355, .77), .002); zs = np.linspace(.393, .680, 9); strip([(0, front(C, 0, z) - .0015, z) for z in zs], [.0065] * 9, .5, CREAM, fwd, rib=.0060, k=.001); s_ = cl(0x2F6F76, .36, 60); scarf(s_, fold=.0230); ring(.3420, .0505, .0125, cl(0xA84A34), long=1.6, rib=0); mitts(0x2F6F76, 1); trousers(cl(0x3A4A6A, .45, 42)); shoes(0xE6D6B4, lace=0xB23028); build(room=True)
def wilhelmina():   # everyone's grandmother: silver bun, a violet cloche with a flower, a long heather coat
    H, G = who(0xEFC0A2, 0xDAD6D2, her=1, seed=34, brow=0xA8A29C); combed(H, G, thick=.0125); fringe(H, G, 3); G.lock([H.on(-172, -8, .008), H.on(180, -16, .030), H.on(172, -26, .012)], [.0260, .0400, .0220], .9, groove=.14, n=3); burns(H, G, -10)
    v = cl(0x6E5290, .38, 45); dome(v, .893, .1180, .092); brim(v, .894, .1310, .1290, lambda u, w: -.010 * u * u - .006, thick=.0062); band(cl(0xE0B45E), .914, .1190, ry=.1170, h=.0100)
    for k in range(6): t = k * tau_ / 6; blob((.0880 + .0150 * math.cos(t), -.0840, .9180 + .0150 * math.sin(t)), (.0105, .0070, .0105), 0xE08AA0, .001)
    blob((.0880, -.0900, .9180), (.0080, .0060, .0080), GOLD, .001); lift(0, .96)
    B = body(1.06, .240, 1.10); h_ = cl(0x8C7A9A, .38, 45); C = coat(B, h_, hem=.255, flap=.0240, folds=.0045); lapels(C, cl(0x6E5290), z0=.6250, w=.0250); buttons(C, (.5750, .5100, .4450, .3800), GOLD, r=.0085); cuffs(0x6E5290); s_ = cl(0xE0B45E, .3, 60); P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .002) - .0610, (z - .7180 + .12 * (y + .02)) / 1.4) - .0140, s_, (-.10, .10, -.11, .10, .67, .77), .002); mitts(0x6E5290, 1); tights(cl(0x5A4A5E, .3, 60), 1.05); tall(0x4E342A, .210, .0570, .0600, roll=0xE6D6B4); build(room=True)
tau_ = 2 * math.pi
if __name__ == '__main__': globals()[os.path.splitext(os.path.basename(OUT))[0].split('_')[1]]()
