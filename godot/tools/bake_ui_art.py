"""The 2.0 UI's hand-placed pixel art (wood, paper, snow) as PNGs in assets/ui/pixel/, one file per box, one pixel per art pixel.
ui/pixel_ui.gd cuts them into nine-patches and scales them up. Every mark is placed by hand below: nothing is random.
The PNGs can also be edited directly in a pixel editor (then don't re-run this). Run from godot/: python tools/bake_ui_art.py (Pillow)"""
import math
from PIL import Image

PAL = {
    "#": "#2E1E1A",   # the logo's outline
    "x": "#46291D", "l": "#5E3A27", "m": "#744A31", "w": "#8A5A3C", "h": "#A87650", "H": "#C4926A",   # bark and plank, dark to light
    "X": "#5E3622", "L": "#7A4A2E", "M": "#8C5233", "W": "#A4633C", "i": "#DDA468", "I": "#F3C88C",   # the same wood with the light on it
    "d": "#A8703F", "c": "#D9A871", "C": "#EFCB98",                                                # cut end grain
    "s": "#F7FBFF", "t": "#DCE7F3", "b": "#B9CBE0",                                                # snow
    "p": "#FAECD0", "q": "#F3E0BC", "r": "#E8D0A8", "y": "#FFF8E6", "k": "#C9A97E",                  # paper
    "n": "#4B3A35", "D": "#7A6560", "N": "#B5A39A",                                                                # iron
    "g": "#FFC983", "G": "#FFE7A8", "o": "#D9963F", "O": "#B86E2C", "v": "#C3A68A", "V": "#D2B99F", "u": "#AD8F74", "U": "#8F725B",
    "P": "#FBE3DC",                                                                                # a cross word's blush
    "B": "#3F6F9E", "f": "#C8423A", "F": "#E8705E", "e": "#3E6B3A", "E": "#5E8F4A"}
PAL = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in PAL.items()}
PAL["~"] = (18, 10, 8, 140)   # the logo's drop shadow
LIT = dict(zip("xlmwhH", "XLMWiI"))
OFF = dict(zip("#xlmwhHnN", "UuuvvVVUV"))

class Art:
    def __init__(s, w, h): s.im = Image.new("RGBA", (w, h)); s.w, s.h = w, h
    def put(s, x, y, k):
        if k not in ". " and 0 <= x < s.w and 0 <= y < s.h: s.im.putpixel((x, y), PAL[k])
    def rect(s, x, y, w, h, k):
        for j in range(y, y + h):
            for i in range(x, x + w): s.put(i, j, k)
        return s
    def map(s, x, y, rows):
        for j, row in enumerate(rows):
            for i, k in enumerate(row): s.put(x + i, y + j, k)
        return s
    def marks(s, x, y, items):   # (dx, dy, run of keys)
        for dx, dy, run in items: s.map(x + dx, y + dy, [run])
        return s
    def wrapmarks(s, x, y, n, shift, items):   # the same, moved along and carried round a repeat of `n`
        for dx, dy, run in items:
            for i, k in enumerate(run): s.put(x + (dx + i + shift) % n, y + dy, k)
        return s
    def vmarks(s, x, y, items):
        for dx, dy, run in items: s.map(x + dx, y + dy, list(run))
        return s
    def recolour(s, m):
        a = Art(s.w, s.h); back = {PAL[k]: k for k in PAL}
        for j in range(s.h):
            for i in range(s.w):
                q = s.im.getpixel((i, j))
                if q[3]: a.put(i, j, m.get(back[q], back[q]))
        return a
    def save(s, name): s.im.save(f"assets/ui/pixel/{name}.png")

def snow(a, x, y, heights, droop):
    """Snow lying on row `y`: `heights` is how high it stands per column, `droop` how far it hangs over the edge. Outlined above,
    blue in the hollows and along the hanging edge."""
    H = [int(c) for c in heights]; D = [int(c) for c in droop]
    for i in range(len(H)):
        l, r = H[i - 1] if i else H[i], H[i + 1] if i + 1 < len(H) else H[i]
        for k in range(-D[i] + 1, H[i] + 1): a.put(x + i, y - k + 1, "s")
        if H[i] > 1: a.put(x + i, y + 1 - 1, "t")
        if D[i] > 1 or H[i] <= 1: a.put(x + i, y + D[i], "b" if D[i] > 1 else "t")
        if H[i] < l or (H[i] < r and H[i] > 1): a.put(x + i, y - H[i] + 1, "t")   # a step down sits in shade
        a.put(x + i, y - H[i], "#")

# ---- the log frame ---------------------------------------------------------------------------------
END = ["....#####....",
       "..##hhhhw##..",
       ".#hwCCCCcwl#.",
       ".#wCCddddcl#.",
       "#hCCdccccdcl#",
       "#hCdccddccdl#",
       "#hCdcdxldcdl#",
       "#wCdccdxccdl#",
       "#wCcdcccxdcl#",
       ".#wccddddxl#.",
       ".#lwcccccll#.",
       "..##lllll##..",
       "....#####...."]
TW, TH = 96, 64          # how much log is drawn before it repeats
LT, RB = 14, 15

def hlog(a, x, y, w, marks):
    for j, k in enumerate("#hwwwwml#"): a.rect(x - 4, y + j, w + 8, 1, k)   # a little longer than its gap: the round ends sit on it
    a.marks(x, y, marks)

def vlog(a, x, y, h, marks):
    for i, k in enumerate("#hwwwwml#"): a.rect(x + i, y - 5, 1, h + 9, k)
    a.vmarks(x, y, marks)

def panel():
    w, h, top = LT + TW + RB, 17 + TH + 14, 4
    a = Art(w, h); R, B = w - 1 - 13, h - 1 - 13
    a.rect(11, 14, w - 22, h - 26, "p")
    a.rect(6, h - 3, w - 10, 1, "~"); a.rect(w - 3, 10, 1, h - 18, "~")
    # top and bottom logs: long bark lines, two knots, worn highlights
    hlog(a, 12, top + 2, w - 26, [(5, 3, "mmmmmmm"), (9, 5, "lmmmml"), (21, 2, "hhhhhhhhh"), (24, 4, "mmmmm"), (33, 6, "llllllll"), (38, 3, "lll"), (37, 4, "lxxxl"), (38, 5, "lll"), (43, 2, "hhhh"),
        (45, 4, "mmmmmmmmm"), (51, 1, "HHHHHH"), (56, 5, "mmmm"), (63, 3, "mmmmmmmmmm"), (67, 2, "hhhhhh"), (71, 6, "lllll"), (78, 4, "ll"), (77, 5, "lxxl"), (84, 3, "mmmmm"), (88, 1, "HHHH"), (90, 5, "mmmmmm")])
    hlog(a, 12, B + 2, w - 26, [(3, 2, "hhhhhh"), (7, 4, "mmmmmmmm"), (12, 1, "HHHHH"), (19, 5, "llmmm"), (26, 3, "mmmmmm"), (31, 6, "lllllll"), (40, 4, "mmmmm"), (44, 2, "hhhhhhhh"), (55, 3, "lll"), (54, 4, "lxxxl"), (55, 5, "lll"),
        (61, 5, "mmmmmmm"), (64, 1, "HHHH"), (70, 3, "mmmmmmmm"), (76, 6, "lllll"), (83, 4, "mmmmmm"), (87, 2, "hhhhh"), (92, 5, "mmm")])
    vlog(a, 2, 15, h - 29, [(3, 4, "mmmmmmm"), (5, 9, "mmmm"), (2, 14, "hhhhhh"), (4, 18, "lll"), (3, 17, "lxxxl"), (5, 18, "lll"), (1, 26, "HHHHH"), (5, 27, "mmmmmmm"), (3, 33, "mmmmm"), (6, 36, "lllll"), (2, 42, "hhhhh"), (4, 44, "mmmmmmmm"), (3, 55, "mmmm"), (5, 58, "mmmmm")])
    vlog(a, R + 2, 15, h - 29, [(4, 3, "mmmmm"), (2, 8, "hhhhhhh"), (5, 13, "mmmmmm"), (3, 21, "mmmmmmm"), (1, 30, "HHHH"), (6, 24, "lllll"), (3, 38, "lll"), (4, 37, "lxxxl"), (5, 38, "lll"), (2, 46, "hhhh"), (4, 48, "mmmmmmm"), (6, 52, "llll"), (3, 58, "mmmmm")])
    # paper: the logs' shade along the top and left, a lighter foot
    a.rect(11, top + 11, w - 23, 1, "r"); a.rect(11, top + 12, w - 23, 1, "q"); a.rect(11, top + 11, 1, B - top - 9, "r"); a.rect(12, top + 13, 1, B - top - 12, "q")
    a.rect(12, B + 1, w - 24, 1, "q")
    for cx, cy in ((0, top), (R, top), (0, B), (R, B)): a.map(cx, cy, END)
    a.map(LT - 2, top + 11, ["rrr", "rq"]).map(R - 1, top + 11, ["rrr", ".qr"])
    # snow: drifts on the top log, a cap on each log end
    drift = "222333344443333222211112222333322221111122233334444444333322221112222222333332222111122223333222"
    hang  = "111122221111111122111111111233211111111111112211111111111222111111111112332111111111112211111111"
    snow(a, LT, top + 3, drift, hang)
    snow(a, 2, top + 2, "012333332", "011222110"[:9]); snow(a, 11, top + 3, "222", "111")
    snow(a, R + 2, top + 2, "233333210", "112222110"); snow(a, R - 1, top + 3, "222", "111")
    return a

# ---- planks ------------------------------------------------------------------------------------------
PW = 64   # plank drawn before it repeats, between two 8-pixel ends with a nail in each

def plank(top, snowy, down=False, rows=17, nails=True, shift=0, grain=True):
    w, h = 8 + PW + 9, top + rows + 1
    a = Art(w, h); y = top + (1 if down else 0); bw = w - 1
    if not down: a.rect(2, y + rows, bw - 1, 1, "~"); a.rect(bw, y + 2, 1, rows - 1, "~"); a.put(bw - 1, y + rows - 1, "~")   # and behind the rounded corner
    a.rect(1, y, bw - 2, rows, "#"); a.rect(0, y + 1, bw, rows - 2, "#")
    a.rect(1, y + 1, bw - 2, rows - 2, "w"); a.rect(1, y + 1, bw - 2, 1, "h"); a.rect(1, y + rows - 2, bw - 2, 1, "l"); a.rect(bw - 2, y + 2, 1, rows - 4, "m")
    a.put(1, y + 1, "H"); a.rect(1, y + 2, 1, rows - 5, "h")
    if rows > 10:
        # the grain runs along the top and the foot of the board: the rows between are the letters', and a dark mark there reads as a stray dot
        f = rows - 4
        if grain: a.wrapmarks(8, y, PW, shift, [(2, 3, "mmmmmmm"), (6, 2, "mmm"), (15, 3, "hhhhhh"), (24, 2, "mmmm"), (28, 3, "mmmmmmmm"), (41, 3, "mmmm"), (48, 2, "hhh"), (49, 3, "mmmmm"), (57, 3, "hhhhh"),
            (0, f, "mmmmmmmm"), (5, f + 1, "llll"), (12, f + 1, "mmmmm"), (19, f, "hhhhhh"), (28, f + 1, "mmmmmm"), (36, f, "mll"), (35, f + 1, "mlxlm"), (43, f, "hhhhhhh"), (50, f + 1, "mmmmmmm"), (59, f, "mmmm")])
        a.marks(1, y, [(1, f - 1, "mmm"), (2, 3, "mm")]).marks(bw - 8, y, [(1, 3, "mmm"), (2, f, "mmmm")])
        if nails:
            for nx in (4, bw - 6): a.map(nx, y + rows // 2 - 1, ["Nn", "nn"])
    else:
        a.marks(4, y, [(3, 3, "mmmmm"), (14, 5, "mmmmmm"), (27, 3, "hhhhh"), (36, 5, "mmmm"), (47, 3, "mmmmmm"), (58, 5, "mmmm")])
    if snowy:
        snow(a, 1, y + 1, "1222222333332222111112222333333222211111222233322221111222333322221111222333222"[:bw - 2], "0111111122111111111111111223211111111111122111111111111111222111111111111211110"[:bw - 2])
    return a

def states(name, top, snowy, rows=17, nails=True, shift=0):
    n = plank(top, snowy, False, rows, nails, shift)
    n.save(name); n.recolour(LIT).save(name + "_lit"); plank(top, snowy, True, rows, nails, shift).recolour(LIT).save(name + "_down")
    plank(top, False, False, rows, nails, shift).recolour(OFF).save(name + "_off")

# ---- snow on its own ---------------------------------------------------------------------------------
def drift():
    a = Art(28, 8); snow(a, 0, 6, "0011223344555544433222211100", "1" * 28)
    for x in range(28): a.im.putpixel((x, 7), PAL["b"] if 2 < x < 25 else (0, 0, 0, 0))
    return a


# ---- small parts -------------------------------------------------------------------------------------
def sign():
    """The board a heading is lettered on, nailed over the top log."""
    a = plank(4, True, False, 16)
    for y in range(a.h): a.im.putpixel((a.w - 1, y), (0, 0, 0, 0))   # no shadow down its side: it would fall on the snow
    return a

def empty():
    """What hangs in an empty save slot's frame: the inn in the snow, only pencilled in."""
    a = Art(48, 27).rect(0, 0, 48, 27, "q")
    a.rect(0, 21, 48, 6, "p").rect(6, 20, 13, 1, "p").rect(33, 20, 11, 1, "p")                             # snow
    for x, y, n in ((6, 8, 5), (40, 6, 6), (12, 12, 3)):                                                   # pines
        for j in range(n * 2): a.rect(x - j // 2 + (j % 4 == 3), y + j, 1 + 2 * (j // 2) - 2 * (j % 4 == 3), 1, "r")
        a.rect(x, y + n * 2, 1, 2, "k")
    for j in range(5): a.rect(20 - j, 9 + j, 11 + 2 * j, 1, "r")                                           # roof, walls, door, window
    a.rect(15, 14, 21, 1, "k").rect(18, 15, 15, 6, "r").rect(18, 15, 1, 6, "k").rect(32, 15, 1, 6, "k").rect(18, 20, 15, 1, "k")
    a.rect(27, 16, 3, 4, "k").rect(21, 16, 4, 3, "y").rect(21, 19, 4, 1, "k")
    a.rect(28, 6, 3, 3, "k").rect(29, 3, 1, 2, "r").rect(30, 1, 2, 1, "r")                                 # chimney and smoke
    return a

def photo(): return Art(17, 17).map(0, 0, [
    ".###############", "#hhhhhhhhhhhhhhw#", "#hwwwwwmmwwwwwml#", "#hw###########ml#", "#hw#rrrrrrrrr#ml#"] + ["#hw#ryyyyyyyy#ml#"] * 3 + ["#hm#ryyyyyyyy#ll#"] + ["#hw#ryyyyyyyy#ml#"] * 4 +
    ["#hw###########ml#", "#wmmmmllmmmmmmll#", "#lllllllllllllll#", ".###############."]).map(16, 0, ["."])

def card(on):
    e, f, b = ("#", "g", "y") if on else ("k", "q", "q")
    a = Art(24, 20)
    a.rect(1, 0, 22, 20, e).rect(0, 1, 24, 18, e).rect(1, 1, 22, 18, f).rect(2, 2, 20, 16, b)
    a.map(17, 0, [e * 2 + ".....", f + e * 2 + "....", b + e + "r" + e + "...", b + e + "rr" + e + "..", b + e + "rrr" + e + ".", b + e * 6, b * 5 + f + e])   # a folded corner
    for x in range(19, 24):
        for y in range(0, x - 18): a.im.putpixel((x, y), (0, 0, 0, 0))
    return a

KNOB = ["..#####..", ".#hhhhl#.", "#hCCCccl#", "#hCdddcl#", "#hCdxdcl#", "#hcdddcl#", "#wccccll#", ".#lllll#.", "..#####.."]   # a slice of a small log

def groove(fill):
    a = Art(12, 6)
    a.rect(1, 0, 10, 6, "#").rect(0, 1, 12, 4, "#")
    if fill: a.rect(1, 1, 10, 4, "o").rect(1, 1, 10, 1, "G").rect(1, 2, 10, 1, "g").rect(1, 4, 10, 1, "O")
    else: a.rect(1, 1, 10, 4, "l").rect(1, 1, 10, 1, "x").rect(1, 4, 10, 1, "m")
    return a

def switch(on):
    a = Art(25, 11)
    a.rect(2, 0, 21, 11, "#").rect(1, 1, 23, 9, "#").rect(0, 2, 25, 7, "#")
    a.rect(2, 1, 21, 9, "E" if on else "l").rect(1, 2, 23, 7, "E" if on else "l").rect(2, 1, 21, 1, "e" if on else "x").rect(1, 2, 1, 6, "e" if on else "x")
    for x, y in ((2, 1), (1, 2), (2, 9), (1, 8), (22, 1), (23, 2), (22, 9), (23, 8)): a.put(x, y, "#")   # nothing peeps out round the knob
    if on: a.map(5, 3, ["....y", "...yy", "y.yy.", "yyy..", ".y..."])   # a tick
    return a

HOLLY = [".##.....##.", "#EE##.##EE#", "#eEEE#EEEe#", "#eeEe#eEee#", ".#ee###ee#.", "..##FfFf##.", "...#ff#ff#.", "....##.##.."]

def hud_tile(lit):
    """The hotbar's wooden square, 34 across and 35 high: one board, no inner frame round the icon."""
    a = Art(35, 36)
    a.rect(2, 35, 32, 1, "~"); a.rect(34, 2, 1, 32, "~"); a.put(33, 34, "~")
    a.rect(1, 0, 32, 35, "#").rect(0, 1, 34, 33, "#")
    a.rect(1, 1, 32, 33, "w").rect(1, 1, 32, 1, "h").rect(1, 33, 32, 1, "l").rect(32, 2, 1, 31, "m").rect(1, 2, 1, 29, "h")
    a.put(1, 1, "H")
    a.marks(1, 1, [(3, 2, "mmmmmm"), (19, 1, "hhhhh"), (24, 4, "mmm"), (1, 9, "mm"), (28, 13, "mmm"), (2, 19, "hhh"), (27, 23, "hhhh"), (1, 27, "mmm"), (7, 30, "mmmmmmm"), (20, 31, "lllll")])
    return a.recolour(LIT) if lit else a

def key(): return Art(11, 12).map(0, 0, [".#########.", "#yyyyyyyyy#"] + ["#yppppppp" + "r#"] * 6 + ["#rrrrrrrrr#", "#kkkkkkkkk#", "#kkkkkkkkk#", ".#########."])
def slot(): return Art(7, 12).map(0, 0, ["..kkk.."] + ["..rqr.."] * 10 + ["..kkk.."])
def grip(): return Art(7, 17).map(0, 0, [".#####.", "#HhhhwL"[:6] + "#"] + ["#hwwml#"] * 4 + ["#lllll#", "#hhhhw#", "#lllll#", "#hhhhw#", "#lllll#", "#hhhhw#"] + ["#hwwml#"] * 3 + ["#mlllx#", ".#####."])
def fade():
    """Paper closing over a scrolled list's edge, in steps one art pixel deep."""
    a = Art(4, 9)
    for y, k in enumerate((255, 235, 205, 170, 135, 100, 68, 40, 18)):
        for x in range(4): a.im.putpixel((x, y), PAL["p"][:3] + (k,))
    return a
def tag(): return Art(7, 11).map(0, 0, [".#####.", "#EEEEE#"] + ["#EEEEe#"] * 7 + ["#eeeee#", ".#####."])
STAR = ["....#....", "...#G#...", "...#G#...", "####g####", "#GGgggoo#", ".#ggggo#.", "..#gog#..", ".#go#oo#.", ".##...##."]
def star(half=False):
    """A guest's star in the morning ledger; `half` keeps its left half lit and the rest pencilled on the paper."""
    a = Art(9, 9).map(0, 0, STAR)
    if half:
        for y, row in enumerate(STAR):
            for x in range(5, 9):
                if row[x] not in ".#": a.put(x, y, "r")
                elif row[x] == "#": a.put(x, y, "k")
    return a
SLIP = ["...##...", "..#Ff#..", "###ff###", "#yy##yy#", "#yyyyyy#", "#ykkkky#", "#yyyyyy#", "#ykkkky#", "#yyyyyy#", "#ykky###", "#yyyy#r#", "######.."]   # a note pinned to the page
LETTER = ["###########", "##yyyyyyy##", "#y#yyyyy#y#", "#yy#yyy#yy#", "#yyy#F#yyy#", "#yyyyfyyyy#", "#yyyyyyyyy#", "#rrrrrrrrr#", "###########"]   # sealed with red wax
# ---- over the scene: a guest's speech bubble, the tutorial's note, its arrow ----------------------------
BUBBLE = ["..#######..", ".#ppppppp#.", "#ppppppppp#"] + ["#ppppppppp#"] * 5 + ["#ppppppppp#", ".#rrrrrrr#.", "..#######.."]
TAIL = ["#ppppp#", "#rrrrr#", ".#rrr#.", "..#r#..", "...#..."]
def note_card():
    """A paper note to float over the scene: dark edged so it reads on snow, its corner folded, a drop shadow under it."""
    a = Art(25, 21)
    a.rect(2, 20, 23, 1, "~").rect(24, 2, 1, 18, "~")
    a.rect(1, 0, 22, 20, "#").rect(0, 1, 24, 18, "#").rect(1, 1, 22, 18, "p").rect(1, 18, 22, 1, "r").rect(22, 2, 1, 16, "r")
    a.map(17, 0, ["##.....", "p##....", "pr###..", "prkr##.", "prkkr##", "p######", "ppppp##"])   # a folded corner
    for x in range(19, 24):
        for y in range(0, x - 18): a.im.putpixel((x, y), (0, 0, 0, 0))
    return a
def pointer(turn):
    """The tutorial's arrow at the screen's edge (1.0's tutarrow path, M14 9 36 24 14 39 20 24 in 48), turned `turn` eighths."""
    import math
    poly = [(7, 4.5), (18, 12), (7, 19.5), (10, 12)]
    c, sn = math.cos(turn * math.pi / 4), math.sin(turn * math.pi / 4)
    poly = [(12 + (x - 12) * c - (y - 12) * sn, 12 + (x - 12) * sn + (y - 12) * c) for x, y in poly]
    if turn % 2: poly[1] = (21, 21)   # a diagonal tip rasterises blunt: reach it into the corner
    def inside(px, py):
        n, j, hit = len(poly), len(poly) - 1, False
        for i in range(n):
            (xi, yi), (xj, yj) = poly[i], poly[j]
            if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi: hit = not hit
            j = i
        return hit
    a = Art(24, 24)
    fill = {(x, y) for y in range(24) for x in range(24) if inside(x + 0.5, y + 0.5)}
    for x, y in fill: a.put(x, y, "G" if (x, y - 1) not in fill or (x, y - 2) not in fill else ("o" if (x, y + 1) not in fill else "g"))
    for y in range(24):
        for x in range(24):
            if (x, y) not in fill and any((x + dx, y + dy) in fill for dx in (-1, 0, 1) for dy in (-1, 0, 1)): a.put(x, y, "#")
    return a
def hud_bar():
    """A HUD meter's frame, 40 across (16 kept at each end, 8 repeat) and 13 high: a hollowed log with a round cut end and a
    nail at each side, snow lying on it. The hollow is rows 5-9, from 5 in at each side; PixelHud.log_bar fills it."""
    a = Art(40, 13)
    a.rect(2, 12, 37, 1, "~")
    a.rect(1, 3, 38, 9, "#").rect(0, 4, 40, 7, "#")
    a.rect(1, 4, 38, 7, "w").rect(2, 4, 36, 1, "h").rect(2, 10, 36, 1, "l")
    a.marks(0, 10, [(7, 0, "mmm"), (19, 0, "mm"), (28, 0, "mmm")])
    for x in (1, 36):   # the cut ends
        a.map(x, 4, [".hH", "hcH", "hCc", "hcd", "hCd", "wdd", ".ll"] if x == 1 else ["hh.", "Hcw", "Ccw", "cdm", "Cdm", "ddl", "ll."])
        a.put(x if x == 1 else 38, 4, "#"); a.put(x if x == 1 else 38, 10, "#")
    a.rect(4, 5, 32, 5, "#").rect(5, 6, 30, 4, "x")
    snow(a, 2, 3, "1122221111", "1121112111"); snow(a, 27, 3, "11122211", "11211121")
    return a

TINY = {"0": "### #.# #.# #.# ###", "2": "### ..# ### #.. ###", "4": "#.# #.# ### ..# ..#", "6": "### #.. ### #.# ###", "8": "### #.# ### #.# ###", "E": "### #.. ##. #.. ###", "F": "### #.. ##. #.. #.."}
CAN = ["..xx..x", ".xx.xx.", "xxxxxxx", "x.xxx.x", "xx.x.xx", "xxx.xxx", "xx.x.xx", "x.xxx.x", "xxxxxxx"]
def dial(n, start, sweep, marks, big, red, words, r_words):
    """A round gauge `n` across in a wooden rim with snow on top (3 rows over it, a shadow row under): `marks` ticks from `start`
    degrees clockwise over `sweep`, every `big`th long, red where `red(share)`, `words` [(share, text)] on a ring `r_words` out."""
    a = Art(n, n + 4); c = n // 2; r = n / 2
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c; d = math.hypot(dx, dy); lit = -(0.6 * dx + 0.8 * dy) / max(d, 1)
            if d > r: continue
            a.put(x, y + 4, "~")
            if d > r - 1.1 or r - 6.1 < d <= r - 5.1: k = "#"
            elif d > r - 5.1: k = "H" if lit > .75 and d > r - 3 else "h" if lit > .2 else "w" if lit > -.45 else "m" if lit > -.8 else "l"
            else: k = "k" if d > r - 7.1 and lit > .1 else "r" if d > r - 8.1 and lit > .5 else "y" if d < r - 12 and lit < 0 else "p"
            a.put(x, y + 3, k)
    at = lambda share, rad: (c + round(math.cos(math.radians(start - sweep * share)) * rad), 3 + c - round(math.sin(math.radians(start - sweep * share)) * rad))
    for i in range(121):   # the red stretch, a thin arc under its ticks
        if red(i / 120): a.put(*at(i / 120, r - 8.5), "F")
    for i in range(marks):
        s = i / (marks - 1)
        for k in range(4 if i % big == 0 else 2): a.put(*at(s, r - 8 - k), "f" if red(s) else "x")
    for s, t in words:
        x, y = at(s, r_words); x -= (4 * len(t) - 1) // 2
        for i, ch in enumerate(t): a.map(x + 4 * i, y - 2, [w.replace("#", "x") for w in TINY[ch].split()])
    q = n // 2
    snow(a, q - 10, 3, "112222333322222211111"[:21], "111121112111211112111"[:21])
    return a
def dial_speed():
    return dial(61, 225, 270, 17, 4, lambda s: s > .74, [(0, "0"), (.25, "20"), (.5, "40"), (.75, "60"), (1, "80")], 13)
def dial_fuel(low):
    a = dial(41, 200, 220, 9, 2, lambda s: s < .21, [(0, "E"), (1, "F")], 6)
    return a.map(17, 28, [r.replace("x", "f") if low else r.replace("x", "k") for r in CAN])

# ---- the sled run (scripts/hud_sled.gd) ----------------------------------------------------------------
def big(a):
    """`a` twice as large with its corners rounded on the art grid (EPX), so it is redrawn, not magnified."""
    b = Art(a.w * 2, a.h * 2); at = lambda x, y: a.im.getpixel((x, y)) if 0 <= x < a.w and 0 <= y < a.h else (0, 0, 0, 0)
    for y in range(a.h):
        for x in range(a.w):
            e, n, w, r, s = at(x, y), at(x, y - 1), at(x - 1, y), at(x + 1, y), at(x, y + 1)
            q = [w if w == n and w != s and n != r else e, n if n == r and n != w and r != s else e, s if s == w and s != r and w != n else e, r if r == s and r != n and s != w else e]
            for i, k in enumerate(q): b.im.putpixel((2 * x + i % 2, 2 * y + i // 2), k)
    return b
def star_off(): return Art(9, 9).map(0, 0, [r.replace("G", "q").replace("g", "q").replace("o", "r").replace("#", "k") for r in STAR])
def board():
    """The clock's board, 33 rows under 4 of snow, with an iron eye at each end for its ropes."""
    a = plank(4, True, False, 33, False)
    a.marks(1, 4, [(2, 11, "mmmmmm"), (4, 12, "mmm"), (a.w - 14, 9, "mmmmmmm"), (a.w - 11, 10, "hhhh"), (3, 20, "hhhh"), (a.w - 13, 21, "mmmmm")])   # grain at the ends only: the middle is the clock's
    for x in (9, a.w - 14): a.map(x, 6, [".nn.", "nNNn", "nNnn", ".nn."])
    return a
def song_record(turns=8, d=17):
    """The song sign's record, one frame a turn side by side: two glints and the gold mark on its red label go round, so the spin shows."""
    a = Art(d * turns, d); c = d // 2
    for n in range(turns):
        for y in range(-c, c + 1):
            for x in range(-c, c + 1):
                r = math.hypot(x, y)
                if r > c + 0.4: continue
                at = (math.degrees(math.atan2(y, x)) + 45 - n * 360 / turns) % 360   # how far round the record this pixel is
                if r < 0.5: k = "#"
                elif r < 3.3: k = "G" if min(at, 360 - at) < 28 else "f"
                elif r > c - 0.6 or r < 4: k = "#"
                else: k = "N" if min(at % 180, 180 - at % 180) < 8 else "D" if min(at % 180, 180 - at % 180) < 13 else "n" if round(r) % 2 else "#"
                a.put(n * d + c + x, c + y, k)
    return a
BELL = ["....#....", "...#f#...", "..#Ggo#..", ".#Gyggo#.", ".#Gyggo#.", ".#Ggggo#.", "#GggggoO#", "#########", "...#o#..."]   # the plain hand-bell shape: a sleigh bell this small reads as a purse
# the controller's buttons for the key caps (Keys.button_art): round, a letter or a PlayStation shape on dark plastic
SHAPES = {"a": [".##.", "#..#", "####", "#..#", "#..#"], "b": ["###.", "#..#", "###.", "#..#", "###."], "x": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"], "y": ["#...#", ".#.#.", "..#..", "..#..", "..#.."],
    "cross": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"], "circle": [".###.", "#...#", "#...#", "#...#", ".###."], "square": ["#####", "#...#", "#...#", "#...#", "#####"],
    "triangle": ["...#...", "..#.#..", "..#.#..", ".#...#.", "#######"], "start": ["#####", ".....", "#####", ".....", "#####"], "back": ["####..", "#..#..", "#.####", "####.#", "..#..#", "..####"]}
def pad_round(shape, face, hi, lo, ink):
    """13 x 13: a domed button, lit from above, its foot in shade, the shape in `ink`."""
    a = Art(13, 13)
    for y in range(13):
        for x in range(13):
            r = math.hypot(x - 6, y - 6)
            if r <= 6.4: a.put(x, y, "#" if r > 5.4 else lo if y >= 10 else hi if r > 4.3 and y <= 3 else face)
    rows = SHAPES[shape]
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c == "#": a.put(6 - len(row) // 2 + i + (1 if len(row) % 2 == 0 else 0), 6 - len(rows) // 2 + j, ink)
    return a
def pad_cross_way(way):
    """The D-pad, the arm to press in honey."""
    a = Art(13, 13)
    a.rect(4, 0, 5, 13, "#").rect(0, 4, 13, 5, "#").rect(5, 1, 3, 11, "D").rect(1, 5, 11, 3, "D").rect(6, 6, 1, 1, "n")
    x, y, w, h = {"up": (5, 1, 3, 4), "down": (5, 8, 3, 4), "left": (1, 5, 4, 3), "right": (8, 5, 4, 3)}[way]
    return a.rect(x, y, w, h, "g")
def pad_stick(side):
    """A thumbstick from above, its rim and its cap, with L or R on it."""
    a = Art(13, 13)
    for y in range(13):
        for x in range(13):
            r = math.hypot(x - 6, y - 6)
            if r <= 6.4: a.put(x, y, "#" if r > 5.4 else "n" if r > 4.4 else "N" if y < 4 else "D")
    return a.map(5, 4, {"l": ["y..", "y..", "y..", "y..", "yyy"], "r": ["yy.", "y.y", "yy.", "y.y", "y.y"]}[side])
# the mouse: a cream arrow with a honey glint, and the hand it turns into over a button (tips at (0, 0) and (3, 0))
CURSOR = ["##........", "#y#.......", "#yy#......", "#yyy#.....", "#ygyy#....", "#yggyy#...", "#ygggyy#..", "#yyyyyyr#.", "#yyyyyyyr#", "#yyyyr####", "#yy#yr#...", "#r#.#yr#..", "##..#yr#..", ".....##..."]
HAND = ["...##.........", "..#yy#........", "..#yr#........", "..#yr#........", "..#yr###......", "..#yr#yy###...", "###yr#yr#yy##.", "#yyyr#yr#yr#y#", "#ryyggyyyyyyr#", ".#rygyyyyyyyr#", "..#yyyyyyyyyr#", "..#ryyyyyyyr#.", "...#ryyyyyyr#.", "...#rrrrrrrr#.", "....########.."]

def stitch(): return Art(8, 2).map(0, 0, ["kkkkk...", ".rrrrr.."])

# the loading screen's railway (scripts/loading_rail.gd): the engine without its drivers, a driver in four turns, the halt with its signal
ENGINE = ["..................#######...",
          ".sssssssss........#NNDDn#...",
          "sstttttttss..##....#Dnn#....",
          "###########.#gG#...#Dn#.....",
          ".#nnnnnnn#..#go#...#Dn#.###.",
          ".#nGGgnGg####oo#####Dn###GG#",
          ".#nGggngo#NNNNoNNNNNNoNDnGG#",
          ".#nggongo#DDDDoDDDDDDoDDn##.",
          ".#nnnnnnn#nnnnonnnnnnonnn#..",
          ".#nnnnnnn#nnnnonnnnnnonnn#..",
          ".#ooooooo#################..",
          "##nnnnnnnnnnnnnnnnnnnnffFF#.",
          "............................"[:28],
          "....................###.#fF#",
          "....................#D#.##fF",
          "....................###.####"]
DRIVER = [[".###.", "#DND#", "#nNn#", "#DND#", ".###."], [".###.", "#NnD#", "#nNn#", "#DnN#", ".###."],
          [".###.", "#DnD#", "#NNN#", "#DnD#", ".###."], [".###.", "#DnN#", "#nNn#", "#NnD#", ".###."]]
HALT = ["....ssss.............",
        "..ssttttsss..........",
        "ssttttttttsss........",
        "#############..###...",
        ".#wwwwwwwww#..#...#..",
        ".#wGGwwxxxw#..#...#..",
        ".#wGgwwxxxw#..#...#..",
        ".#hggwhxxxw#...###...",
        ".#wwwwwxoxw#....D....",
        ".#llllwxxxl#....D....",
        ".#wwwwwxxxw#....D....",
        "ttttttttttttttttDtttt",
        "#mmmmmmmmmmmmmmmmmmm#",
        "#####################"]

if __name__ == "__main__":
    panel().save("panel")
    states("plank", 0, False); states("plank_b", 0, False, shift=23); states("plank_c", 0, False, shift=45); states("plank_snow", 4, True); states("tab", 0, False, 15, False)
    plank(0, False, False, 15, False, grain=False).recolour(LIT).save("row_lit")   # a picked line of words: its grain only at the ends, never behind them
    drift().save("drift")
    sign().save("sign"); photo().save("photo"); card(False).save("card"); card(True).save("card_lit")
    Art(9, 9).map(0, 0, KNOB).save("knob"); Art(9, 9).map(0, 0, KNOB).recolour({"h": "i", "w": "W", "l": "L", "C": "y", "c": "C", "d": "c"}).save("knob_lit")
    groove(False).save("groove"); groove(True).save("groove_fill"); switch(False).save("switch_off"); switch(True).save("switch_on")
    hud_tile(False).save("hud_tile"); hud_tile(True).save("hud_tile_lit")
    hud_bar().save("hud_bar")
    dial_speed().save("dial_speed"); dial_fuel(False).save("dial_fuel"); dial_fuel(True).save("dial_fuel_low")
    song_record().save("song_record")
    board().save("board"); big(star()).save("star_big"); big(star_off()).save("star_big_off")
    b = Art(9, 9).map(0, 0, BELL); b.save("bell"); b.recolour({"f": "u", "F": "v", "G": "v", "g": "u", "o": "U", "O": "U"}).save("bell_off")
    Art(10, 14).map(0, 0, CURSOR).save("cursor"); Art(14, 15).map(0, 0, HAND).save("cursor_hand")
    for n, f in {"a": "eEe", "b": "fFO", "x": "BbB", "y": "ogO"}.items(): pad_round(n, *f, "y").save("pad_" + n)
    for n, k in {"cross": "b", "circle": "F", "square": "P", "triangle": "E", "start": "y", "back": "y"}.items(): pad_round(n, "n", "D", "x", k).save("pad_" + n)
    for n in ["up", "down", "left", "right"]: pad_cross_way(n).save("pad_" + n)
    for n in "lr": pad_stick(n).save(f"pad_{n}s")
    key().save("key"); slot().save("slot"); grip().save("grip"); stitch().save("stitch"); fade().save("fade"); tag().save("tag"); star().save("star"); Art(11, 11).map(0, 0, BUBBLE).save("bubble"); Art(11, 11).map(0, 0, BUBBLE).recolour({"p": "P"}).save("bubble_cross"); Art(7, 5).map(0, 0, TAIL).save("bubble_tail"); Art(7, 5).map(0, 0, TAIL).recolour({"p": "P"}).save("bubble_tail_cross"); note_card().save("note_card"); pointer(0).save("point_e"); pointer(1).save("point_se"); Art(8, 12).map(0, 0, SLIP).save("slip"); Art(11, 9).map(0, 0, LETTER).save("letter"); star(True).save("star_half"); empty().save("empty"); Art(11, 8).map(0, 0, HOLLY).save("holly")
    Art(28, 16).map(0, 0, ENGINE).save("rail_engine"); Art(21, 14).map(0, 0, HALT).save("rail_halt")
    for n, d in enumerate(DRIVER): Art(5, 5).map(0, 0, d).save(f"rail_driver_{n}")
