"""
The keeper's fold-out tourist map (scripts/tourist_map.gd): python tools/bake_tourist_map.py <sprites> [out dir], from godot/ (Pillow, numpy).
One picture in the manner of a screen print: a dozen flat inks, no outlines, dense little pines, the valley's own cliffs, cream roads, white lanes where the snow lies, lettering by hand.
Everything stands where it does in the game, all of it at one scale (at()): never place anything by eye. The buildings alone are drawn
half as big again as they are, or a house would be a speck.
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


M = 3.9   # one scale for every building, boat and balloon: map pixels a real metre
SIZES = json.load(open(os.path.join(SPR, "sizes.json")))
TINY = {"bench": 26, "sled": 30, "car": 26, "home": 92, "cocoa": 20}   # specks at that scale, drawn as signs, and your own cabin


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

# ================================================================ the valley, at one scale
K, Z0, X0 = 2.6, -26.0, 241.0      # map pixels a metre, and the world's z and x at the print's top left corner
LEFT, TOP = CROP[0] + BOX[0] * (CROP[2] - CROP[0]) / W, CROP[1] + BOX[1] * (CROP[3] - CROP[1]) / (H)
def at(x, z, dx=0, dy=0):
    """Anywhere in the world (Godot x, z) on the sheet. The world's x is up, its z goes along."""
    return LEFT + (z - Z0) * K + dx, TOP + (X0 - x) * K + dy


def nodes(kind):
    """The road model's own marks along a road, in order."""
    P = sorted((int(n["name"].split("_")[1]), n["translation"]) for n in NODES if n.get("name", "").startswith(kind + "_")); return [at(t[0], t[2]) for _, t in P]


b = open("assets/models/mountain_road.glb", "rb").read(); NODES = json.loads(b[20:20 + int.from_bytes(b[12:16], "little")])["nodes"]
TX, _, TZ = next(n["translation"] for n in NODES if n.get("name") == "TownAt")   # the town stands a quarter turned (mountain_road.gd town_at)
def town(P): return [at(TX - z, TZ + x) for x, z in P]


BL_ = "../cabin-keeper/blender/"; sys.path.insert(0, BL_)
from town_map_ridge import RIVER
src = open(BL_ + "town_map.py", encoding="utf8").read(); plan = {"np": np, "math": math, "SPK": 5.2}
exec(src[src.index("def catmull("):src.index("ALLR0, ALLR")], plan)   # only its plan: the roads' lines
src = open(BL_ + "build_road.py", encoding="utf8").read(); valley = {"np": np, "math": math}
exec(src[src.index("BASIN, FLOOR, BASIN_R ="):src.index("def lake_d(")], valley)   # only the lake's shore
SLED = json.load(open("assets/models/sledcourse.json"))
LAY = json.load(open("data/town_layout.json", encoding="utf8"))
DRIVE = json.load(open("data/drive_map.json"))   # tools/bake_drive_map.py: what stands where outside town, and the side roads


# ================================================================ water
river = town(RIVER[::2])
lake2 = smooth(town([(55 + math.cos(a) * 12 * w, 30.5 + math.sin(a) * 8 * w) for a, w in ((i * math.tau / 9, (1, 1.08, .96)[i % 3]) for i in range(9))]), closed=True)
lake1 = [at(x, z) for x, z in valley["SHORE"][::12]]
creek = smooth([at(x, 288 + 2.5 * math.sin(x * .07) + 1.5 * math.sin(x * .19)) for x in range(-66, 57, 6)])   # as far as its ice goes, under the road
k_ = len(creek) // 2; [brush(P, (1, w), c) for w, c in ((14, BLUE2), (9, BLUE)) for P in (creek[:k_ + 1], creek[:k_ - 1:-1])]   # nothing at its two ends
brush(river, (22, 25), BLUE2); brush(river, (16, 19), BLUE)
for L in (lake1, lake2):
    brush(L + L[:1], 10, BLUE2); d.polygon(sc(L), fill=BLUE)
brush(river, 3, ICE, .5, -4)
for x, y in (at(92, 172), at(70, 158), at(66, 178), at(78, 122), *town([(51, 28), (59, 32)])): brush(smooth([(x - 18, y), (x, y - 3), (x + 18, y + 1)], 8), 4, ICE, .4)
fx, fy = river[0]
for sx in (-1, 1):
    for i in range(6): blot(fx + sx * (20 + i % 3 * 8), fy - 22 + i * 10, 27, 20, (BLUE2, NAVY, WHITE, ICE)[i % 4], 7)
brush([(fx, fy - 32), (fx, fy + 30)], 25, BLUE, .05)
for i in range(4): brush([(fx - 8 + i * 5, fy - 33 + i % 2 * 5), (fx - 8 + i * 5, fy + 26 + i % 3 * 4)], 3.5, WHITE, .3)   # the falls
for i in range(7): blot(fx - 16 + i * 5, fy + 31 + i % 3 * 3, 15, 9, WHITE)

# ================================================================ the cliffs: the game's own rock seen from above, each face in the print's ink (blender/build_minimap_land.py; no mountains: Kevin, 2027-01-01)
def stone():
    """The rock's faces in the world: corners, and whether each lies under snow."""
    b = open("assets/models/minimap_land.glb", "rb").read(); n = int.from_bytes(b[12:16], "little"); J = json.loads(b[20:20 + n]); raw = b[28 + n:]; kind = {5123: "<u2", 5125: "<u4", 5126: "<f4", 5121: "u1"}; T, C = [], []
    def read(i, wide):
        a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; t = np.dtype(kind[a["componentType"]]); step = v.get("byteStride", t.itemsize * wide); at_ = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], wide), t, raw, at_, (step, t.itemsize))
    for q in J["nodes"]:
        if not q["name"].startswith("rock"): continue
        for p in J["meshes"][q["mesh"]]["primitives"]:
            ix = read(p["indices"], 1).ravel(); c = p["attributes"]["COLOR_0"]; T.append(read(p["attributes"]["POSITION"], 3)[ix].reshape(-1, 3, 3)); C.append(read(c, {"VEC3": 3, "VEC4": 4}[J["accessors"][c]["type"]])[ix][::3, :3].astype(float))
    T, C = np.concatenate(T), np.concatenate(C); return T, C / C.max()


ROCK, ROCK_INK = stone(); rocks = Image.new("1", (W, H)); rq = ImageDraw.Draw(rocks); up_ = np.cross(ROCK[:, 1] - ROCK[:, 0], ROCK[:, 2] - ROCK[:, 0]); up_ /= np.maximum(np.linalg.norm(up_, axis=1, keepdims=True), 1e-9); up_ *= np.where(up_[:, 1:2] < 0, -1, 1)
STONES = ["#C9C6DA", "#A9A7BE", "#8E8CAC", "#6F6E9E"]; tone = ROCK_INK.mean(1); cut_ = np.percentile(tone[tone < .8], [30, 70]); sheet = [[at(v[0], v[2]) for v in t] for t in ROCK]
for P in sheet: rq.polygon([(x + 3, y + 5) for x, y in P], fill=1)
rim = np.array(rocks.filter(ImageFilter.MaxFilter(5)).resize((W * S, H * S))); g.paste(Image.new("RGB", g.size, BLUE), (0, 0), Image.fromarray(rim))   # what it shades
for i in np.argsort(ROCK[:, :, 1].mean(1)):   # the high over the low; lit from the sheet's top left, as the houses are
    shade = up_[i] @ np.array([.55, .55, -.62]); k = int(np.searchsorted(-cut_[::-1], -tone[i])) + (shade < .30) + (shade < -.05) - (shade > .72)
    P = sheet[i]; d.polygon(sc(P), fill=WHITE if tone[i] > .8 else STONES[min(max(k, 0), 3)]); rq.polygon(P, fill=1)
bare = rocks.filter(ImageFilter.MaxFilter(9))   # where no pine grows

# ================================================================ the lanes
road = {k: town(plan[k].P) for k in ("MAIN", "MAPLE", "FALLS", "CHURCH", "LAKE", "SHORE", "RING", "LOOP", "EMAIN", "CEDAR", "CRES", "CROSS", "MILL", "QUARRY", "LANE_S", "PINE", "BULB_M", "BULB_H")}
square = road.pop("RING")
drive = nodes("RoadPt"); drive = [at(0, 14)] + [p for p in drive if p[0] < town([(-50, 0)])[0][0] - 3] + town([(-50, 0)])
street = town([(x, 0) for x in range(-50, 21, 5)]) + road.pop("MAIN")
SLOPE_AT = [(-118, 162), (-203, 291)]   # the ski lift, foot to top (ski_line.gd)
piste = [at(*q) for q in DRIVE["piste"]]; run = [at(x, z) for x, z in zip(SLED["x"], SLED["z"])]
lanes = {"village": nodes("LanePt"), "pass": nodes("PassPt"), **{k: [at(*q) for q in P] for k, P in DRIVE["spurs"].items()}}
hill = piste[::-1]; brush(hill, (34, 70), BLUE2, .12, 3, 5); brush(hill, (30, 66), WHITE, .12); brush([(x + 12, y + 9) for x, y in hill], (5, 18), ICE, .3)
for k, P in lanes.items(): brush(P, 14 if k == "village" else 16, MINT3, .08, 2, 3)
for P in road.values(): brush(P, 15, MINT3, .06, 2, 2)
brush(drive, 22, MINT3, .06, 2, 3); brush(street, 20, MINT3, .05, 2, 2); brush(square, 14, MINT3, .05, 2, 2)
brush(run, 15, BLUE2, .1); brush(run, 11, ICE, .1); brush(run, 3, WHITE, .5)
for k, P in lanes.items(): k == "village" or brush(P, 13, LANE, .1)
def snowy(P, w):
    """A lane that is never ploughed bare, as it is in the game: white between its blue banks, two wheel ruts down it."""
    brush(P, w + 5, BLUE, .05, 1, 2); brush(P, w + 1, WHITE, .05); n = len(P)
    for s in (-1, 1): brush([(x - s * w * .22 * (b[1] - a[1]) / (math.dist(a, b) or 1), y + s * w * .22 * (b[0] - a[0]) / (math.dist(a, b) or 1)) for (x, y), a, b in ((P[i], P[max(i - 1, 0)], P[min(i + 1, n - 1)]) for i in range(n))], 2.2, ICE, .2)
snowy(smooth([lanes["village"][-1], at(112, 184), at(114, 165), at(114, 144)]), 9); snowy(lanes["village"], 12)   # the village's own street and the lane down to it
brush(piste, 2.5, BLUE, .3, -3)   # one ski track down the groomed run
for P in road.values(): brush(P, 12, LANE, .06)
own = [at(0, 14)] + [p for p in drive[1:] if p[0] < at(0, 54)[0]] + [at(1.5, 54)]; snowy(own, 15)   # the cabin's lane, before the road proper
brush([p for p in drive if p[0] >= at(0, 54)[0]], 19, LANE, .06); brush(street, 17, LANE, .05); brush(square, 11, LANE, .05)
i = min(range(3, len(drive) - 3), key=lambda i: min(math.dist(drive[i], q) for q in creek)); (ax, ay), (bx, by), (x, y) = drive[i - 3], drive[i + 3], drive[i]; n = math.dist((ax, ay), (bx, by)); u, v = (bx - ax) / n, (by - ay) / n
for q in (-11, 11): brush([(x - u * 12 - v * q, y - v * 12 + u * q), (x + u * 12 - v * q, y + v * 12 + u * q)], 4.5, "#8A5038")   # the timber bridge over the creek
for P, col in ((street, "#8A5038"), (road["MAPLE"], RED)):   # the town's two bridges, where its roads meet the river
    i, j = min(((i, j) for i in range(1, len(P) - 1) for j in range(len(river))), key=lambda q: math.dist(P[q[0]], river[q[1]])); (ax, ay), (bx, by), (x, y) = P[i - 1], P[i + 1], P[i]; n = math.dist((ax, ay), (bx, by)); u, v = (bx - ax) / n, (by - ay) / n
    for q in (-9, 9): brush([(x - u * 14 - v * q, y - v * 14 + u * q), (x + u * 14 - v * q, y + v * 14 + u * q)], 4, col)

# ================================================================ the places: (key, middle of the foot, width, name, the name's middle)
DEEP = {"townhall": 16, "church": 20, "arcade": 16, "gas": 12, "library": 14}   # a building's place is its front step: how far back it goes, m
STANDS = []   # [key, the world's x and z of its middle]: every building the minimap has, from the same list
for k, x, z, yaw, *_ in DRIVE["stands"]:
    if k == "station": continue   # below: its picture is its whole yard, tunnel to buffer stop
    if k in ("skitower", "forsale", "pine0", "cabin"): continue
    d_ = 0 if k in ("tower", "wheel", "carousel", "boathouse", "mine_tower", "village_trawler", "hut") or k.startswith("balloon") else DEEP.get(k, 9) / 2
    STANDS.append((k.removeprefix("village_").removeprefix("way_"), x - math.sin(yaw) * d_, z - math.cos(yaw) * d_))
STANDS.append(("cocoa", TX + LAY["props"]["Stall_cocoa"][0][1], TZ + LAY["props"]["Stall_cocoa"][0][0]))
lines = [(p, 7) for P in list(road.values()) + [square] for p in P[::2]] + [(p, 9) for p in street[::2]] + [(p, 9) for p in river[::2]] + [(p, 4) for p in lake2[::4]] + [(p, 9) for p in drive[::3]]
BIG = {k: 3.5 for k in "church townhall cinema arcade inn library fire".split()} | {"station": 3.0} | {"wheel": 3.4}   # the town's big ones, or they would cover the streets


def apart(T):
    """Nudges the buildings off each other and off the roads, and no farther than that needs: [key, its foot's middle]."""
    B = [[k, *size(k, BIG.get(k, M)), *at(x, z)] for k, x, z in T]; home = [(b[3], b[4]) for b in B]
    for step in range(400):
        for i, a in enumerate(B):
            for b in B[i + 1:]:
                dx, dy = b[3] - a[3], b[4] - a[4]; ox, oy = (a[1] + b[1]) * .43 - abs(dx), (a[2] + b[2]) * .36 - abs(dy)
                if ox > 0 and oy > 0:
                    if ox < oy: q = math.copysign(ox * .25, dx or 1); a[3] -= q; b[3] += q
                    else: q = math.copysign(oy * .25, dy or 1); a[4] -= q; b[4] += q
            if a[0] in ("boathouse", "cocoa", "trawler", "gas") or a[0].startswith("balloon"): continue
            for (x, y), w in lines:
                dx, dy = a[3] - x, a[4] - y; ox, oy = a[1] * .40 + w - abs(dx), a[2] * .34 + w - abs(dy)
                if ox > 0 and oy > 0:
                    if ox < oy: a[3] += math.copysign(ox * .2, dx)
                    else: a[4] += math.copysign(oy * .2, dy)
        for a, h in zip(B, home): a[3] += (h[0] - a[3]) * .03; a[4] += (h[1] - a[4]) * .03
    far = sorted(((round(math.dist((b[3], b[4]), h)), b[0]) for b, h in zip(B, home)), reverse=True); print("moved most, px:", far[:8])
    return [(b[0], (b[3], b[4] + b[2] * .42)) for b in B]


PUT = apart(STANDS) + [("station", at(139, TZ + 203.5))]   # its foot is the buffer stop, up the line is the tunnel
SPOTS = [("home", at(0, 0, 0, 34)), ("car", at(-9, 38, 4, 8)), ("sled", at(SLED["x"][-1], SLED["z"][-1], 0, 8)), ("bench", at(37, 184, 0, 6))] + PUT
SPOTS = [(k, f, *size(k, BIG.get(k, M))) for k, f in SPOTS]
# the names: each the middle of its place in the world, and how far off it is written, so it covers neither the place nor a road
NAMES = {"Home": (0, 0, 16, 48), "Lookout": (37, 184, 66, 76), "Fishing Village": (114, 166, 62, -96), "Lake": (76, 150, 0, 0), "Ski Hill": (-127, 137, -92, -36), "High Pass": (-181, 294, 10, 56), "Lookout Tower": (-188, 337, 172, -24),
         "Sled Run": (-92, 458, -30, 22), "Carnival": (187, 378, 0, 78), "Balloon Field": (178, 458, 76, 64), "Farm": (93, 451, -82, 2), "Syrup Mill": (27, 497, 70, 40), "Crystal Mine": (-218, 507, 190, 0), "Station": (139, 768, -6, 8)}
NAMES = {k: at(*q) for k, q in NAMES.items()}
F = lambda n, f="segoeprb.ttf": ImageFont.truetype("C:/Windows/Fonts/" + f, n)
NAME = 41

# ================================================================ the pines: hundreds, small, thick at the edges and thinning to the lanes
busy = [(p, 20) for P in lanes.values() for p in P] + [(p, 12) for P in list(road.values()) + [square] for p in P[::2]] + [(p, 17) for p in run[::2]] + [(p, 23) for p in drive[::2]] + [(p, 15) for p in street[::2]] + [(p, 17) for p in river[::2]] + [(p, 12) for p in creek[::5]]
busy += [(p, 42) for p in piste] + [(at(*q), r * K * .62) for q, r in (((187, 378), 38), ((178, 458), 32), ((-218, 507), 34), ((-110, 148), 26), ((27, 490), 15), ((112, 166), 16), ((112, 186), 12), ((0, 8), 22))]   # the clearings (data/map_sites.json), the village, your yard
rects = [(x - w * .50, y - h * .92, x + w * .52, y + 9) for k, (x, y), w, h in SPOTS] + [(n[0] - len(t) * 12 - 4, n[1] - 10, n[0] + len(t) * 12 + 4, n[1] + 38) for t, n in NAMES.items()]
GLADE = (446, 218, 322, 88)   # the title's clearing: middle and half-size
PLAZA = town([(53, -26), (75, -9)]); rects += [(*PLAZA[0], *PLAZA[1]), (2150, 1262, 2290, 1396)]
inlake = Image.new("1", (W, H)); q = ImageDraw.Draw(inlake); [q.polygon(L, fill=1) or q.line(L + L[:1], fill=1, width=18) for L in (lake1, lake2)]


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
for _ in range(150000):
    x, y = R.uniform(112, 2288), R.uniform(112, 1400); h = R.triangular(22, 46, 33); cy = y - h * .4   # young ones to full grown
    edge = min(x - 104, 2296 - x, 1404 - y, y - 96) / 150
    if R.random() > (.97 if edge < 1 else .80 + .19 * math.sin(x * .011 + 1) * math.sin(y * .014)): continue
    if any(a < x + 8 and x - 8 < c and b < y and y - h * .8 < e for a, b, c, e in rects) or inlake.getpixel((int(x), int(cy))) or inlake.getpixel((int(x), min(H - 1, int(y)))) or any(bare.getpixel((int(x + q * h * .25), min(H - 1, int(y - u * h)))) for q in (-1, 0, 1) for u in (0, .35, .7)): continue
    if any(abs(x - p[0]) < r + 4 and (math.hypot(x - p[0], cy - p[1]) < r or math.hypot(x - p[0], y - h * .8 - p[1]) < r * .66) for p, r in busy) or any(abs(x - a) < (h + e) * .30 and abs(y - b) < (h + e) * .19 for a, b, e in spots): continue
    if abs((x - GLADE[0]) / GLADE[2]) ** 3 + abs((y - GLADE[1]) / GLADE[3]) ** 3 < 1 + .16 * math.sin(x * .031) + .12 * math.sin(x * .013 + y * .02): continue
    if abs(x - fx) < 30 and fy - 50 < y < fy + 62: continue
    spots.append((x, y, h))
    if len(spots) > 5200: break
things = [(y, None, x, h) for x, y, h in spots] + [(town([(0, -16)])[0][1], None, town([(69, 0)])[0][0], 34), (1402, None, 0, 0)] + [(f[1], k, f[0], w) for k, f, w, _ in SPOTS]
# which pixels are which shop, 10 per step, 0 for none: the closed ones are dimmed (shaders/map_shut.gdshaderinc)
SHOPS = ["diner", "cafe", "bakery", "post", "grocery", "hardware", "records", "clothing", "cinema", "pets", "burger", "pizza", "doctor", "music"]
ids = Image.new("L", g.size, 0)
for y, k, x, w in sorted(things, key=lambda t: t[0]):
    if k is None: w and pine(x, y, w); continue
    im = building(k, w); a = im.getchannel("A"); x0, y0 = round(x * S - im.width / 2), round(y * S - im.height)
    if k.startswith("balloon"): g.paste(im.convert("RGB"), (x0, y0), a); continue   # up in the air: no shadow at their feet
    sh = a.resize((im.width, max(1, im.height // 3))).transform((im.width + 50, max(1, im.height // 3)), Image.AFFINE, (1, 50 / max(1, im.height // 3), -50, 0, 1, 0))   # laid down on the snow
    g.paste(Image.new("RGB", sh.size, BLUE), (x0, y0 + im.height - sh.height), sh.point(lambda v: 255 if v > 120 else 0)); g.paste(im.convert("RGB"), (x0, y0), a)
    ids.paste((SHOPS.index(k) + 1) * 10 if k in SHOPS else 0, (x0, y0), a)

# the ski lift, over everything on its hill: towers, the cable, chairs
(ax, ay), (bx, by) = (at(*q) for q in SLOPE_AT); lift = [(ax + (bx - ax) * u, ay + (by - ay) * u) for u in (1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6)]   # as SkiLine spaces them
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


for t, n in NAMES.items(): letters(t, n[0], n[1] + 9, NAME + (10 if t == "Home" else 0), RED if t == "Home" else NAVY, "segoeprb.ttf", (MINT2, 13))


def script(s, x, y, size, col, turn=3):
    """Our signature lettering (signature.py), its left end at x and its baseline at y, on a paler halo."""
    m, (x0, y0) = signature(s, size * S); pad = Image.new("L", (m.width + 60, m.height + 60)); pad.paste(m, (30, 30)); pad = pad.rotate(turn, Image.BICUBIC, center=(x0 + 30, y0 + 30)); at = (round(x * S - x0) - 30, round(y * S - y0) - 30)
    g.paste(Image.new("RGB", pad.size, MINT2), at, pad.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 110 else 0)); g.paste(Image.new("RGB", pad.size, col), at, pad)


script("Welcome to", 190, 178, 19, NAVY)
script("Maplewood Falls", 205, 268, 32, RED)

cx, cy = 2220, 1328   # the compass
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
ids.crop([v * S for v in CROP]).resize((W, H), Image.NEAREST).save(OUT + "/tourist_map_shops.png")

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
for x, y, h in [(X + 40 + i * 30 + j % 2 * 15, 356 + j * 26, 62) for j in range(4) for i in range(14)]: pine(x, y, h)   # the wood behind the cabin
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

# ================================================================ where things are on the sheet (0..1), for the pin and the routes (scripts/tourist_map.gd, drive_map.gd)
uv = lambda x, y: [round((x - CROP[0]) / (CROP[2] - CROP[0]), 5), round((y - CROP[1]) / (CROP[3] - CROP[1]), 5)]
o, a = uv(*at(0, 0)), uv(*at(-100, 100))
json.dump({"home": o, "metre": [round((a[0] - o[0]) / 100, 8), round((a[1] - o[1]) / 100, 8)],   # the world's 0, 0, and how far a metre of z goes along and one of x up
           "names": {k: uv(x, y + 9) for k, (x, y) in NAMES.items()}, "shops": SHOPS}, open(OUT + "/tourist_map.json", "w"))
