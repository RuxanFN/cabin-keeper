"""
The keeper's fold-out tourist map (scripts/tourist_map.gd): python tools/bake_tourist_map.py <sprites> [out dir], from godot/ (Pillow, numpy).
One picture in the manner of a screen print: a dozen flat inks, no outlines, dense little pines, cream lanes, lettering by hand. The town is about to scale;
the drive to it is drawn long and winding, as it is (580 m to the town's 150), if not quite that long.
<sprites> holds the game's own buildings, rendered by cabin-keeper/blender/map_sprites.py; here they are cut down to the same inks.
"""
import json
import math
import os
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from signature import signature

SPR, OUT = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "assets/ui/map"
W, H, S = 2400, 1500, 2
CROP = (54, 34, 2346, 1466.5)                          # what of the painting is kept...
BOX = (52, 65, 2348, 1434)                             # ...and the print on it, cream paper round it
R = random.Random(8)
PAPER, MINT, MINT2, MINT3 = "#F4EBD3", "#B4DDD0", "#C6E8DC", "#9ACFC3"
LANE, BLUE, BLUE2, ICE, WHITE, NAVY = "#F6EFD9", "#8C9BE2", "#6272C6", "#BCC8F4", "#FBFBF6", "#2B2F63"
PINE, PINE2, PINE3 = "#1F7F78", "#155E62", "#4FA897"
RED = "#D9533F"
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
# the buildings' inks, each with the one it turns to in shade
INKS = [("#FBFBF6", "#AEBBF0"), ("#F6E6C4", "#C9A6B8"), ("#F2B544", "#C9713F"), ("#EE8A3C", "#B24E42"), ("#D9533F", "#8F2F4E"), ("#A8383C", "#6A2550"), ("#F0A3A0", "#B4688C"),
        ("#C4763F", "#7E4048"), ("#8A5038", "#5A3350"), ("#55386A", "#34265E"), ("#2B2F63", "#1F214C"), ("#5B79C4", "#3B4A94"), ("#2E8C80", "#1C5A68"), ("#3F8F5B", "#22595A"), ("#7FA8DC", "#5468B4"), ("#A9A7BE", "#6F6E9E"), ("#6B6A8C", "#46457A")]


def lab(c):
    c = np.asarray(c, float) / 255; c = np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)
    x = c @ np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]]) / np.array([.9505, 1, 1.089]); f = np.where(x > .008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


LIT, SHADE = np.array([rgb(a) for a, _ in INKS]), np.array([rgb(b) for _, b in INKS]); LITLAB = lab(LIT)


M = 6.9   # one scale for every building, boat and pine: map pixels a real metre
SIZES = json.load(open(os.path.join(SPR, "sizes.json")))
TINY = {"bench": 30, "sled": 34}   # a speck at that scale: drawn as signs, the only two that are not to it


def size(key):
    b = Image.open(os.path.join(SPR, key + "_c.png")).getbbox(); w = TINY.get(key) or (b[2] - b[0]) / SIZES[key] * M
    return round(w), round(w * (b[3] - b[1]) / (b[2] - b[0]))


def building(key, width):
    """A building in the print's inks: every patch the nearest one, its shaded side the darker, small detail cut away like a stencil's."""
    c, l = (Image.open(os.path.join(SPR, key + t)).convert("RGBA") for t in ("_c.png", "_l.png"))
    bb = c.getbbox(); c, l = c.crop(bb), l.crop(bb); w = width * S; h = round(c.height * w / c.width)
    c, l = c.resize((w, h), Image.LANCZOS), l.resize((w, h), Image.LANCZOS); a = np.array(c.getchannel("A")) > 120
    rgbc = np.array(c.convert("RGB").filter(ImageFilter.MedianFilter(5)), float); hi, lo = rgbc.max(-1), rgbc.min(-1)
    glass = (hi - lo < 44) & (rgbc[..., 1] >= rgbc[..., 0] + 8) & (rgbc[..., 1] >= rgbc[..., 2] + 3) & (hi > 112) & (hi < 205)   # the grey-green panes are lamplit here
    if key == "home": rgbc = np.where((hi < 170)[..., None], np.clip(rgbc * 1.75 + 14, 0, 255), rgbc)   # its logs are nearly black at this size
    m = rgbc.mean(-1, keepdims=True); vivid = np.clip(m + (rgbc - m) * 1.35, 0, 255); L = lab(vivid); L[..., 0] = L[..., 0] * .92 + 6
    k = ((L[..., None, :] - LITLAB) ** 2 * np.array([.7, 1.3, 1.3])).sum(-1).argmin(-1)
    lit = np.array(l.convert("RGB").filter(ImageFilter.MedianFilter(7)), float).mean(-1) > 105
    out = np.where(lit[..., None], LIT[k], SHADE[k]); out[glass] = rgb("#FFD257")
    im = Image.fromarray(np.dstack([out, a * 255]).astype("uint8"), "RGBA"); al = im.getchannel("A")
    im = im.convert("RGB").filter(ImageFilter.ModeFilter(3)).convert("RGBA"); im.putalpha(al); return im


g = Image.new("RGB", (W * S, H * S), MINT); d = ImageDraw.Draw(g)
sc = lambda P: [(x * S, y * S) for x, y in P]


def smooth(P, n=26, closed=False):
    Q = [P[-1]] + P + P[:2] if closed else [P[0]] + P + [P[-1]]; out = []
    for a, b, c, e in zip(Q, Q[1:], Q[2:], Q[3:]):
        for i in range(n):
            t = i / n; out.append(tuple(.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - e[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + e[k]) * t ** 3) for k in (0, 1)))
    return out + ([] if closed else [P[-1]])


def brush(P, w, col, wob=.10, dx=0, dy=0):
    """A loaded brush: its width breathes along the stroke. w: one width, or (start, end)."""
    ph = R.uniform(0, 9); s = 0; n = len(P) - 1
    for i, (a, b) in enumerate(zip(P, P[1:])):
        m = max(3, int(math.dist(a, b) / 1.5))
        for q in range(m + (i == n - 1)):
            x, y = a[0] + (b[0] - a[0]) * q / m + dx, a[1] + (b[1] - a[1]) * q / m + dy; s += math.dist(a, b) / m
            r = (w if not isinstance(w, tuple) else w[0] + (w[1] - w[0]) * (i + q / m) / n) / 2 * (1 + wob * math.sin(s * .035 + ph) + wob * .5 * math.sin(s * .11 + ph * 2)) * S
            d.ellipse([x * S - r, y * S - r, x * S + r, y * S + r], fill=col)


def blot(x, y, w, h, col, n=9, rough=.18):
    d.polygon(sc(smooth([(x + math.cos(a) * w / 2 * (1 + R.uniform(-rough, rough)), y + math.sin(a) * h / 2 * (1 + R.uniform(-rough, rough))) for a in (i * math.tau / n for i in range(n))], 8, True)), fill=col)


# ================================================================ the ground: two more mints laid over in long dabs
for _ in range(150): blot(R.uniform(90, 2310), R.uniform(80, 1420), R.uniform(70, 260), R.uniform(12, 38), R.choice((MINT2, MINT2, MINT3)))

# ================================================================ the mountains along the top, and the pass
def mountain(x, y, w, h):
    lean = R.uniform(-.06, .06); top = (x + lean * w, y - h); L, Q = (x - w / 2, y), (x + w / 2, y)
    left = [L] + [(L[0] + (top[0] - L[0]) * t, y + (top[1] - y) * (t + .05 * math.sin(t * 9 + x))) for t in (.2, .4, .6, .8)] + [top]
    right = [(top[0] + (Q[0] - top[0]) * t, top[1] + (y - top[1]) * (t - .05 * math.sin(t * 8 + x))) for t in (.2, .4, .6, .8)] + [Q]
    d.polygon(sc(left + right), fill=WHITE)
    ridge = [top] + [(top[0] + w * .05 * math.sin(i * 2.2 + x) + w * .015 * i, y - h * (1 - i / 6)) for i in range(1, 7)]
    d.polygon(sc(ridge + right[::-1]), fill=BLUE)
    for i in range(7):   # spurs in the light, gullies in the shade
        t = R.uniform(.22, .92); px, py = top[0] + (Q[0] - top[0]) * t * R.uniform(.3, .85), top[1] + h * t
        brush([(px, py), (px + w * .05, py + h * .10)], (h * .055, 2), R.choice((ICE, BLUE2)), .2)
    for i in range(6):
        t = R.uniform(.3, .92); px, py = top[0] + (L[0] - top[0]) * t * R.uniform(.15, .8), top[1] + h * t
        brush([(px, py), (px - w * .04, py + h * .12)], (h * .05, 2), ICE, .2)


for x, y, w, h in ((180, 230, 240, 110), (400, 215, 270, 100), (640, 225, 300, 118), (900, 220, 280, 105), (1140, 250, 300, 125), (300, 250, 240, 95), (530, 255, 270, 110), (780, 255, 260, 95), (1020, 275, 260, 110),
                   (1400, 300, 330, 160), (1660, 320, 340, 175), (2110, 320, 330, 170), (2280, 330, 260, 150), (1900, 300, 340, 170), (1280, 335, 260, 115), (1530, 385, 300, 140), (1760, 410, 290, 150), (2060, 405, 290, 150), (2230, 410, 270, 130)): mountain(x, y, w, h)
for x, y, w, h in ((560, 1420, 270, 190), (960, 1420, 280, 200), (700, 1440, 330, 250), (840, 1450, 250, 160)): mountain(x, y, w, h)

K, KX, KY = .567, 1385.0, 440.0
def town(P): return [(KX + (x - 690) * K, KY + (y - 170) * K) for x, y in P]


# ================================================================ water
river = smooth(town([(1652, 175), (1650, 300), (1610, 410), (1548, 520), (1560, 660), (1596, 790), (1584, 910), (1600, 1030), (1690, 1120), (1790, 1190)]))
lake2 = smooth(town([(1700, 1225), (1760, 1168), (1890, 1158), (1980, 1200), (1960, 1268), (1850, 1296), (1740, 1280)]), closed=True)
lake1 = smooth([(330, 560), (345, 440), (450, 385), (600, 400), (700, 440), (712, 520), (630, 575), (500, 565), (410, 610)], closed=True)
creek = smooth([(520, 1010), (560, 1000), (600, 985), (660, 960), (715, 945), (780, 925), (850, 930), (905, 905), (1000, 880), (1090, 850), (1120, 800)])
brush(creek, 15, BLUE2); brush(creek, 10, BLUE)
brush(river, (44, 52), BLUE2); brush(river, (34, 42), BLUE)
for L in (lake1, lake2):
    brush(L + L[:1], 13, BLUE2); d.polygon(sc(L), fill=BLUE)
brush(river, 6, ICE, .5, -8); brush(river[30:200], 3, BLUE2, .5, 9)
for x, y in ((420, 470), (520, 435), (490, 520), (610, 470), (600, 535), *town([(1790, 1212), (1880, 1200), (1890, 1250)])): brush(smooth([(x - 26, y), (x, y - 4), (x + 26, y + 1)], 8), 5, ICE, .4)
fx, fy = town([(1652, 175)])[0]
for sx in (-1, 1):
    for i in range(6): blot(fx + sx * (32 + i % 3 * 12), fy - 34 + i * 17, 42, 32, (BLUE2, NAVY, WHITE, ICE)[i % 4], 7)
brush([(fx, fy - 50), (fx, fy + 60)], 38, BLUE, .05)
for i in range(4): brush([(fx - 12 + i * 8, fy - 52 + i % 2 * 8), (fx - 12 + i * 8, fy + 50 + i % 3 * 6)], 5, WHITE, .3)   # the falls
for i in range(7): blot(fx - 24 + i * 8, fy + 60 + i % 3 * 4, 22, 13, WHITE)

# ================================================================ the lanes
square = smooth(town([(1712, 742), (1840, 728), (1978, 742), (1996, 830), (1978, 916), (1840, 928), (1712, 916), (1698, 830)]), closed=True)
drive = smooth([(222, 1098), (300, 1140), (395, 1120), (440, 1025), (415, 915), (460, 805), (570, 755), (665, 800), (700, 905), (735, 1010), (830, 1070), (940, 1030), (985, 915), (965, 790), (1035, 690), (1160, 685), (1235, 760), (1310, 838), (1390, 848)])
street = smooth(town([(690, 892), (900, 896), (1100, 894), (1300, 892), (1460, 888), (1584, 872), (1704, 860)]))
main = drive + street
VILL, PASS_ = [(520, 768), (580, 700), (690, 690), (770, 630), (760, 560)], [(800, 1056), (745, 1120), (850, 1155), (745, 1205), (800, 1255)]
lanes = {"maple": [(1246, 890), (1236, 760), (1244, 640), (1310, 545), (1430, 505), (1556, 500), (1660, 520), (1704, 610), (1716, 745)], "falls": [(1664, 522), (1690, 440), (1730, 370)], "church": [(1994, 800), (2090, 780), (2160, 690), (2182, 560)],
         "lake": [(1846, 926), (1850, 1010), (1848, 1090)], "shore": [(1850, 1020), (1960, 1040), (2080, 1110), (2150, 1170)]}
# the carnival's road leaves the drive's left after the pass's, the Birch Hill road its right after that: past the syrup mill to the mine
FAIR, BIRCH = [(1100, 684), (1118, 640), (1180, 612), (1262, 594), (1335, 548), (1374, 466)], [(1236, 762), (1214, 850), (1186, 935), (1200, 1000), (1160, 1060), (1112, 1090)]
lanes = {k: smooth(town(v)) for k, v in lanes.items()} | {"village": smooth(VILL), "pass": smooth(PASS_), "fair": smooth(FAIR), "birch": smooth(BIRCH)}
for P in lanes.values(): brush(P, 21, MINT3, .08, 2, 3)
brush(main, 34, MINT3, .06, 2, 4); brush(square + square[:1], 28, MINT3, .06, 2, 4)
run = smooth([(180, 1112), (130, 1165), (215, 1200), (120, 1245), (190, 1290), (150, 1330)]); brush(run, 20, BLUE2, .1); brush(run, 14, ICE, .1); brush(run, 4, WHITE, .5)
for P in lanes.values(): brush(P, 18, LANE, .1)
brush(main, 31, LANE, .06); brush(square + square[:1], 25, LANE, .06)
cx, cy = town([(1850, 1088)])[0]; d.ellipse([(cx - 21) * S, (cy - 14) * S, (cx + 21) * S, (cy + 14) * S], fill=LANE)
for a, b in (((701, 925), (695, 948)), ((735, 912), (730, 938)), ((966, 868), (964, 894)), ((1006, 862), (1004, 888))): brush([a, b], 6, "#8A5038")   # the timber bridges over the creek
for a, b in (((1532, 842), (1632, 836)), ((1532, 906), (1632, 900))): brush(town([a, b]), 6, "#8A5038")
for a, b in (((1520, 484), (1600, 480)), ((1520, 526), (1600, 526))): brush(town([a, b]), 6, RED)

# ================================================================ the places: (key, middle of the foot, width, name, the name's middle)
TOWN = [("arcade", (822, 806)), ("bakery", (1022, 806)), ("cafe", (1158, 806)), ("post", (1338, 806)), ("hardware", (1484, 806)), ("gas", (840, 1080)), ("grocery", (1070, 1080)), ("diner", (1270, 1080)), ("records", (1742, 1070)),
        ("townhall", (1862, 690)), ("library", (2084, 692)), ("church", (2170, 530)), ("inn", (2134, 985)), ("icecream", (2180, 1160)), ("mill", (1452, 436)), ("boathouse", (2056, 1322)), ("house01", (1112, 640)), ("house02", (1110, 480)), ("house03", (1290, 450)),
        ("house04", (1390, 655)), ("house08", (1812, 345)), ("house09", (1960, 385)), ("house12", (930, 520)), ("house15", (1490, 1062)), ("cocoa", (1905, 885)), ("house14", (930, 660))]
SPOTS = [("home", (212, 1076), "Home", (222, 940)), ("sled", (172, 1346), "Sled Run", (292, 1326)), ("cotb", (742, 548), "", 0), ("cota", (822, 520), "", 0), ("cotd", (838, 622), "Fishing Village", (985, 528)), ("trawler", (505, 492), "", 0),
         ("bench", (560, 728), "Lookout", (505, 662)), ("hut", (806, 1290), "High Pass", (820, 1306)), ("tower", (900, 1300), "", 0), ("wheel", (1264, 540), "", 0), ("carousel", (1204, 584), "", 0), ("stand", (1204, 498), "", 0), ("splash", (1324, 524), "Carnival", (1290, 630)),
         ("balloon0", (1350, 432), "", 0), ("balloon1", (1428, 400), "", 0), ("balloon2", (1456, 488), "Balloon Field", (1512, 508)),
         ("syrup", (1282, 968), "Syrup Mill", (1330, 978)), ("minetower", (1078, 1112), "", 0), ("mineshop", (1010, 1118), "", 0), ("minecab", (962, 1092), "", 0), ("den", (1150, 1128), "Crystal Mine", (1082, 1142)), ("car", (430, 1040), "", 0)] + [(k, town([f])[0], "", 0) for k, f in TOWN]
SPOTS = [(k, f, *size(k), t, n) for k, f, t, n in SPOTS]
F = lambda n, f="segoeprb.ttf": ImageFont.truetype("C:/Windows/Fonts/" + f, n)
NAME = 46

# ================================================================ the pines: hundreds, small, thick at the edges and thinning to the lanes
busy = [(p, 19) for P in list(lanes.values()) + [square] for p in P[::6]] + [(p, 20) for p in run[::4]] + [(p, 26) for p in main[::6]] + [(p, 32) for p in river[::6]] + [(p, 15) for p in creek[::5]]
rects = [(x - w * .52, y - h * .94, x + w * .54, y + 14) for k, (x, y), w, h, _, _ in SPOTS] + [(n[0] - len(t) * 14 - 8, n[1] - 16, n[0] + len(t) * 14 + 8, n[1] + 46) for _, _, _, _, t, n in SPOTS if t]
GLADE = (1660, 1290, 480, 172)   # the title's clearing: middle and half-size
PLAZA = town([(1716, 735), (1980, 912)]); rects += [(*PLAZA[0], *PLAZA[1]), (2140, 1262, 2290, 1400)]
inlake = Image.new("1", (W, H)); q = ImageDraw.Draw(inlake); [q.polygon(L, fill=1) or q.line(L + L[:1], fill=1, width=26) for L in (lake1, lake2)]


def pine(x, y, h):
    w = h * .62; brush([(x + 2, y + 1), (x + h * .55, y + h * .10)], (h * .22, 3), BLUE, .1)   # its shadow on the snow
    d.rectangle([(x - 1.6) * S, (y - 3) * S, (x + 1.6) * S, (y + 3) * S], fill=NAVY); c, k = R.choice(((PINE, PINE2), (PINE, PINE2), (PINE3, PINE), (PINE2, NAVY)))
    for i in range(3):
        b, t, r = y - h * .27 * i, y - h * (.52 + .24 * i), w / 2 * (1 - .27 * i); j = lambda a=1.4: R.uniform(-a, a)
        d.polygon(sc([(x + j(1), t), (x + r + j(), b + j()), (x + r * .3, b - 2 + j()), (x - r * .3, b + 1 + j()), (x - r + j(), b + j())]), fill=c)
        d.polygon(sc([(x, t + 1), (x + r + j(1), b), (x + r * .25, b - 1), (x + r * .15, (t + b) / 2)]), fill=k)
    if h > 26 and R.random() < .55:
        for i in range(3): px, py = x - w * R.uniform(.02, .26), y - h * (.18 + i * .25); brush([(px, py), (px - 4, py + 4)], (4.5, 2), WHITE, .2)


spots = []
for _ in range(120000):
    x, y = R.uniform(112, 2288), R.uniform(256, 1402); h = M * R.triangular(2.9, 6.0, 4.3); cy = y - h * .4   # young ones to full grown
    edge = min(x - 104, 2296 - x, 1404 - y, y - 240) / 150
    if R.random() > (.95 if edge < 1 else .62 + .35 * math.sin(x * .011 + 1) * math.sin(y * .014)): continue
    if any(a < x + 8 and x - 8 < c and b < y and y - h * .8 < e for a, b, c, e in rects) or inlake.getpixel((int(x), int(cy))) or inlake.getpixel((int(x), min(H - 1, int(y)))): continue
    if any(abs(x - p[0]) < r + 4 and math.hypot(x - p[0], cy - p[1]) < r for p, r in busy) or any(abs(x - a) < (h + e) * .30 and abs(y - b) < (h + e) * .19 for a, b, e in spots): continue
    if abs((x - GLADE[0]) / GLADE[2]) ** 3 + abs((y - GLADE[1]) / GLADE[3]) ** 3 < 1 + .16 * math.sin(x * .031) + .12 * math.sin(x * .013 + y * .02): continue
    if abs(x - fx) < 46 and fy - 90 < y < fy + 125: continue
    if y < 246 + 165 / (1 + math.exp((1225 - x) / 26)) + 12 * math.sin(x * .045) or y > 1210 and 440 < x < 1090 and R.random() < .6: continue
    spots.append((x, y, h))
    if len(spots) > 2300: break
things = [(y, None, x, h) for x, y, h in spots] + [(town([(0, 849)])[0][1], None, town([(1790, 0)])[0][0], 62), (1402, None, 0, 0)] + [(f[1], k, f[0], w) for k, f, w, _, _, _ in SPOTS]
for y, k, x, w in sorted(things, key=lambda t: t[0]):
    if k is None: w and pine(x, y, w); continue
    im = building(k, w); a = im.getchannel("A"); x0, y0 = round(x * S - im.width / 2), round(y * S - im.height)
    if k in ("balloon0", "balloon1"): g.paste(im.convert("RGB"), (x0, y0), a); continue   # up in the air: no shadow at their feet
    sh = a.resize((im.width, max(1, im.height // 3))).transform((im.width + 50, max(1, im.height // 3)), Image.AFFINE, (1, 50 / max(1, im.height // 3), -50, 0, 1, 0))   # laid down on the snow
    g.paste(Image.new("RGB", sh.size, BLUE), (x0, y0 + im.height - sh.height), sh.point(lambda v: 255 if v > 120 else 0)); g.paste(im.convert("RGB"), (x0, y0), a)

# ================================================================ lettering
def letters(s, x, y, size, col, font, halo=None, turn=0.0, squash=1.0):
    f = F(size * S, font); w, h = int(f.getlength(s)) + size * S, size * S * 2; m = Image.new("L", (w, h)); ImageDraw.Draw(m).text((w / 2, h / 2), s, 255, f, "mm", stroke_width=0)
    if turn: m = m.rotate(turn, Image.BICUBIC, expand=True)
    at = (round(x * S - m.width / 2), round(y * S - m.height / 2))
    if halo: g.paste(Image.new("RGB", m.size, halo[0]), at, m.filter(ImageFilter.MaxFilter(halo[1])).filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 110 else 0))
    g.paste(Image.new("RGB", m.size, col), at, m)


for k, _, _, _, t, n in SPOTS:
    if t: letters(t, n[0], n[1] + 9, NAME + (10 if k == "home" else 0), RED if k == "home" else NAVY, "segoeprb.ttf", (MINT2, 13))


def script(s, x, y, size, col, turn=3):
    """Our signature lettering (signature.py), its left end at x and its baseline at y, on a paler halo."""
    m, (x0, y0) = signature(s, size * S); pad = Image.new("L", (m.width + 60, m.height + 60)); pad.paste(m, (30, 30)); pad = pad.rotate(turn, Image.BICUBIC, center=(x0 + 30, y0 + 30)); at = (round(x * S - x0) - 30, round(y * S - y0) - 30)
    g.paste(Image.new("RGB", pad.size, MINT2), at, pad.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 110 else 0)); g.paste(Image.new("RGB", pad.size, col), at, pad)


script("Welcome to", 1262, 1200, 24, NAVY)
script("Maplewood Falls", 1285, 1328, 45, RED)

cx, cy = 2218, 1332   # the compass
for r, c in ((52, RED), (47, LANE), (39, RED), (36, LANE)): d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=c)
for i in range(16):
    a = i * math.tau / 16; r = (48, 14, 28, 14)[i % 4]
    if r > 14:
        for s, c in ((-1, RED), (1, NAVY)): d.polygon(sc([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r), (cx + math.cos(a + s * .5) * 11, cy + math.sin(a + s * .5) * 11)]), fill=c)

# ================================================================ off the press: ragged edge, dry ink, paper tooth
rr = np.random.default_rng(4)


def press(im, box, folds, name, border=PAPER):
    h, w = im.shape[:2]
    def noise(n): return np.array(Image.fromarray((rr.random((h // n + 2, w // n + 2)) * 255).astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255
    yy, xx = np.mgrid[0:h, 0:w]; rag = (noise(7) - .5) * 9 + (noise(40) - .5) * 8
    ink = np.minimum.reduce([np.minimum.reduce([xx - b[0], b[2] - xx, yy - b[1], b[3] - yy]) * -1 for b in box]) * -1 + rag > 0
    dry = (noise(2) * .6 + noise(5) * .4 > .80) & (noise(60) > .42); paper = rgb(border) + (noise(2)[..., None] - .5) * 9
    im = im + (noise(2)[..., None] - .5) * 13; im = np.where(dry[..., None], im * .72 + paper * .28, im); im = np.where(ink[..., None], im, paper)
    fold = np.maximum.reduce([np.exp(-((xx - x) / 2.2) ** 2) for x in (480, 960, 1440, 1920)] + [np.exp(-((yy - y) / 2.2) ** 2) for y in folds])   # creases, rubbed pale
    fold = (fold * (.15 + .35 * np.clip(noise(9), 0, 1)))[..., None]; im = im * (1 - fold) + 250 * fold
    Image.fromarray(np.clip(im, 0, 255).astype("uint8")).save(OUT + "/" + name)


os.makedirs(OUT, exist_ok=True)
press(np.array(g.crop([v * S for v in CROP]).resize((W, H), Image.LANCZOS), float), [BOX], [750], "tourist_map.png"); print(len(spots), "pines")

# ================================================================ the backs of the lower panels, the way up you see them folded: pines on four, the cover on the last
g = Image.new("RGB", (W * S, 750 * S), PINE2); d = ImageDraw.Draw(g); H = 750
for i in range(420): blot(R.uniform(0, W), R.uniform(0, 750), R.uniform(40, 150), R.uniform(8, 24), R.choice((PINE2, PINE, PINE2, "#124F57")))
for j in range(9):
    for i in range(29):
        x, y = 30 + i * 84 + j % 2 * 42, 50 + j * 84
        for k in range(3): a = k * math.pi / 3; brush([(x - math.cos(a) * 13, y - math.sin(a) * 13), (x + math.cos(a) * 13, y + math.sin(a) * 13)], 4, MINT if (i + j) % 3 else ICE, .2)
X = 1920; pines_side = g.crop((0, 0, X * S, 750 * S))
d.rectangle([(X + 28) * S, 28 * S, (X + 452) * S, 722 * S], fill=MINT)
for _ in range(26): blot(X + R.uniform(40, 440), R.uniform(40, 710), R.uniform(70, 200), R.uniform(10, 26), R.choice((MINT2, MINT3)))
for x, y, w, h in ((90, 420, 250, 150), (390, 420, 260, 165), (240, 440, 330, 230)): mountain(X + x, y, w, h)
brush(smooth([(X + 250, 560), (X + 300, 610), (X + 210, 660), (X + 260, 730)]), (22, 66), LANE)
M = 15.0; stand = [(X + x, y, h) for x, y, h in ((50, 470, 64), (92, 452, 56), (130, 474, 70), (330, 458, 58), (372, 470, 70), (414, 456, 60), (446, 480, 66), (62, 560, 80), (104, 610, 88), (396, 570, 84), (436, 625, 92), (64, 690, 96), (360, 690, 90), (140, 700, 84), (420, 712, 88))]
for y, k, x, h in sorted([(y, None, x, h) for x, y, h in stand] + [(580, "home", X + 240, 0)], key=lambda t: t[0]):
    if k is None: pine(x, y, h); continue
    im = building(k, 214); a = im.getchannel("A"); g.paste(im.convert("RGB"), (round(x * S - im.width / 2), y * S - im.height), a)
def cover(): script("Welcome to", X + 78, 100, 18, NAVY); script("Maplewood", X + 92, 176, 29, RED); script("Falls", X + 210, 250, 29, RED)
cover()
g.paste(pines_side, (0, 0))
for q in ((X, 0, W, 28), (X, 722, W, 750), (X, 0, X + 28, 750), (X + 452, 0, W, 750)): d.rectangle([v * S for v in q], fill=PAPER)
press(np.array(g.resize((W, 750), Image.LANCZOS), float), [(-50, -50, W + 50, 800)], [], "tourist_map_back.png")

# ================================================================ where things are on the sheet (0..1), for the pin (scripts/tourist_map.gd)
uv = lambda P: [[round((x - CROP[0]) / (CROP[2] - CROP[0]), 4), round((y - CROP[1]) / (CROP[3] - CROP[1]), 4)] for x, y in P]
KEYS = {"diner": "Diner", "cafe": "Cafe", "bakery": "Bakery", "post": "Post", "grocery": "Grocery", "hardware": "Hardware", "records": "Records", "inn": "Inn", "library": "Library", "icecream": "IceCream", "townhall": "TownHall", "arcade": "Arcade", "church": "Church", "gas": "Gas"}
# the same two roads in the world, x and z (build_road.py SPUR_DEF, whose points the game's model does not carry), and the lots' middles on the sheet
FAIR_AT = [(17, 353), (30, 338), (58, 328), (74, 324), (112, 332), (140, 364), (143, 404), (148, 442), (152, 456)]
BIRCH_AT = [(68, 370), (65, 391), (74, 428), (48, 470), (14, 477), (-45, 490), (-125, 499), (-176, 506)]
LOTS = {"carnival": (1262, 560), "balloons": (1420, 470), "syrup": (1282, 972), "mine": (1078, 1116)}
street_x = {-50: (690, 892), -33: (840, 894), -10: (1100, 894), 13: (1338, 892), 23: (1484, 886), 34: (1584, 872), 48: (1704, 860)}   # metres along the street: where that is drawn
json.dump({"home": uv([(212, 1088)])[0], "lake": uv([(500, 500)])[0], "square": uv(town([(1840, 830)]))[0], "drive": uv(drive[::4]), "village": uv(smooth(VILL)[::4]), "pass": uv(smooth(PASS_)[::4]), "fair": uv(lanes["fair"][::4]), "birch": uv(lanes["birch"][::4]), "fair_at": FAIR_AT, "birch_at": BIRCH_AT, "lots": {k: uv([p])[0] for k, p in LOTS.items()}, "sled": uv(run[::4]),
           "street": [[k, *uv(town([v]))[0]] for k, v in street_x.items()], "places": {KEYS.get(k, "home_" + k): uv(town([(x, y + 14)]))[0] for k, (x, y) in TOWN if k in KEYS or k in ("house01", "house02", "house03", "house04", "house08", "house09", "house15")}},
          open(OUT + "/tourist_map.json", "w"))
