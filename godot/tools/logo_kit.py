"""Pixel-art kit for the logo concepts (bake_logo_concepts.py): hand-drawn letters, wood, snow, trees, the cabin, Biscuit.
One array cell is one art pixel. Nothing is resized, rotated or smoothed, so everything stays on one grid."""
import math
import numpy as np
from PIL import Image

HEX = {
    "#": "#2E1E1A",                                                                                   # outline, as in the UI
    "x": "#46291D", "l": "#5E3A27", "m": "#744A31", "w": "#8A5A3C", "h": "#A87650", "H": "#C4926A",   # wood, dark to light
    "X": "#5E3622", "L": "#7A4A2E", "M": "#8C5233", "W": "#A4633C", "i": "#DDA468", "I": "#F3C88C",   # lit wood
    "d": "#A8703F", "c": "#D9A871", "C": "#EFCB98",                                                   # cut end grain
    "s": "#F7FBFF", "t": "#DCE7F3", "b": "#B9CBE0", "B": "#8FA6C6",                                   # snow
    "p": "#FAECD0", "q": "#F3E0BC", "r": "#E8D0A8", "y": "#FFF8E6", "k": "#C9A97E",                   # paper, cream
    "n": "#4B3A35", "D": "#7A6560", "N": "#B5A39A",                                                   # iron, stone
    "g": "#FFC983", "G": "#FFE7A8", "o": "#D9963F", "O": "#B86E2C",                                   # lamplight
    "f": "#C8423A", "F": "#E8705E", "R": "#8E2C2C",                                                   # red
    "e": "#3E6B3A", "E": "#5E8F4A", "j": "#264A3A", "J": "#1B3530", "K": "#38644A",                   # pine
    "1": "#1A2340", "2": "#24325A", "3": "#33477A", "4": "#4C669C", "5": "#7C96C4",                   # night
    "a": "#E8954A", "A": "#C46A2C", "z": "#F6B56E", "P": "#E99A94", "S": "#5A4A5E",                   # Biscuit; S: soft plum
}
PAL = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in HEX.items()}

# ---- lettering ---------------------------------------------------------------------------------
PLUMP = {   # 18 high, strokes of 5: big and round
"C": """....#######....
..###########..
.#############.
.#############.
######...######
#####.....#####
#####......###.
#####..........
#####..........
#####..........
#####..........
#####..........
#####......###.
######...######
.#############.
.#############.
..###########..
....#######....""",
"A": """....#######....
..###########..
.#############.
.#############.
######...######
#####.....#####
#####.....#####
#####.....#####
#####.....#####
###############
###############
###############
###############
#####.....#####
#####.....#####
#####.....#####
#####.....#####
.###.......###.""",
"B": """.###########...
#############..
##############.
##############.
#####....#####.
#####.....####.
#####....#####.
#############..
############...
#############..
##############.
#####....######
#####.....#####
#####....######
###############
##############.
#############..
.###########...""",
"I": """.#########.
###########
###########
.#########.
...#####...
...#####...
...#####...
...#####...
...#####...
...#####...
...#####...
...#####...
...#####...
...#####...
.#########.
###########
###########
.#########.""",
"N": """.####......###.
######....#####
######....#####
#######...#####
#######...#####
########..#####
########..#####
#########.#####
#########.#####
#####.#########
#####.#########
#####..########
#####..########
#####...#######
#####...#######
#####....######
#####....######
.###......####.""",
"K": """.###......####.
#####....######
#####...#######
#####..#######.
#####.#######..
############...
###########....
##########.....
#########......
#########......
##########.....
###########....
############...
#####.#######..
#####..#######.
#####...#######
#####....######
.###......####.""",
"E": """.############.
##############
##############
#############.
#####.........
#####.........
#####.........
###########...
############..
############..
###########...
#####.........
#####.........
#####.........
#############.
##############
##############
.############.""",
"P": """.###########...
#############..
##############.
##############.
#####....######
#####.....#####
#####.....#####
#####....######
##############.
##############.
#############..
###########....
#####..........
#####..........
#####..........
#####..........
#####..........
.###...........""",
"R": """.###########...
#############..
##############.
##############.
#####....######
#####.....#####
#####....######
##############.
##############.
#############..
###########....
###########....
#####.######...
#####..######..
#####...######.
#####....######
#####....######
.###......####."""}

CHUB = {   # 12 high, strokes of 4: the same hand, for boards
"C": """..#######..
.#########.
###########
####...####
####...####
####.......
####.......
####...####
####...####
###########
.#########.
..#######..""",
"A": """..#######..
.#########.
###########
####...####
####...####
####...####
###########
###########
###########
####...####
####...####
####...####""",
"B": """#########..
##########.
##########.
####..####.
####..####.
#########..
##########.
####...####
####...####
###########
##########.
#########..""",
"I": """########
########
########
..####..
..####..
..####..
..####..
..####..
..####..
########
########
########""",
"N": """####....####
#####...####
#####...####
######..####
######..####
#######.####
####.#######
####..######
####..######
####...#####
####...#####
####....####""",
"K": """####...####
####..#####
####.#####.
#########..
########...
#######....
#######....
########...
#########..
####.#####.
####..#####
####...####""",
"E": """##########
##########
##########
####......
####......
########..
########..
####......
####......
##########
##########
##########""",
"P": """#########..
##########.
###########
####...####
####...####
####...####
###########
##########.
#########..
####.......
####.......
####.......""",
"R": """#########..
##########.
###########
####...####
####...####
###########
##########.
#########..
#########..
####.#####.
####..#####
####...####"""}

SERIF = {   # 14 high, thick and thin strokes with feet: an old inn sign
"C": """...######.##
..##########
.#####..####
.####.....##
#####......#
####........
####........
####........
####........
#####......#
.####.....##
.#####..####
..#########.
...######...""",
"A": """.....####.....
.....####.....
....######....
....######....
...###.###....
...##..####...
...##...###...
..###...####..
..##########..
..##########..
.###.....###..
.##......####.
#####...######
#####...######""",
"B": """#########...
##########..
.####..####.
.####...###.
.####...###.
.####..###..
.########...
.#########..
.####..####.
.####...####
.####...####
.####..#####
###########.
##########..""",
"I": """######
######
.####.
.####.
.####.
.####.
.####.
.####.
.####.
.####.
.####.
.####.
######
######""",
"N": """#####....####
######...####
.#####....##.
.######...##.
.#######..##.
.##.####..##.
.##.#####.##.
.##..####.##.
.##..#######.
.##...######.
.##...######.
.##....#####.
####...#####.
####....####.""",
"K": """######..#####
######..#####
.####...###..
.####..###...
.####.###....
.#######.....
.######......
.#######.....
.########....
.####.####...
.####..####..
.####..####..
######..#####
######..#####""",
"E": """###########
###########
.####....##
.####.....#
.####......
.####..#...
.#######...
.#######...
.####..#...
.####......
.####.....#
.####....##
###########
###########""",
"P": """#########...
##########..
.####..####.
.####...####
.####...####
.####...####
.####..####.
.#########..
.########...
.####.......
.####.......
.####.......
######......
######......""",
"R": """#########....
##########...
.####..####..
.####...####.
.####...####.
.####..####..
.#########...
.########....
.########....
.####.####...
.####.####...
.####..####..
######..#####
######...####"""}

for f in (PLUMP, CHUB, SERIF):   # a slip in a letter's rows would skew it: catch it here
    n = {len(v.split("\n")) for v in f.values()}
    assert len(n) == 1, n
    for ch, v in f.items(): assert len({len(r) for r in v.split("\n")}) == 1, (ch, [len(r) for r in v.split("\n")])

def glyph(font, ch): return np.array([[c == "#" for c in r] for r in font[ch].split("\n")])

def text(font, word, gap=2, dy=None, ups=0):
    """The word as a mask, and each letter's (x, width). `dy` moves whole letters down."""
    gs = [glyph(font, c) for c in word]; dy = dy or [0] * len(gs)
    m = np.zeros((gs[0].shape[0] + max(dy), sum(g.shape[1] for g in gs) + gap * (len(gs) - 1)), bool); x = 0; at = []
    for g, d in zip(gs, dy):
        m[d:d + g.shape[0], x:x + g.shape[1]] |= g; at.append((x, g.shape[1])); x += g.shape[1] + gap
    return m, at

# ---- the canvas ----------------------------------------------------------------------------------
def shift(m, dx, dy):
    o = np.zeros_like(m); h, w = m.shape[:2]
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o

class Art:
    def __init__(s, w, h): s.w, s.h = w, h; s.a = np.zeros((h, w, 4), np.uint8)
    @property
    def mask(s): return s.a[..., 3] > 0
    def put(s, x, y, k):
        if k not in ". " and 0 <= x < s.w and 0 <= y < s.h: s.a[y, x] = PAL[k]
    def rect(s, x, y, w, h, k): s.a[max(y, 0):max(y + h, 0), max(x, 0):max(x + w, 0)] = PAL[k]; return s
    def map(s, x, y, rows, flip=False):
        for j, r in enumerate(rows.strip("\n").split("\n") if isinstance(rows, str) else rows):
            for i, k in enumerate(r[::-1] if flip else r): s.put(x + i, y + j, k)
        return s
    def fill(s, m, k, x=0, y=0):
        """Paint mask `m` with its corner at x, y."""
        for j, i in zip(*np.nonzero(m)): s.put(x + i, y + j, k)
        return s
    def blit(s, o, x=0, y=0):
        for j, i in zip(*np.nonzero(o.mask)):
            if 0 <= y + j < s.h and 0 <= x + i < s.w: s.a[y + j, x + i] = o.a[j, i]
        return s
    def disc(s, cx, cy, r, k): return s.fill(disc(s.w, s.h, cx, cy, r), k)
    def outline(s, k="#", diag=False):
        m = s.mask; o = shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
        if diag: o |= shift(m, 1, 1) | shift(m, -1, 1) | shift(m, 1, -1) | shift(m, -1, -1)
        s.a[o & ~m] = PAL[k]; return s
    def flip(s): o = Art(s.w, s.h); o.a = s.a[:, ::-1].copy(); return o
    def crop(s, pad=2):
        ys, xs = np.nonzero(s.mask); o = Art(xs.max() - xs.min() + 1 + pad * 2, ys.max() - ys.min() + 1 + pad * 2)
        o.a[pad:o.h - pad, pad:o.w - pad] = s.a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; return o
    def img(s, k=1): return Image.fromarray(s.a, "RGBA").resize((s.w * k, s.h * k), Image.NEAREST)

def disc(w, h, cx, cy, r):
    y, x = np.mgrid[0:h, 0:w]; return (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * 0.6

WAVE = "2233443322122334554332211233443322334432211223455433221223344332"

def lumps(i, seed): return math.sin(i / 5.3 + seed * 1.7) * 0.6 + math.sin(i / 2.9 + seed * 0.9) * 0.4   # -1..1, soft heaps

def snow_on(a, m, high=4, seed=0, drip=True, least=3, over=1, lean=0):
    """Snow lying on top of mask `m` (canvas-sized): round-shouldered heaps, blue where they hang over the edge."""
    tops = np.where(m.any(0), m.argmax(0), -1); runs = []; x = 0
    while x < a.w:
        if tops[x] < 0: x += 1; continue
        e = x + 1
        while e < a.w and tops[e] >= 0 and abs(tops[e] - tops[e - 1]) <= 2: e += 1
        runs.append((x, e)); x = e
    for l, r in runs:
        if r - l < least: continue
        small = r - l < 24
        for i in range(l - over, r + over):
            t = tops[min(max(i, l), r - 1)]; edge = min(i - l + over, r - 1 + over - i)
            full = min(high, (r - l + 1) // 3) + (lean * math.sin(i / 4.2 + seed + l) if r - l > 8 else 0) if small else high + lumps(i, seed)
            up = max(0, round(min(full, [0, 2, 3, 4, 4.6, 5][edge] if edge < 6 else 99)))
            dn = min(max(0, round(0.9 + 1.7 * math.sin(i / 2.6 + seed) * (0.6 + 0.4 * math.sin(i / 7.1 + seed * 2)))), edge + 1) if drip else 0
            for y in range(t - up, t + dn + 1): a.put(i, y, "s")
            a.put(i, t + dn, "b" if dn > 1 else "t")
            if dn > 1: a.put(i, t + dn - 1, "t")
    return a

def icicles(a, y, items):
    for x, n in items:
        for j in range(n): a.put(x, y + j, "s" if j < n // 2 else "t" if j < n - 1 else "b")
        for j in range(n // 2): a.put(x + 1, y + j, "t" if j < n // 2 - 1 else "b")

def letters(m, top, face, foot, hi, lo, side=None, deep=0, edge=None, thick=1, glint=None, at=()):
    """A raised word: three flat bands of colour, a lit top edge, a shaded foot, `deep` pixels of thickness, an outline."""
    p = thick + 1; h, w = m.shape; a = Art(w + p * 2, h + deep + p * 2)
    M = np.zeros((a.h, a.w), bool); M[p:p + h, p:p + w] = m
    if side:
        for d in range(deep, 0, -1): a.a[shift(M, 0, d)] = PAL[side[0] if d < deep or len(side) < 2 else side[1]]
    y = np.arange(a.h)[:, None] - p
    a.a[M] = PAL[face]; a.a[M & (y < h * 0.38)] = PAL[top]; a.a[M & (y >= h * 0.72)] = PAL[foot]
    if lo: a.a[M & ~shift(M, 0, -1)] = PAL[lo]
    if hi: a.a[M & ~shift(M, 0, 1)] = PAL[hi]
    if glint:
        for x, _ in at: a.map(p + x + 1, p + 2, [glint + glint, glint])
    if edge:
        for _ in range(thick): a.outline(edge, diag=_ > 0 or thick == 1)
    return a

# ---- wood ----------------------------------------------------------------------------------------
GRAIN = [(2, 1, 9, "h"), (15, 2, 7, "m"), (27, 1, 6, "m"), (38, 2, 11, "h"), (54, 1, 8, "m"), (68, 2, 6, "h"), (79, 1, 10, "m"), (95, 2, 8, "h"), (110, 1, 9, "m"), (125, 2, 7, "h")]

def board(m, planks=(), seed=0, tone="xlmwhH", rim=True):
    """Wood in the shape of mask `m`: grain, seams at the given rows, a lit top edge and a dark foot. No outline yet."""
    x_, l, mm, w, h_, H = tone; a = Art(m.shape[1], m.shape[0]); a.a[m] = PAL[w]; T = {"h": h_, "m": mm}
    cuts = [0, *planks, a.h]
    for n, (t, b) in enumerate(zip(cuts, cuts[1:])):
        for gx, gy, ln, k in GRAIN:
            for y in (t + 1 + gy, b - 2 - gy):
                X = (gx + n * 23 + seed * 17 + (31 if y > t + 1 + gy else 0)) % 136
                for i in range(ln):
                    if t < y < b and X + i < a.w and m[y, X + i]: a.put(X + i, y, T[k])
        if t:
            row = np.zeros_like(m); row[t] = True; a.a[m & row] = PAL[x_]; row = shift(row, 0, 1); a.a[m & row] = PAL[h_]
    if rim:
        a.a[m & ~shift(m, 0, -1)] = PAL[l]; a.a[m & ~shift(m, -1, 0)] = PAL[mm]; a.a[m & ~shift(m, 1, 0)] = PAL[h_]; a.a[m & ~shift(m, 0, 1)] = PAL[H]
    return a

def rmask(w, h, cut=1):
    m = np.ones((h, w), bool)
    for i in range(cut):
        for j in range(cut - i): m[i, j] = m[i, w - 1 - j] = m[h - 1 - i, j] = m[h - 1 - i, w - 1 - j] = False
    return m

def nail(a, x, y): a.map(x, y, ["Nn", "n#"])

def post(a, x, y, w, h, tone="xlmwhH", marks=0):
    x_, l, mm, wd, h_, H = tone
    for i in range(w): a.rect(x + i, y, 1, h, H if i == 0 and w > 5 else h_ if i <= w // 5 else l if i >= w - max(1, w // 5) else wd)
    for j in range(marks, h - 6, 13):
        for i in range(5): a.put(x + 2 + (j // 13) % max(1, w - 4), y + j + i, mm)
        for i in range(3): a.put(x + 1 + (j // 13 * 2 + 1) % max(1, w - 3), y + j + 7 + i, mm)

LOG_END = """..ddd..
.dCCCd.
dCcccCd
dCcdcCd
dCcccCd
.dCCCd.
..ddd.."""

# ---- sprites -------------------------------------------------------------------------------------
def pine(tiers=4, w0=3, seed=0, snowy=True):
    """A plump little fir: each skirt wider than the last, snow on its shoulders."""
    step = 5; half = w0 + tiers * 2 + 2; a = Art(half * 2 + 3, tiers * step + 10); cx = half + 1
    a.rect(cx - 1, tiers * step + 3, 3, 4, "l"); a.rect(cx - 1, tiers * step + 3, 1, 4, "w")
    for t in reversed(range(tiers)):
        top = 2 + t * step
        for j in range(step + 3):
            r = min((w0 - 2 + t * 2) * (j + 1) // (step + 1) + (1 if j else 0), w0 + t * 2)
            for i in range(-r, r + 1):
                k = "K" if i < -r // 3 else "j" if i < r // 2 + 1 else "J"
                if j == step + 2 and (i + t + seed) % 3 == 0: continue
                a.put(cx + i, top + j, k)
            if snowy:
                for i in range(-r, r + 1):
                    d = "2312032213021320"[(i + t * 5 + seed * 3) % 16]
                    if (0 if t == 0 else 3) <= j < int(d) + (2 if t == 0 else 3): a.put(cx + i, top + j, "s" if i < r // 3 + 1 else "b")
    return a.outline("#").crop(0)

def smoke(a, x, y, puffs, k="sb"):
    for dx, dy, r in puffs:
        a.disc(x + dx, y + dy, r, k[1]); a.disc(x + dx - (r > 1), y + dy - 1, r - (r > 2), k[0])

def window(a, x, y, w, h, cross=True):
    a.rect(x - 1, y - 1, w + 2, h + 2, "x"); a.rect(x, y, w, h, "g"); a.rect(x, y, w, max(1, h // 2), "G")
    if cross: a.rect(x + w // 2, y, 1, h, "l"); a.rect(x, y + h // 2, w, 1, "l")
    a.rect(x - 1, y + h + 1, w + 2, 1, "s")

def cabin(w=38, wall=16, door=True, chimney=True, puff=True, log=4):
    """The cabin from the front: log walls, a steep roof under thick snow, lamplight in every window. `w`: the wall, even."""
    ov = 5; half = w // 2; rh = half + ov; up = 32; a = Art(w + ov * 2 + 8, up + rh + wall + 6); cx = a.w // 2; eave = up + rh - 1; L = cx - half
    if chimney:
        X = cx + half // 2; Y = eave - half // 2 - 15
        a.rect(X, Y, 7, 18, "D")
        for j in range(18):
            for i in range(7):
                if j % 4 == 3: a.put(X + i, Y + j, "n")
                elif (i + (j // 4 % 2) * 2) % 4 == 3: a.put(X + i, Y + j, "n")
                elif j % 4 == 0: a.put(X + i, Y + j, "N")
        a.rect(X - 1, Y - 1, 9, 2, "D"); a.rect(X - 1, Y - 3, 9, 2, "s"); a.rect(X, Y - 4, 6, 1, "s"); a.rect(X - 1, Y - 1, 9, 1, "b")
    # gable and wall, in logs
    for y in range(eave - half + 2, eave + wall):
        r = min(half, y - (eave - half) - 1)
        j = (y - eave) % log
        a.rect(cx - r, y, r * 2, 1, "h" if j == 0 else "l" if j == log - 1 else "w")
    for y in range(eave, eave + wall, log):       # log ends past the corners
        for X in (L - 2, L + w - 1):
            n = min(log - 1, eave + wall - y); a.rect(X, y, 3, n, "c"); a.put(X + 1, y + min(1, n - 1), "d")
            if n == log - 1 and y + n < eave + wall: a.rect(X, y + n, 3, 1, "l")
    # shade under the eaves
    for i in range(half + 1):
        for s in (-1, 0):
            X = cx + (i if s == 0 else -i - 1)
            for d in (0, 1): a.put(X, eave - half + i + 2 + d, "x")
    # roof: a board edge, then snow
    for i in range(rh):
        for X in (cx - 1 - i, cx + i):
            y = eave - half + i
            a.put(X, y + 1, "m"); a.put(X, y, "h")
            t = 5 + (1 if (i * 5 // 7) % 3 == 0 else 0) - (2 if i == rh - 1 else 1 if i == rh - 2 else 0)
            for d in range(1, t + 1): a.put(X, y - d, "s")
            a.put(X, y - 1, "b" if X >= cx else "t")
            if i % 6 in (3, 4): a.put(X, y, "t")
            if X >= cx: a.put(X, y - 2, "t")
    for x in (cx - 1, cx): a.put(x, eave - half - 6, "s")
    base = eave + wall
    if door:
        dw = 8; dh = min(12, wall - 1); x = cx - dw // 2
        a.rect(x - 1, base - dh - 1, dw + 2, dh + 1, "x"); a.rect(x, base - dh, dw, dh, "f"); a.rect(x, base - dh, 1, dh, "F"); a.rect(x + dw - 1, base - dh, 1, dh, "R")
        a.rect(x + 3, base - dh, 1, dh, "R"); a.rect(x + 2, base - dh + 2, dw - 4, 3, "G"); a.put(x + dw - 2, base - dh // 2 + 1, "G")
        ws = (half - dw // 2 - 1) - 7
        if ws >= 0:
            for X in (L + (half - 5 - 6) // 2, L + w - (half - 5 - 6) // 2 - 6): window(a, X, base - dh + 2, 6, 6)
    window(a, cx - 3, eave - half // 2 + 1 - 2, 6, 5)
    a.outline("#")
    if chimney and puff: s = Art(a.w, a.h); smoke(s, cx + half // 2 + 3, eave - half // 2 - 22, [(0, 0, 1.5), (2, -4, 2.5), (6, -9, 3.5)]); s.outline("#"); s.blit(a); a = s
    return a

# Biscuit, asleep and sitting
LOAF = """
.#.......#...............
#a#.....#a#..............
#aa#####aa#....#####.....
#PaAaAaAaP#.###aAaaa##...
#aaaAaAaaa##aAaaAaaAaa#..
#aaaaaaaaaaaaAaaAaaAaaa#.
##a#aa#a#aaaaaAaaAaaAaa#.
#a#aaaa#aaaaaaAaaAaaAaaa#
#Pyyy#yyyPaaaaaaaaaaaaaa#
#ayyyyyyyaaaaaaaaaaaaaAA#
.#ayyyyyaaayyyaaaaaaaaAA#
..#######################"""
TAIL = """
#aa#
#AA#
#aa#
#aa#
#AA#
#aa#.
.#aa#
.#yy#
..##."""
SIT = """
.#........#....
#a#......#a#...
#aa######aa#...
#PaaAaaAaaP#...
#aaaAaaAaaa#...
#aaaaaaaaaa#...
#ay#aaaay#a#...
#a##aaaa##a#...
#PyyyPPyyyP#...
.#ayyyyyya#....
..#aayyaa#..##.
.#aayyyyaa##aa#
.#Aayyyyaa##AA#
#aaayyyyaaa#aa#
#AAaayyaaAA#aa#
#aaaayyaaaa#AA#
#AaaayyaaaAaaa#
#aayyaayyaaaa#.
.############.."""

LANTERN = """
....#....
...#.#...
...###...
..#nnn#..
.#nDDnn#.
.#######.
.#gGGGg#.
.#gGyGg#.
.#GGyyG#.
.#GyyyG#.
.#gGyGg#.
.#oggGo#.
.#######.
.#nDnnn#.
..#####.."""

def star(a, x, y, big=False, k="G"):
    a.put(x, y, "y")
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): a.put(x + dx, y + dy, k)
    if big:
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)): a.put(x + dx, y + dy, "o" if k == "G" else "b")

def flake(a, x, y, k="s"):
    for dx, dy in ((0, 0), (1, 1), (-1, -1), (1, -1), (-1, 1), (2, 0), (-2, 0), (0, 2), (0, -2)): a.put(x + dx, y + dy, k)

def crest(x0, x1, y, h, i):
    """The snow bank's top row at column i: nearly flat, thinning out softly at both ends."""
    u = abs(2 * (i - x0 + 0.5) / (x1 - x0) - 1); return y + round((h - 3) * (1 - (1 - u ** 5) ** 0.8) + lumps(i, x0) * 0.7 * (1 - u))

def ground(a, x0, x1, y, h, seed=0):
    for i in range(x0, x1):
        e = min(i - x0, x1 - 1 - i); c = crest(x0, x1, y, h, i); b = y + h - (2 if e < 4 else 1 if e < 12 else 0); d = b - c
        for j in range(c, b): a.put(i, j, "s" if j < c + max(1, d * 0.4 + lumps(i, seed + 3)) else "t" if j < b - max(1, d // 6) else "b")
