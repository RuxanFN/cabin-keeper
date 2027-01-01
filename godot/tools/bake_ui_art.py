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


# ---- snow on its own ---------------------------------------------------------------------------------
def drift():
    a = Art(28, 8); snow(a, 0, 6, "0011223344555544433222211100", "1" * 28)
    for x in range(28): a.im.putpixel((x, 7), PAL["b"] if 2 < x < 25 else (0, 0, 0, 0))
    return a


# ---- small parts -------------------------------------------------------------------------------------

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

SMOKE = (22, 13, 18); LIGHT = (255, 241, 220); GLOW = (232, 185, 107)   # Biscuit's list (scripts/helper_list.gd): smoke, cream, buttery gold (#E8B96B; Kevin, 2026-12-29)
SAGE = {"#": "#2B2F2A", "E": "#91AE78", "e": "#6E8A5B", "y": "#FFF8E6"}; BUTTER = {"#": "#3A2C22", "G": "#F6DFAE", "g": "#EFCB8C", "o": "#E8B96B", "O": "#BF9150"}
def tint(a, m):
    """`a` with the keys of `m` in other colours: soft ones the shared palette does not have."""
    t = {PAL[k]: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in m.items()}
    a.im.putdata([t.get(q, q) for q in a.im.getdata()]); return a
def inset(y, r):
    """How far row y from the end of a round corner starts in from the side (ShopRow.inset)."""
    return 0 if y >= r else r - int((r * r - (r - y - 0.5) ** 2) ** 0.5 + 0.5)
def glass(w, h, fill, line=None, top=None, spare=1, r=5):
    """A see-through slab with round corners, a line along its foot that follows them and one along its top. No pixel is laid over another,
    so each keeps its own strength. `spare` clear pixels are left at the right and the foot, where the wooden boxes have their shadow."""
    a = Art(w, h); W, H = w - spare, h - spare
    for y in range(H):
        for x in range(W):
            side = min(x, W - 1 - x); up = H - 1 - y; i = inset(min(y, up), r)
            if side < i: continue
            foot = up == 0 or (up < r and side < inset(up - 1, r))
            a.im.putpixel((x, y), line if line and foot else top if top and y == 0 else fill)
    return a
def thick_button(rim, hi, body, low, lip, lip2, dip=0):
    """A button with a front edge: a face 18 rows high under a dark rim, and 3 rows of side below it. Pressed (`dip`) the face sinks that far and hides as much of its side."""
    a = Art(24, 23); W, H, r = 24, 23, 5; c = lambda v: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    top = lambda x: next(y for y in range(r + 1) if min(x, W - 1 - x) >= inset(y, r))
    for x in range(W):
        t = top(x); up, foot = t + dip, H - 1 - t; side = foot - 1 - (3 - dip)   # the face ends at `side`, its front edge under it to the foot
        for y in range(up, foot + 1):
            edge = y in (up, foot) or x in (0, W - 1) or y <= dip + top(max(x - 1, 0)) and x < r or y <= dip + top(min(x + 1, W - 1)) and x >= W - r \
                or y >= H - 1 - top(max(x - 1, 0)) and x < r or y >= H - 1 - top(min(x + 1, W - 1)) and x >= W - r
            a.im.putpixel((x, y), c(rim if edge else lip2 if y == foot - 1 else lip if y > side else hi if y == up + 1 else low if y == side else body))
    return a
MOON = ["...###.....", "..###......", ".###.....#.", ".###....###", "###......#.", "###........", "###........", "####.......", ".####...##.", ".#########.", "..#######..", "....###...."]
def btn_moon():
    """The next night, on its gold button: dark, as the words beside it."""
    a = Art(11, 12)
    for y, row in enumerate(MOON):
        for x, v in enumerate(row):
            if v == "#": a.im.putpixel((x, y), (74, 42, 28, 255))
    return a
def glass_all():
    btn_moon().save("btn_moon")
    a = glass(48, 48, (38, 24, 30, 214), spare=0, r=10)   # a small pane with no frost behind it, its edge as the pages'
    solid = lambda x, y: 0 <= x < 48 and 0 <= y < 48 and a.im.getpixel((x, y))[3]
    rim = [(x, y) for x in range(48) for y in range(48) if solid(x, y) and not (solid(x - 1, y) and solid(x + 1, y) and solid(x, y - 1) and solid(x, y + 1))]
    for q in rim: a.im.putpixel(q, (104, 84, 82, 230))
    a.save("glass")
    off = switch(False); a = off.im.copy(); lit = lambda x, y: 0 <= x < 25 and 0 <= y < 11 and a.getpixel((x, y))[3]
    for y in range(11):   # the switch when off: smoke in a light edge
        for x in range(25):
            if lit(x, y): off.im.putpixel((x, y), SMOKE + (150,) if lit(x - 1, y) and lit(x + 1, y) and lit(x, y - 1) and lit(x, y + 1) else LIGHT + (92,))
    off.save("switch_off")
    a = Art(24, 13)   # a meter's trough: a light edge round rows 5 to 9, where the fill goes
    for y in range(4, 11):
        for x in range(4, 20):
            rim = x in (4, 19) or y in (4, 10)
            if not (x in (4, 19) and y in (4, 10)): a.im.putpixel((x, y), LIGHT + (115,) if rim else SMOKE + (175,))
    for x in range(5, 19): a.im.putpixel((x, 11), SMOKE + (175,))   # its foot, which the icicles hang from
    a.save("glass_bar")
    glass(12, 12, SMOKE + (190,), LIGHT + (92,), LIGHT + (40,), 0, 4).save("glass_field")   # where you type
    glass(24, 18, LIGHT + (26,), LIGHT + (92,)).save("glass_btn")
    glass(24, 18, GLOW + (84,), GLOW + (225,)).save("glass_btn_lit")
    glass(24, 18, GLOW + (120,), GLOW + (255,)).save("glass_btn_down")
    glass(24, 18, LIGHT + (12,), LIGHT + (34,)).save("glass_btn_off")
    glass(24, 18, LIGHT + (18,), LIGHT + (40,)).save("glass_card")
    # a page's own buttons (MenuBtn), solid and thick: gold for what comes next, warm wood-brown for the rest
    for n, rim, hi, body, low, lip, lip2 in (("btn_gold", "2A1712", "F9E3AE", "E8B96B", "D9A457", "A86F38", "8C5A2E"), ("btn_gold_lit", "FFF6DE", "FFF3CF", "F6D08A", "EBBB6C", "B87C40", "9A6533"),
            ("btn_dark", "1E1214", "8A6A5E", "654A45", "5A403D", "3F2A2B", "342224"), ("btn_dark_lit", "F0C67C", "AC8671", "7E5D52", "705047", "4C3331", "3F2A2A"), ("btn_dark_off", "1E1214", "4C3A3B", "433234", "3E2E30", "33262A", "2C2025")):
        thick_button(rim, hi, body, low, lip, lip2).save(n)
        if not n.endswith(("lit", "off")): continue
        if n.endswith("lit"): thick_button(rim, body, low, low, lip, lip2, 2).save(n.replace("_lit", "_down"))
    glass(24, 24, SMOKE + (236,), LIGHT + (92,), LIGHT + (60,), 0).save("glass_pop")   # a list dropped over a page: nearly solid
    glass(9, 6, SMOKE + (150,), LIGHT + (60,), spare=0, r=2).save("glass_groove")
    a = Art(7, 12)
    for y in range(12): a.im.putpixel((3, y), LIGHT + (50,))
    a.save("glass_slot")
    a = Art(7, 17)
    for y in range(17):
        for x in range(2, 5):
            if not (x != 3 and y in (0, 16)): a.im.putpixel((x, y), LIGHT + (165,))
    a.save("glass_grip")
    a = Art(8, 2)
    for x in range(8): a.im.putpixel((x, 0), LIGHT + (77,))
    a.save("glass_rule")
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

TINY = {"0": "### #.# #.# #.# ###", "2": "### ..# ### #.. ###", "4": "#.# #.# ### ..# ..#", "6": "### #.. ### #.# ###", "8": "### #.# ### #.# ###", "E": "### #.. ##. #.. ###", "F": "### #.. ##. #.. #.."}
CAN = ["..xx..x", ".xx.xx.", "xxxxxxx", "x.xxx.x", "xx.x.xx", "xxx.xxx", "xx.x.xx", "x.xxx.x", "xxxxxxx"]
def dial(n, start, sweep, marks, big, red, words, r_words):
    """A round gauge `n` across in a wooden rim (3 clear rows over it, a shadow row under): `marks` ticks from `start`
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
    return a
def dial_speed():
    return dial(61, 225, 270, 17, 4, lambda s: s > .74, [(0, "0"), (.25, "20"), (.5, "40"), (.75, "60"), (1, "80")], 13)
def dial_fuel(low):
    a = dial(41, 200, 220, 9, 2, lambda s: s < .21, [(0, "E"), (1, "F")], 6)
    return a.map(17, 28, [r.replace("x", "f") if low else r.replace("x", "k") for r in CAN])

# ---- the car's minimap (scripts/hud_minimap.gd): the gauges' wooden rim with nothing in it, and the flag at its edge
MAP_FLAG = ["###......", "#y#####..", "#yFFfff##", "#yFffffff", "#yffffff#", "#yffff##.", "#yf###...", "#y#......", "#y#......", "#r#......", "#r#......"]
def dial_map():
    a = dial(121, 0, 1, 2, 9, lambda s: False, [], 0); c = 60
    for y in range(121):
        for x in range(121):
            if math.hypot(x - c, y - c) <= 121 / 2 - 6.1: a.im.putpixel((x, y + 3), (0, 0, 0, 0))
    return a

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
HALF_MOON = [".......#####.......", ".....##DDDDD##.....", "...##DDDDDDDry##...", "..##DDNNDDDrryy##..", "..#DDDNNDDDryyyy#..", ".#DDDDDDDDrrykkyy#.", ".#DDDDDDDDryykkky#.", "#DDDNDDDDrryyyyyyy#", "#DDDDDDDDryyyyyyyy#",
    "#DDDDDDDrryyyyykyy#", "#DDDDDDDrykkyyyyyy#", "#DDDNNDDrykkkyyyyr#", ".#DDNDDrryykkyyyr#.", ".#DDDDDryyyyyyyyr#.", "..#DDDDryyykyyyr#..", "..##DDrryyyyyrr##..", "...##Dryyyyrr##....", ".....##rrrr##......", ".......####........"]   # beside "Go to bed?", its other half in the dark
MOONLIT = {"#": "#14152A", "D": "#343A5E", "N": "#2A2F4F", "y": "#FFF1DC", "r": "#E6CFA6", "k": "#D3B88E"}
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
PIN = ["..#####..", ".#FFfff#.", "#FFfffff#", "#Ffyyyff#", "#ffyyyff#", "#ffyyyff#", "#fffffff#", ".#fffff#.", ".#fffff#.", "..#fff#..", "..#fff#..", "...#f#...", "...#f#...", "....#...."]   # you are here, on the map at the wheel

def book():
    """The ledger, open: 512 wide, brown leather with brass corners, two cream pages and the shade where they meet. Its middle row repeats."""
    W, H = 512, 56; im = Image.new("RGBA", (W, H)); c = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    def slab(x, y, w, h, r, col, top=None, foot=None):
        cut = lambda j: 0 if j >= r else r - math.floor(math.sqrt(r * r - (r - j - .5) ** 2) + .5)
        for j in range(h):
            k = cut(min(j, h - 1 - j))
            for i in range(x + k, x + w - k): im.putpixel((i, y + j), c(top if top and j == 0 else foot if foot and j == h - 1 else col))
    slab(0, 0, W, H, 7, "#1A0F10"); slab(1, 1, W - 2, H - 2, 6, "#6B3A26", "#8A4E32", "#46241A")
    for x in (1, W - 15):
        for y in (1, H - 15): slab(x, y, 14, 14, 4, "#E8B96B", "#F6DFAE", "#A86F38")
    for i in range(3): slab(9 - i, 8 + i, W - 18 + 2 * i, H - 18, 3, ("#F3E1BC", "#D9BF92")[i % 2])   # the leaves under the top one
    slab(10, 6, W - 20, H - 18, 3, "#FAECD0")
    for i, a in enumerate((64, 46, 32, 20, 10)):
        for k in range(3):
            for x in (255 - i * 3 - k, 256 + i * 3 + k):
                for y in range(6, H - 12): im.putpixel((x, y), tuple(round(p + (q - p) * a / 255) for p, q in zip(im.getpixel((x, y))[:3], (150, 104, 62))) + (255,))
    for y in range(6, H - 12): im.putpixel((256, y), c("#A8845A"))
    im.save("assets/ui/pixel/ledger_open.png")

if __name__ == "__main__":
    book()
    panel().save("panel")
    glass_all()
    drift().save("drift")
    photo().save("photo")
    for n, cols in {"knob": "#3A2C22 #D8B988 #A98A5E #A98A5E #EFDDBB #D8B988 #C4A273 #A98A5E", "knob_lit": "#3A2C22 #F6DFAE #E8B96B #BF9150 #FFF8E6 #F6DFAE #E8B96B #BF9150"}.items():
        tint(Art(9, 9).map(0, 0, KNOB), dict(zip("#hwlCcdx", cols.split()))).save(n)
    tint(groove(True), BUTTER).save("groove_fill"); tint(switch(True), SAGE).save("switch_on")
    hud_tile(False).save("hud_tile"); hud_tile(True).save("hud_tile_lit")
    dial_speed().save("dial_speed"); dial_fuel(False).save("dial_fuel"); dial_fuel(True).save("dial_fuel_low")
    dial_map().save("dial_map"); Art(9, 11).map(0, 0, MAP_FLAG).save("map_flag")
    song_record().save("song_record")
    big(star()).save("star_big"); big(star_off()).save("star_big_off")
    b = Art(9, 9).map(0, 0, BELL); b.save("bell"); b.recolour({"f": "u", "F": "v", "G": "v", "g": "u", "o": "U", "O": "U"}).save("bell_off")
    Art(10, 14).map(0, 0, CURSOR).save("cursor"); Art(14, 15).map(0, 0, HAND).save("cursor_hand")
    for n, f in {"a": "eEe", "b": "fFO", "x": "BbB", "y": "ogO"}.items(): pad_round(n, *f, "y").save("pad_" + n)
    for n, k in {"cross": "b", "circle": "F", "square": "P", "triangle": "E", "start": "y", "back": "y"}.items(): pad_round(n, "n", "D", "x", k).save("pad_" + n)
    for n in ["up", "down", "left", "right"]: pad_cross_way(n).save("pad_" + n)
    for n in "lr": pad_stick(n).save(f"pad_{n}s")
    Art(9, 14).map(0, 0, PIN).save("map_pin")
    key().save("key"); tint(tag(), SAGE).save("tag"); star().save("star"); Art(11, 11).map(0, 0, BUBBLE).save("bubble"); Art(11, 11).map(0, 0, BUBBLE).recolour({"p": "P"}).save("bubble_cross"); Art(7, 5).map(0, 0, TAIL).save("bubble_tail"); Art(7, 5).map(0, 0, TAIL).recolour({"p": "P"}).save("bubble_tail_cross"); pointer(0).save("point_e"); pointer(1).save("point_se"); Art(8, 12).map(0, 0, SLIP).save("slip"); Art(11, 9).map(0, 0, LETTER).save("letter"); star(True).save("star_half"); tint(Art(19, 19).map(0, 0, HALF_MOON), MOONLIT).save("half_moon"); empty().save("empty"); Art(11, 8).map(0, 0, HOLLY).save("holly")
    Art(28, 16).map(0, 0, ENGINE).save("rail_engine"); Art(21, 14).map(0, 0, HALT).save("rail_halt")
    for n, d in enumerate(DRIVER): Art(5, 5).map(0, 0, d).save(f"rail_driver_{n}")
