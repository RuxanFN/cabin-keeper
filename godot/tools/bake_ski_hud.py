"""
The ski run's own HUD (scripts/hud_ski.gd), nothing like the sled's hanging board: python tools/bake_ski_hud.py, from godot/.
A racing bib for the clock, the course on a strip of paper between two wooden rods, a punched lift ticket for the result, and
inked stars stamped on it. Painted a pixel at a time. Writes ski_bib, ski_strip, ski_ticket, ski_hole, stamp_star(_off), strip_*, gate_* and map_skier.
STRIP, TOP and PER_M are hud_ski.gd's.
"""
import math
import random
from PIL import Image

R = random.Random(4)
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in {
    "#": "2E1E1A", "i": "4A2E24", "j": "704A34", "p": "FAECD0", "P": "FFF6E2", "q": "F3E0BC", "r": "E8D0A8", "k": "C9A87E",
    "s": "F7FBFF", "t": "E4ECF5", "u": "CBD8E8", "v": "AFC1D8", "w": "8FA6C4", "b": "5AA2DA", "B": "2F6C9C", "n": "23486E", "N": "1B3654",
    "g": "2C4A33", "G": "3E6B3A", "h": "5E8F4A", "e": "223A2B", "o": "FFC983", "O": "FFE7A8", "y": "D98A3A",
    "x": "C8423A", "X": "F08A74", "z": "8E2C2A", "m": "8A5A3C", "M": "A87650", "l": "5E3A27", "c": "C9B59A", "C": "9A866E"}.items()}


class Art:
    def __init__(self, w, h):
        self.w, self.h, self.im = w, h, Image.new("RGBA", (w, h)); self.px = self.im.load()

    def put(self, x, y, k):
        x, y = round(x), round(y)
        if k != "." and 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = C[k] if k != " " else (0, 0, 0, 0)

    def box(self, x0, y0, x1, y1, k):
        for y in range(y0, y1):
            for x in range(x0, x1): self.put(x, y, k)

    def stamp(self, cx, by, rows):
        for y, row in enumerate(rows):
            for x, k in enumerate(row): self.put(round(cx) - len(rows[0]) // 2 + x, round(by) - len(rows) + 1 + y, k)

    def save(self, name): self.im.save("assets/ui/pixel/%s.png" % name)


def small(name, rows):
    a = Art(max(map(len, rows)), len(rows)); a.stamp(a.w // 2, a.h - 1, rows); a.save(name)


# ---- the bib: a cotton square, a red band across its top, taped edges, tied at the corners
W, H = 104, 62
a = Art(W, H)
for s in (1, -1):   # its ties, looped off either corner
    ex = lambda x: x if s == 1 else W - 1 - x
    for x, y in ((6, 8), (5, 7), (4, 6), (3, 5), (2, 4), (2, 3), (3, 2), (4, 2), (5, 3), (5, 4), (4, 5), (1, 6), (0, 7), (0, 8), (1, 9)): a.put(ex(x), y, "#")
    for x, y in ((6, H - 5), (5, H - 4), (4, H - 3), (3, H - 3), (2, H - 2), (1, H - 1)): a.put(ex(x), y, "#")
X0, Y0, X1, Y1 = 6, 6, W - 6, H - 3
for y in range(Y0, Y1):
    for x in range(X0, X1):
        e = min(x - X0, X1 - 1 - x, y - Y0, Y1 - 1 - y)
        if (x in (X0, X1 - 1)) and (y in (Y0, Y1 - 1)): continue
        hem = Y1 - 1 - y - (1 if (x // 9) % 2 else 0)   # the cloth's lower edge waves a little
        if hem < 0: continue
        k = "#" if e == 0 or hem == 0 else "P" if e == 1 else "p"
        if k == "p" and y > 21:
            f = (x * .16 + 1.2 * math.sin(y * .10))   # soft folds
            k = "q" if math.sin(f) > .90 else "P" if math.sin(f) < -.94 else "p"
        if e >= 1 and 7 <= y < 20: k = "z" if y == 19 else "X" if y == 7 else "x"
        if y == 20 and e >= 1: k = "r"
        if hem == 1 or (e == 1 and x == X1 - 2): k = "r"
        a.put(x, y, k)
for x in range(X0 + 3, X1 - 3, 3):   # stitches
    a.put(x, Y1 - 5, "k")
for x in (X0 + 4, X1 - 5):
    for y in (10, Y1 - 7):   # eyelets
        for q in range(-1, 2):
            for r in range(-1, 2): a.put(x + q, y + r, "o" if abs(q) + abs(r) == 1 else "y" if q or r else "#")
a.save("ski_bib")

# ---- the course: a strip of paper, the run straightened out, woods either side, start at the top and the finish at the foot
W, H, TOP, PER = 66, 236, 26, 1.11
a = Art(W, H)
for y in range(6, H - 6):
    for x in range(4, W - 4):
        e = min(x - 4, W - 5 - x)
        a.put(x, y, "#" if e == 0 else "r" if e == 1 else "p" if e == 2 else "j" if e == 3 else "s")
BAYER = (0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5)
for y in range(8, H - 8):
    for x in range(8, W - 8):
        d = abs(x - W / 2 + .5)
        f = .7 + .9 * math.sin(y * .11 + x * .05) * math.sin(y * .043 + 1) + (.9 if d > 14 else 0) + (BAYER[y % 4 * 4 + x % 4] / 16 - .5) * .8
        a.put(x, y, "stuv"[max(0, min(3, int(f)))] if d > 13 else "s" if f < 1.2 else "t")
for y in range(TOP - 4, round(TOP + 158 * PER) + 2):   # the fences
    for x in (W // 2 - 15, W // 2 + 14): a.put(x, y, "x" if y % 5 else "i")
for y in range(TOP, round(TOP + 156 * PER), 4):   # the groomer's comb
    for x in (-8, -3, 2, 7): a.put(W // 2 + x, y, "u")
PINES = [["...#...", "..#s#..", "..#h#..", ".#ssG#.", ".#hGg#.", "#ssGGg#", "#hGGgg#", "###l###", "..#l#.."],
         ["..#..", ".#s#.", ".#h#.", "#sGg#", "#hGg#", "##l##", ".#l#."]]
for side in (1, -1):
    y, i = 21 + (side < 0) * 4, 0
    while y < H - 11:
        x = 11 if i % 2 else 13
        a.stamp(x if side > 0 else W - 1 - x, y, PINES[R.random() < .45]); a.put((x if side > 0 else W - 1 - x) + 3, y, "v")
        y += R.choice((9, 10, 12)); i += 1
for m, _ in ((50, 0), (121, 0), (146, 0)):   # the jumps
    y = round(TOP + m * PER)
    for q in range(-5, 6): a.put(W // 2 + q, y, "B"); a.put(W // 2 + q, y - 1, "b"); a.put(W // 2 + q, y + 1, "w")
    for q in range(-4, 5): a.put(W // 2 + q, y - 2, "v")
WHEEL = ["..#####..", ".#cCCCc#.", "#cC###Cc#", "#C#.#.#C#", "#cC###Cc#", ".#cCCCc#.", "..#####.."]
a.stamp(W // 2, 19, WHEEL)
y = round(TOP + 158.5 * PER)   # the banner
for x in range(W // 2 - 14, W // 2 + 14):
    for q in range(-3, 3): a.put(x, y + q, "#" if q in (-3, 2) else "x" if (x // 2 + q // 2) % 2 else "s")
LODGE = ["......#......", ".....#s#.##..", "....#sss##M#.", "...#sssss#M#.", "..#sssssss##.", ".#ssuuuuuss#.", "#uu#######uu#", ".#mMoOMoOMm#.", ".#mMoOMoOMm#.", ".###########."]
a.stamp(W // 2, H - 11, LODGE)
for y0 in (2, H - 9):   # the rods it is rolled on, turned ends, snow along the upper one
    for y in range(7):
        for x in range(1, W - 1):
            end = x < 4 or x >= W - 4
            if end and y in (0, 6): continue
            a.put(x, y0 + y, "#" if y in (0, 6) or x in (1, W - 2) or (end and y in (1, 5)) else "M" if y == 1 or (y == 2 and (x * 7) % 5) else "l" if y == 5 or (x * 5 + y) % 13 == 0 else "m")
for x in range(5, W - 5):
    n = 1 + (math.sin(x * .55) + math.sin(x * .21 + 1) > .2)
    for q in range(n): a.put(x, 2 - q, "s")
    a.put(x, 3, "t" if x % 3 else "u")
a.save("ski_strip")

# ---- the ticket: a nine-patch, 12 either side, 24 on top (its blue band), 12 below; its sides torn along a row of holes
W = H = 48
a = Art(W, H)
for y in range(H):
    for x in range(W):
        e = min(x, W - 1 - x); v = min(y, H - 1 - y)
        bite = math.hypot(e + .5, (y % 8) - 3.5)   # holes down the sides, every 8
        if bite < 2.6 and 4 < y < H - 4: continue
        if e + v < 3: continue
        rim = v == 0 or e + v == 3 or (e == 0) or (bite < 3.7 and 4 < y < H - 4)
        k = "#" if rim else "n" if y < 21 else "O" if y == 21 else "o" if y == 22 else "#" if y == 23 else "p"
        if k == "n": k = "b" if y == 1 else "B" if y < 19 else "n"
        if k == "p" and (v == 1 or e == 1): k = "r"
        if k == "p" and v > 4 and 12 <= x < 36 and (x * 5 + y * 3) % 24 == 0: k = "q"   # fibres in the card
        a.put(x, y, k)
a.save("ski_ticket")
small("ski_hole", ["......kk......", ".....k..k.....", ".....k..k.....", "......kk......", "......ck......", ".....#kk#.....", "....#OooO#....", "...#Oo##oy#...", "...#o#ck#y#...", "...#o#kc#y#...", "...#yo##oy#...", "....#yyyy#....", ".....####....."])


# ---- stars: a rubber stamp's, its ink patchy; and the place one goes
def star(name, ink, hi, fill):
    a = Art(23, 23); c = 11
    pt = [(c + r * math.sin(math.tau * i / 10), c + .5 - r * math.cos(math.tau * i / 10)) for i in range(10) for r in [(9.6 if i % 2 == 0 else 4.9)]]
    def inside(x, y, s=1.0):
        n = False
        for (x0, y0), (x1, y1) in zip(pt, pt[1:] + pt[:1]):
            x0, y0, x1, y1 = [c + (q - c) * s for q in (x0, y0, x1, y1)]
            if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0: n = not n
        return n
    for y in range(23):
        for x in range(23):
            r = math.hypot(x - c, y - c)
            if fill:
                if 10.4 < r < 11.6 and R.random() > .16: a.put(x, y, ink)
                elif inside(x, y, .92): a.put(x, y, hi if R.random() < .12 else ink)
            elif inside(x, y) and not inside(x, y, .74): a.put(x, y, ink)
    a.save(name)


star("stamp_star", "x", "X", True)
star("stamp_star_off", "k", "k", False)

small("map_skier", ["..#####..", ".#sssss#.", "#ssxXxss#", "#ssooos##", "#sxxxxx##", "#ssxxxss#", "#sbsssbs#", ".#bsssb#.", "..#####.."])
for name, a1, b1, c1 in (("red", "x", "X", "z"), ("blue", "b", "t", "B"), ("off", "C", "c", "C")):
    flag = ["#.......", "########", "#%s%s%s%s%s%s#" % (b1, b1, b1, a1, a1, a1), "#%s%s%s%s%s%s#" % (a1, a1, "s", "s", a1, a1), "#%s%s%s%s%s%s#" % (a1, a1, a1, a1, a1, c1), "#%s%s%s%s###" % (a1, c1, c1, c1), "#####...", "#.......", "#......."]
    if name == "off": flag = [row.replace("s", "c") for row in flag]
    small("gate_" + name, [row + "." for row in flag])
    small("strip_" + name, ["#####", "#%s%s%s#" % (b1, a1, a1), "#%s%s%s#" % (a1, a1, c1), "#####", "#....", "#...."])
small("strip_tick", ["......##", ".....#O#", "##..#Oo#", "#O##Oo#.", "#oOOo#..", ".#oo#...", "..##...."])
