"""
The keeper's fold-out tourist map (scripts/tourist_map.gd): python tools/bake_tourist_map.py <sprites> [out dir], from godot/ (Pillow, numpy).
One picture in the manner of a screen print: a dozen flat inks, no outlines, dense little pines, cream lanes, lettering by hand.
Everything stands where it does in the game (at()): the town to scale, the country round it at about half that.
The roads and the lake outside town are the game's own too, from assets/models/mountain_road.glb, blender/build_road.py and sledcourse.json.
The town is the game's own: its roads and river from blender/town_map.py, its shops and houses from data/town_layout.json. Bake again when they change.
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


def size(key, M=M):
    b = Image.open(os.path.join(SPR, key + "_c.png")).getbbox(); w = TINY.get(key) or (b[2] - b[0]) / SIZES[key] * M
    return round(w), round(w * (b[3] - b[1]) / (b[2] - b[0]))


def building(key, width):
    """A building in the print's inks: every patch the nearest one, its shaded side the darker, small detail cut away like a stencil's."""
    c, l = (Image.open(os.path.join(SPR, key + t)).convert("RGBA") for t in ("_c.png", "_l.png"))
    bb = c.getbbox(); c, l = c.crop(bb), l.crop(bb); w = width * S; h = round(c.height * w / c.width)
    if key == "home": ImageDraw.Draw(c).rectangle([c.width * 41 // 100, c.height * 54 // 100, c.width * 58 // 100, c.height * 65 // 100], fill="#EEF1FA")   # the bare patch in its roof's snow: a blotch at this size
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

# ================================================================ the town, as the game builds it
K, KX, KY = 4.25, 1441.0, 800.0   # map pixels a metre, and where the middle of the street is
MT = 4.7                          # its buildings' scale: a little small for the sheet, or they would stand on each other
def town(P): return [(KX + x * K, KY + z * K) for x, z in P]


HX = 185.0                        # the cabin's place across the sheet; from there to the edge of town the country is drawn smaller
def at(x, z, dx=0, dy=0):
    """Anywhere in the world (Godot x, z) on the sheet. East is up in the world's x: the town stands a quarter turned (mountain_road.gd town_at)."""
    edge = KX - 50 * K; return (HX + z * (edge - HX) / 515.2 if z < 515.2 else edge + (z - 515.2) * K) + dx, KY - (x - 98) * (3.0 if x > 98 else 1.78) + dy


def nodes(kind):
    """The road model's own marks along a road, in order."""
    b = open("assets/models/mountain_road.glb", "rb").read(); N = json.loads(b[20:20 + int.from_bytes(b[12:16], "little")])["nodes"]
    P = sorted((int(n["name"].split("_")[1]), n["translation"]) for n in N if n.get("name", "").startswith(kind + "_")); return [at(t[0], t[2]) for _, t in P]




BL_ = "../cabin-keeper/blender/"; sys.path.insert(0, BL_)
from town_map_ridge import RIVER
src = open(BL_ + "town_map.py", encoding="utf8").read(); plan = {"np": np, "math": math, "SPK": 5.2}
exec(src[src.index("def catmull("):src.index("ALLR0, ALLR")], plan)   # only its plan: the roads' lines
src = open(BL_ + "build_road.py", encoding="utf8").read(); valley = {"np": np, "math": math}
exec(src[src.index("BASIN, FLOOR, BASIN_R ="):src.index("def lake_d(")], valley)   # only the lake's shore
SLED = json.load(open("assets/models/sledcourse.json"))
LAY = json.load(open("data/town_layout.json", encoding="utf8"))


# ================================================================ water
river = town(RIVER[::2])
lake2 = smooth(town([(55 + math.cos(a) * 12 * w, 30.5 + math.sin(a) * 8 * w) for a, w in ((i * math.tau / 9, (1, 1.08, .96)[i % 3]) for i in range(9))]), closed=True)
lake1 = [at(x, z) for x, z in valley["SHORE"][::12]]
creek = smooth([at(x, 288 + 2.5 * math.sin(x * .07) + 1.5 * math.sin(x * .19)) for x in range(-96, 150, 12)])   # from the mountain's foot, under the road
brush(creek, (15, 4), BLUE2); brush(creek, (10, 1), BLUE)
brush(river, (30, 34), BLUE2); brush(river, (22, 26), BLUE)
for L in (lake1, lake2):
    brush(L + L[:1], 13, BLUE2); d.polygon(sc(L), fill=BLUE)
brush(river, 4, ICE, .5, -5)
for x, y in (at(92, 172), at(70, 158), at(66, 178), at(78, 122), *town([(51, 28), (59, 32)])): brush(smooth([(x - 26, y), (x, y - 4), (x + 26, y + 1)], 8), 5, ICE, .4)
fx, fy = river[0]
for sx in (-1, 1):
    for i in range(6): blot(fx + sx * (32 + i % 3 * 12), fy - 34 + i * 17, 42, 32, (BLUE2, NAVY, WHITE, ICE)[i % 4], 7)
brush([(fx, fy - 50), (fx, fy + 60)], 38, BLUE, .05)
for i in range(4): brush([(fx - 12 + i * 8, fy - 52 + i % 2 * 8), (fx - 12 + i * 8, fy + 50 + i % 3 * 6)], 5, WHITE, .3)   # the falls
for i in range(7): blot(fx - 24 + i * 8, fy + 60 + i % 3 * 4, 22, 13, WHITE)

# ================================================================ the lanes
road = {k: town(plan[k].P) for k in ("MAIN", "MAPLE", "FALLS", "CHURCH", "LAKE", "SHORE", "RING", "LOOP", "EMAIN", "CEDAR", "CRES", "CROSS", "MILL", "QUARRY", "LANE_S", "PINE", "BULB_M", "BULB_H")}
square = road.pop("RING")
drive = nodes("RoadPt"); drive = [p for p in drive if p[0] < town([(-50, 0)])[0][0] - 3] + town([(-50, 0)])
street = town([(x, 0) for x in range(-50, 21, 5)]) + road.pop("MAIN")
main = drive + street
# the same three roads build_road.py SPUR_DEF has and the game's model carries no marks for: the carnival's leaves the drive's left, the Birch Hill road its right
# (past the syrup mill to the mine), and the way to the ski hill the first bend's right
FAIR_AT = [(17, 353), (30, 338), (58, 328), (74, 324), (112, 332), (140, 364), (143, 404), (148, 442), (152, 456)]
BIRCH_AT = [(68, 370), (65, 391), (74, 428), (48, 470), (14, 477), (-45, 490), (-125, 499), (-176, 506)]
SKI_AT = [(8, 162), (-5, 158), (-19, 154), (-24, 142), (-33, 129), (-46, 120), (-60, 121), (-72, 128), (-91, 140), (-97, 146)]
SLOPE_AT = [(-118, 162), (-203, 291)]   # the ski lift, foot to top (ski_line.gd)
def way(P): return smooth([at(*q) for q in P])
def on_hill(u, side=0.0): (ax, ay), (bx, by) = (at(*q) for q in SLOPE_AT); return bx + (ax - bx) * u, by + (ay - by) * u + side   # 0 its top, 1 the lodge's door
piste = smooth([on_hill(0, 6), on_hill(.2, 20), on_hill(.42, 16), on_hill(.62, 40), on_hill(.82, 24), on_hill(1.02, 16)])
lanes = {"ski": way(SKI_AT), "village": nodes("LanePt"), "pass": nodes("PassPt"), "fair": way(FAIR_AT), "birch": way(BIRCH_AT)}
hill = [on_hill(0, 14), on_hill(1, 14)]; brush(hill, (34, 112), BLUE2, .12, 3, 5); brush(hill, (30, 108), WHITE, .12); brush([(x - 12, y + 30) for x, y in hill], (6, 28), ICE, .3)
for k, P in lanes.items(): brush(P, 16 if k == "village" else 21, MINT3, .08, 2, 3)
for P in road.values(): brush(P, 17, MINT3, .06, 2, 3)
brush(drive, 34, MINT3, .06, 2, 4); brush(street, 26, MINT3, .05, 2, 3); brush(square, 19, MINT3, .05, 2, 3)
run = [at(x, z) for x, z in zip(SLED["x"], SLED["z"])]; brush(run, 20, BLUE2, .1); brush(run, 14, ICE, .1); brush(run, 4, WHITE, .5)
for k, P in lanes.items(): brush(P, 13 if k == "village" else 18, LANE, .1)
brush(smooth([lanes["village"][-1], at(112, 184), at(114, 165), at(114, 144)]), 11, LANE, .1)   # the village's own street
brush(piste, (12, 27), ICE, .12, 2, 2); brush(piste, (8, 21), WHITE, .12); brush(piste, 2.5, BLUE, .3, -3)   # groomed, one ski track down it
for P in road.values(): brush(P, 14, LANE, .06)
brush(drive, (31, 24), LANE, .06); brush(street, 23, LANE, .05); brush(square, 16, LANE, .05)
i = min(range(len(drive)), key=lambda i: min(math.dist(drive[i], q) for q in creek)); (ax, ay), (bx, by), (x, y) = drive[i - 3], drive[i + 3], drive[i]; n = math.dist((ax, ay), (bx, by)); u, v = (bx - ax) / n, (by - ay) / n
for q in (-16, 16): brush([(x - u * 15 - v * q, y - v * 15 + u * q), (x + u * 15 - v * q, y + v * 15 + u * q)], 6, "#8A5038")   # the timber bridge over the creek
for P, col in ((street, "#8A5038"), (road["MAPLE"], RED)):   # the town's two bridges, where its roads meet the river
    i, j = min(((i, j) for i in range(1, len(P) - 1) for j in range(len(river))), key=lambda q: math.dist(P[q[0]], river[q[1]])); (ax, ay), (bx, by), (x, y) = P[i - 1], P[i + 1], P[i]; n = math.dist((ax, ay), (bx, by)); u, v = (bx - ax) / n, (by - ay) / n
    for q in (-13, 13): brush([(x - u * 21 - v * q, y - v * 21 + u * q), (x + u * 21 - v * q, y + v * 21 + u * q)], 5, col)

# ================================================================ the places: (key, middle of the foot, width, name, the name's middle)
KEYS = {"diner": "Diner", "cafe": "Cafe", "bakery": "Bakery", "post": "Post", "grocery": "Grocery", "hardware": "Hardware", "records": "Records", "inn": "Inn", "library": "Library", "icecream": "IceCream", "townhall": "TownHall", "arcade": "Arcade", "church": "Church", "gas": "Gas",
        "clothing": "Clothing", "cinema": "Cinema", "pets": "Pets", "police": "Police", "fire": "Fire", "burger": "Burger", "pizza": "Pizza", "doctor": "Doctor", "music": "Music"}
DEEP = {"townhall": 16, "church": 20, "arcade": 16, "gas": 12, "library": 14}   # a shop's place is its front door's step: how far back the building goes, m


def homes():
    """The empty lots' houses, each the design scripts/town_lots.gd picks: the one that fits whose nearest twin is farthest off."""
    B = LAY["buildings"]; kinds = [b for b in B if b["key"].startswith("house")]; stand = [(b["key"], b["x"], b["z"]) for b in kinds]
    for b in B:
        if b["key"].startswith("lot"):
            fit = [k for k in kinds if k["w"] <= b["w"] + .5 and k["d"] + k["porch"] <= b["d"] + .5]
            k = max(fit, key=lambda k: min(math.dist((b["x"], b["z"]), q[1:]) for q in stand if q[0] == k["key"])); stand.append((k["key"], b["x"], b["z"]))
    return stand


TOWN = [(k, b["x"], b["z"]) for b in LAY["buildings"] for k in [b["key"]] if k in ("mill", "boathouse")] + homes()
for k, n in KEYS.items(): q = LAY["place"][n]; d_ = DEEP.get(k, 10) / 2; TOWN.append((k, q["x"] - math.sin(q["yaw"]) * d_, q["z"] - math.cos(q["yaw"]) * d_))
TOWN += [("cocoa", LAY["props"]["Stall_cocoa"][0][0], -LAY["props"]["Stall_cocoa"][0][1])]
lines = [(p, 9) for P in list(road.values()) + [square] for p in P[::2]] + [(p, 13) for p in street[::2]] + [(p, 14) for p in river[::2]] + [(p, 5) for p in lake2[::4]]


def apart(T):
    """Nudges the buildings off each other and off the roads, and no farther than that needs: [key, its foot's middle]."""
    B = [[k, *size(k, MT), *town([(x, z)])[0]] for k, x, z in T]; home = [(b[3], b[4]) for b in B]
    for step in range(400):
        for i, a in enumerate(B):
            for b in B[i + 1:]:
                dx, dy = b[3] - a[3], b[4] - a[4]; ox, oy = (a[1] + b[1]) * .43 - abs(dx), (a[2] + b[2]) * .36 - abs(dy)
                if ox > 0 and oy > 0:
                    if ox < oy: q = math.copysign(ox * .25, dx or 1); a[3] -= q; b[3] += q
                    else: q = math.copysign(oy * .25, dy or 1); a[4] -= q; b[4] += q
            if a[0] in ("boathouse", "cocoa"): continue
            for (x, y), w in lines:
                dx, dy = a[3] - x, a[4] - y; ox, oy = a[1] * .40 + w - abs(dx), a[2] * .34 + w - abs(dy)
                if ox > 0 and oy > 0:
                    if ox < oy: a[3] += math.copysign(ox * .2, dx)
                    else: a[4] += math.copysign(oy * .2, dy)
        for a, h in zip(B, home): a[3] += (h[0] - a[3]) * .03; a[4] += (h[1] - a[4]) * .03
    far = sorted(((round(math.dist((b[3], b[4]), h)), b[0]) for b, h in zip(B, home)), reverse=True); print("moved most, px:", far[:8])
    return [(b[0], (b[3], b[4] + b[2] / 2)) for b in B]


TOWN = apart(TOWN)
f_, b_, m_ = at(187, 378), at(180, 465), at(-205, 503)   # the carnival, the balloon field, the mine
off = lambda p, dx, dy: (p[0] + dx, p[1] + dy)
SPOTS = [("home", at(0, 0, 0, 26), "Home", at(0, 0, 12, -112)), ("car", at(-14, 58), "", 0), ("sled", at(-98, 466, 0, 10), "Sled Run", (1035, 935)), ("cotb", at(124, 140), "", 0), ("cotd", at(127, 165), "Fishing Village", at(127, 165, 0, -112)), ("cota", at(122, 193), "", 0),
         ("trawler", at(72, 152), "", 0), ("bench", at(37, 184), "Lookout", (575, 996)), ("hut", at(-181, 294, 0, 6), "High Pass", (1024, 1240)), ("tower", at(-188, 337), "", 0),
         ("lodge", at(-110, 146, -14, 34), "Ski Hill", (432, 1222)), ("wheel", off(f_, 2, -4), "", 0), ("carousel", off(f_, -58, 40), "", 0), ("stand", off(f_, -58, -46), "", 0), ("splash", off(f_, 62, -20), "Carnival", off(f_, -50, 74)),
         ("balloon0", off(b_, -46, -38), "", 0), ("balloon1", off(b_, 24, -70), "", 0), ("balloon2", off(b_, 56, 18), "Balloon Field", off(b_, 74, 36)), ("farm", at(90, 451, 4, 26), "", 0), ("barn", at(121, 442, 0, 14), "", 0),
         ("syrup", at(27, 497, 6, 28), "Syrup Mill", (1290, 990)), ("minetower", off(m_, -6, 0), "", 0), ("mineshop", off(m_, -74, 6), "", 0), ("minecab", off(m_, -122, -20), "", 0), ("den", off(m_, 66, 16), "Crystal Mine", off(m_, -2, 22)),
         ("station", town([(179, -71)])[0], "Station", town([(174, -68)])[0])] + [(k, f, "", 0) for k, f in TOWN]
SPOTS = [(k, f, *size(k, MT if k == "station" or i >= len(SPOTS) - len(TOWN) else M), t, n) for i, (k, f, t, n) in enumerate(SPOTS)]
F = lambda n, f="segoeprb.ttf": ImageFont.truetype("C:/Windows/Fonts/" + f, n)
NAME = 46

# ================================================================ the pines: hundreds, small, thick at the edges and thinning to the lanes
busy = [(p, 19) for P in lanes.values() for p in P[::6]] + [(p, 15) for P in list(road.values()) + [square] for p in P[::2]] + [(p, 20) for p in run[::4]] + [(p, 26) for p in drive[::6]] + [(p, 20) for p in street[::2]] + [(p, 22) for p in river[::2]] + [(p, 15) for p in creek[::5]]
busy += [(p, 24) for p in piste[::4]] + [(p, 50) for p in smooth(hill)]
rects = [(x - w * .52, y - h * .94, x + w * .54, y + 14) for k, (x, y), w, h, _, _ in SPOTS] + [(n[0] - len(t) * 14 - 8, n[1] - 16, n[0] + len(t) * 14 + 8, n[1] + 46) for _, _, _, _, t, n in SPOTS if t]
GLADE = (560, 340, 330, 92)   # the title's clearing: middle and half-size
PLAZA = town([(53, -26), (75, -9)]); rects += [(*PLAZA[0], *PLAZA[1]), (2150, 1270, 2290, 1400)]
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
things = [(y, None, x, h) for x, y, h in spots] + [(town([(0, -16)])[0][1], None, town([(69, 0)])[0][0], 44), (1402, None, 0, 0)] + [(f[1], k, f[0], w) for k, f, w, _, _, _ in SPOTS]
for y, k, x, w in sorted(things, key=lambda t: t[0]):
    if k is None: w and pine(x, y, w); continue
    im = building(k, w); a = im.getchannel("A"); x0, y0 = round(x * S - im.width / 2), round(y * S - im.height)
    if k in ("balloon0", "balloon1"): g.paste(im.convert("RGB"), (x0, y0), a); continue   # up in the air: no shadow at their feet
    sh = a.resize((im.width, max(1, im.height // 3))).transform((im.width + 50, max(1, im.height // 3)), Image.AFFINE, (1, 50 / max(1, im.height // 3), -50, 0, 1, 0))   # laid down on the snow
    g.paste(Image.new("RGB", sh.size, BLUE), (x0, y0 + im.height - sh.height), sh.point(lambda v: 255 if v > 120 else 0)); g.paste(im.convert("RGB"), (x0, y0), a)

# the ski lift, over everything on its hill: towers, the cable, chairs
lift = [on_hill(u, -4) for u in (.06, .36, .66, .96)]
for x, y in lift: im = building("skitower", size("skitower")[0]); g.paste(im.convert("RGB"), (round(x * S - im.width / 2), round(y * S - im.height)), im.getchannel("A"))
up_ = size("skitower")[1] - 4; wire = [(x, y - up_) for x, y in lift]; d.line(sc(wire), fill=NAVY, width=3)
for i, (a, b) in enumerate(zip(wire, wire[1:])):
    im = building("chair", size("chair")[0]); g.paste(im.convert("RGB"), (round((a[0] + b[0]) / 2 * S - im.width / 2), round((a[1] + b[1]) / 2 * S)), im.getchannel("A"))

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


script("Welcome to", 340, 302, 19, NAVY)
script("Maplewood Falls", 355, 392, 32, RED)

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
LOTS = {k: at(q["x"], q["z"]) for k, q in json.load(open("data/map_sites.json"))["sites"].items()}
json.dump({"home": uv([at(0, 0)])[0], "lake": uv([at(80, 166)])[0], "drive": uv(drive), "village": uv(lanes["village"]), "pass": uv(lanes["pass"]), "fair": uv(lanes["fair"]), "birch": uv(lanes["birch"]), "ski": uv(lanes["ski"]), "ski_at": SKI_AT, "slope": uv([on_hill(1), on_hill(0)]), "slope_at": SLOPE_AT, "fair_at": FAIR_AT, "birch_at": BIRCH_AT, "lots": {k: uv([p])[0] for k, p in LOTS.items()}, "sled": uv(run),
           "town": [[round(float(x), 1), round(float(z), 1), *uv(town([(x, z)]))[0]] for P in [[(-50, 0), (-40, 0), (-30, 0), (-20, 0), (-10, 0), (0, 0), (10, 0), (64, -17.5)]] + [plan[k].P[::12] for k in ["MAIN", "RING", *road]] for x, z in P],
           "places": {KEYS.get(k, "home_" + k): uv([(x, y - 6)])[0] for k, (x, y) in TOWN if k in KEYS}},
          open(OUT + "/tourist_map.json", "w"))
