"""Draws the 2.0 HUD's icons: one per carried item (assets/px/it_<name>.png, 28x29 like the shop's, drawn on the same
26x26 grid with the same pen), and the few small ones the HUD adds (moon, heart_big, mouse, mouse_hold).
Run from godot/: python tools/bake_item_icons.py [preview.png]   (needs Pillow; the PNGs are committed)"""
import sys
from PIL import Image
import bake_shop_icons
from bake_shop_icons import *   # the pen, the palette, and the drawings a carried thing shares with a shop row

bake_shop_icons.SHADE = "#24150F"   # the shop's shadow falls on paper; these hang over the scene and on wood

# ---- tools (axe, shovel and wood redrawn 2026-12-20: bolder, clearer silhouettes on the same 26x26 grid)
def axe(p):
    LEATHER, LEATHER_D = "#8A5636", "#6A3E26"
    p.l([(3, 24), (13, 10)], W3, 3).l([(2, 23), (12, 10)], W1).l([(4, 25), (14, 11)], W4)
    p.p([(1, 22), (5, 25), (3, 26), (0, 24)], W3).p([(1, 21), (4, 21), (5, 24), (2, 25)], W2).t(W1, (2, 22))
    for i in range(3): p.l([(11 + i // 2, 9 + i * 2 // 2 + 1), (15, 10 + i)], LEATHER_D if i % 2 == 0 else LEATHER)
    p.r(11, 1, 3, 3, W2).r(11, 1, 3, 1, W1)
    p.p([(10, 3), (16, 3), (20, 4), (25, 2), (24, 8), (22, 14), (18, 12), (15, 9), (10, 9)], S2)
    p.p([(10, 3), (16, 3), (20, 4), (17, 7), (10, 7)], S1).l([(11, 4), (16, 4)], S0).r(10, 3, 2, 6, S3)
    p.l([(25, 2), (24, 8), (22, 14)], C1).l([(24, 4), (23, 8), (21, 13)], S0)
    p.l([(17, 12), (15, 9)], S3).l([(16, 8), (21, 8)], S3)
def shovel(p):
    LEATHER, LEATHER_D = "#8A5636", "#6A3E26"
    p.l([(18, 8), (11, 14)], W3, 3).l([(17, 8), (10, 14)], W1).l([(19, 9), (12, 15)], W4)
    for i in range(3): p.l([(16 - i, 9 + i - 1), (18 - i, 11 + i - 1)], LEATHER_D if i % 2 == 0 else LEATHER)
    p.p([(14, 2), (25, 0), (25, 8), (16, 9)], W3).p([(17, 4), (22, 3), (22, 6), (18, 7)], (0, 0, 0, 0)).l([(15, 2), (24, 0)], W0).l([(25, 1), (25, 7)], W4).l([(17, 9), (24, 8)], W4)
    p.p([(8, 12), (13, 11), (14, 15), (10, 15)], S3).l([(9, 13), (12, 12)], S1)
    p.p([(1, 25), (2, 18), (6, 14), (12, 14), (14, 18), (12, 23), (6, 25)], S2).p([(2, 18), (6, 14), (12, 14), (9, 17), (4, 19)], S1)
    p.l([(8, 15), (7, 23)], S3).l([(1, 25), (2, 18), (6, 14)], C1).l([(3, 19), (2, 24)], S0)
def lantern(p):
    p.l([(8, 7), (8, 3), (11, 1), (15, 1), (18, 3), (18, 7)], S3).l([(11, 1), (15, 1)], S1)
    p.r(9, 5, 8, 2, N2).r(9, 5, 8, 1, N0).r(7, 7, 12, 2, N2).r(7, 7, 12, 1, N1).r(7, 8, 12, 1, N3)
    p.r(8, 9, 10, 11, Y1).r(9, 10, 8, 9, Y0).p([(13, 11), (15, 15), (14, 18), (12, 18), (11, 15)], Y2).p([(13, 14), (14, 16), (13, 18), (12, 16)], Y3).r(9, 10, 1, 7, C0)
    p.r(8, 9, 1, 11, N3).r(17, 9, 1, 11, N3).r(12, 9, 1, 2, S3)
    p.r(7, 20, 12, 2, N2).r(7, 20, 12, 1, N1).r(6, 22, 14, 2, N2).r(6, 22, 14, 1, N1).r(6, 23, 14, 1, N3)

# ---- wood
def end(p, x, y):   # a log's cut end, 9 across
    p.e(x, y, 9, 9, W4).e(x + 1, y + 1, 7, 7, N0).e(x + 2, y + 2, 5, 5, N1).e(x + 3, y + 3, 3, 3, N0).t(W3, (x + 4, y + 4)).t(C1, (x + 2, y + 2), (x + 3, y + 1))
def wood(p):
    BARK, IN = "#4A2E1C", "#EAC890"
    for x, y in ((1, 12), (13, 12), (7, 1)):
        p.p([(x + 5, y), (x + 12, y + 1), (x + 12, y + 11), (x + 5, y + 11)], W4).l([(x + 6, y + 2), (x + 11, y + 2)], W3).l([(x + 7, y + 5), (x + 11, y + 5)], BARK).l([(x + 6, y + 8), (x + 11, y + 8)], W3)
        p.e(x, y, 11, 11, BARK).e(x + 1, y + 1, 9, 9, W3).e(x + 2, y + 2, 7, 7, IN).e(x + 3, y + 3, 5, 5, N1).e(x + 4, y + 4, 3, 3, IN).t(W3, (x + 5, y + 5)).t(C0, (x + 3, y + 3))
def log(p):
    p.p([(2, 14), (14, 4), (23, 15), (11, 23)], W3).l([(4, 13), (14, 5)], W1, 2).l([(9, 14), (17, 8)], W2).l([(12, 19), (20, 13)], W4, 2).l([(8, 10), (12, 7)], W0).l([(15, 12), (19, 9)], W4)
    p.l([(16, 6), (19, 3)], W4, 3).t(N0, (19, 3))
    p.e(1, 12, 12, 13, W4).e(2, 13, 10, 11, N0).e(3, 14, 8, 9, N1).e(4, 15, 6, 7, N0).e(5, 17, 4, 3, N1).t(W3, (6, 18)).t(C1, (4, 15), (5, 15), (3, 17))

# ---- kitchen and comfort
def steam(p, *xs):
    for x in xs: p.l([(x, 7), (x + 1, 5), (x, 3), (x + 1, 1)], "#C9D6E6")
def cup(p):
    steam(p, 8, 14)
    p.l([(18, 13), (22, 13), (23, 15), (22, 18), (18, 19)], R2, 2).l([(19, 13), (21, 13)], R1)
    p.r(4, 11, 15, 10, R1).r(5, 21, 13, 2, R2).r(4, 11, 2, 10, R0).r(16, 11, 3, 10, R2).r(5, 16, 13, 2, C0).r(16, 16, 2, 2, C2)
    p.e(4, 8, 15, 6, R0).e(5, 9, 13, 4, W4).e(7, 9, 5, 3, C0).e(12, 10, 4, 3, C1)
def blanket(p):
    p.r(2, 13, 20, 9, B2).r(2, 13, 20, 1, B1).r(2, 21, 20, 1, B3).e(1, 13, 6, 9, B1).e(2, 14, 4, 6, B2)
    for x, y, c in ((8, 15, C0), (14, 15, Y1), (11, 18, Y1), (17, 18, C0)): p.r(x, y, 3, 3, c)
    p.r(3, 7, 18, 6, R1).r(3, 7, 18, 1, R0).r(3, 12, 18, 1, R3).e(2, 7, 5, 6, R2).r(9, 8, 2, 4, C0).r(16, 8, 2, 4, C0)
    p.r(19, 9, 5, 12, R1).r(19, 9, 1, 12, R0).r(23, 10, 1, 11, R3).r(19, 13, 5, 2, C0).r(19, 18, 5, 1, C0)
    for x in (19, 21, 23): p.r(x, 21, 1, 3, R2)
def dough(p):
    p.p([(1, 14), (24, 14), (22, 22), (3, 22)], S2).r(1, 13, 24, 2, S1).r(1, 13, 24, 1, S0).l([(3, 21), (22, 21)], S3)
    for x, y in ((3, 8), (10, 7), (17, 8), (6, 13), (14, 13)): p.e(x, y, 7, 6, K2).e(x, y, 6, 5, K1).t(C0, (x + 1, y + 1), (x + 2, y + 1)).t(W3, (x + 4, y + 2), (x + 2, y + 3))
def veg(p):
    p.l([(5, 12), (7, 4), (13, 2), (19, 4), (21, 12)], W3, 2).l([(8, 3), (13, 2), (17, 3)], W1)
    p.p([(6, 12), (9, 5), (11, 7), (10, 12)], "#E58A3C").l([(7, 11), (9, 7)], "#F7B86C").l([(9, 5), (8, 2)], G1).l([(10, 5), (12, 3)], G2)
    p.e(10, 7, 8, 8, "#C9A4D0").e(11, 8, 3, 3, "#E6CDEA").l([(14, 7), (15, 4)], G1)
    p.e(15, 9, 8, 7, K3).e(16, 9, 5, 4, K2).t(W3, (19, 12), (17, 14))
    p.p([(2, 13), (23, 13), (20, 23), (5, 23)], W2).r(1, 12, 23, 3, W1).r(1, 12, 23, 1, W0).r(1, 14, 23, 1, WD)
    for y in (17, 20): p.l([(4, y), (21, y)], WD)
    for x in (7, 11, 15, 19): p.l([(x, 15), (x, 22)], W3)
def bowlful(p, soup, light, bits):
    bowl(p, W1, W2, WD, soup, light); bits and bits(p); steam(p, 9, 15)
def d_soup(p): bowlful(p, "#C4563A", "#E2805C", lambda p: p.r(8, 9, 2, 2, "#F7B86C").r(14, 8, 3, 2, C1).r(16, 11, 2, 1, "#F7B86C").t(G1, (11, 11), (18, 9), (12, 8)))
def empty_bowl(p): bowl(p, W1, W2, WD, WD, W3)
def hot(f):   # a shop's dish, steaming in the hands
    def g(p): f(p); steam(p, 8, 17)
    return g

# ---- the rest
def brush(p):
    p.l([(2, 23), (15, 10)], B2, 3).l([(2, 22), (14, 10)], B1).l([(2, 23), (6, 19)], W4, 3).l([(2, 22), (5, 19)], W2)
    for i in range(0, 12, 2): p.l([(13 + i, 8 + i // 1), (17 + i, 4 + i)], Y1).t(Y3, (13 + i, 8 + i))
    p.p([(10, 7), (13, 4), (23, 14), (20, 17)], R1).l([(10, 7), (13, 4)], R0).l([(13, 7), (22, 16)], R2)
def thermos(p):
    steam(p, 9, 14)
    p.l([(18, 12), (22, 13), (22, 19), (18, 20)], S2, 2)
    p.r(5, 10, 14, 12, G2).r(5, 10, 3, 12, G1).r(16, 10, 3, 12, G3).r(6, 22, 12, 2, G3).r(5, 14, 14, 3, C1).r(16, 14, 3, 3, C2)
    p.e(5, 7, 14, 6, S0).e(6, 8, 12, 4, N3).e(8, 9, 6, 2, N2)
def cat(p):   # Biscuit's face
    O0, O1, O2, O3, PK = "#F7B86C", "#E58A3C", "#C86A24", "#8E4517", "#F2A0A0"
    p.p([(2, 13), (3, 1), (11, 7)], O1).p([(23, 13), (22, 1), (14, 7)], O1).p([(4, 9), (4, 4), (8, 7)], PK).p([(21, 9), (21, 4), (17, 7)], PK)
    p.e(1, 5, 24, 20, O1).l([(5, 7), (10, 6)], O0).l([(23, 13), (23, 18), (20, 22)], O2)
    p.r(12, 5, 2, 5, O2).r(8, 6, 1, 3, O2).r(17, 6, 1, 3, O2).l([(1, 15), (3, 15)], O2).l([(22, 15), (24, 15)], O2)
    p.e(7, 15, 12, 9, C0).p([(12, 10), (14, 10), (15, 16), (11, 16)], C0)
    for x in (5, 16): p.e(x, 11, 5, 6, O3).r(x + 1, 12, 3, 4, DK).t(Y2, (x + 1, 15), (x + 3, 15)).t(C0, (x + 1, 12))
    p.r(12, 16, 2, 1, R1).t(R2, (12, 17), (13, 17)).l([(9, 19), (11, 20)], O3).l([(14, 20), (16, 19)], O3).t(O3, (12, 19), (13, 19), (12, 18), (13, 18))
def hand(p):   # an empty mitten
    p.p([(8, 4), (11, 1), (16, 1), (19, 4), (19, 18), (8, 18)], R1).e(2, 9, 8, 7, R1).r(6, 12, 4, 6, R1)
    p.l([(9, 4), (11, 2), (15, 2)], R0).r(9, 4, 2, 10, R0).r(17, 5, 2, 12, R2).e(3, 10, 4, 3, R0).l([(8, 12), (8, 15)], R3)
    for x, y in ((12, 7), (15, 10), (12, 12), (14, 14)): p.t(C0, (x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1))
    p.r(7, 18, 13, 6, C1).r(7, 18, 13, 1, C0).r(7, 23, 13, 1, C3)
    for x in range(8, 20, 2): p.r(x, 19, 1, 4, C2)

ITEMS = {"axe": axe, "shovel": shovel, "rod": rod, "lantern": lantern, "wood": wood, "log": log, "cup": cup, "blanket": blanket,
         "dough": dough, "cookies": cookies, "veg": veg, "crate": crate, "bowl": empty_bowl, "soup": d_soup, "stew": hot(stew),
         "porridge": hot(porridge), "chowder": hot(chowder), "fishstew": hot(fishstew), "brush": brush, "thermos": thermos, "hand": hand, "cat": cat}

# ---- the small ones, placed pixel by pixel
KEY = {"#": "#2E1E1A", "y": "#FFF0BE", "Y": "#FFD074", "o": "#F0A040", "r": "#DB5547", "R": "#F29A84", "q": "#8A2A2C",
       "c": "#FFFBF2", "C": "#EFE0C4", "k": "#B79A70", "g": "#FFC983", "G": "#FFE7A8"}
SMALL = {
    "moon": [".....####.......", "...##yyy#.......", "..#yyyY#........", ".#yyYY#.........", ".#yYYo#.........", "#yyYo#..........", "#yYYo#..........",
             "#yYYo#..........", "#yYYYo#.........", "#yYYYYo##....##.", ".#YYYYYYo####o#.", ".#oYYYYYYYYYoo#.", "..#ooYYYYYYoo#..", "...##ooooooo#...", ".....#######....", "................"],
    "heart_big": ["..####....####..", ".#RRRr#..#rrrr#.", "#RRRrrr##rrrrrr#", "#RRrrrrrrrrrrrq#", "#Rrrrrrrrrrrrrq#", "#rrrrrrrrrrrrrq#", "#rrrrrrrrrrrrqq#",
                  ".#rrrrrrrrrrqq#.", "..#rrrrrrrrqq#..", "...#rrrrrrqq#...", "....#rrrrqq#....", ".....#rrqq#.....", "......#qq#......", ".......##.......", "................", "................"],
    "mouse": [".....#.....", "..###.###..", ".#gGg#ccc#.", "#gGGg#cccc#", "#gggg#ccCc#", "#gggg#cCCc#", "#####.#####", "#cccccccCk#", "#cccccccCk#", "#cccccccCk#", "#ccccccCCk#", ".#cccccCk#.", "..#CCCCk#..", "...#####..."],
}

def small(rows):
    im = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            if k != ".": im.putpixel((x, y), tuple(int(KEY[k][i:i + 2], 16) for i in (1, 3, 5)) + (255,))
    return im

if __name__ == "__main__":
    ims = {}
    for n, f in ITEMS.items():
        p = Pen(); f(p); ims["it_" + n] = p.done()
    ims.update({n: small(r) for n, r in SMALL.items()})
    if len(sys.argv) > 1:   # a contact sheet instead of the PNGs
        sheet = Image.new("RGB", (7 * 180, -(-len(ims) // 7) * 190), "#4A3628")
        for i, im in enumerate(ims.values()): b = im.resize((im.width * 6, im.height * 6), 0); sheet.paste(b, (i % 7 * 180 + 6, i // 7 * 190 + 8), b)
        sheet.save(sys.argv[1]); sys.exit()
    for n, im in ims.items(): im.save(f"assets/px/{n}.png")
