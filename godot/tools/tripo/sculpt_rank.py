# The people the cabin's ranks announce (scripts/rank.gd, data/quests_data.gd UNIQUES), one function each like sculpt_guests.py,
# whose pieces they are made from:
#   bash conv.sh rank_ike --sculpt '{"neck": 0.075, "face": 3000, "h": 1.0}'
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt_guests import *
import keeper_kit as kit

def earflaps(felt, dark, tab):   # the keeper's own trapper hat in another wool
    kit.INK, kit.INKD, kit.LEATHER = felt, dark, tab; kit.trapper()

def rank_ike():   # the mountain ranger: a pine-green jacket with a brass pine on it, a brown hat with earflaps, a short dark beard, a mustard scarf
    H, G = who(0xC68863, 0x2A1D18, seed=61, nose=(.0180, .0200, .0150), brow=0x1E1411, mouth=(.7780, .0250, 13)); short(H, G, thick=.0100, hat=1); fringe(H, G, 2, -1)
    beard(H, G, chin=(.0580, .0440, .0340), cz=.7500, full=.0000, tache=1.05, gap=1.15); burns(H, G, -20); earflaps(0x6B4A35, 0x3F2A1D, 0x3A2418); lift(0, .96)
    gr = 0x4F6B3A; c = cl(gr, .40, 45); B = body(1.06, .315, 1.04); C = coat(B, c, hem=.3350, flap=.0170, folds=.0025, rs=(.0680, .0640, .0610, .0600, .0630, .0610)); lapels(C, cl(dk(gr, .80)), z0=.6450, w=.0230)
    buttons(C, (.5900, .5350, .4000), GOLD, x=.0040, r=.0085); belt(B, .4700, cl(0x5A3A26, .4, 45), GOLD, .0130, .0110, .0200)
    for s in (1, -1): pouch(C, s * .0880, .3950, .0340, .0320, c); blob((s * .0880, front(C, s * .088, .412) - .008, .4120), (.0060, .0040, .0060), GOLD, .001)
    pouch(C, -.0680, .5750, .0270, .0240, c); kit.pine_pin(C, .0700, .5620); cuffs(dk(gr, .80), .3400, .0540, .0160)
    y_ = cl(0xD9A441, .36, 60); scarf(y_, fold=.0225); scarf_tail(C, -.0360, y_, z1=.5300, w=.0250, sway=-.006); mitts(0x6B4A35)
    trousers(cl(0x4A3B2E, .42, 42), bottom=.205); tall(0x5A3A26, .225, .0570, .0610, sole=0x2E1E14); build(room=True)

def rank_nell():   # the village midwife: a navy coat to the shin, a red spotted headscarf, a cream shawl collar, a red heart on her chest
    H, G = who(0x6E4A33, 0x2A1D18, her=1, seed=62, mouth=(.7780, .0255, 14)); combed(H, G, thick=.0120); parted(H, G); R = cl(0xC0523F, .38, 60)
    spot = lambda x, y, z: mix(R(x, y, z), CREAM, 1.0 * (np.hypot((np.arctan2(x, -y + .01) * .11 / .0230 + .5 * (np.floor(z / .0200) % 2)) % 1 - .5, (z / .0200) % 1 - .5) < .17))
    P(lambda x, y, z: smax(ell(x, y, z, (0, .012, .890), (.1190, .1180, .0950)), np.interp(y, [-.11, -.05, .0, .06, .12], [.922, .912, .880, .830, .795]) - z, .008), spot, (-.14, .14, -.13, .16, .77, 1.0), .002)
    k0 = np.array([0, .1260, .8150])
    for s in (1, -1): strip([k0, k0 + (s * .026, .012, -.028), k0 + (s * .036, .010, -.064)], [.0100, .0190, .0060], .4, spot, lambda p: (0, 1, .1), k=.002)
    blob(k0, (.0150, .0120, .0140), R, .002)
    for s in (1, -1): n = len(PARTS); blob(H.on(s * 84, -24, .004), (.0060, .0060, .0060), GOLD, .001); metal(n, .3)
    lift(0, .95); N_ = 0x2F4A6B; c = cl(N_, .40, 45); B = body(1.02, .215, 1.06); C = coat(B, c, hem=.2300, folds=.0045, flap=.0190, rs=(.0660, .0620, .0590, .0580, .0610, .0590)); buttons(C, (.5850, .5250, .4650, .4050), 0xC0523F, r=.0090)
    for s in (1, -1): pouch(C, s * .0880, .3900, .0340, .0340, c)
    w_ = cl(CREAM, .30, 60); scarf(w_, fold=.0235); scarf_tail(C, .0400, w_, z1=.5350, w=.0250, sway=.006); hx, hz = -.0640, .5900; yh = front(C, hx, hz)
    P(lambda x, y, z: smax(np.minimum(np.hypot(np.abs(x - hx) - .0072, z - hz - .0050) - .0090, smax(np.abs(x - hx) * .78 + np.abs(z - hz + .0020) * .78 - .0125, z - hz - .0060, .001)), np.abs(y - yh) - .0055, .002), 0xC0523F, bx((hx, yh, hz), .03), .001)
    cuffs(dk(N_, .75), .3400, .0530, .0150); mitts(0xC0523F, 1); tights(cl(0x3B3A4A, .4, 42)); socks(w_); shoes(0x4A3026, lace=CREAM, sole=0x2A1D18); build(room=True)

def rank_cass():   # the food critic: a charcoal coat with a wide wine-red hat, a lilac scarf, gold round glasses, a dark bun, a little notebook in her pocket
    H, G = who(0xF1C7A5, 0x2A1D18, her=1, seed=63, mouth=(.7770, .0180, 5), brows=((.0190, .8790), (.0370, .8870), (.0560, .8800)), lip=0x8E2F3C); KN = np.array([0, .97, -.24]); KN /= np.linalg.norm(KN); KNOT = HC + KN * .1080
    updo(H, G, KNOT); fringe(H, G, 2, -1); bun(G, KNOT, KN, 1.05, tie=cl(0xC9A0DC)); glasses(H, 0xB98A34); W_ = 0x6E2F40; hat = cl(W_, .38, 45)
    fedora(hat, 0x2A2028, .1900, .1780, .092, z0=.906); n = len(PARTS); f0 = np.array([.1120, -.0260, .9260]); strip([f0, f0 + (.010, .012, .030), f0 + (.008, .034, .058), f0 + (-.004, .060, .078)], [.0060, .0130, .0120, .0040], .36, cl(0xC9A0DC, .3, 60), lambda p: (1, -.1, 0), groove=.10, n=2.2, k=.001); lift(0, .95)
    K_ = 0x3A3946; c = cl(K_, .40, 45); B = body(.98, .225, 1.06); C = coat(B, c, hem=.2400, folds=.0040, flap=.0260, rs=(.0640, .0600, .0570, .0560, .0590, .0570)); lapels(C, cl(W_), z0=.6100, w=.0270)
    for s in (1, -1): buttons(C, (.5700, .5150, .4600), GOLD, x=s * .0300, r=.0085)
    belt(B, .4250, cl(dk(K_, .6)), None, .0110, .0110)
    for s in (1, -1): pouch(C, s * .0860, .3650, .0330, .0330, c)
    yp = front(C, -.086, .395) - .004; box((-.0860, yp, .4050), (.0220, .0060, .0260), .15, cl(0xE9DDC4, .2), r=.003); rod((-.0620, yp - .002, .3900), (-.0580, yp - .002, .4450), .0042, 0xD9A441, k=.001)
    li = cl(0xC9A0DC, .32, 60); scarf(li, fold=.0215); scarf_tail(C, .0380, li, z1=.5400, w=.0230, sway=.006); cuffs(W_, .3400, .0510, .0150); mitts(0x5A2A35); tights(cl(0x2E2E36, .3, 42)); tall(0x3A2A28, .215, .0530, .0560, sole=0x1E1614); build(room=True)

def rank_elspeth():   # the professor: silver hair cut short, a green field hat, round glasses, a brown coat with a rust scarf, a rock hammer in her belt
    H, G = who(0xF5D5BC, 0xB0B0B0, her=1, seed=64, brow=0x86827E, mouth=(.7770, .0250, 14)); combed(H, G, thick=.0150, line=(.905, .895, .865, .815, .770)); parted(H, G)
    for s in (1, -1): G.lock([H.on(s * 70, 24, .002), H.on(s * 78, 6, .010), H.on(s * 80, -12, .011), H.on(s * 70, -25, .004)], [.0130, .0180, .0170, .0060], .6)
    glasses(H, 0x5A3A26); gr = 0x4F6B3A; hat = cl(gr, .38, 45); crown(hat, .904, ((0, .1150, .1110), (.050, .1060, .1030), (.100, .0820, .0850)), lambda x, y: .018 * bump(x, 0, .020), .026); brim(hat, .904, .1720, .1640, lambda u, v: .010 * u * u - .006 * v * v, .0058); band(0x7A3E22, .921, .1150, ry=.1110, h=.0095)
    strip([(-.1080, -.0460, .9220), (-.1160, -.0400, .9500), (-.1120, -.0260, .9760)], [.0050, .0120, .0030], .4, cl(0xE9DDC4, .3), lambda p: (-1, -.3, 0), groove=.12, n=2, k=.001); lift(0, .95)
    br = 0x8A6248; c = cl(br, .40, 45); B = body(1.00, .300, 1.04); C = coat(B, c, hem=.3200, flap=.0170, folds=.0025, rs=(.0660, .0620, .0590, .0580, .0610, .0590)); lapels(C, cl(dk(br, .75)), z0=.6350, w=.0240); buttons(C, (.5750, .5200, .3950), 0x3E2818, x=.004, r=.0085); belt(B, .4600, cl(0x4A3020, .4, 45), GOLD, .0120, .0110, .0190)
    for s in (1, -1): pouch(C, s * .0880, .3850, .0350, .0330, c); pouch(C, s * .0680, .5700, .0260, .0230, c)
    hx = .1000; yh = front(C, hx, .46) - .014; rod((hx, yh, .3600), (hx + .004, yh - .002, .4780), .0070, cl(0xC08A4A, .3), k=.001); n = len(PARTS); box((hx + .004, yh - .002, .4860), (.0290, .0085, .0085), .25, 0x9CA0A6, r=.003); metal(n, .4)
    r_ = cl(0xB86A3C, .36, 60); scarf(r_, fold=.0220); scarf_tail(C, -.0380, r_, z1=.5400, w=.0240, sway=-.006); cuffs(dk(br, .75), .3400, .0530, .0150); mitts(gr, 1)
    trousers(cl(0x4A3B2E, .42, 42), rs=(.0540, .0530, .0520, .0550, .0580), w=.92); socks(r_); shoes(0x6A4630, lace=0xD9A441, sole=0x3A261A); build(room=True)

def rank_grigor():   # the plow driver: a great ochre work coat with two pale bands, a dark-red hat with earflaps, a big ginger beard, a navy scarf
    H, G = who(0xF1C7A5, 0x8A5A36, seed=65, nose=(.0215, .0235, .0175), brow=0x6E4426, bw=.0100, brows=((.0170, .8725), (.0365, .8790), (.0590, .8740)), mouth=(.7770, .0230, 8)); short(H, G, thick=.0100, hat=1)
    beard(H, G, chin=(.0700, .0530, .0520), cz=.7400, full=.0070, tache=1.35, gap=1.15); burns(H, G, -20); earflaps(0x8E3B35, 0x5A221E, 0x3A2418); lift(0, .99)
    oc = 0xD09A3C; w = 1.20; pale = cl(0xEFE6CC, .25, 60); base = cl(oc, .40, 42); hi = lambda x, y, z: mix(base(x, y, z), 0xEFE6CC, 1.0 * (np.abs(x) < .15) * (np.abs(z - .4250) < .0130))
    B = body(w, .300, 1.02); C = coat(B, hi, hem=.3200, flap=.0210, folds=.0022, rs=(.0780, .0740, .0700, .0680, .0700, .0670)); ring(.2550, .0660, .0060, pale, long=2.4, rib=0, amp=0)
    zs = np.linspace(.340, .660, 8); strip([(.0060, front(C, .006, z) - .0015, z) for z in zs], [.0065] * 8, .5, 0x3B3A4A, fwd, rib=.0055, k=.001)
    for s in (1, -1): pouch(C, s * .1020, .3700, .0360, .0330, base); pouch(C, s * .0800, .5650, .0300, .0260, base)
    nv = cl(0x2F4A6B, .36, 60); scarf(nv, fold=.0215); scarf_tail(C, -.0380, nv, z1=.5350, w=.0260, sway=-.006); cuffs(0x6E5238, .3400, .0600, .0160); mitts(0x2F4A6B)
    trousers(cl(0x3B3A4A, .42, 42), rs=(.0610, .0610, .0600, .0630, .0650), w=1.10, bottom=.205); tall(0x3A2A20, .225, .0620, .0660, sole=0x1E1612, roll=0x6E5238); build(room=True)

SEVEN = ('#####', '....#', '...#.', '..#..', '..#..', '..#..', '..#..')
def rank_sven():   # the ski racer: a blue racing jacket under a white bib with a 7, a red knitted hat with his goggles up on it, pale hair, a big smile
    H, G = who(0xF5D5BC, 0xD9C3A0, seed=66, brow=0xB99C70, mouth=(.7760, .0285, 15)); short(H, G, thick=.0110, hat=1); fringe(H, G, 3); kit.DYE, kit.DYED = 0xE0505A, 0x9A2C36; kit.ski(); pompom((0, .0100, 1.0000), .0270, cl(CREAM, .4, 150)); lift(0, .95)
    bl = 0x4F7FB8; side = lambda x, y, z: ss(np.abs(x), .115, .145); base = cl(bl, .36, 45); B = torso(1.02)
    sleeve = lambda x, y, z: mix(base(x, y, z), CREAM, 1.0 * (np.abs(x) > .14) * (np.abs(ang(y, z) - pi / 2) < .26)); C = coat(B, sleeve, hem=.3900, rs=(.0640, .0600, .0580, .0570, .0600, .0580))
    bib = lambda x, y, z: smax(smax(loft(x, y, z, B) - .0115, np.abs(x) - np.interp(z, [.43, .62, .69, .735], [.170, .112, .084, .070]), .006), np.maximum(.4350 - z, z - np.where(y < 0, .690, .700)), .005)
    def bibcol(x, y, z): return mix(mix(paint(len(x), 0xF2EFEA), 0xE0505A, 1.0 * ((np.abs(z - .4480) < .0070) | (np.abs(z - .6450) < .0050))), 0x2F3A4A, 1.0 * (y < 0) * bitmap(SEVEN, x, z, 0, .5480, .0165))
    P(bib, bibcol, (-.20, .20, -.17, .17, .42, .72), .001)
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0060, np.abs(z - .3960) - .0120, .006), 0x2F3A4A, (-.18, .18, -.16, .16, .37, .42), .002); s_ = cl(CREAM, .30, 60); scarf(s_, fold=.0215); cuffs(0x2F3A4A, .3400, .0520, .0150); mitts(0xE0505A)
    pc = cl(0x2F3A4A, .40, 42); trousers(lambda x, y, z: mix(pc(x, y, z), 0xE0505A, 1.0 * (np.abs(x) > LX) * (np.abs(y - .010) < .0085)), rs=(.0540, .0530, .0520, .0550, .0580), w=.90, bottom=.190); W = cl(0xE8E4DC, .3, 50); boots(W, cl(0x8E9096), 0x4F7FB8)
    P(lambda x, y, z: smax(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - .0600, np.maximum(.12 - z, z - .200), .008), W, (-.17, .17, -.10, .11, .1, .22), .010)
    for z in (.110, .140, .170): P(lambda x, y, z_, z=z: smax(smax(np.hypot(np.abs(x) - LX - .006, (y - .010) / 1.12) - .0650, np.abs(z_ - z) - .0075, .004), y + .015, .004), 0xE0505A, (-.17, .17, -.11, .0, z - .02, z + .02), .001)
    build(room=True)

if __name__ == '__main__': globals()[os.path.splitext(os.path.basename(OUT))[0]]()
