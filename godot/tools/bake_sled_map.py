"""
The sled run's paper map for its HUD (scripts/hud_sled.gd): python tools/bake_sled_map.py, from godot/, after build_sledcourse.py.
Painted a pixel at a time from assets/models/sledcourse.json, so the run, its woods and its landmarks are where they stand.
Writes assets/ui/pixel/map_run.png, map_sled.png and map_bell.png. K, AT and IN are hud_sled.gd's MAP_K, MAP_AT and MAP_IN.
"""
import json
import math
import random
from PIL import Image

W, H, K, AT, IN = 121, 107, .76, (-122.0, 335.0), (7, 7)
ROADS = [[(-9, 323), (-4, 331), (2, 340), (9, 347), (17, 353), (25, 358), (35, 362), (44, 364), (54, 367)],   # the main road past the finish
         [(-52, 321), (-60, 327), (-65, 336), (-69, 345), (-72, 355), (-73, 364), (-77, 374), (-86, 377), (-92, 369), (-94, 360), (-95, 350), (-96, 340), (-98, 330), (-100, 320), (-102, 310), (-104, 300)]]   # the High Pass road's first hairpin
D = json.load(open("assets/models/sledcourse.json"))
R = random.Random(4)
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in {
    "#": "2E1E1A", "i": "4A2E24", "j": "704A34", "p": "FAECD0", "q": "F3E0BC", "r": "E8D0A8", "k": "C9A87E",
    "s": "F7FBFF", "t": "E4ECF5", "u": "CBD8E8", "v": "AFC1D8", "w": "8FA6C4", "b": "8CC8EE", "B": "5AA2DA", "d": "3D7DBB",
    "g": "2C4A33", "G": "3E6B3A", "h": "5E8F4A", "e": "223A2B", "o": "FFC983", "O": "FFE7A8", "y": "D98A3A",
    "x": "C8423A", "X": "F08A74", "z": "8E2C2A", "m": "8A5A3C", "M": "A87650", "l": "5E3A27"}.items()}
im = Image.new("RGBA", (W, H))
px = im.load()
at = lambda x, z: (IN[0] + (x - AT[0]) * K, IN[1] + (z - AT[1]) * K)
X, Z = [at(x, z)[0] for x, z in zip(D["x"], D["z"])], [at(x, z)[1] for x, z in zip(D["x"], D["z"])]
N = len(X)
idx = lambda l: min(N - 1, max(0, round((l + D["back"]) / D["step"])))


def put(x, y, k):
    if k != "." and 0 <= x < W and 0 <= y < H:
        px[x, y] = C[k]


def stamp(cx, by, rows):
    """A little drawing standing at (cx, by), the middle of its foot."""
    x0, y0 = round(cx) - len(rows[0]) // 2, round(by) - len(rows) + 1
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            put(x0 + x, y0 + y, k)


# ---- the paper: a card with an inked frame, its corners nibbled, a fold down the middle
for y in range(H):
    for x in range(W):
        c = min(x, W - 1 - x) + min(y, H - 1 - y)
        if c >= 3:
            e = min(x, W - 1 - x, y, H - 1 - y)
            put(x, y, "#" if e == 0 or c == 3 else "r" if e == 1 or y == H - 2 else "k" if y == H - 3 else "p" if e < 5 else "j" if e == 5 else "s")
for x, y in ((5, 5), (W - 6, 5), (5, H - 6), (W - 6, H - 6)):   # the frame's corners, crossed
    for q in range(-2, 3):
        put(x + q, y, "j"); put(x, y + q, "j")
    put(x, y, "x")

# ---- the lie of the land: the hill rises to the start, lit from the north-west, in five snows with a dithered seam
inside = lambda x, y: 6 <= x < W - 6 and 6 <= y < H - 6
lift = [[0.0] * W for _ in range(H)]
for y in range(H):
    for x in range(W):
        best = 0.0
        for i in range(0, N, 6):
            d = math.hypot(x - X[i], y - Z[i]) / K
            t = min(1, max(0, (d - 3) / max(D["reach"][i], 1)))
            best = max(best, (D["h"][i] - D["h"][-1]) * (1 - t * t * (3 - 2 * t)))
        lift[y][x] = best + .9 * math.sin(x * .16 + 1) * math.sin(y * .19) + .5 * math.sin(x * .31 + y * .27)
BAYER = (0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5)
for y in range(6, H - 6):
    for x in range(6, W - 6):
        a, b = lift[min(y + 1, H - 1)][x] - lift[y - 1][x], lift[y][min(x + 1, W - 1)] - lift[y][x - 1]
        v = 1.25 - (a + b) * -.85 + (BAYER[y % 4 * 4 + x % 4] / 16 - .5) * .55
        put(x, y, "stuvw"[min(4, max(0, int(v)))])
for y in range(7, H - 7):   # contour lines, every 3 m, broken like a pen's
    for x in range(7, W - 7):
        if int(lift[y][x] / 3) != int(lift[y][x + 1] / 3) or int(lift[y][x] / 3) != int(lift[y + 1][x] / 3):
            if (x * 3 + y * 5) % 11 > 2 and lift[y][x] > 2:
                put(x, y, "v" if px[x, y] in (C["s"], C["t"]) else "w")

# ---- the roads, two wheel ruts each
for road in ROADS:
    for (ax, az), (bx, bz) in zip(road, road[1:]):
        n = 40; dx, dz = bx - ax, bz - az; m = math.hypot(dx, dz)
        for i in range(n):
            for o in (-1.6, 1.6):
                x, y = map(round, at(ax + dx * i / n - dz / m * o, az + dz * i / n + dx / m * o))
                if inside(x, y): put(x, y, "k" if (x + y) % 3 else "m")

# ---- the run: a shadowed trough with a lit far bank and the blue ice down it
def brush(r, k, l0=1.0, l1=999.0, dx=0, dy=0, off=None):
    for i in range(idx(l0), idx(l1) + 1):
        o = (off[i] if off else 0) * K
        cx, cy = X[i] - D["dz"][i] * o + dx, Z[i] + D["dx"][i] * o + dy
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if math.hypot(x - cx, y - cy) <= r and inside(x, y): put(x, y, k)


brush(4.2, "w", dx=1, dy=1); brush(4.0, "i"); brush(3.1, "u"); brush(2.6, "s", dx=.5, dy=.5); brush(1.0, "b", 8, D["end"] + 4, off=D["ice"])

# ---- the woods: the run's own pines, and the forest thinning out beyond them
PINES = [["..#..", ".#h#.", ".#s#.", "#hGg#", ".sGg#", "#Ggg#", "#sGge", ".#l#."],
         ["..#..", ".#s#.", "#hGg#", "#sGg#", "#Gggg", ".#l#."],
         ["...#...", "..#h#..", "..#s#..", ".#hGg#.", ".#sGg#.", "#hGGgg#", "#ssGgg#", "#Gggge#", "..#l#.."]]
spots = [(at(t[0], t[2]), t[3]) for t in D["trees"]]
for _ in range(420):
    spots.append(((R.uniform(8, W - 8), R.uniform(12, H - 8)), R.uniform(.5, 1.2)))
keep = []
marks = {n: at(*[D[k][idx(l)] - D["dz" if k == "x" else "dx"][idx(l)] * o * (1 if k == "x" else -1) for k in ("x", "z")]) for n, l, o in (
    ("hut", 1, 0), ("bridge", 59, 0), ("folk", 78, 21), ("ice", 107, 0), ("log", 135, 0), ("end", D["end"], 0), ("camp", 157, 10), ("bear", 37, -7))}
marks["rose"] = (W - 21, H - 21)
room = {"hut": 9, "bridge": 8, "folk": 11, "ice": 9, "log": 8, "end": 9, "camp": 7, "bear": 5, "rose": 17}
for (x, y), s in spots:
    if not (9 < x < W - 10 and 14 < y < H - 7): continue
    if min(math.hypot(x - X[i], (y - 2 - Z[i])) for i in range(0, N, 3)) < 7.2: continue
    if any(math.hypot(x - q[0], (y - 3 - q[1])) < room[n] for n, q in marks.items()): continue
    if any(abs(x - a) < 5.2 and abs(y - b) < 4.6 for a, b, _ in keep): continue
    if any(math.hypot(x - at(*q)[0], y - 3 - at(*q)[1]) < 6.5 for road in ROADS for q in road): continue
    keep.append((x, y, s))

# ---- the landmarks, drawn from the south like the trees, back to front
HUT = [".......#.......", "......#s#......", "....##sss##....", "..##sssssss##..", "##sssuuuuusss##", "#uu#########uu#", ".##MmMmMmMmM##.", "..#mM#####Mm#..", "..#Mm#Oo##mM#..", "..#lm#oo##ml#..", "..###########.."]
ICE = ["....#####....", "..##bbbbb##..", ".#bbsssssbB#.", ".#bs#####bB#.", "#bs#ddddd#bB#", "#bs#ddddd#BB#", "#bB#d...d#BB#", "#BB#.....#Bd#", "#Bd#.....#dd#"]
LOG = ["...######....", "..#ssssss##..", ".#ssmMmsss#..", "#MM####mMMm#.", "#M#llll#MmMm#", "#M#l##l#mMml#", "#Mm#..#mMmll#", ".#m#..#mmll#."]
END = ["#x#.........#x#", "#s############s", "#M#s#s#s#s#sM#.", "#M##s#s#s#s#M#.", "#M##########M#.", "#m#.........m#.", "#m#.........m#.", "#l#.........l#."]
SNOWMAN = ["..###..", "..###..", ".#####.", "..#s#..", ".#sss#.", ".#xxx#.", "#sssxu#", "#ssssu#", ".#ssu#."]
CAMP = ["...o...", "..#O#..", ".#oOy#.", ".#yOy#.", "#lyxyl#", ".#lml#."]
BEAR = [".#...#.", "#M###M#", "#MMMMm#", "#M#M#m#", ".#MMm#.", "#xxxxx#", "#MOOmm#", "#MOOml#", ".#####."]


def bridge(cx, cy):
    """Seen from above the run, which goes in under the roof: ridge along the way down."""
    i = idx(59); dx, dz = D["dx"][i], D["dz"][i]
    for y in range(-11, 12):
        for x in range(-11, 12):
            a, o = x * dx + y * dz, -x * dz + y * dx
            if abs(a) <= 6.4 and abs(o) <= 5.2:
                put(round(cx) + x, round(cy) + y, "#" if abs(a) > 5.5 or abs(o) > 4.3 else "z" if abs(a) > 4.6 else "l" if abs(o) < .5 else "X" if o < -3.2 else "x" if o < 0 else "z" if int(a + 20) % 3 == 0 else "x")
            if abs(a) <= 4.2 and -3.6 < o < -.8: put(round(cx) + x, round(cy) + y, "s" if o < -1.6 else "u")


todo = [(y, "tree", x, s) for x, y, s in keep] + [(marks[n][1] + d, n, marks[n][0], 0) for n, d in (("hut", 4), ("folk", 3), ("ice", 4), ("log", 4), ("end", 2), ("camp", 2), ("bear", 3))]
bridge(*marks["bridge"])
for y, n, x, s in sorted(todo):
    if n == "tree":
        for q in range(-1, 4):   # its shadow on the snow
            if inside(round(x) + q + 1, round(y) + 1): put(round(x) + q + 1, round(y) + 1, "w" if q < 3 else "v")
        stamp(x, y, PINES[2 if s > 1.0 else 0 if s > .72 else 1])
    elif n == "folk":
        stamp(x - 4, y - 1, SNOWMAN[1:]); stamp(x + 4, y, SNOWMAN)
    else:
        stamp(x, y, {"hut": HUT, "ice": ICE, "log": LOG, "end": END, "camp": CAMP, "bear": BEAR}[n])

# ---- a compass rose where the map is empty
cx, cy = marks["rose"]
for y in range(-10, 11):
    for x in range(-10, 11):
        d = math.hypot(x, y)
        if 6.5 <= d < 7.5: put(cx + x, cy + y, "j" if (x + y) % 2 else "k")
        if abs(x) + abs(y) <= 9 and min(abs(x), abs(y)) * 3.2 + max(abs(x), abs(y)) <= 9.4:
            put(cx + x, cy + y, ("x" if y < 0 and abs(y) > abs(x) else "j") if (x * y > 0) ^ (abs(x) > abs(y)) or x == 0 and y < 0 else "X" if y < 0 and abs(y) > abs(x) else "p")
put(cx, cy, "#")
for y, row in enumerate(["#..#", "##.#", "#.##", "#..#"]):
    for x, k in enumerate(row): put(cx - 1 + x, cy - 14 + y, "i" if k == "#" else ".")
im.save("assets/ui/pixel/map_run.png")


def small(name, rows):
    global im, px, W, H
    W, H = len(rows[0]), len(rows); im = Image.new("RGBA", (W, H)); px = im.load(); stamp(W // 2, H - 1, rows); im.save("assets/ui/pixel/%s.png" % name)


small("map_sled", ["..#####..", ".#sssss#.", "#sXxxxzs#", "#sxOOOzs#", "#sxOoOzs#", "#sxOOOzs#", "#sxxxzzs#", ".#sssss#.", "..#####.."])
small("map_bell", [".###.", "#OOo#", "#Ooy#", "#oyy#", ".###."])
