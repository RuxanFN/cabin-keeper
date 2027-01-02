"""Draws the shop's three tab pictures (assets/px/tab_*.png) and coin_small by hand, and holds `Pen`: the 26x26 grid, the dark outline and the
floor line every picture of a thing shares. The things themselves come from the clay models: bake_clay_icons.py, bake_food_icons.py.
Run from godot/: python tools/bake_shop_icons.py   (needs Pillow; the PNGs are committed)"""
from PIL import Image, ImageDraw

INK, SHADE = "#2E1E1A", "#C9A97E"
W0, W1, W2, W3, W4 = "#DDB083", "#C4926A", "#A06A42", "#8A5A3C", "#5E3A27"      # wood, light to dark
WD = "#744A31"
S0, S1, S2, S3 = "#E4E3EC", "#BDBBC8", "#8E8A94", "#5A5662"                      # iron
R0, R1, R2, R3 = "#F29A84", "#DB5547", "#B93A36", "#8A2A2C"                      # red
G0, G1, G2, G3 = "#B9DB86", "#86B15E", "#4F7F45", "#335A35"                      # green
Y0, Y1, Y2, Y3 = "#FFF0BE", "#FFD074", "#F0A040", "#C8702E"                      # gold and flame
C0, C1, C2, C3 = "#FFFBF2", "#EFE0C4", "#D6BF98", "#B79A70"                      # cream
B0, B1, B2, B3 = "#D3ECFA", "#8FBFE0", "#5F90BC", "#3F638C"                      # blue
N0, N1, N2, N3 = "#F2BE88", "#D98F54", "#B06A38", "#7C4420"                      # copper and leather
K1, K2, K3 = "#F2CF92", "#D9A560", "#B57C3E"                                     # baked dough
DK = "#2B1A18"

class Pen:
    def __init__(s): s.im = Image.new("RGBA", (26, 26)); s.d = ImageDraw.Draw(s.im); s.d.fontmode = "1"
    def r(s, x, y, w, h, c): s.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c); return s
    def e(s, x, y, w, h, c): s.d.ellipse([x, y, x + w - 1, y + h - 1], fill=c); return s
    def p(s, pts, c): s.d.polygon(pts, fill=c); return s
    def l(s, pts, c, w=1): s.d.line(pts, fill=c, width=w); return s
    def t(s, c, *pts): s.d.point(pts, fill=c); return s
    def done(s):
        out = Image.new("RGBA", (28, 29)); a = s.im.load(); o = out.load(); on = lambda x, y: 0 <= x < 26 and 0 <= y < 26 and a[x, y][3]
        rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
        low = max(y for y in range(26) for x in range(26) if a[x, y][3]); xs = [x for x in range(26) for y in range(low - 3, low + 1) if a[x, y][3]]
        if max(xs) - min(xs) < 12: xs = [x for x in range(26) for y in range(26) if a[x, y][3]]   # stands on a point: the shadow is as wide as the thing
        for x in range(min(xs) + 1, max(xs) + 3): o[x, low + 3] = rgb(SHADE)
        for y in range(28):
            for x in range(28):
                if on(x - 1, y - 1): o[x, y] = a[x - 1, y - 1]
                elif on(x, y - 1) or on(x - 2, y - 1) or on(x - 1, y) or on(x - 1, y - 2): o[x, y] = rgb(INK)
        return out

# ---- the shop's tabs, where no upgrade's own icon says what the whole tab sells (the others use crate, bigpot and cot)
def tab_comfort(p):   # warmth: a crackling fire on two logs
    p.p([(13, 0), (17, 5), (18, 8), (20, 6), (22, 12), (20, 18), (16, 20), (9, 20), (5, 17), (4, 11), (7, 6), (9, 8), (10, 4)], Y3)
    p.p([(13, 5), (16, 10), (19, 11), (19, 16), (16, 19), (9, 19), (7, 16), (7, 11), (10, 11)], Y2).p([(13, 10), (16, 15), (15, 19), (10, 19), (9, 15)], Y1).p([(13, 14), (14, 17), (13, 19), (12, 19), (11, 17)], Y0)
    p.r(1, 19, 23, 5, W3).r(1, 19, 23, 1, W1).r(1, 23, 23, 1, W4).l([(8, 21), (13, 21)], W4).l([(15, 22), (18, 22)], W4)
    for x in (1, 20): p.r(x, 19, 4, 5, W1).r(x + 1, 20, 2, 3, W0).t(W3, (x + 1, 21), (x + 2, 21))
def tab_outdoors(p):   # a snowy pine and the axe leaning by it
    p.r(7, 20, 3, 4, W4).r(7, 20, 1, 4, W2)
    for y, w in ((14, 8), (8, 6), (2, 4)):
        p.p([(8, y - 1), (8 + w, y + 7), (8 - w, y + 7)], G3).p([(8, y - 1), (8 + w - 4, y + 6), (8 - w + 1, y + 6)], G2)
        p.p([(8, y - 1), (8 + w // 2, y + 3), (8 - w // 2, y + 3)], "#F7FBFF").l([(8, y + 3), (8 + w // 2, y + 3)], "#C6D6E8")
    p.l([(18, 6), (23, 23)], N2, 2).l([(18, 6), (22, 21)], N1)
    p.p([(12, 7), (19, 3), (21, 8), (15, 13)], S2).p([(12, 7), (14, 6), (17, 11), (15, 13)], S0).l([(19, 3), (21, 8)], S3)
def tab_decor(p):   # a painting on the wall over a potted plant
    p.r(1, 1, 19, 15, Y2).r(1, 1, 19, 1, Y1).r(1, 1, 1, 15, Y1).r(1, 15, 19, 1, Y3).r(19, 2, 1, 14, Y3).r(3, 3, 15, 11, B1)
    p.e(5, 4, 3, 3, Y0).p([(3, 13), (9, 6), (15, 13)], B3).p([(9, 6), (11, 8), (7, 8)], "#F7FBFF").r(3, 11, 15, 3, G2).r(3, 11, 15, 1, G1)
    p.e(12, 7, 7, 8, G3).e(18, 7, 7, 8, G3).e(15, 4, 7, 10, G3).e(12, 7, 5, 6, G2).e(19, 7, 5, 6, G2).e(15, 4, 5, 8, G2).t(G0, (14, 9), (17, 6), (21, 9), (17, 9)).r(17, 11, 3, 5, G3)
    p.p([(13, 16), (23, 16), (21, 24), (15, 24)], R1).p([(20, 16), (23, 16), (21, 24), (19, 24)], R3).r(12, 15, 13, 3, R2).r(12, 15, 13, 1, R0)
TABS = [tab_comfort, tab_outdoors, tab_decor]

if __name__ == "__main__":
    for f in TABS:
        p = Pen(); f(p); p.done().save(f"assets/px/{f.__name__}.png")
    coin = ["..###..", ".#HHg#.", "#HHggo#", "#Hgggo#", "#ggggo#", ".#goo#.", "..###.."]   # the small coin
    im = Image.new("RGBA", (7, 7))
    for y, row in enumerate(coin):
        for x, k in enumerate(row):
            if k != ".": im.putpixel((x, y), {"#": (46, 30, 26, 255), "H": (255, 231, 168, 255), "g": (255, 201, 131, 255), "o": (217, 150, 63, 255)}[k])
    im.save("assets/px/coin_small.png")
    # the same coin on a gold button, where the light one looks like an empty ring
    rows = ["..###..", ".#Hgg#.", "#HHggg#", "#Hgggg#", "#ggggg#", ".#ggg#.", "..###.."]
    im = Image.new("RGBA", (7, 7))
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            if k != ".": im.putpixel((x, y), {"#": (107, 58, 30, 255), "H": (255, 241, 220, 255), "g": (208, 138, 52, 255)}[k])
    im.save("assets/px/coin_on_gold.png")
