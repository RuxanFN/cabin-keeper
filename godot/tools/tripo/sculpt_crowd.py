# The town's crowd (TownFolk.OUTFITS, one each): crowd1 .. crowd13, from the table below. conv.sh comes here for any crowd<n>;
# the number is read off the output file. Lighter than the named people (conv.sh): a dozen are out at once.
import os, re, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

CREAM, SHADE, INKS = 0xF0E5D0, 0xCFBE9E, 0x2A211C
def dk(h, f=.62): return sum(int((h >> s & 255) * f) << s for s in (16, 8, 0))
def lt(h, f=.28): return sum(int((h >> s & 255) + (255 - (h >> s & 255)) * f) << s for s in (16, 8, 0))
def yarnc(h, a=.38): return lumpy(h, dk(h), a, 60)
# cut: how the coat is made. w: how broad. g: her or him (the brows, nose and jaw)
W = [dict(g='m', skin=0xE0AC85, coat=0x47668F, cut='pea', hair=0x6A4428, do='short', hat=0x8E3B35, legs=0x3F3E50),
     dict(g='f', skin=0xF0CDB0, coat=0x8A5C38, cut='duffle', hair=0xC07A3A, do='pony', scarf=0x4A6D8C, legs=0x3C3C48),
     dict(g='f', skin=0x8A5A3C, coat=0xA04440, cut='puffer', hair=0x33241C, do='curly', muffs=0xF0E5D0, legs=0x343440),
     dict(g='m', skin=0xF2CDB0, coat=0x567562, cut='parka', hair=0xA09E9A, do='short', beard=1, glasses=0x4A3A30, w=1.06, legs=0x443C4A),
     dict(g='f', skin=0xD89C78, coat=0xCB8A3A, cut='long', hair=0x4A3222, do='bun', scarf=0x7F4F70, legs=0x4A4250, skirt=0x5A4452),
     dict(g='f', skin=0xE2B08A, coat=0x6A588A, cut='jumper', hair=0x3A2820, do='long', hat=0xE2C28A, pom=0xF0E5D0, scarf=0xE2C28A, legs=0x3C3C46),
     dict(g='f', skin=0xC88A64, coat=0x3A7C80, cut='long', hair=0x2E211B, do='braid', scarf=0xD8B04A, legs=0x40384A),
     dict(g='m', skin=0xEAC0A0, coat=0xB84E40, cut='puffer', hair=0xD2BE92, do='short', tache=1, hat=0x465A6E, w=1.05, legs=0x44434F),
     dict(g='m', skin=0x9A6A4A, coat=0xD9A53A, cut='parka', hair=0x2E211B, do='short', pack=0x8A4A34, legs=0x34343C, hat=0x3E5374),
     dict(g='f', skin=0xF2D2B6, coat=0x6C8EBF, cut='duffle', hair=0xB0623A, do='long', muffs=0xF0E5D0, scarf=0xC0392B, w=.96, legs=0x3E3E4A),
     dict(g='f', skin=0xD8A882, coat=0x5A5A66, cut='long', hair=0xD0CFCB, do='bun', scarf=0x65875A, glasses=0x7A3B2E, w=1.04, legs=0x4A4250, skirt=0x4E4A5C),
     dict(g='m', skin=0xE2B08A, coat=0x7A4A68, cut='jumper', hair=0x7A5638, do='short', beard=2, braces=0x4A342A, w=1.08, legs=0x4A4A58),
     dict(g='f', skin=0xF0C8A8, coat=0x3C5E4C, cut='parka', hair=0x6E4628, do='pony', hat=0xC24A3A, pom=0xF0E5D0, w=.97, legs=0x54443A)]
S = W[int(re.search(r'crowd(\d+)', os.path.basename(OUT))[1]) - 1]; K = int(re.search(r'crowd(\d+)', os.path.basename(OUT))[1]); w = S.get('w', 1.0); her = S['g'] == 'f'; hat = S.get('hat')

# ---- the head
rs = np.random.default_rng(100 + K); SKIN = S['skin']; deep = SKIN < 0xB00000
H = Head(SKIN, 0xA8452F if deep else 0xDE6C58, dk(S['hair'], .72), jaw=((.0930, .0870, .0770) if her else (.0980, .0895, .0790)) if K % 2 else ((.0955, .0885, .0760) if her else (.1010, .0905, .0785)),
         nose=(.0118 + .0012 * (K % 3), .0145, .0112) if her else (.0165 + .0015 * (K % 3), .0190, .0142), mouth=(.7780, .0225 + .0015 * (K % 3), 14), bw=.0052 if her else .0076,
         brows=((.0190, .8800), (.0370, .8855), (.0550, .8780)) if her else ((.0180, .8755), (.0370, .8800), (.0570, .8720)), lip=(0x6A241C if deep else 0x923834) if her else 0x3A1A14)
on = H.on; G = Hair(S['hair'], dk(S['hair']), lt(S['hair']), seed=80 + K); do = S['do']
def fringe(low=0):
    for a0, a1, a2, z2 in ((8, 28, 50, 19), (6, -14, -36, 21), (24, 46, 66, 12), (-10, -34, -60, 13)): G.lock([on(a0, 46, .000), on(a1, 34 - low, .007), on(a2, z2, .003)], [.0130, .0175, .0060], .55, groove=.14)
def parted():
    for a, b, c, d in ((10, 30, 50, 70), (4, -18, -42, -66)): G.lock([on(a, 46, .000), on(b, 36, .006), on(c, 23, .009), on(d, 9, .003)], [.0120, .0205, .0195, .0085], .56, groove=.14, n=3)
if do == 'short':
    combed(H, G, thick=.0125)
    if hat is None:
        for a0, a1, a2, r in ((-44, -24, 2, .0190), (-28, -4, 24, .0205), (-8, 18, 46, .0195), (22, 44, 66, .0160)): G.lock([on(a0, 46, .000), on(a1, 42, .013), on(a2, 31, .006)], [.0140, r, .0080], .62, groove=.14, n=3)
    for s in (1, -1): G.lock([on(s * 68, 26, .001), on(s * 72, 10, .004), on(s * 74, -6, .001)], [.0110, .0125, .0060], .5)
elif do == 'curly':
    P(lambda x, y, z: smax(H.skull(x, y, z) - .0100, np.interp(y, [-.10, -.055, -.02, .01, .035], [.912, .900, .876, .868, .765]) - z, .010), S['hair'], (-.13, .13, -.13, .13, .75, .97))
    tone = lambda x, y, z: mix(paint(len(x), S['hair']), lt(S['hair'], .2), .45 * ss(noise(x, y, z, 70), 0, .9)); pts, rad = [], []
    for i in range(460):
        v = 1 - 2 * (i + .5) / 460; t = i * pi * (3 - 5 ** .5); r = math.sqrt(1 - v * v); q = np.array([0, .022, .884]) + np.array([r * math.sin(t), -r * math.cos(t), v]) * (.1330, .1200, .1080) + rs.uniform(-.004, .004, 3)
        if q[2] < .786 or (q[1] < -.030 + .55 * max(q[2] - .92, 0) and q[2] < .935) or (q[1] < .026 and q[2] < .880): continue
        pts.append(q); rad.append(rs.uniform(.0165, .0210))
    curls(pts, rad, tone, (-.18, .18, -.13, .18, .75, 1.03), .0034)
    for a0 in (-60, -42, -24, -6, 12, 30, 48, 64): c = [on(a0, 34, .005), on(a0 + 8, 27, .004)]; curls(c, [.0165, .0130], tone, tuple(f(v[i] for v in c) + d for i in range(3) for f, d in ((min, -.03), (max, .03))), .0030)
elif do in ('pony', 'bun'):
    KN = np.array([0, .92, .12 if hat else .40]) if do == 'pony' else np.array([0, .95, .28]); KN = KN / np.linalg.norm(KN); KNOT = HC + KN * .1100; updo(H, G, KNOT); fringe() if hat else parted()
    if do == 'bun': bun(G, KNOT, KN, 1.1, tie=yarnc(S.get('scarf', 0x8E3B35)))
    else:
        P(lambda x, y, z: np.hypot(np.hypot(x, z - KNOT[2] - .001) - .0170, y - KNOT[1] - .012) - .0075, S.get('scarf', 0xC24A3A), (-.03, .03, KNOT[1] - .01, KNOT[1] + .03, KNOT[2] - .03, KNOT[2] + .03), .001); q = KNOT[2]
        for dx, r, zb, fl in ((-.014, .0190, .742, .010), (.015, .0190, .734, .016), (0, .0230, .722, .004), (.002, .0170, .764, .034)):
            G.lock([KNOT + (dx * .3, .006, .002), KNOT + (dx * .8, .036, .004), (dx * 1.2, .1560 + fl * .5, q - .030), (dx * 1.3, .1540 + fl * .8, .785), (dx * .7, .1500 + fl, zb)], [.0130, r * .95, r, r * .85, .0045], .85, out=lambda p: (p[0] * .6, 1, .1), groove=.15, n=3)
elif do == 'long':
    combed(H, G, thick=.0120)
    def flow(x, y, z): return np.arctan2(x, y - .012) * 13 + 1.2 * np.sin(z * 34 + 2 * np.arctan2(x, y - .012))
    def mane(x, y, z):
        e = np.hypot(x / 1.05, (y - .012) / .97) - np.interp(z, [.690, .715, .760, .820, .860, .885, .910, .930], [.0980, .1130, .1170, .1150, .1090, .1010, .0880, .0700]) + .0042 * np.sin(flow(x, y, z) * .5) ** 6 - .0018 * np.sin(flow(x, y, z) * .31 + 1)
        return smax(smax(e, .7000 + .0070 * np.cos(flow(x, y, z)) + .0140 * bump(np.abs(x), .115, .03) - z, .010), -.0060 - y, .012)
    P(mane, lambda x, y, z: mix(mix(paint(len(x), S['hair']), dk(S['hair']), .35 * np.sin(flow(x, y, z) * .5) ** 6), lt(S['hair']), .25 * ss(noise(x, y, z, 40), 0, 1)), (-.14, .14, -.05, .15, .68, .94), .008)
    fringe() if hat else parted()
    for s in (1, -1): G.lock([on(s * 72, 26, .002), on(s * 80, 8, .010), on(s * 86, -10, .016), (s * .1110, -.0080, .7700), (s * .1010, -.0120, .7260)], [.0130, .0180, .0190, .0170, .0060], .60, groove=.14, n=3)
elif do == 'braid':
    combed(H, G, thick=.0125); parted(); G.lock([on(-70, 22, .001), on(-75, 6, .005), on(-77, -10, .004), on(-72, -22, .000)], [.0110, .0140, .0130, .0070], .55)
    G.lock([on(64, 26, .002), on(84, 8, .012), on(98, -10, .016), (.0980, -.0040, .7760)], [.0130, .0190, .0200, .0165], .7, groove=.16, n=3)
    L = curve([(.0960, -.0020, .7820), (.1030, -.0420, .7500), (.0960, -.0900, .7060), (.0880, -.1150, .6480), (.0860, -.1200, .5900), (.0860, -.1190, .5500)], 4)
    for i, p in enumerate(L[:-1]):
        t = L[min(i + 1, len(L) - 1)] - L[max(i - 1, 0)]; t /= np.linalg.norm(t); n = np.cross(t, (0, 0, 1)); n /= np.linalg.norm(n); r = .0205 * (1 - .22 * i / len(L)); sd = 1 if i % 2 else -1
        G.lock([p + n * sd * r * .75 - t * r * .7, p + n * sd * r * .25, p - n * sd * r * .45 + t * r * .9], [r * .55, r * .80, r * .45], .8, out=lambda q: (q[0] * .3, -1, .3), groove=.10, n=2)
    e = L[-1]; P(lambda x, y, z: np.hypot(np.hypot(x - e[0], y - e[1]) - .0105, (z - e[2]) / 1.3) - .0052, S['scarf'], tuple(v for i in range(3) for v in (e[i] - .02, e[i] + .02)), .001); G.lock([e, e + (.002, -.004, -.018), e + (.005, -.002, -.040)], [.0100, .0150, .0040], .75, out=fwd)
if S.get('beard'):
    big = S['beard'] == 2; beard(H, G, mz=.7780, chin=(.0660, .0480, .0450) if big else (.0540, .0430, .0330), cz=.7420 if big else .7510, full=.0040 if big else -.0010, tache=1.3 if big else 1.0, n=14, gap=.86)
    for s in (1, -1): G.lock([on(s * 72, -2, .003), on(s * 72, -14, .002), on(s * 70, -24, .000)], [.0110, .0125, .0070], .55)
if S.get('tache'): P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0145, -.1035, .7990), (.0180, .0125, .0085)), ell(np.abs(x), y, z, (.0330, -.0975, .7930), (.0140, .0105, .0070)), .008) + .0018 * np.cos(np.arctan2(x, .826 - z) * 11) ** 8, lambda x, y, z: mix(paint(len(x), S['hair']), dk(S['hair']), .4 * ss(noise(x, y, z, 80), 0, 1)), (-.06, .06, -.13, -.06, .78, .82), .003)
if S.get('glasses'): glasses(H, S['glasses'], r=.0345)
if hat:
    beanie(yarnc(hat), yarnc(hat, .55), top=.0940 - .004 * (K % 2), h=.0235)
    if S.get('pom'): pompom((0, .0090, 1.0000), .0290, lumpy(S['pom'], dk(S['pom'], .85), .5, 150))
if S.get('muffs'): muffs(H, lumpy(S['muffs'], dk(S['muffs'], .85), .55, 170), S.get('scarf', 0x4A3A50))

# ---- the clothes
COL = S['coat']; cloth = lumpy(COL, dk(COL), .40, 50); trim = lumpy(dk(COL, .66), dk(COL, .42), .3, 60); cut = S['cut']
hem = {'pea': .355, 'duffle': .320, 'puffer': .385, 'parka': .325, 'long': .270, 'jumper': .398}[cut]
BODY = [(.270, .1520 * w, .1270 * w, .003), (.330, .1500 * max(w, 1), .1240 * w, .002), (.430, .1440 * max(w, 1), .1130 * w, 0), (.500, .1290 * w, .1040 * w, 0), (.580, .1260 * w, .0995 * w, 0), (.635, .1190 * w, .0930, .001), (.685, .0965, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
if cut == 'jumper':
    n_ = fairisle(cloth, CREAM, .6350, ((-.010, CREAM, 'line'), (.008, CREAM, 'diamond'), (.026, CREAM, 'line'))) if her else cloth
    C = jumper(BODY[2:], n_, trim, rs=(.0640, .0600, .0575, .0560, .0590, .0575))
    if S.get('braces'):
        for s in (1, -1): strip([(s * .0560, front(C, s * .056, z) - .004, z) for z in (.420, .500, .580, .650)] + [(s * .0740, -.0380, .7330), (s * .0700, .0220, .7440), (s * .0520, .0880, .6900)] + [(s * .0400, behind(C, s * .040, z) + .004, z) for z in (.600, .500, .420)], [.0105] * 10, .36, S['braces'], lambda p: (p[0] * .3, p[1], .4 * (p[2] > .7)), k=.001)
elif cut == 'puffer':
    C0 = coat(BODY, cloth, hem=hem); PARTS.pop()
    def C(x, y, z):   # quilted in rolls, round the body and round the sleeves
        u = np.abs(x); q = ss(u, .115, .145); return C0(x, y, z) - .0105 * (np.sqrt(np.abs(np.sin((z - hem) / .0520 * pi))) * (1 - q) + np.sqrt(np.abs(np.sin((u - .1300) / .0440 * pi))) * q) * ss(.735 - z, 0, .03) + .0060
    P(C, cloth, (-.36, .36, -.20, .20, hem - .03, .77), .002)
    P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .003) - .0620, (z - .7180 + .18 * (y + .03)) / 1.75) - .0165, cloth, (-.11, .11, -.11, .10, .66, .78), .002)   # a padded collar
    zs = np.linspace(hem + .008, .690, 9); strip([(0, front(C, 0, z) - .0015, z) for z in zs], [.0065] * 9, .5, CREAM if K % 2 else trim, fwd, rib=.0060, k=.001)
else:
    C = coat(BODY, cloth, hem=hem, folds={'long': .0050, 'pea': .0015}.get(cut, .0028), flap=.0170 if cut != 'pea' else .0240)
    if cut == 'pea':
        lapels(C, trim, z0=.6200, w=.0255)
        for s in (1, -1): buttons(C, (.5700, .5100, .4500), dk(COL, .40), x=s * .0290, r=.0085)
    if cut == 'long':
        lapels(C, trim, z0=.6250, w=.0240); buttons(C, (.5750, .5100, .4450, .3800), CREAM, r=.0085)
        P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0120, np.abs(z - .4850) - .0110, .005), trim, (-.18, .18, -.16, .16, .46, .51), .001)
    if cut == 'duffle':
        if do != 'long': hood(cloth, trim)
        for z in (.6000, .5300, .4600, .3900): y0 = front(C, 0, z) - .0030; rod((-.0230, y0 + .001, z), (.0230, y0 + .001, z), .0030, CREAM, k=.001); rod((-.0140, y0 - .0045, z - .001), (.0140, y0 - .0045, z + .001), .0064, 0xB8804A, k=.001)
    if cut == 'parka':
        fur = lumpy(0xE2D2AC, 0xB29C70, .55, 170); furcollar(fur, r=.0660, w=.0250, z0=.7170); hood(cloth, fur); zs = np.linspace(hem + .012, .660, 8); strip([(0, front(C, 0, z) - .0015, z) for z in zs], [.0050] * 8, .5, 0xC9B48E, fwd, rib=.0050, k=.001)
        P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0080 - fuzz(x, y, z, .0035), np.abs(z - hem - .004) - .0130, .010), fur, (-.20, .20, -.17, .17, hem - .03, hem + .04), .002)
    for s in (1, -1): pouch(C, s * .0860 * w, hem + .085, .0320, .0310, cloth)
if cut != 'jumper': ring(.3420, .0505, .0125, trim if cut != 'parka' else lumpy(0xE2D2AC, 0xB29C70, .55, 170), long=1.6, rib=0)
sc = S.get('scarf')
if sc:
    yarn = yarnc(sc); scarf(yarn, fold=.0220)
    scarf_tail(C, -.0340, lambda x, y, z: mix(yarn(x, y, z), CREAM if sc < 0xE00000 else dk(sc), 1.0 * ((np.abs(z - .5550) < .0060) | (np.abs(z - .5750) < .0030) * (K % 2 == 0))), z1=.5300, w=.0245, sway=-.008)
if S.get('pack'):
    pk = lumpy(S['pack'], dk(S['pack']), .4, 50); yb = behind(C, 0, .56); box((0, yb + .0330, .5600), (.0720, .0400, .0900), 0, pk, r=.026, puff=.006, k=.002); box((0, yb + .0760, .5250), (.0480, .0150, .0380), 0, pk, r=.012, puff=.004)
    box((0, yb + .0420, .6300), (.0740, .0440, .0300), 0, lumpy(dk(S['pack'], .8), dk(S['pack'], .5), .4, 50), r=.022, puff=.004); rod((-.0640, yb + .0300, .6800), (.0640, yb + .0300, .6800), .0200, yarnc(0x5E7F5A), k=.001)   # his blanket roll
    for s in (1, -1): strip([(s * .0620, yb + .006, .6500), (s * .0720, .0250, .7360), (s * .0760, -.0350, .7240), (s * .0760, front(C, s * .076, .650) - .004, .6500), (s * .0820, front(C, s * .082, .560) - .004, .5600), (s * .1150, -.0350, .5000)], [.0115] * 6, .38, dk(S['pack'], .7), lambda p: (p[0] * .4, p[1], .4 * (p[2] > .7)), k=.001)
mit = yarnc(sc or hat or S.get('muffs') or 0x7A4E31); hands(mit, bumps=lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)); ring(.3700, .0390, .0085, mit, long=1.3, rib=13)

# ---- below
LEGS = lumpy(S['legs'], dk(S['legs']), .45, 42)
if S.get('skirt'):
    SK = [(.150, .1500 * w, .1260 * w, .004), (.265, .1400 * w, .1150 * w, .003), (.330, .1290 * w, .1040 * w, .001), (.420, .1200 * w, .0950 * w, 0)]
    P(lambda x, y, z: smax(smax(loft(x, y, z, SK) - ss(z, .40, .19) * .0055 * np.sin(np.arctan2(x, -y) * 12), .175 - z, .008), z - .400, .008) - .0026 * bump(z, .1870, .006), lumpy(S['skirt'], dk(S['skirt']), .4, 45), (-.18, .18, -.16, .16, .15, .42), .002); tights(LEGS)
else: trousers(LEGS, rs=(.0520, .0510, .0500, .0530, .0560) if her else (.0550, .0540, .0530, .0560, .0590), w=.88)
if her or K % 3 == 0: socks(yarnc(sc or CREAM))
bt = (0x6B4630, 0x4E3A30, 0x7F4A2C, 0x5E4632)[K % 4]; boots(lumpy(bt, dk(bt), .45, 40), lumpy(0xDCCBA6, 0xB8A57C, .4, 60), dk(bt, .5), lace=(CREAM, INKS, 0xC24A3A)[K % 3])
build()
