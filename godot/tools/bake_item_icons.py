"""Draws the 2.0 HUD's icons: one per carried item (assets/px/it_<name>.png) and the few small ones the HUD adds (moon,
heart_big, mouse). Items are hand-drawn on a 32x32 grid in the shop icons' palette, light from the top left: a 4-step ramp
per material, one dark outline round the whole, and a thin shadow pixel row under and beside it (they float over the scene).
Run from godot/: python tools/bake_item_icons.py [preview.png]   (needs Pillow; the PNGs are committed)"""
import sys
from PIL import Image
from bake_shop_icons import INK, W0, W1, W2, W3, W4, WD, S0, S1, S2, S3, R0, R1, R2, R3, G0, G1, G2, G3, Y0, Y1, Y2, Y3, C0, C1, C2, C3, B0, B1, B2, B3, N0, N1, N2, N3, K1, K2, K3, DK

N = 32
SHADOW = (18, 10, 8, 150)


class Pen:
    def __init__(s):
        from PIL import ImageDraw
        s.im = Image.new("RGBA", (N, N)); s.d = ImageDraw.Draw(s.im); s.d.fontmode = "1"
    def r(s, x, y, w, h, c): s.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c); return s
    def e(s, x, y, w, h, c): s.d.ellipse([x, y, x + w - 1, y + h - 1], fill=c); return s
    def p(s, pts, c): s.d.polygon(pts, fill=c); return s
    def l(s, pts, c, w=1): s.d.line(pts, fill=c, width=w); return s
    def t(s, c, *pts): s.d.point(pts, fill=c); return s

    def done(s):
        """The drawing, one dark outline round it, and a shadow one pixel down and right."""
        a = s.im.load()
        on = lambda x, y: 0 <= x < N and 0 <= y < N and a[x, y][3] > 0
        out = Image.new("RGBA", (N + 3, N + 3)); o = out.load()
        rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
        solid = set()
        for y in range(-1, N + 1):
            for x in range(-1, N + 1):
                if on(x, y): solid.add((x + 1, y + 1)); o[x + 1, y + 1] = a[x, y]
                elif on(x - 1, y) or on(x + 1, y) or on(x, y - 1) or on(x, y + 1): solid.add((x + 1, y + 1)); o[x + 1, y + 1] = rgb(INK)
        for (x, y) in solid:
            if (x + 1, y + 1) not in solid and x + 1 < N + 3 and y + 1 < N + 3: o[x + 1, y + 1] = SHADOW
        return out


def tip(p, x, y, c=Y1): p.t(c, (x, y))


# ---- tools
def axe(p):
    p.l([(5, 28), (20, 13)], W3, 4).l([(4, 27), (19, 12)], W1, 1).l([(6, 29), (21, 14)], W4, 1).l([(8, 27), (17, 18)], W2, 1)
    p.l([(5, 28), (10, 23)], N3, 5).l([(4, 27), (9, 22)], N2, 1)
    for a, b in (((6, 26), (8, 28)), ((8, 24), (10, 26))): p.l([a, b], N1)
    p.e(2, 26, 5, 5, W2).e(2, 26, 4, 4, W1).t(W0, (3, 27))
    p.p([(9, 6), (14, 4), (16, 13), (11, 14)], S3).l([(10, 7), (13, 5)], S2)
    p.p([(14, 4), (22, 1), (29, 5), (30, 12), (30, 20), (24, 16), (19, 15), (14, 12)], S2)
    p.p([(14, 4), (22, 1), (26, 3), (17, 8)], S1).l([(16, 5), (23, 2)], S0).l([(24, 3), (28, 6)], S0)
    p.l([(30, 8), (30, 19)], S0, 1).l([(29, 9), (29, 17)], S1)
    p.l([(18, 15), (24, 16), (29, 20)], S3).l([(16, 12), (19, 14)], S3).p([(16, 8), (19, 9), (19, 12), (16, 12)], S3).l([(17, 9), (18, 9)], S2)
def shovel(p):
    p.l([(26, 3), (12, 17)], W3, 3).l([(25, 3), (11, 16)], W1).l([(27, 4), (13, 18)], W4)
    p.l([(22, 2), (30, 6)], W3, 3).l([(22, 1), (30, 5)], W0).l([(22, 3), (30, 7)], W4).e(20, 1, 3, 4, W2).e(29, 4, 3, 4, W2)
    p.p([(11, 15), (15, 15), (17, 20), (12, 20)], S3).l([(12, 16), (15, 16)], S1)
    p.p([(3, 19), (10, 13), (17, 20), (16, 26), (10, 30), (4, 26)], S2)
    p.p([(3, 19), (10, 13), (12, 15), (5, 23)], S1).l([(4, 19), (10, 14)], S0).l([(5, 22), (5, 25)], S1)
    p.l([(11, 17), (10, 28)], S3).l([(16, 22), (15, 26), (10, 30)], S3).l([(5, 26), (9, 29)], S3).t(S0, (6, 21), (7, 20))
def rod(p):
    p.l([(3, 29), (24, 4)], W3, 2).l([(2, 29), (23, 3)], W1).l([(24, 4), (27, 1)], W3)
    p.l([(2, 29), (9, 21)], C1, 4).l([(1, 28), (8, 20)], C0).l([(3, 30), (10, 22)], C3)
    for a, b in (((3, 27), (5, 29)), ((5, 24), (7, 26))): p.l([a, b], C3)
    p.e(9, 19, 10, 10, S3).e(10, 20, 8, 8, S1).e(11, 21, 6, 6, S2).e(13, 23, 2, 2, S3).l([(11, 21), (14, 21)], S0).p([(17, 22), (21, 20), (21, 24), (18, 26)], W3)
    p.t(S0, (22, 15), (22, 14)).l([(27, 2), (27, 16)], S0)
    p.e(24, 16, 7, 8, R1).e(24, 16, 6, 4, R0).r(24, 20, 7, 4, C0).e(24, 20, 7, 4, C0).r(24, 19, 7, 1, R3).t(R0, (25, 17), (26, 17)).t(R2, (29, 22))
    p.l([(27, 24), (27, 28)], S1).l([(27, 28), (24, 29)], S1).l([(24, 29), (23, 27)], S1).t(S0, (27, 25))
def lantern(p):
    p.l([(9, 8), (9, 3), (12, 1), (19, 1), (22, 3), (22, 8)], S3, 2).l([(12, 1), (19, 1)], S1)
    p.r(11, 6, 10, 3, N2).r(11, 6, 10, 1, N0).r(9, 9, 14, 3, N2).r(9, 9, 14, 1, N1).r(9, 11, 14, 1, N3).p([(12, 5), (16, 3), (20, 5)], N2)
    p.r(10, 12, 12, 14, Y1).r(11, 13, 10, 12, Y0).p([(16, 14), (19, 19), (18, 24), (13, 24), (12, 19)], Y2).p([(16, 17), (18, 21), (17, 24), (14, 24), (13, 21)], Y3).p([(16, 19), (17, 22), (16, 24), (15, 22)], Y0)
    p.r(11, 13, 2, 8, C0).t(Y0, (11, 22))
    p.r(10, 12, 1, 14, N3).r(21, 12, 1, 14, N3).r(15, 12, 2, 1, N3)
    p.r(9, 26, 14, 2, N2).r(9, 26, 14, 1, N1).r(8, 28, 16, 3, N2).r(8, 28, 16, 1, N1).r(8, 30, 16, 1, N3).t(N0, (12, 29), (20, 29))

# ---- wood
def ring(p, x, y, d):   # a log's cut end, d across
    p.e(x, y, d, d, W4).e(x + 1, y + 1, d - 2, d - 2, N0).e(x + 2, y + 2, d - 4, d - 4, N1).e(x + 3, y + 3, d - 6, d - 6, N0).e(x + 5, y + 5, d - 10, d - 10, N1)
    p.t(W3, (x + d // 2, y + d // 2)).l([(x + 2, y + 2), (x + 4, y + 1)], C1).t(C0, (x + 2, y + 3))
def wood(p):
    for x, y in ((1, 17), (15, 17), (8, 4)):
        p.p([(x + 4, y + 1), (x + 14, y + 3), (x + 14, y + 12), (x + 7, y + 13)], W3).l([(x + 6, y + 2), (x + 13, y + 4)], W1).l([(x + 9, y + 8), (x + 13, y + 9)], W4).l([(x + 8, y + 5), (x + 11, y + 6)], W2)
        ring(p, x, y, 12)
def log(p):
    p.p([(4, 20), (20, 5), (30, 16), (14, 29)], W3).l([(7, 18), (20, 6)], W1, 2).l([(11, 22), (22, 12)], W2).l([(15, 26), (27, 15)], W4, 2).l([(10, 14), (15, 10)], W0).l([(17, 17), (24, 11)], W4).l([(20, 22), (26, 17)], W2)
    p.l([(21, 7), (25, 3)], W4, 3).t(N0, (25, 3)).l([(22, 6), (24, 4)], W2)
    p.e(1, 16, 15, 15, W4).e(2, 17, 13, 13, N0).e(3, 18, 11, 11, N1).e(4, 19, 9, 9, N0).e(6, 21, 5, 5, N1).t(W3, (8, 23)).l([(4, 19), (7, 17)], C1).t(C0, (4, 20), (5, 19))

# ---- kitchen and comfort
def steam(p, *xs):
    for x in xs: p.l([(x, 9), (x + 2, 6), (x, 3), (x + 1, 1)], "#DCE7F3").t("#B9CBE0", (x + 2, 6))
def cup(p):
    steam(p, 9, 16)
    p.l([(21, 15), (27, 15), (29, 18), (28, 23), (22, 24)], R2, 3).l([(22, 15), (27, 15)], R1).t(R0, (28, 17))
    p.r(5, 13, 18, 14, R1).r(6, 27, 16, 2, R2).r(5, 13, 3, 14, R0).r(20, 13, 3, 14, R2).r(5, 21, 18, 3, C0).r(20, 21, 3, 3, C2).r(8, 22, 12, 1, C1)
    p.e(5, 9, 18, 8, R0).e(6, 10, 16, 6, W4).e(8, 11, 6, 4, C0).e(15, 12, 5, 4, C1).t(C2, (13, 14), (19, 15)).e(10, 10, 4, 3, W3)
def blanket(p):
    p.r(2, 16, 25, 12, B2).r(2, 16, 25, 1, B1).r(2, 27, 25, 1, B3).e(1, 16, 8, 12, B1).e(2, 17, 5, 9, B2).l([(3, 18), (3, 24)], B0)
    for x, y, c in ((10, 19, C0), (17, 19, Y1), (13, 23, Y1), (21, 23, C0)): p.r(x, y, 3, 3, c).t(Y3 if c == Y1 else C2, (x + 2, y + 2))
    p.r(4, 8, 22, 8, R1).r(4, 8, 22, 1, R0).r(4, 15, 22, 1, R3).e(2, 8, 7, 8, R2).e(3, 9, 5, 6, R1).r(11, 9, 3, 6, C0).r(19, 9, 3, 6, C0).t(R0, (4, 9), (5, 9))
    p.r(24, 11, 6, 15, R1).r(24, 11, 1, 15, R0).r(29, 12, 1, 14, R3).r(24, 16, 6, 3, C0).r(24, 22, 6, 2, C0)
    for x in (24, 26, 28): p.r(x, 26, 2, 4, R2).t(R0, (x, 26))
def dough(p):
    p.p([(1, 18), (30, 18), (27, 28), (4, 28)], S2).r(1, 16, 30, 3, S1).r(1, 16, 30, 1, S0).p([(1, 18), (4, 28), (6, 28), (3, 18)], S1).l([(5, 27), (26, 27)], S3).l([(28, 20), (26, 27)], S3)
    for x, y in ((3, 9), (12, 7), (21, 9), (7, 15), (17, 15)):
        p.e(x, y, 9, 8, K3).e(x, y, 8, 7, K2).e(x + 1, y + 1, 5, 4, K1).t(C0, (x + 2, y + 1), (x + 3, y + 1)).t(W3, (x + 5, y + 3))
def cookies(p):
    def one(x, y, d, bits):
        p.e(x, y, d, d, K3).e(x, y, d - 1, d - 1, K2).e(x + 2, y + 2, d - 7, d - 7, K1)
        for bx, by in bits: p.r(x + bx, y + by, 2, 2, W4).t(W3, (x + bx, y + by))
    one(13, 1, 17, ((3, 4), (9, 3), (6, 9), (11, 11), (3, 12)))
    one(1, 11, 20, ((4, 4), (11, 3), (7, 9), (14, 8), (4, 14), (11, 15), (15, 13)))
def veg(p):
    p.l([(5, 15), (8, 5), (16, 2), (24, 5), (27, 15)], W3, 3).l([(8, 5), (16, 2), (24, 5)], W1)
    p.p([(7, 16), (11, 6), (14, 9), (12, 16)], "#E58A3C").l([(8, 14), (11, 8)], "#F7B86C").l([(11, 6), (10, 2)], G1).l([(12, 6), (14, 3)], G2).l([(13, 7), (16, 4)], G1)
    p.e(12, 8, 10, 10, "#C9A4D0").e(13, 9, 4, 4, "#E6CDEA").l([(17, 8), (18, 4)], G1).l([(17, 17), (19, 17)], "#8B6A94")
    p.e(19, 10, 10, 9, K3).e(20, 10, 7, 5, K2).e(21, 11, 4, 3, K1).t(W3, (25, 14), (22, 16))
    p.p([(2, 16), (29, 16), (26, 29), (5, 29)], W2).r(1, 15, 29, 4, W1).r(1, 15, 29, 1, W0).r(1, 18, 29, 1, WD)
    for y in (22, 26): p.l([(4, y), (27, y)], WD)
    for x in (8, 13, 18, 23): p.l([(x, 19), (x, 28)], W3)
    p.p([(2, 16), (5, 29), (7, 29), (4, 16)], W1)
def crate(p):
    p.e(3, 2, 10, 10, R2).e(3, 2, 9, 9, R1).e(5, 3, 4, 3, R0).l([(8, 2), (9, 0)], G2).p([(9, 1), (12, 0), (11, 3)], G1)
    p.e(18, 4, 10, 9, Y3).e(18, 4, 9, 8, Y2).e(19, 5, 4, 3, Y1).p([(21, 3), (25, 1), (24, 5)], G1)
    p.r(13, 3, 5, 10, G2).r(13, 3, 1, 9, G1).l([(12, 5), (14, 1)], G1).l([(17, 5), (19, 1)], G2)
    p.r(2, 12, 28, 18, W4)
    for y in (12, 18, 24): p.r(2, y, 28, 5, W2).r(2, y, 28, 1, "#D2A070").r(2, y + 4, 28, 1, WD).l([(5, y + 2), (10, y + 2)], W3).l([(16, y + 3), (23, y + 3)], W3)
    for x in (2, 26): p.r(x, 12, 4, 18, W3).r(x, 12, 1, 18, W1).t("#3A241C", (x + 2, 15), (x + 2, 21), (x + 2, 27))
def bowl(p, rim, body, dark, soup, light):
    p.e(2, 8, 28, 20, dark).e(2, 6, 28, 20, body).e(4, 11, 10, 14, rim).e(3, 4, 26, 12, body).e(3, 4, 26, 11, rim).e(5, 6, 22, 8, soup).l([(9, 8), (18, 8)], light).t(light, (20, 9), (7, 10)).r(10, 27, 12, 2, dark)
def empty_bowl(p): bowl(p, W1, W2, WD, WD, W3)
def stew(p):
    bowl(p, W1, W2, WD, "#8A4A26", "#A8622F"); steam(p, 9, 20)
    p.r(9, 8, 4, 4, "#E58A3C").r(9, 8, 4, 1, "#F7B86C").r(17, 7, 5, 4, C2).r(17, 7, 5, 1, C0).r(14, 11, 4, 3, "#6E4429").t(G1, (22, 10), (23, 9), (8, 12)).r(21, 11, 3, 1, "#E58A3C")
def soup(p):
    bowl(p, W1, W2, WD, "#C4563A", "#E2805C"); steam(p, 9, 20)
    p.r(9, 8, 3, 3, "#F7B86C").r(17, 7, 4, 3, C1).r(21, 11, 3, 2, "#F7B86C").t(G1, (14, 11), (23, 8), (15, 8)).r(11, 11, 2, 2, G2)
def porridge(p):
    bowl(p, R0, R1, R3, C1, C0); steam(p, 9, 20)
    p.l([(15, 9), (11, 11), (15, 13), (20, 11), (16, 9)], Y2).t(Y1, (12, 11), (17, 11)).e(21, 10, 4, 4, B3).t(B1, (21, 10)).e(8, 11, 3, 3, R1).l([(19, 8), (25, 1)], W2, 2).l([(19, 7), (24, 1)], W0).e(16, 7, 5, 4, W2).t(Y1, (17, 8))
def chowder(p):
    bowl(p, G1, G2, G3, "#F4DFA0", C0); steam(p, 9, 20)
    for x, y in ((9, 9), (15, 8), (21, 11)): p.r(x, y, 3, 3, Y2).t(Y1, (x, y))
    p.r(12, 12, 4, 2, C0).r(12, 13, 4, 1, C2).t(G2, (18, 11), (19, 8), (14, 10)).t(Y2, (18, 14))
def fishstew(p):
    bowl(p, B1, B2, B3, "#D9703C", "#EF9A60"); steam(p, 9, 22)
    p.e(11, 3, 12, 10, "#8FA6B5").e(12, 4, 6, 6, "#C4D4DC").p([(19, 5), (27, 1), (26, 10)], "#8FA6B5").l([(21, 5), (25, 4)], "#C4D4DC").r(10, 11, 14, 3, "#D9703C").t(INK, (14, 7)).r(7, 12, 4, 2, C1).r(7, 12, 4, 1, C0).t(G1, (20, 15), (15, 13), (24, 12)).r(16, 13, 3, 2, "#F7B86C")

# ---- the rest
def brush(p):
    p.l([(14, 21), (25, 4)], W3, 4).l([(13, 21), (24, 4)], W1).l([(16, 21), (27, 4)], W4).e(22, 1, 6, 5, W2).t(W0, (23, 2))
    p.r(14, 18, 5, 4, B2).r(14, 18, 5, 1, B1)
    p.r(3, 20, 26, 6, R1).r(3, 20, 26, 1, R0).r(3, 25, 26, 1, R3).r(3, 20, 2, 6, R0).r(27, 20, 2, 6, R2).r(6, 22, 20, 1, R0)
    p.r(4, 26, 24, 5, Y2)
    for x in range(5, 28, 3): p.r(x, 26, 1, 5, Y1).r(x + 1, 26, 1, 5, Y3)
    p.r(4, 26, 24, 1, Y3)
def thermos(p):
    steam(p, 10, 17)
    p.l([(22, 13), (28, 14), (29, 22), (23, 24)], S2, 3).l([(23, 13), (28, 14)], S0)
    p.r(5, 12, 19, 16, G2).r(5, 12, 4, 16, G1).r(20, 12, 4, 16, G3).r(7, 28, 15, 2, G3).r(5, 18, 19, 4, C1).r(20, 18, 4, 4, C2).r(5, 18, 19, 1, C0).r(6, 13, 1, 14, G0)
    p.e(4, 8, 21, 8, S0).e(5, 9, 19, 6, N3).e(7, 10, 15, 4, W4).e(9, 10, 8, 2, W3)
def hand(p):
    p.p([(10, 4), (14, 1), (21, 1), (24, 5), (24, 23), (10, 23)], R1).e(2, 11, 11, 10, R1).r(8, 15, 5, 9, R1)
    p.l([(12, 3), (14, 1), (20, 1)], R0).r(11, 4, 3, 14, R0).r(21, 5, 3, 17, R2).e(3, 12, 5, 4, R0).l([(10, 15), (10, 20)], R3).l([(2, 17), (5, 21)], R2)
    for x, y in ((16, 8), (19, 12), (16, 15), (18, 18)): p.t(C0, (x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1)).t(C1, (x, y))
    p.r(9, 23, 16, 7, C1).r(9, 23, 16, 1, C0).r(9, 29, 16, 1, C3)
    for x in range(10, 24, 2): p.r(x, 24, 1, 5, C2)

ITEMS = {"axe": axe, "shovel": shovel, "rod": rod, "lantern": lantern, "wood": wood, "log": log, "cup": cup, "blanket": blanket,
         "dough": dough, "cookies": cookies, "veg": veg, "crate": crate, "bowl": empty_bowl, "soup": soup, "stew": stew,
         "porridge": porridge, "chowder": chowder, "fishstew": fishstew, "brush": brush, "thermos": thermos, "hand": hand}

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
    if len(sys.argv) > 1:   # a contact sheet instead of the PNGs
        sheet = Image.new("RGB", (7 * 230, -(-len(ims) // 7) * 230), "#4A3628")
        for i, im in enumerate(ims.values()): b = im.resize((im.width * 6, im.height * 6), 0); sheet.paste(b, (i % 7 * 230 + 10, i // 7 * 230 + 10), b)
        sheet.save(sys.argv[1]); sys.exit()
    ims.update({n: small(r) for n, r in SMALL.items()})
    for n, im in ims.items(): im.save(f"assets/px/{n}.png")
