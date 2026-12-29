"""
The ski run's paper map and flags for its HUD (scripts/hud_ski.gd): python tools/bake_ski_map.py, from godot/.
Painted a pixel at a time, like the sled's (bake_sled_map.py), from the run's own numbers in scripts/ski_line.gd, ski_run.gd and ski_hill.gd.
The top of the hill is at the top of the card, so south is up. Writes assets/ui/pixel/map_ski.png, map_skier.png, map_gate_*.png and gate_*.png.
W, H, K, AT and IN are hud_ski.gd's SKI_MAP, SKI_K, SKI_AT and hud_sled.gd's MAP_IN.
"""
import math
import random
import re
from PIL import Image

W, H, K, AT, IN = 121, 127, .62, (-65.0, 311.0), (7, 7)
LINE, RUN = (open("scripts/ski_%s.gd" % n, encoding="utf8").read() for n in ("line", "run"))
nums = lambda src, name: [(float(a), float(b)) for a, b in re.findall(r"(?:Vector2\(|\[)(-?[\d.]+), (-?[\d.]+)", re.search(r"const %s := (.*(?:\n\t.*)*)" % name, src)[1])]
FOOT, TOP = nums(LINE, "FOOT")[0], nums(LINE, "TOP")[0]
R = random.Random(9)
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in {
    "#": "2E1E1A", "i": "4A2E24", "j": "704A34", "p": "FAECD0", "q": "F3E0BC", "r": "E8D0A8", "k": "C9A87E",
    "s": "F7FBFF", "t": "E4ECF5", "u": "CBD8E8", "v": "AFC1D8", "w": "8FA6C4", "b": "5AA2DA", "B": "2F6C9C",
    "g": "2C4A33", "G": "3E6B3A", "h": "5E8F4A", "e": "223A2B", "o": "FFC983", "O": "FFE7A8", "y": "D98A3A",
    "x": "C8423A", "X": "F08A74", "z": "8E2C2A", "m": "8A5A3C", "M": "A87650", "l": "5E3A27", "c": "C9B59A", "C": "9A866E"}.items()}
im = Image.new("RGBA", (W, H))
px = im.load()
at = lambda p: (IN[0] + (AT[0] - p[0]) * K, IN[1] + (AT[1] - p[1]) * K)
d = math.dist(FOOT, TOP)
UP = ((TOP[0] - FOOT[0]) / d, (TOP[1] - FOOT[1]) / d)
put_ = lambda u, v: (FOOT[0] + UP[0] * u - UP[1] * v, FOOT[1] + UP[1] * u + UP[0] * v)   # SkiLine.put


def cubic(p, t):
    a, b, c, e = p
    return .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3)


pts = nums(LINE, "RUN")
run = []
for i in range(len(pts) - 1):
    four = [pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]]
    run += [put_(*(cubic([q[a] for q in four], k / 12) for a in (0, 1))) for k in range(12)]
run.append(put_(*pts[-1]))
far = [0.0]
for a, b in zip(run, run[1:]):
    far.append(far[-1] + math.dist(a, b))


def on(l, off=0.0):
    i = max(0, min(len(run) - 2, next((i for i, f in enumerate(far) if f > l), len(run)) - 1))
    a, b = run[i], run[i + 1]
    n = math.dist(a, b); dx, dz = (b[0] - a[0]) / n, (b[1] - a[1]) / n
    t = l - far[i]
    return a[0] + dx * t - dz * off, a[1] + dz * t + dx * off


def put(x, y, k):
    if k != "." and 0 <= x < W and 0 <= y < H:
        px[x, y] = C[k]


def stamp(cx, by, rows):
    """A little drawing standing at (cx, by), the middle of its foot."""
    x0, y0 = round(cx) - len(rows[0]) // 2, round(by) - len(rows) + 1
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            put(x0 + x, y0 + y, k)


# ---- the paper, as the sled's
for y in range(H):
    for x in range(W):
        c = min(x, W - 1 - x) + min(y, H - 1 - y)
        if c >= 3:
            e = min(x, W - 1 - x, y, H - 1 - y)
            put(x, y, "#" if e == 0 or c == 3 else "r" if e == 1 or y == H - 2 else "k" if y == H - 3 else "p" if e < 5 else "j" if e == 5 else "s")
for x, y in ((5, 5), (W - 6, 5), (5, H - 6), (W - 6, H - 6)):
    for q in range(-2, 3):
        put(x + q, y, "j"); put(x, y + q, "j")
    put(x, y, "x")
inside = lambda x, y: 6 <= x < W - 6 and 6 <= y < H - 6

# ---- the hill: up the lift's line it climbs 45 m, falling away either side, lit from the left
P = [at(p) for p in run]
lift = [[0.0] * W for _ in range(H)]
for y in range(H):
    for x in range(W):
        wx, wz = AT[0] - (x - IN[0]) / K - FOOT[0], AT[1] - (y - IN[1]) / K - FOOT[1]
        u, v = wx * UP[0] + wz * UP[1], -wx * UP[1] + wz * UP[0]
        t = min(1, max(0, (u - 8) / 150)); s = min(1, max(0, (abs(v + 4) - 26) / 70))
        lift[y][x] = 45 * t * t * (3 - 2 * t) * (1 - .8 * s * s * (3 - 2 * s)) + 1.3 * math.sin(x * .15 + 2) * math.sin(y * .17) + .6 * math.sin(x * .33 - y * .29)
BAYER = (0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5)
for y in range(6, H - 6):
    for x in range(6, W - 6):
        a, b = lift[min(y + 1, H - 1)][x] - lift[y - 1][x], lift[y][min(x + 1, W - 1)] - lift[y][x - 1]
        v = 1.5 - (b * 1.0 - a * .25) * 1.1 + (BAYER[y % 4 * 4 + x % 4] / 16 - .5) * .55
        put(x, y, "stuvw"[min(4, max(0, int(v)))])
for y in range(7, H - 7):   # contour lines, broken like a pen's
    for x in range(7, W - 7):
        if int(lift[y][x] / 5) != int(lift[y][x + 1] / 5) or int(lift[y][x] / 5) != int(lift[y + 1][x] / 5):
            if (x * 3 + y * 5) % 11 > 2 and lift[y][x] > 2:
                put(x, y, "v" if px[x, y] in (C["s"], C["t"]) else "w")


def brush(points, r, k, dx=0.0, dy=0.0):
    for cx, cy in points:
        cx += dx; cy += dy
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if math.hypot(x - cx, y - cy) <= r and inside(x, y): put(x, y, k)


# ---- the way in and the lot, ploughed; then the run, a pale groomed ribbon inside its fences
way = nums(open("scripts/ski_hill.gd", encoding="utf8").read(), "WAY")
road = [at((a[0] + (b[0] - a[0]) * i / 30, a[1] + (b[1] - a[1]) * i / 30)) for a, b in zip(way, way[1:]) for i in range(31)]
lot = at((-107, 152))
for y in range(H):
    for x in range(W):
        e = math.hypot((x - lot[0]) / 1.15, y - lot[1]) + .8 * math.sin(math.atan2(y - lot[1], x - lot[0]) * 5)
        if e < 13 and inside(x, y): put(x, y, "v" if e > 12 else "t" if (x + y) % 2 and e > 10 else "s")
brush(road, 2.6, "v"); brush(road, 1.9, "t")
fine = [at(on(i * .5)) for i in range(int(far[-1] * 2))]
brush(fine, 5.4, "w", 1, 1); brush(fine, 5.2, "i"); brush(fine, 4.3, "u"); brush(fine, 3.7, "s", .4, .4)
for i in range(6, int(far[-1]) - 8, 3):   # the groomer's comb
    for o in (-3, 0, 3):
        x, y = at(on(i, o)); put(round(x), round(y), "t")

# ---- the lift: its cable over everything but the trees' heads, a chair here and there, posts at the towers
def cable(o):
    a, b = at(put_(0, o)), at(put_(d, o)); n = 260
    for i in range(n + 1):
        put(round(a[0] + (b[0] - a[0]) * i / n), round(a[1] + (b[1] - a[1]) * i / n), "i")


# ---- the woods
PINES = [["..#..", ".#h#.", ".#s#.", "#hGg#", ".sGg#", "#Ggg#", "#sGge", ".#l#."],
         ["..#..", ".#s#.", "#hGg#", "#sGg#", "#Gggg", ".#l#."],
         ["...#...", "..#h#..", "..#s#..", ".#hGg#.", ".#sGg#.", "#hGGgg#", "#ssGgg#", "#Gggge#", "..#l#.."]]
marks = {"top": at(TOP), "deck": at(put_(164.5, -10)), "lodge": at((-127, 137)), "foot": at(FOOT), "end": at(on(far[-1] - 17))}
keep = []
line = [at(put_(u, 0)) for u in range(0, int(d), 4)]
for _ in range(1500):
    x, y, s = R.uniform(9, W - 9), R.uniform(15, H - 8), R.uniform(.5, 1.2)
    if min(math.hypot(x - q[0], y - 2 - q[1]) for q in P) < 8.6: continue
    if min(math.hypot(x - q[0], y - 3 - q[1]) for q in line) < 5.0: continue
    if any(math.hypot(x - q[0], y - 3 - q[1]) < 11 for q in marks.values()): continue
    if math.hypot((x - lot[0]) / 1.15, y - 2 - lot[1]) < 15 or min(math.hypot(x - q[0], y - 3 - q[1]) for q in road) < 5: continue
    if any(abs(x - a) < 7.0 and abs(y - b) < 6.4 for a, b, _ in keep): continue
    keep.append((x, y, s))

LODGE = ["......#.......", ".....#s#..##..", "....#sss#.#M#.", "...#sssss##M#.", "..#sssssssss#.", ".#sssuuuuusss#", "#uu#########uu", ".##MmMmMmMmM#.", "..#M#O#MM#O#..", "..#m#o#ll#o#..", "..#M###ll###..", "..##########.."]
SHED = ["..######..", ".#ssssss#.", "#ssssssss#", "#uu####uu#", ".#zXXXXz#.", ".#x#OO#x#.", ".#x#oo#x#.", ".########."]
WHEEL = ["..#####..", ".#cCCCc#.", "#cC###Cc#", "#C#...#C#", "#C#.#.#C#", "#cC###Cc#", ".#cCCCc#.", "..#####.."]
DECK = [".#######.", ".#sssss#.", "#M#M#M#M#", "#MMMMMMM#", "#mmmmmmm#", ".#.....#.", ".#.....#."]
END = ["#x#.........#x#", "#s############s", "#x#s#s#s#s#s#x#", "#s##s#s#s#s##s#", "#x###########x#", "#s#.........#s#", "#x#.........#x#", "#s#.........#s#"]
CHAIR = ["..i..", "..i..", "#xxx#", "#zzz#", "#...#"]
stamp(marks["top"][0], marks["top"][1] + 4, WHEEL)
for x, y, s in sorted(keep, key=lambda q: q[1]):
    for q in range(-1, 4):
        if inside(round(x) + q + 1, round(y) + 1): put(round(x) + q + 1, round(y) + 1, "w" if q < 3 else "v")
    stamp(x, y, PINES[2 if s > 1.0 else 0 if s > .72 else 1])
for o in (-2.6, 2.6): cable(o)
for i in range(1, 6):   # towers
    x, y = map(round, at(put_(d * i / 6, 0)))
    for q in range(-3, 4): put(x + q, y - 1, "#")
    for q in range(-1, 6): put(x, y + q, "#"); put(x + 1, y + q, "m")
for u, o in ((14, 2.6), (40, -2.6), (66, 2.6), (90, -2.6), (117, 2.6), (142, -2.6)):
    x, y = at(put_(u, o)); stamp(x, y + 4, CHAIR)
stamp(marks["deck"][0], marks["deck"][1] + 3, DECK)
stamp(marks["end"][0], marks["end"][1] + 2, END)
stamp(marks["foot"][0], marks["foot"][1] + 5, SHED)
stamp(marks["lodge"][0], marks["lodge"][1] + 4, LODGE)
im.save("assets/ui/pixel/map_ski.png")


def small(name, rows):
    global im, px, W, H
    W, H = len(rows[0]), len(rows); im = Image.new("RGBA", (W, H)); px = im.load(); stamp(W // 2, H - 1, rows); im.save("assets/ui/pixel/%s.png" % name)


small("map_skier", ["..#####..", ".#sssss#.", "#ssxXxss#", "#ssooos##", "#sxxxxx##", "#ssxxxss#", "#sbsssbs#", ".#bsssb#.", "..#####.."])
for name, a, b, c in (("red", "x", "X", "z"), ("blue", "b", "t", "B"), ("off", "C", "c", "C")):
    flag = ["#.......", "##%%%###", "#%s%s%s%s%s%s#" % (b, b, b, a, a, a), "#%s%s%s%s%s%s#" % (a, a, "s", "s", a, a), "#%s%s%s%s%s%s#" % (a, a, a, a, a, c), "#%s%s%s%s###" % (a, c, c, c), "#####...", "#.......", "#......."]
    flag[1] = "########"
    if name == "off": flag = [row.replace("s", "c") for row in flag]
    small("gate_" + name, ["%s." % row for row in flag])
    if name != "off": small("map_gate_" + name, ["####", "#%s%s#" % (a, a), "#%s%s#" % (a, c), "####", "#...", "#..."])
