"""Draws the 2.0 HUD's icons: one per carried item (assets/px/it_<name>.png, 28x29 like the shop's, drawn on the same
26x26 grid with the same pen), and the few small ones the HUD adds (moon, mouse).
Run from godot/: python tools/bake_item_icons.py [preview.png]   (needs Pillow; the PNGs are committed)"""
import sys
from PIL import Image
import bake_shop_icons
from bake_shop_icons import *   # the pen, the palette, and the drawings a carried thing shares with a shop row

bake_shop_icons.SHADE = "#24150F"   # the shop's shadow falls on paper; these hang over the scene and on wood

# ---- tools (axe, shovel and wood redrawn 2026-12-20: bolder, clearer silhouettes on the same 26x26 grid)
def shovel(p):   # the snow shovel in the keeper's hands: broad red scoop, steel collar, long pale shaft, D-grip
    p.l([(9, 16), (18, 7)], W2, 3).l([(8, 15), (17, 6)], W0).l([(10, 17), (19, 8)], W3)
    p.p([(16, 7), (16, 4), (19, 0), (21, 0), (25, 4), (25, 6), (21, 9), (18, 9)], W2).p([(18, 7), (18, 5), (20, 3), (22, 5), (20, 7)], (0, 0, 0, 0))
    p.l([(16, 7), (16, 4), (19, 0), (21, 0), (24, 3)], W0).l([(25, 4), (25, 6), (21, 9), (19, 9)], W3)
    p.p([(5, 11), (7, 11), (14, 18), (14, 20), (9, 25), (6, 25), (0, 19), (0, 16)], R1)
    p.l([(14, 18), (14, 20), (10, 24)], R3).l([(13, 18), (13, 20), (10, 23)], R2).l([(9, 25), (6, 25), (0, 19)], S1).l([(9, 24), (6, 24), (1, 19)], S2)
    p.l([(0, 17), (0, 16), (5, 11), (7, 11)], R0).l([(1, 16), (5, 12)], R0)
    p.l([(5, 15), (3, 17)], R3).l([(6, 15), (4, 17)], R0).l([(10, 20), (8, 22)], R3).l([(11, 20), (9, 22)], R0)
    p.p([(7, 15), (9, 13), (12, 16), (10, 18)], S2).l([(7, 15), (9, 13)], S0).l([(10, 18), (12, 16)], S3).t(S0, (9, 14))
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
def dough(p):   # a soft pale lump on a floured board, the rolling pin leaning over it
    p.r(1, 20, 24, 4, W2).r(1, 20, 24, 1, W0).r(1, 23, 24, 1, W4).l([(5, 22), (11, 22)], W3).l([(15, 21), (21, 21)], W3)
    p.p([(2, 20), (2, 15), (5, 11), (10, 9), (16, 9), (21, 12), (23, 16), (23, 20)], C1)
    p.p([(3, 16), (5, 12), (10, 10), (14, 10), (9, 13), (6, 17)], C0).l([(23, 16), (23, 20), (4, 20)], C3).l([(22, 16), (22, 19), (7, 19)], C2).l([(17, 14), (19, 16), (19, 17)], C2)
    p.t(C0, (1, 20), (24, 20), (0, 20), (25, 20))
    p.l([(3, 3), (22, 13)], W4, 2).l([(2, 2), (4, 3)], R1, 3).l([(21, 12), (23, 13)], R1, 3).t(R0, (1, 1), (2, 1), (20, 11))
    p.p([(7, 2), (20, 8), (18, 13), (5, 7)], N1).l([(7, 2), (20, 8)], N0).l([(7, 3), (19, 9)], N0).l([(5, 7), (18, 13)], N3).l([(6, 6), (18, 12)], N2)
def vinyl(p):   # a sleeve with a pine and the moon on it, the record half out
    p.e(9, 4, 17, 17, "#17141A").e(10, 5, 15, 15, "#332E38").e(12, 7, 11, 11, "#17141A").e(13, 8, 9, 9, "#332E38").e(15, 10, 5, 5, R1).l([(21, 7), (23, 10)], "#8A8494").l([(20, 18), (22, 17)], "#5C5664")
    p.r(0, 3, 18, 20, B3).r(1, 4, 16, 18, B2).r(1, 4, 16, 1, B1).r(1, 4, 1, 18, B1).r(1, 17, 16, 5, C0).r(1, 21, 16, 1, C2).e(11, 6, 4, 4, Y0)
    p.p([(6, 6), (2, 13), (10, 13)], G2).p([(6, 10), (1, 18), (11, 18)], G2).l([(6, 7), (3, 12)], G1).l([(6, 11), (2, 17)], G1).r(5, 19, 2, 2, W3)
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
def plate(p, rim=B2): p.e(0, 13, 26, 12, C3).e(0, 12, 26, 11, C0).e(1, 13, 24, 9, rim).e(2, 13, 22, 8, C0).e(4, 15, 18, 5, C1)
def pancakes(p): plate(p); cakes(p, 1)
def panfish(p):   # a whole one, crisp and golden, with lemon
    plate(p, N1); p.p([(17, 11), (23, 5), (24, 8), (23, 11), (24, 15), (21, 16)], N3).p([(17, 10), (22, 6), (22, 14)], N1).l([(19, 10), (22, 7)], N3).l([(19, 11), (22, 13)], N3)
    p.e(1, 5, 19, 13, N3).e(1, 5, 18, 11, N1).e(3, 6, 13, 5, K1).p([(8, 6), (11, 2), (15, 6)], N2).l([(7, 6), (8, 10), (7, 14)], N3).r(4, 8, 2, 2, DK).t(C0, (4, 8)).l([(1, 11), (3, 12)], N3)
    for x in (11, 14): p.l([(x + 1, 7), (x, 13)], N3)
    p.e(12, 14, 9, 7, Y2).e(12, 13, 9, 7, Y1).e(13, 14, 7, 5, Y0).l([(16, 14), (16, 18)], Y2).l([(13, 16), (19, 16)], Y2).l([(4, 16), (8, 18)], G1).t(G2, (5, 15), (7, 19))
def cheesetoast(p):   # a slice standing up, cheese running off it
    p.e(2, 2, 13, 9, N3).e(11, 2, 13, 9, N3).r(4, 6, 18, 18, N3).e(3, 3, 12, 8, K1).e(11, 3, 12, 8, K1).r(5, 6, 16, 17, K1).r(6, 20, 14, 2, C1)
    p.e(4, 4, 11, 7, Y2).e(11, 4, 11, 7, Y2).p([(5, 7), (20, 7), (20, 16), (18, 19), (16, 15), (14, 16), (12, 21), (9, 16), (7, 18), (5, 14)], Y2).e(5, 5, 9, 5, Y1).e(11, 5, 9, 5, Y1).p([(6, 8), (18, 8), (17, 13), (11, 15), (7, 13)], Y1).l([(7, 6), (10, 6)], Y0).e(15, 7, 4, 3, Y3).e(7, 12, 3, 2, Y3).t(Y3, (11, 10), (12, 10), (17, 13))
def sausages(p):
    plate(p, N1)
    for y in (12, 6): p.l([(4, y + 5), (8, y + 3), (17, y + 3), (21, y)], R3, 7).e(1, y + 2, 7, 7, R3).e(18, y - 3, 7, 7, R3).l([(4, y + 4), (8, y + 2), (17, y + 2), (21, y - 1)], "#B4502E", 5).l([(4, y + 2), (8, y + 1), (16, y + 1), (20, y - 2)], N0)
    for y in (12, 6):
        for x in (8, 12, 16): p.l([(x + 1, y), (x - 1, y + 5)], "#5A2018")
def mallow(p):   # two on a stick, browned
    p.l([(1, 24), (24, 1)], W4, 3).l([(1, 23), (23, 1)], W1)
    for x, y in ((3, 10), (12, 1)):
        p.p([(x, y + 3), (x + 4, y), (x + 11, y + 6), (x + 11, y + 9), (x + 7, y + 12), (x, y + 6)], K3).p([(x, y + 3), (x + 4, y), (x + 11, y + 6), (x + 7, y + 9)], C0).p([(x, y + 4), (x + 7, y + 10), (x + 7, y + 12), (x, y + 6)], C2)
        p.l([(x + 2, y + 6), (x + 6, y + 10)], K2).l([(x + 5, y + 1), (x + 9, y + 5)], K1, 2).t(N2, (x + 8, y + 4), (x + 9, y + 5), (x + 8, y + 10), (x + 9, y + 9))
def it_bread(p):   # slices off the loaf
    p.r(0, 21, 26, 3, W2).r(0, 21, 26, 1, W0).r(0, 23, 26, 1, W4)
    for x in (11, 6, 1): p.p([(x + 1, 6), (x + 4, 3), (x + 10, 3), (x + 13, 6), (x + 12, 9), (x + 12, 20), (x + 2, 20), (x + 2, 9)], N3).p([(x + 2, 6), (x + 4, 4), (x + 10, 4), (x + 12, 6), (x + 11, 9), (x + 11, 19), (x + 3, 19), (x + 3, 9)], K1 if x == 1 else K2)
    p.p([(4, 7), (6, 6), (10, 6), (12, 7), (11, 9), (11, 18), (5, 18), (5, 9)], C1).t(C3, (7, 9), (9, 12), (6, 14), (9, 16), (8, 7)).t(C0, (6, 7), (6, 8), (7, 11))
def it_pie(p):   # a slice, its point to you
    p.p([(2, 8), (23, 5), (24, 13), (10, 24), (3, 15)], N3).p([(3, 9), (11, 17), (11, 23), (3, 15)], "#74203C").p([(11, 17), (23, 8), (23, 13), (11, 23)], "#A23048").t("#EE8A88", (14, 17), (18, 14), (6, 14), (20, 12), (15, 19)).t("#4A1630", (13, 19), (17, 16), (8, 17), (21, 11))
    p.l([(3, 15), (11, 23), (24, 13)], K2, 2).p([(2, 8), (23, 4), (23, 8), (11, 17)], "#74203C").l([(3, 9), (11, 17), (23, 8)], K1)
    for a in (((7, 7), (14, 14)), ((14, 6), (18, 11)), ((6, 12), (19, 5)), ((9, 15), (23, 7))): p.l(a, K3, 3).l(a, K1)
    p.l([(2, 8), (12, 5), (23, 3)], K3, 5).l([(2, 7), (12, 4), (23, 2)], K2, 3).t(K1, (3, 6), (6, 5), (9, 4), (12, 3), (15, 3), (18, 2), (21, 1))
def mug(p):
    steam(p, 8, 14); p.l([(18, 12), (22, 12), (24, 15), (22, 19), (18, 20)], B3, 2).l([(19, 12), (22, 12)], B1)
    p.r(3, 11, 16, 11, B2).r(4, 22, 14, 2, B3).r(3, 11, 2, 11, B1).r(16, 11, 3, 11, B3).e(3, 8, 16, 7, B1).e(4, 9, 14, 5, "#38201C").e(5, 10, 9, 3, "#6B3E26").t(K2, (6, 11), (12, 12), (15, 11))
def brush(p):   # the snow brush as it is held, head down like a broom: long wooden handle, red head, pale bristles in the snow
    p.r(11, 0, 3, 13, W1).r(11, 0, 1, 13, W0).r(13, 0, 1, 13, W3).r(11, 0, 3, 2, R1).r(11, 0, 1, 2, R0)
    p.r(10, 10, 5, 2, R2).r(10, 10, 1, 2, R1)
    p.r(3, 12, 19, 3, R1).r(3, 12, 19, 1, R0).r(3, 14, 19, 1, R3)
    p.r(3, 15, 19, 8, Y1).r(2, 18, 21, 5, Y1)
    for x in range(4, 22, 3): p.r(x, 15, 1, 8, Y3).r(x + 1, 15, 1, 8, Y0)
    p.r(3, 15, 19, 1, Y3).t(Y3, (2, 18), (22, 18))
    p.e(0, 21, 7, 5, "#F7FBFF").r(4, 23, 18, 3, "#F7FBFF").e(17, 20, 9, 6, "#F7FBFF").r(2, 25, 22, 1, "#C6D6E8").t("#F7FBFF", (9, 22), (10, 22), (14, 22))
def thermos(p):   # a tall flask with its steel cup screwed on top
    p.r(8, 0, 10, 6, S1).r(9, 0, 2, 6, S0).r(15, 0, 3, 6, S2).r(8, 5, 10, 1, S3).t((0, 0, 0, 0), (8, 0), (17, 0))
    p.l([(18, 1), (20, 1), (20, 4), (18, 4)], S2)
    p.r(9, 6, 8, 2, S2).r(9, 6, 2, 2, S0)
    p.r(7, 8, 12, 15, G2).r(7, 9, 1, 14, G1).r(9, 8, 2, 15, G0).r(8, 8, 1, 15, G1).r(16, 8, 3, 15, G3).t((0, 0, 0, 0), (7, 8), (18, 8))
    p.r(7, 13, 12, 5, C1).r(9, 13, 2, 5, C0).r(16, 13, 3, 5, C2).r(7, 15, 12, 1, R1).r(9, 15, 2, 1, R0).r(16, 15, 3, 1, R2)
    p.r(7, 23, 12, 2, S2).r(9, 23, 2, 2, S0).r(16, 23, 3, 2, S3)
def guitar(p):   # the acoustic from Loose Strings, neck up to the right
    p.l([(13, 13), (22, 4)], N2, 3).l([(13, 12), (21, 4)], N3)
    p.p([(20, 3), (23, 0), (25, 2), (22, 5)], N3).t(C0, (22, 0), (20, 2), (25, 3), (23, 5))
    p.e(8, 8, 10, 10, N1).e(1, 11, 14, 14, N1).e(9, 9, 8, 8, Y1).e(2, 12, 12, 12, Y1).e(3, 13, 7, 6, Y0)
    p.e(9, 12, 5, 5, N3).l([(4, 18), (8, 22)], N3, 2).l([(6, 19), (20, 5)], C0)
def cat(p):   # Biscuit's face
    O0, O1, O2, O3, PK = "#F7B86C", "#E58A3C", "#C86A24", "#8E4517", "#F2A0A0"
    p.p([(2, 13), (3, 1), (11, 7)], O1).p([(23, 13), (22, 1), (14, 7)], O1).p([(4, 9), (4, 4), (8, 7)], PK).p([(21, 9), (21, 4), (17, 7)], PK)
    p.e(1, 5, 24, 20, O1).l([(5, 7), (10, 6)], O0).l([(23, 13), (23, 18), (20, 22)], O2)
    p.r(12, 5, 2, 5, O2).r(8, 6, 1, 3, O2).r(17, 6, 1, 3, O2).l([(1, 15), (3, 15)], O2).l([(22, 15), (24, 15)], O2)
    p.e(7, 15, 12, 9, C0).p([(12, 10), (14, 10), (15, 16), (11, 16)], C0)
    for x in (5, 16): p.e(x, 11, 5, 6, O3).r(x + 1, 12, 3, 4, DK).t(Y2, (x + 1, 15), (x + 3, 15)).t(C0, (x + 1, 12))
    p.r(12, 16, 2, 1, R1).t(R2, (12, 17), (13, 17)).l([(9, 19), (11, 20)], O3).l([(14, 20), (16, 19)], O3).t(O3, (12, 19), (13, 19), (12, 18), (13, 18))
def hand(p):   # an empty mitten: knitted red wool with a snowflake, thumb out, a striped cream cuff like the keeper's
    p.p([(8, 6), (10, 2), (13, 0), (17, 0), (20, 2), (22, 6), (22, 14), (20, 18), (9, 18), (8, 14)], R1)
    p.p([(1, 9), (3, 7), (5, 7), (9, 12), (9, 18), (6, 16), (2, 12)], R1)
    p.l([(8, 9), (8, 6), (10, 2), (13, 0), (17, 0)], R0).l([(9, 7), (11, 3), (13, 1)], R0).l([(1, 10), (1, 9), (3, 7), (5, 7), (7, 9)], R0)
    p.l([(22, 6), (22, 14), (20, 18)], R3).l([(21, 5), (21, 14), (19, 18)], R2).l([(2, 12), (6, 16), (9, 18)], R2).l([(8, 11), (9, 12), (9, 15)], R3)
    for x, y in ((15, 9), (15, 5), (15, 13), (11, 9), (19, 9), (13, 7), (17, 7), (13, 11), (17, 11), (15, 7), (15, 11), (13, 9), (17, 9), (14, 9), (16, 9), (15, 8), (15, 10)): p.t(C0, (x, y))
    p.r(7, 18, 16, 7, C1).r(7, 18, 16, 1, C0).r(7, 18, 1, 7, C0).r(7, 24, 16, 1, C3).r(22, 19, 1, 6, C3)
    p.r(7, 20, 16, 1, R1).r(7, 22, 16, 1, R1).r(21, 20, 2, 1, R2).r(21, 22, 2, 1, R2)

ITEMS = {"axe": axe, "guitar": guitar, "shovel": shovel, "rod": rod, "lantern": lantern, "wood": wood, "log": log, "cup": cup, "blanket": blanket,
         "dough": dough, "cookies": cookies, "veg": veg, "crate": crate, "vinyl": vinyl, "bowl": empty_bowl, "soup": d_soup, "stew": hot(stew),
         "porridge": hot(porridge), "chowder": hot(chowder), "fishstew": hot(fishstew), "mushsoup": mushsoup, "carrotsoup": carrotsoup, "onionsoup": onionsoup, "brush": brush, "thermos": thermos, "pancakes": pancakes, "panfish": panfish,
         "cheesetoast": cheesetoast, "sausage": sausages, "mallow": mallow, "bread": it_bread, "pie": it_pie, "coffee": mug, "hand": hand, "cat": cat}

# ---- the small ones, placed pixel by pixel
KEY = {"#": "#2E1E1A", "y": "#FFF0BE", "Y": "#FFD074", "o": "#F0A040", "r": "#DB5547", "R": "#F29A84", "q": "#8A2A2C",
       "c": "#FFFBF2", "C": "#EFE0C4", "k": "#B79A70", "g": "#FFC983", "G": "#FFE7A8"}
SMALL = {
    "moon": [".....####.......", "...##yyy#.......", "..#yyyY#........", ".#yyYY#.........", ".#yYYo#.........", "#yyYo#..........", "#yYYo#..........",
             "#yYYo#..........", "#yYYYo#.........", "#yYYYYo##....##.", ".#YYYYYYo####o#.", ".#oYYYYYYYYYoo#.", "..#ooYYYYYYoo#..", "...##ooooooo#...", ".....#######....", "................"],
    "mouse": [".....#.....", "..###.###..", ".#gGg#ccc#.", "#gGGg#cccc#", "#gggg#ccCc#", "#gggg#cCCc#", "#####.#####", "#cccccccCk#", "#cccccccCk#", "#cccccccCk#", "#ccccccCCk#", ".#cccccCk#.", "..#CCCCk#..", "...#####..."],
}

def small(rows):
    im = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            if k != ".": im.putpixel((x, y), tuple(int(KEY[k][i:i + 2], 16) for i in (1, 3, 5)) + (255,))
    return im

# ---- the 16x16 dishes of the guests' bubbles and the notebook: 1.0's d_chowder with another soup in its bowl (its two rows of soup)
DISH16 = {"mushsoup": ("cWcbWcccWc", "ccbWccgccbWc"), "carrotsoup": ("oyoogoyyoo", "ooyyoooogoyo"), "onionsoup": ("ayyKaawaga", "aKyyyKawaaga")}
DISH16_KEY = {"c": "#C9B596", "W": "#FFF9EE", "b": "#8A5A3C", "g": "#78AC52", "o": "#E8741E", "y": "#FFD074", "a": "#9A5218", "K": "#B57C3E", "w": "#F2D290"}
def dish16(k):
    im = Image.open("assets/px/d_chowder.png").convert("RGBA")
    for x0, y, row in ((3, 7, DISH16[k][0]), (2, 8, DISH16[k][1])):
        for i, q in enumerate(row): im.putpixel((x0 + i, y), tuple(int(DISH16_KEY[q][j:j + 2], 16) for j in (1, 3, 5)) + (255,))
    return im

if __name__ == "__main__":
    ims = {"d_" + k: dish16(k) for k in DISH16}
    for n, f in ITEMS.items():
        p = Pen(); f(p); ims["it_" + n] = p.done()
    ims.update({n: small(r) for n, r in SMALL.items()})
    if len(sys.argv) > 1:   # a contact sheet instead of the PNGs
        sheet = Image.new("RGB", (7 * 180, -(-len(ims) // 7) * 190), "#4A3628")
        for i, im in enumerate(ims.values()): b = im.resize((im.width * 6, im.height * 6), 0); sheet.paste(b, (i % 7 * 180 + 6, i // 7 * 190 + 8), b)
        sheet.save(sys.argv[1]); sys.exit()
    for n, im in ims.items(): im.save(f"assets/px/{n}.png")
