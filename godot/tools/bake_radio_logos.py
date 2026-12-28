"""The radio's station logos (scripts/car_radio.gd) in assets/ui/pixel/radio_*.png: 40x40 art pixels each, outlined like the rest of the
2.0 UI (bake_ui_art.py), a small face on every one. Run from godot/: python tools/bake_radio_logos.py [sheet.png] (Pillow)"""
import sys
from PIL import Image, ImageDraw

N = 40
OUT = "#2E1E1A"


class Logo:
    def __init__(s, base, rim, low):   # a round badge: outline, a rim, the face of it, darker along the bottom
        s.im = Image.new("RGBA", (N, N)); s.d = ImageDraw.Draw(s.im)
        s.d.ellipse((0, 0, 39, 39), fill=OUT); s.d.ellipse((1, 1, 38, 38), fill=rim)
        s.d.ellipse((3, 3, 36, 36), fill=OUT); s.d.ellipse((4, 4, 35, 35), fill=low); s.d.ellipse((4, 4, 35, 33), fill=base)
    def poly(s, pts, fill, line=OUT): s.d.polygon(pts, fill=fill, outline=line); return s
    def box(s, x0, y0, x1, y1, fill, line=None): s.d.rectangle((x0, y0, x1, y1), fill=fill, outline=line); return s
    def oval(s, x0, y0, x1, y1, fill, line=None): s.d.ellipse((x0, y0, x1, y1), fill=fill, outline=line); return s
    def dots(s, col, *pts):
        for p in pts: s.im.putpixel(p, tuple(int(col[i:i + 2], 16) for i in (1, 3, 5)) + (255,))
        return s
    def face(s, x, y, blush="#F08A74", gap=4):   # two shining eyes, a smile and pink cheeks, its middle at x, y
        for sx in (-gap, gap - 1):
            s.box(x + sx, y - 2, x + sx + 1, y, OUT); s.dots("#FFFFFF", (x + sx, y - 2))
        s.dots(OUT, (x - 2, y + 1), (x - 1, y + 2), (x, y + 2), (x + 1, y + 1))
        s.box(x - gap - 2, y + 2, x - gap - 1, y + 2, blush); s.box(x + gap + 1, y + 2, x + gap + 2, y + 2, blush)
        return s


def hearth():   # a flame on two logs
    a = Logo("#7A2E24", "#FFC983", "#5E211B")
    a.poly([(20, 6), (25, 13), (28, 12), (30, 21), (27, 28), (13, 28), (10, 21), (12, 14), (15, 16)], "#F0803A")
    a.poly([(20, 14), (24, 19), (26, 24), (24, 27), (16, 27), (14, 24), (16, 19)], "#FFC24A", None)
    a.face(20, 22, "#F0803A")
    a.box(9, 28, 30, 32, "#A87650", OUT); a.box(10, 31, 29, 31, "#8A5A3C"); a.oval(8, 28, 12, 32, "#EFCB98", OUT); a.oval(27, 28, 31, 32, "#EFCB98", OUT)
    return a


def powder():   # a puff of new snow with sunglasses pushed up
    a = Logo("#F27FA8", "#FFF1DC", "#D9608C")
    puffs = [(20, 11), (27, 14), (30, 20), (27, 27), (20, 30), (13, 27), (10, 20), (13, 14)]
    for x, y in puffs: a.oval(x - 5, y - 5, x + 4, y + 4, OUT)
    for x, y in puffs: a.oval(x - 4, y - 4, x + 3, y + 3, "#DCE7F3" if y > 25 else "#F7FBFF")
    a.oval(11, 11, 28, 28, "#F7FBFF")
    a.face(20, 22)
    a.box(12, 13, 18, 17, "#7A4CC2", OUT); a.box(22, 13, 28, 17, "#7A4CC2", OUT); a.box(18, 14, 22, 14, OUT)
    return a.dots("#D9C2FF", (14, 14), (15, 14), (24, 14), (25, 14))


def ice():   # an ice cube in dark glasses and a gold chain
    a = Logo("#2B3350", "#8FC9EE", "#1D233A")
    a.poly([(10, 12), (15, 7), (31, 7), (31, 23), (26, 28), (10, 28)], "#8FC9EE")
    a.poly([(11, 12), (15, 8), (30, 8), (26, 12)], "#DDF3FF", None); a.poly([(27, 13), (30, 9), (30, 22), (27, 26)], "#5E9CCB", None)
    a.d.line((26, 12, 26, 27), fill=OUT); a.d.line((10, 12, 26, 12), fill=OUT); a.d.line((26, 12, 31, 7), fill=OUT)
    a.box(11, 16, 17, 19, OUT); a.box(19, 16, 25, 19, OUT); a.box(17, 16, 19, 16, OUT)
    a.dots("#FFFFFF", (12, 17), (13, 17), (20, 17), (21, 17), (12, 14), (13, 14), (12, 15))
    a.dots(OUT, (16, 22), (17, 23), (18, 23), (19, 23), (20, 22), (21, 21))
    for i, y in enumerate((27, 29, 30, 31, 31, 31, 30, 29, 27)): a.box(10 + i * 2, y, 11 + i * 2, y + 1, "#FFC983" if i % 2 else "#D9963F")
    return a.oval(15, 30, 21, 35, "#FFC983", OUT).dots("#FFE7A8", (17, 32), (18, 32))


def avalanche():   # a roaring peak, a bolt each side
    a = Logo("#C8423A", "#4B3A35", "#9C2F2A")
    a.poly([(20, 6), (33, 30), (7, 30)], "#6E7A99")
    a.poly([(20, 6), (27, 19), (24, 17), (22, 20), (20, 17), (17, 20), (15, 17), (13, 19)], "#F7FBFF")
    for x in (15, 23): a.box(x, 21, x + 2, 23, OUT); a.dots("#FFFFFF", (x, 21))
    a.d.line((13, 19, 17, 20), fill=OUT); a.d.line((23, 20, 27, 19), fill=OUT)
    a.oval(17, 24, 23, 29, OUT); a.box(18, 25, 22, 25, "#FFFFFF"); a.box(19, 28, 21, 28, "#F08A74")
    for m in (lambda x: x, lambda x: 39 - x): a.poly([(m(10), 9), (m(6), 16), (m(9), 16), (m(7), 22), (m(13), 14), (m(10), 14), (m(12), 9)], "#FFC983")
    return a


def pine():   # a little pine in a cowboy hat
    a = Logo("#E8B45C", "#5E8F4A", "#CC933F")
    a.box(18, 29, 21, 34, "#8A5A3C", OUT)
    a.poly([(20, 19), (31, 31), (8, 31)], "#3E6B3A"); a.poly([(20, 11), (28, 24), (11, 24)], "#5E8F4A"); a.box(14, 23, 25, 25, "#5E8F4A")
    a.face(20, 21)
    a.oval(8, 11, 31, 16, "#A4633C", OUT); a.poly([(14, 13), (14, 6), (17, 5), (20, 7), (22, 5), (25, 6), (25, 13)], "#A4633C"); a.box(15, 11, 24, 12, "#F3C88C")
    return a.dots("#C8423A", (12, 28), (26, 28), (20, 29), (16, 30), (23, 27))


def spruce():   # a blue spruce at night, the moon and a note
    a = Logo("#27355E", "#C9D6E6", "#1B2647")
    a.oval(24, 6, 31, 13, "#FFE7A8"); a.oval(22, 5, 28, 11, "#27355E")
    a.box(15, 30, 18, 34, "#8A5A3C", OUT)
    a.poly([(17, 18), (27, 31), (6, 31)], "#3F78A8"); a.poly([(17, 7), (25, 24), (8, 24)], "#6FA9D6"); a.box(11, 23, 22, 25, "#6FA9D6")
    a.poly([(17, 7), (20, 13), (17, 12), (14, 13)], "#F7FBFF")
    a.face(17, 21)
    a.box(29, 17, 30, 27, "#FFC983"); a.box(30, 17, 33, 19, "#FFC983"); a.oval(26, 25, 30, 29, "#FFC983")
    return a.dots("#F7FBFF", (9, 12), (12, 8), (32, 23), (24, 16))


def tape():   # the winter mixtape
    a = Logo("#5E8F4A", "#FFF1DC", "#3E6B3A")
    a.box(6, 11, 33, 29, "#FAECD0", OUT); a.box(8, 13, 31, 16, "#C8423A"); a.box(10, 14, 27, 14, "#FFF1DC")
    a.box(9, 18, 30, 25, "#4B3A35", OUT)
    for x in (10, 23): a.oval(x, 18, x + 6, 24, "#F7FBFF", OUT); a.box(x + 2, 20, x + 4, 22, OUT); a.dots("#FFFFFF", (x + 2, 20))
    a.dots("#FFF1DC", (18, 22), (19, 23), (20, 23), (21, 22)); a.poly([(12, 29), (14, 26), (25, 26), (27, 29)], "#E8D0A8")
    return a


def off():   # the knob, asleep
    a = Logo("#A87650", "#C4926A", "#8A5A3C")
    a.oval(9, 9, 30, 30, "#FAECD0", OUT); a.oval(11, 25, 28, 29, "#E8D0A8"); a.box(19, 6, 20, 12, "#C8423A", OUT)
    for x in (13, 22): a.dots(OUT, (x, 19), (x + 1, 20), (x + 2, 20), (x + 3, 19))
    a.box(18, 24, 21, 24, OUT); a.box(11, 22, 12, 22, "#F08A74"); a.box(27, 22, 28, 22, "#F08A74")
    a.d.line((28, 6, 32, 6), fill="#FFF1DC"); a.d.line((32, 6, 28, 10), fill="#FFF1DC"); a.d.line((28, 10, 32, 10), fill="#FFF1DC")
    return a


ALL = {"off": off, "hearth": hearth, "powder": powder, "ice": ice, "avalanche": avalanche, "pine": pine, "spruce": spruce, "tape": tape}
if __name__ == "__main__":
    sheet = Image.new("RGB", (len(ALL) * 176, 176), "#FAECD0")
    for i, (k, f) in enumerate(ALL.items()):
        im = f().im
        im.save(f"assets/ui/pixel/radio_{k}.png")
        big = im.resize((160, 160), Image.NEAREST); sheet.paste(big, (i * 176 + 8, 8), big)
    if len(sys.argv) > 1: sheet.save(sys.argv[1])
