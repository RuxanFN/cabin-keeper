"""
The covers of the 25 records on the inn's shelf (vinyl.gd): flat winter prints in a few inks on toothy card, a little worn at the edges.
Writes record_covers.png beside this script, 4 x 7 cells of 512 px (2048 x 3584): the covers in vinyl order (Sfx.RECORDS) in cells 0..24,
then the spines one under the other, 15 to a cell, in cells 25 and 26. build_vinyl_shelf.py (ATLAS_W, ATLAS_H) maps the sleeves onto it.

    python cabin-keeper/blender/record_covers.py [out.png]
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, 'fonts')
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'record_covers.png')
CELL, SS = 512, 3
N = CELL * SS
U = N / 100   # art is drawn on a 100 x 100 sheet, y down
CREAM, INK, NIGHT, RED, GOLD, PINE = '#F3E6CB', '#2B2330', '#22314F', '#B9402F', '#E5A93F', '#2F5A4A'


def font(name, size): return ImageFont.truetype(os.path.join(FONTS, name + '-Regular.ttf'), int(size * U))


class Art:
    def __init__(self, bg): self.im = Image.new('RGB', (N, N), bg); self.d = ImageDraw.Draw(self.im)
    def poly(self, pts, c): self.d.polygon([(x * U, y * U) for x, y in pts], fill=c)
    def oval(self, x, y, rx, c, ry=None): ry = ry or rx; self.d.ellipse([(x - rx) * U, (y - ry) * U, (x + rx) * U, (y + ry) * U], fill=c)
    def ring(self, x, y, r, w, c): self.d.ellipse([(x - r) * U, (y - r) * U, (x + r) * U, (y + r) * U], outline=c, width=int(w * U))
    def rect(self, x0, y0, x1, y1, c, r=0): self.d.rounded_rectangle([x0 * U, y0 * U, x1 * U, y1 * U], r * U, fill=c)
    def line(self, pts, w, c):
        self.d.line([(x * U, y * U) for x, y in pts], fill=c, width=int(w * U), joint='curve')
        for x, y in (pts[0], pts[-1]): self.oval(x, y, w / 2, c)
    def arc(self, x, y, r, a, b, w, c): self.line([(x + r * math.cos(math.radians(a + (b - a) * k / 40)), y + r * math.sin(math.radians(a + (b - a) * k / 40))) for k in range(41)], w, c)
    def blob(self, pts, c, n=14):
        """A smooth closed shape through the points."""
        out, m = [], len(pts)
        for i in range(m):
            a, b, e, f = (pts[(i + k) % m] for k in (-1, 0, 1, 2))
            for j in range(n):
                t = j / n
                out.append(tuple(.5 * (2 * b[k] + (e[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * e[k] - f[k]) * t * t + (3 * b[k] - a[k] - 3 * e[k] + f[k]) * t ** 3) for k in (0, 1)))
        self.poly(out, c)
    def text(self, s, x, y, size, c, f='Ultra', anchor='mm', wide=88):
        ft = font(f, size)
        while ft.getlength(s) > wide * U: size *= .96; ft = font(f, size)
        self.d.text((x * U, y * U), s, font=ft, fill=c, anchor=anchor)
    def flakes(self, seed, n, c, box=(0, 0, 100, 100), r=(.35, .9)):
        rnd = random.Random(seed)
        for _ in range(n): self.oval(rnd.uniform(box[0], box[2]), rnd.uniform(box[1], box[3]), rnd.uniform(*r), c)
    def pine(self, x, y, h, c, snow=None):
        self.rect(x - h * .035, y - h * .12, x + h * .035, y, '#4A3226')
        for k in range(4):
            w, t = h * (.30 - .06 * k), y - h * (.10 + .21 * k); top = t - h * .34
            self.poly([(x - w, t), (x, top), (x + w, t)], c)
            if snow: self.poly([(x - w * .42, top + (t - top) * .42), (x, top), (x + w * .42, top + (t - top) * .42), (x + w * .18, top + (t - top) * .34), (x, top + (t - top) * .48), (x - w * .2, top + (t - top) * .34)], snow)
    def steam(self, x, y, h, c, w=1.5): self.line([(x + math.sin(k / 24 * 2 * math.pi) * h * .11, y - h * k / 24) for k in range(25)], w, c)


def fire(a, x, y, s, cols=('#C8472B', '#E98A34', '#F8D27A')):
    for c, k in zip(cols, (1, .68, .38)):
        q = s * k; a.blob([(x - q * .55, y - q * .1), (x - q * .5, y - q * .6), (x - q * .22, y - q * .82), (x - q * .16, y - q * 1.12), (x + q * .04, y - q * 1.55), (x + q * .2, y - q * 1.0), (x + q * .42, y - q * .95), (x + q * .55, y - q * .45), (x + q * .42, y), (x, y + q * .08), (x - q * .4, y)], c)


def cat(a, x, y, s, c, dark, belly):
    """Biscuit from the side, walking on her toes to the right; y is the ledge."""
    P = lambda u, v: (x + u * s, y - v * s)
    a.line([P(-1.0, .98), P(-1.32, 1.12), P(-1.5, 1.45), P(-1.42, 1.8), P(-1.2, 1.88)], .2 * s, c)
    for u, l, k in ((-.82, 0, dark), (.48, .12, dark), (-.6, .0, c), (.72, .34, c)):
        a.line([P(u, .8), P(u + .04, .4), P(u + .1, .1 + l)], .2 * s, k); a.oval(*P(u + .17, .08 + l), .15 * s, k, .08 * s)
    a.blob([P(-1.08, .95), P(-.8, 1.22), P(0, 1.16), P(.62, 1.24), P(.96, 1.0), P(.8, .7), P(0, .6), P(-.8, .62)], c)
    a.blob([P(-.45, .7), P(.2, .76), P(.7, .8), P(.5, .64), P(0, .59)], belly)
    for u in (-.62, -.3, .02, .32): a.line([P(u, 1.17), P(u + .05, .95)], .075 * s, dark)
    a.poly([P(.66, 1.72), P(.7, 2.1), P(.96, 1.86)], c); a.poly([P(1.08, 1.86), P(1.34, 2.1), P(1.36, 1.7)], c)
    a.oval(*P(1.02, 1.5), .42 * s, c, .37 * s); a.oval(*P(1.16, 1.36), .2 * s, belly, .14 * s)
    a.oval(*P(.98, 1.54), .06 * s, INK, .085 * s); a.oval(*P(1.26, 1.54), .06 * s, INK, .085 * s); a.poly([P(1.13, 1.43), P(1.21, 1.43), P(1.17, 1.37)], '#B9604F')
    for u in (.9, 1.02, 1.14): a.line([P(u, 1.86), P(u + .02, 1.74)], .05 * s, dark)


def cabin(a, x, y, s, wall='#7A4A2E', roof='#F4F0E6', glow='#F8CE73'):
    a.rect(x - s, y - s * .8, x + s, y, wall)
    for k in range(1, 5): a.line([(x - s, y - s * .16 * k), (x + s, y - s * .16 * k)], s * .02, '#5B341F')
    a.rect(x + s * .45, y - s * 1.75, x + s * .75, y - s, '#6A5B57'); a.rect(x + s * .4, y - s * 1.82, x + s * .8, y - s * 1.7, roof, .5)
    a.poly([(x - s * 1.25, y - s * .72), (x, y - s * 1.62), (x + s * 1.25, y - s * .72)], roof); a.poly([(x - s * .78, y - s * .8), (x, y - s * 1.32), (x + s * .78, y - s * .8)], wall)
    a.rect(x - s * .72, y - s * .56, x - s * .2, y - s * .2, glow); a.line([(x - s * .46, y - s * .56), (x - s * .46, y - s * .2)], s * .04, wall); a.line([(x - s * .72, y - s * .38), (x - s * .2, y - s * .38)], s * .04, wall)
    a.rect(x + s * .2, y - s * .6, x + s * .6, y, '#A5432F', .4); a.oval(x + s * .5, y - s * .3, s * .035, glow)


def c1():   # One More by the Fire: the hearth, two mugs on the mantel
    a = Art('#5A2A26'); rnd = random.Random(4)
    for j in range(9):
        for i in range(-1, 8):
            x = i * 15 + (7.5 if j % 2 else 0); a.rect(x + .5, 24 + j * 7.4, x + 14.5, 30.4 + j * 7.4, rnd.choice(('#8C4636', '#98503C', '#7E3D31')), .8)
    a.rect(0, 90, 100, 100, '#3A2420'); a.rect(22, 48, 78, 91, '#1E1417', 0); a.oval(50, 50, 28, '#1E1417', 15)
    a.rect(6, 27, 94, 34, '#C98F52', 1); a.rect(10, 34, 90, 37, '#A06B39', .6)
    fire(a, 50, 84, 23); a.line([(33, 87), (66, 81)], 6, '#6E4327'); a.line([(34, 81), (67, 87)], 6, '#875531'); a.oval(67, 87, 3, '#D9A867'); a.oval(33, 87, 3, '#D9A867')
    for x, c in ((34, CREAM), (62, GOLD)): a.ring(x + 6.5, 21, 3.6, 1.5, c); a.rect(x - 6, 15, x + 6, 27, c, 1.6); a.steam(x - 1.5, 13, 8, '#E6C9A8', 1.1)
    a.rect(0, 90, 100, 100, '#3A2420'); a.text('ONE MORE BY THE FIRE', 50, 95.2, 7, '#F8D27A'); return a
def c2():   # All My Love, Ada: her letter, sealed
    a = Art('#A9BFB8'); [a.line([(x, 0), (x, 100)], .5, '#9CB3AC') for x in range(4, 100, 8)]
    a.poly([(13, 35), (87, 29), (91, 76), (17, 82)], '#86A099'); a.poly([(11, 32), (85, 26), (89, 73), (15, 79)], CREAM)
    a.poly([(15, 79), (45, 51), (55, 50), (89, 73)], '#EAD8B4'); a.poly([(11, 32), (48.6, 59), (52, 58.7), (85, 26)], '#FBF1DB'); a.line([(11, 32), (50, 60), (85, 26)], .7, '#C9B083')
    a.blob([(50 + (9.5 + (i % 2)) * math.cos(i * math.pi / 6), 58 + (9.5 + (i % 2)) * math.sin(i * math.pi / 6)) for i in range(12)], RED); a.ring(50, 58, 7.6, .7, '#8E2C22'); a.text('A', 50, 58, 9, '#F0B9A2')
    a.line([(16, 92), (30, 87), (44, 85)], 1, PINE)
    for k in range(6): x, y = 18 + k * 4.6, 91 - k * 1.3; a.blob([(x, y), (x + 1, y - 4), (x + 4, y - 6), (x + 3.4, y - 2)], PINE); a.blob([(x, y), (x + 3, y + 2.6), (x + 6, y + 2), (x + 3, y - .3)], '#3F7360')
    for x, y in ((45, 85), (48.5, 87), (47.5, 82.5)): a.oval(x, y, 1.7, RED)
    a.text('ALL MY LOVE,', 50, 10, 9, '#34424A'); a.text('Ada', 50, 20, 11, RED); return a
def c3():   # Biscuit on Tiptoe: along the shelf past the jars, by moonlight
    a = Art('#2C4A5C'); a.oval(70, 40, 25, '#F2DFA6'); a.oval(70, 40, 20, '#F8EBC2'); a.flakes(3, 40, '#D8E3E2', (0, 0, 100, 60))
    a.rect(0, 77, 100, 82, '#C08A52'); a.rect(0, 82, 100, 84, '#8A5B32'); cat(a, 47, 77, 18.5, '#DD9447', '#A9612A', '#F6E2BE')
    for x, h, c in ((8, 15, '#B9402F'), (91, 18, '#5E8C6A')): a.rect(x - 6, 77 - h, x + 6, 77, c, 1.5); a.rect(x - 6.6, 73.5 - h, x + 6.6, 77.5 - h, '#EBD9B4', 1); a.rect(x - 4, 77 - h * .7, x + 4, 77 - h * .3, CREAM)
    a.text('Biscuit on Tiptoe', 50, 91.5, 10.5, CREAM); return a
def c4():   # Soup for Six: the pot in the middle of six bowls, from above
    a = Art('#D9A441'); [a.rect(x, 0, x + 6, 100, '#D09833') for x in range(0, 100, 12)]
    for k in range(6):
        t = math.radians(k * 60 + 30); x, y = 50 + 33 * math.cos(t), 45 + 32 * math.sin(t); a.oval(x + 1, y + 1.4, 10.6, '#A97A22'); a.oval(x, y, 10.6, CREAM); a.oval(x, y, 8.2, '#C9572F')
        for i, c in enumerate(('#F1B24A', '#7FA052', '#F6E3B8')): a.oval(x + 4 * math.cos(i * 2.1 + k), y + 4 * math.sin(i * 2.1 + k), 1.5, c)
    a.oval(51, 46.6, 18.5, '#A97A22'); a.line([(29, 45), (71, 45)], 5, '#2E3440'); a.oval(50, 45, 18.5, '#2E3440'); a.oval(50, 45, 15.6, '#C9572F')
    rnd = random.Random(8)
    for i in range(15): t, r = rnd.uniform(0, 6.28), 12.5 * rnd.random() ** .5; a.oval(50 + r * math.cos(t), 45 + r * math.sin(t), rnd.uniform(1.2, 2), ('#F1B24A', '#7FA052', '#F6E3B8')[i % 3])
    a.line([(53, 46), (76, 17)], 2.4, '#8A5B32'); a.oval(51.5, 48, 5, '#A86F3C', 4.2); a.rect(0, 87, 100, 100, '#2E3440'); a.text('SOUP FOR SIX', 50, 93.4, 9.5, CREAM); return a
def c5():   # Mittens on Main Street: a pair on their string across the shopfronts
    a = Art('#F0C9A6')
    for x, w, h, c, r in ((0, 24, 38, '#5E8C8A', 0), (24, 27, 47, '#C46A4A', 1), (51, 24, 40, '#E2B65B', 0), (75, 25, 45, '#7A6A94', 1)):
        t = 86 - h; a.rect(x, t, x + w, 86, c); (a.poly([(x - 1, t), (x + w / 2, t - 10), (x + w + 1, t)], '#FBF6EA') if r else a.rect(x - 1, t - 3, x + w + 1, t + 1, '#FBF6EA', 1))
        for q in (.27, .73): a.rect(x + w * q - 3, t + 6, x + w * q + 3, t + 14, '#FBE3A0')
        for k in range(6): a.rect(x + 2 + k * (w - 4) / 6, 66, x + 2 + (k + 1) * (w - 4) / 6, 70, (CREAM, RED)[k % 2])
        a.rect(x + 3, 71, x + w - 10, 82, '#FBE3A0'); a.rect(x + w - 8, 71, x + w - 3, 86, '#4A3226')
    a.rect(0, 86, 100, 100, '#FBF6EA'); a.line([(0, 16), (18, 23), (34, 25), (50, 21), (66, 25), (82, 23), (100, 16)], .9, '#6B4130')
    for x, s in ((32, 1), (68, -1)):
        P = lambda u, v: (x + s * u, 25 + v); a.blob([P(-9, 13), P(9, 13), P(10, 28), P(7, 38), P(0, 41), P(-7, 38), P(-10, 28)], '#C23B30'); a.blob([P(7, 17), P(14, 19), P(16, 26), P(13, 30), P(8, 30)], '#C23B30')
        a.rect(x - 9.5, 24, x + 9.5, 38, CREAM, 2); [a.line([(x + q, 25.5), (x + q, 36.5)], .6, '#D8C49C') for q in (-6, -3, 0, 3, 6)]
        for u, v in ((0, 22), (0, 26), (0, 30), (0, 18), (-4, 24), (4, 24), (-4, 20), (4, 20), (-4, 28), (4, 28)): a.oval(*P(u, v), .95, '#FBF1DB')
    a.flakes(5, 50, '#FFFFFF', (0, 0, 100, 84)); a.text('MITTENS on MAIN STREET', 50, 93.2, 7, '#7A3428'); return a
def c6():   # Tucked In Upstairs: the bed under the eaves
    a = Art('#1D2A48'); a.flakes(6, 60, '#C9D4EA', (0, 0, 100, 80), (.25, .6)); a.poly([(4, 74), (50, 17), (96, 74)], '#F3EFE4'); a.poly([(11, 74), (50, 25), (89, 74), (89, 82), (11, 82)], '#C58B55')
    for x in range(17, 88, 6): a.line([(x, max(29, 25 + abs(x - 50) * 1.26 + 3)), (x, 82)], .4, '#A87242')
    a.oval(50, 45, 9.5, '#F3EFE4'); a.oval(50, 45, 7.7, '#31466F'); a.oval(51.5, 44, 4.6, '#F8E6AA'); a.oval(53.6, 43, 4.2, '#31466F'); a.line([(50, 37.6), (50, 52.4)], .8, '#F3EFE4'); a.line([(42.6, 45), (57.4, 45)], .8, '#F3EFE4')
    a.rect(24, 57, 28, 82, '#6B3F25', 1); a.rect(73, 65, 77, 82, '#6B3F25', 1); a.rect(27, 74, 75, 79, '#7F4E2E'); a.rect(28, 64, 43, 73, CREAM, 3)
    a.oval(38, 63.5, 4.8, '#EDBE98'); a.blob([(33, 62), (35, 58), (40, 57.6), (43.4, 61), (39, 60.4)], '#6B3F25'); a.line([(36.4, 64), (38, 64.6)], .5, INK); a.line([(40, 64.6), (41.6, 64)], .5, INK)
    a.blob([(39, 67), (52, 62), (68, 64), (75, 68), (75, 78), (40, 78), (37, 72)], '#B9402F')
    for i in range(4): [a.rect(43 + i * 8, 67 + j * 5.4, 46.6 + i * 8, 70.4 + j * 5.4, ('#E5A93F', CREAM, '#5E8C8A')[(i + j) % 3], .5) for j in range(2)]
    a.text('z', 45.5, 59.4, 4.6, CREAM); a.text('z', 50.4, 57.4, 3.4, CREAM); a.text('Tucked In', 50, 9, 11, '#F8E6AA'); a.text('UPSTAIRS', 50, 91.5, 9.5, '#F8E6AA'); return a
def c7():   # Cocoa Rings: a mug from above and the rings it left
    a = Art('#E9CFA0'); rnd = random.Random(2)
    for y in range(0, 100, 20): a.line([(0, y), (100, y)], .7, '#CFAE78'); [a.line([(x, y + q), (x + rnd.uniform(14, 36), y + q + rnd.uniform(-1, 1))], .3, '#DBBC88') for q in (5, 9, 14) for x in (rnd.uniform(0, 30), rnd.uniform(50, 80))]
    for x, y, r, w, c, s in ((23, 27, 16, 2.2, '#A8703F', 20), (74, 71, 17, 1.8, '#B98654', 200), (28, 75, 13, 1.3, '#C89A66', 80)): a.arc(x, y, r, s, s + 330, w, c); a.arc(x, y, r - 1.6, s + 40, s + 150, .7, c)
    a.oval(58, 46, 25, '#C7A268'); a.ring(82, 26, 8.5, 4, '#356C68'); a.oval(56, 43.5, 25, '#3F7F7A'); a.oval(56, 43.5, 21.6, '#2D5C58'); a.oval(56, 43.5, 20.4, '#6A3B22'); a.arc(56, 43.5, 17, 190, 250, 1.2, '#8E5836')
    for x, y, r in ((49, 40, 20), (62, 37, -12), (58, 51, 40)):
        t = math.radians(r); a.poly([(x + 5.6 * math.cos(t + q), y + 5.6 * math.sin(t + q)) for q in (.785, 2.356, 3.927, 5.498)], '#FBF1DB'); a.poly([(x + 3.4 * math.cos(t + q), y + 3.4 * math.sin(t + q)) for q in (.785, 2.356, 3.927, 5.498)], '#F2DFC0')
    a.text('COCOA', 24, 88.5, 9, '#6A3B22', anchor='mm', wide=40); a.text('Rings', 74, 71, 9, '#6A3B22', wide=28); return a
def c8():   # Paws in the Snow: a trail over the drifts to the pines
    a = Art('#6F9BB8'); a.oval(78, 20, 8, '#FBF1DB'); [a.pine(x, 45 + d, h, '#2F5A5A', '#F4F7F8') for x, h, d in ((8, 26, 2), (24, 25, 1), (36, 23, -1), (66, 21, -1), (92, 32, 2))]
    a.blob([(-20, 46), (15, 42), (50, 46), (85, 41), (120, 46), (120, 130), (-20, 130)], '#DCE9EF'); a.blob([(-20, 68), (20, 60), (55, 69), (90, 60), (120, 68), (120, 140), (-20, 140)], '#F6FAFB')
    for x, y, s, r in ((20, 90, 1.25, 35), (40, 85, 1.12, 40), (47, 72, .95, 15), (62, 67, .8, 30), (63, 56.5, .62, -10), (54, 51, .5, -35)):
        t = math.radians(r); R = lambda u, v: (x + s * (u * math.cos(t) - v * math.sin(t)), y + s * (u * math.sin(t) + v * math.cos(t)))
        a.blob([R(-4, 3), R(0, -1.5), R(4, 3), R(2.4, 5.4), R(0, 4.6), R(-2.4, 5.4)], '#5F87A6'); [a.oval(*R(u, v), 1.55 * s, '#5F87A6', 1.9 * s) for u, v in ((-5, -1.4), (-1.9, -4.6), (1.9, -4.6), (5, -1.4))]
    a.flakes(9, 40, '#FFFFFF', (0, 0, 100, 42)); a.text('PAWS', 28, 9.5, 11, '#1F3F55', wide=46); a.text('in the snow', 73, 92, 7.4, '#355D7A', wide=48); return a
def c9():   # Last Ember: one coal still lit
    a = Art('#17131B')
    for r, c in ((44, '#1F161C'), (35, '#2B191B'), (26, '#40201B'), (18, '#5E2A1B')): a.oval(50, 58, r, c, r * .8)
    a.blob([(6, 84), (22, 73), (40, 70), (62, 71), (82, 74), (95, 84), (90, 92), (50, 95), (10, 92)], '#4B4348'); a.blob([(18, 80), (36, 74), (58, 73), (80, 79), (60, 84), (34, 85)], '#6B6166')
    a.blob([(33, 66), (39, 54), (52, 49), (64, 55), (69, 66), (62, 76), (46, 78), (36, 74)], '#2A1D20'); a.blob([(36, 66), (42, 56), (52, 52), (61, 57), (65, 66), (60, 73), (46, 75), (39, 72)], '#D4501F'); a.blob([(43, 66), (47, 59), (54, 57), (60, 64), (55, 71), (47, 71)], '#F7A53A'); a.blob([(48, 66), (51, 61), (55, 63), (54, 68)], '#FFE3A0')
    for p in ([(40, 58), (46, 65), (43, 73)], [(58, 54), (55, 62), (62, 69)], [(46, 65), (55, 62)]): a.line(p, 1.1, '#2A1D20')
    for x, y, r in ((44, 42, .9), (55, 35, .7), (49, 28, .6), (60, 43, .6), (39, 33, .5)): a.oval(x, y, r, '#F7A53A')
    a.text('LAST', 50, 9.5, 12, '#F0C38A'); a.text('EMBER', 50, 20.5, 12, '#E2702E'); return a
def c10():   # Maple Stack: pancakes, butter, syrup
    a = Art('#7FB0A4'); a.oval(50, 51, 40, '#8FBDB1'); a.oval(50, 80, 40, '#5F8F84', 6); a.oval(50, 78, 38, CREAM, 6.5); a.oval(50, 77, 30, '#E3D1AC', 4.4); rnd = random.Random(3)
    for k in range(6): x, y = 50 + rnd.uniform(-1.6, 1.6), 74 - k * 6.2; a.rect(x - 25, y - 4.6, x + 25, y + 2.4, '#B8702F', 3.4); a.rect(x - 25, y - 4.6, x + 25, y - .6, '#EDBB6C', 3)
    a.oval(50, 39.5, 25, '#D9994A', 6.4); a.oval(50, 38.8, 23.4, '#C67F35', 5.6); a.blob([(30, 38), (40, 33.6), (60, 33.6), (71, 38), (72, 50), (69.6, 60), (67, 50), (65, 44), (58, 45), (57, 56), (54, 63), (51.6, 55), (50, 45.6), (40, 45), (38, 52), (35, 55), (33, 47)], '#7A3414')
    a.poly([(43, 33.4), (52, 30), (60, 33), (51, 37)], '#FFF0B0'); a.poly([(43, 33.4), (51, 37), (51, 41), (43, 37)], '#F2D46F'); a.poly([(51, 37), (60, 33), (60, 36.6), (51, 41)], '#E5BF55')
    leaf = [(0, -10), (2, -6), (5, -7.4), (4.4, -2.6), (9.4, -4), (8, -1), (10, 1), (4, 4.4), (4.8, 6.6), (.6, 5.8), (.5, 10), (-.5, 10), (-.6, 5.8), (-4.8, 6.6), (-4, 4.4), (-10, 1), (-8, -1), (-9.4, -4), (-4.4, -2.6), (-5, -7.4), (-2, -6)]
    for x, y, r, s in ((13, 60, -.4, .8), (88, 56, .5, .7)): a.poly([(x + s * (u * math.cos(r) - v * math.sin(r)), y + s * (u * math.sin(r) + v * math.cos(r))) for u, v in leaf], '#C4482E')
    a.text('MAPLE STACK', 50, 13, 11, '#7A3414'); a.text('good till the last forkful', 50, 92, 4.6, '#31574F'); return a
def c11():   # Red Sled: down the hill
    a = Art('#F2D9B0'); a.oval(22, 33, 10, '#E98A4A'); a.poly([(38, 60), (66, 26), (100, 52), (100, 70)], '#A9BFC9'); a.poly([(58, 35.6), (66, 26), (76, 33.6), (70, 34), (66, 38), (62, 34.6)], '#FBFBF8'); a.pine(88, 74, 30, PINE, '#FBFBF8'); a.pine(74, 66, 20, PINE, '#FBFBF8')
    a.poly([(0, 41), (30, 50), (100, 80), (100, 100), (0, 100)], '#FBFBF8'); a.poly([(0, 62), (100, 98), (100, 100), (0, 100)], '#DDE8EC')
    t = math.radians(23); R = lambda u, v: (47 + u * math.cos(t) - v * math.sin(t), 55 + u * math.sin(t) + v * math.cos(t))
    a.line([R(-22, 6), R(18, 6), R(24, 4.6), R(27, 0), R(25, -5), R(21, -6)], 1.9, '#4A3226')
    for u in (-15, 0, 14): a.line([R(u, 6), R(u, -1)], 1.9, '#4A3226')
    a.line([R(-22, -2.4), R(20, -2.4)], 3.6, '#C8322B'); a.line([R(-21, -3.4), R(19, -3.4)], .8, '#E8695A'); a.line([R(21, -6), R(10, -14), R(3, -9)], .8, '#8A5B32')
    for k in range(3): a.line([(4 + k * 5, 34 + k * 8), (17 + k * 5, 39.6 + k * 8)], .9, '#A9BFC9')
    a.flakes(12, 30, '#FFFFFF', (6, 36, 40, 60), (.6, 1.5)); a.text('RED SLED', 50, 12, 14, '#C8322B'); return a
def c12():   # Save Me a Seat: the empty chair at a laid table
    a = Art('#3E5A4C'); [a.rect(x, 0, x + 5, 74, '#466556') for x in range(0, 100, 10)]; a.rect(0, 74, 100, 100, '#7A5233'); [a.line([(0, y), (100, y)], .5, '#63401F') for y in (80, 88)]
    a.poly([(38, 20), (62, 20), (70, 58), (30, 58)], '#5E7D62'); a.line([(50, 0), (50, 12)], .8, INK); a.poly([(44, 12), (56, 12), (63, 21), (37, 21)], RED); a.oval(50, 21.6, 4, '#FCE8A8', 2.6)
    for x in (13, 32): a.rect(x, 38, x + 3.4, 86, '#C98F52', 1)
    for y in (42, 50, 58): a.rect(14, y, 34, y + 4.4, '#DDA868', 1.6)
    a.rect(11, 66, 41, 70.6, '#C23B30', 2); a.rect(38, 70, 41, 87, '#C98F52', 1)
    a.rect(47, 56, 97, 60.6, '#E2B878', 1); a.rect(52, 60, 56, 88, '#B07A42'); a.rect(89, 60, 93, 88, '#B07A42'); a.poly([(62, 56), (84, 56), (84, 68), (80.4, 72), (76.6, 68), (73, 72), (69.4, 68), (65.6, 72), (62, 68)], CREAM)
    a.blob([(64, 48), (82, 48), (79, 55.6), (67, 55.6)], '#5E8CA8'); a.oval(73, 48, 9, '#D98A45', 1.7); a.steam(70, 45, 9, CREAM, 1); a.steam(76, 45, 9, CREAM, 1); a.rect(88, 45, 91.4, 56, CREAM); a.blob([(89.7, 37.6), (91.4, 42), (89.7, 44.4), (88, 42)], '#F8CE73')
    a.text('SAVE ME A SEAT', 50, 94, 8.4, CREAM); return a
def wedge(a, x, y, r, a0, a1, c): a.poly([(x, y)] + [(x + r * math.cos(math.radians(a0 + (a1 - a0) * k / 24)), y + r * math.sin(math.radians(a0 + (a1 - a0) * k / 24))) for k in range(25)], c)


def stamp(a, x, y, w, h, c, bg):
    """A postage stamp: white paper with its perforations bitten out in `bg`, then its coloured field."""
    a.rect(x - w / 2, y - h / 2, x + w / 2, y + h / 2, '#FBF6EA')
    for k in range(int(w / 2.4) + 1): a.oval(x - w / 2 + k * 2.4, y - h / 2, .8, bg); a.oval(x - w / 2 + k * 2.4, y + h / 2, .8, bg)
    for k in range(int(h / 2.4) + 1): a.oval(x - w / 2, y - h / 2 + k * 2.4, .8, bg); a.oval(x + w / 2, y - h / 2 + k * 2.4, .8, bg)
    a.rect(x - w / 2 + 1.8, y - h / 2 + 1.8, x + w / 2 - 1.8, y + h / 2 - 1.8, c)


def skate(a, x, y, s, d, c='#FBF6EA'):
    """A figure skate from the side: heel at x, toe toward d (1 right, -1 left), y the top of the boot."""
    P = lambda u, v: (x + d * u * s, y + v * s)
    a.blob([P(-.6, 0), P(7, 0), P(7.6, 8), P(12, 10.4), P(15.4, 13.4), P(15.4, 17), P(-.4, 17), P(-1.2, 8)], c)
    a.line([P(-.6, 1.6), P(7.2, 1.6)], 1.6 * s, '#B9402F'); a.line([P(-.4, 17), P(15.4, 17)], .9 * s, '#6B4A3A')
    a.line([P(7.2, 3.4), P(9.6, 5.4), P(7.6, 7.2), P(10.8, 8.8), P(8.8, 10.4)], .35 * s, INK)
    for u in (1.6, 12.4): a.line([P(u, 17), P(u, 19.4)], .8 * s, '#8C98B4')
    a.line([P(-1.4, 19.6), P(15.6, 19.6), P(17.6, 18.4), P(18, 16.8)], .9 * s, '#8C98B4')


def note(a, x, y, c): a.oval(x, y, 2.5, c, 1.9); a.line([(x + 2.2, y - .4), (x + 2.2, y - 8.4)], .8, c); a.line([(x + 2.2, y - 8.4), (x + 5, y - 6.4), (x + 5.4, y - 4)], .8, c)


def c13():   # Whiskers in the Flour: Biscuit peeks past the flour sack, her prints across the spill
    a = Art('#E7B65E'); [a.rect(0, y, 100, y + 3, '#DFAC55') for y in range(2, 62, 9)]
    a.rect(0, 62, 100, 100, '#B9773F'); [a.line([(0, y), (100, y)], .5, '#9C6033') for y in (72, 80)]
    a.blob([(8, 65), (40, 62.4), (78, 63), (95, 66.6), (72, 70), (30, 70.4)], '#F8F3E8')
    a.blob([(18, 64), (15, 50), (20, 40), (25, 33), (31, 37), (36, 31), (42, 36), (48, 33), (51, 41), (54, 52), (52, 64)], '#F1E6CF'); a.line([(22, 40), (49, 39)], 2, '#B9402F')
    a.rect(23, 47, 46, 57, '#2F5A4A', 1.2); a.text('FLOUR', 34.5, 52, 5, CREAM, f='Bungee', wide=20)
    a.oval(66, 52, 13, '#DD9447', 12); a.poly([(54.6, 46), (55.6, 33), (64, 41)], '#DD9447'); a.poly([(68, 41), (76.4, 33), (77.4, 46)], '#DD9447')
    a.poly([(57, 43.6), (57.4, 37), (61.6, 41.4)], '#F6C9A0'); a.poly([(70.4, 41.4), (74.6, 37), (75, 43.6)], '#F6C9A0')
    a.blob([(58, 45), (63, 40.6), (70, 41), (73, 44.4), (66, 46.6)], '#FBF6EA')   # flour on her head
    for x in (61, 71): a.oval(x, 51.6, 1.9, INK, 2.5); a.oval(x + .6, 50.6, .6, '#FFFFFF')
    a.oval(66, 58, 5.4, '#F6E2BE', 3.8); a.poly([(64.4, 55.4), (67.6, 55.4), (66, 57.4)], '#B9604F'); a.arc(64.4, 58.2, 1.6, 0, 180, .5, INK); a.arc(67.6, 58.2, 1.6, 0, 180, .5, INK)
    for v in (-3, 1, 5): a.line([(61, 57.6), (45, 57.6 + v)], .7, '#FFFDF6'); a.line([(71, 57.6), (87, 57.6 + v)], .7, '#FFFDF6')
    for x in (59, 73): a.oval(x, 63.6, 3.4, '#DD9447', 2.2); a.oval(x, 63, 2, '#FBF6EA', 1)
    for x, y in ((14, 66.4), (22, 65), (30, 67), (38, 65.4)): a.oval(x, y, 1.5, '#D6BF95', 1.1); [a.oval(x + u, y - 1.7, .55, '#D6BF95') for u in (-1.2, 0, 1.2)]
    a.line([(12, 82), (46, 79.6)], 4.4, '#E9C48A'); a.line([(5, 82.5), (12, 82)], 1.8, '#A06B39'); a.line([(46, 79.6), (53, 79.1)], 1.8, '#A06B39')
    a.flakes(13, 26, '#FBF6EA', (40, 26, 94, 46), (.3, .8)); a.rect(0, 87, 100, 100, '#6B3F25'); a.text('Whiskers in the Flour', 50, 93.4, 8.6, CREAM); return a
def c14():   # Second Helpings: the cherry pie, one slice gone and the next on its way
    a = Art('#F3E6CB')
    for k in range(0, 100, 10): a.rect(k, 0, k + 5, 100, '#EBC3B1'); a.rect(0, k, 100, k + 5, '#EBC3B1')
    for x in range(0, 100, 10):
        for y in range(0, 100, 10): a.rect(x, y, x + 5, y + 5, '#DE9A86')
    a.oval(52, 56, 35, '#C99A86'); a.oval(50, 54, 35, '#5E8CA8'); a.oval(50, 54, 30.5, '#86AECA'); a.oval(50, 54, 29, '#E0A458'); a.oval(50, 54, 25, '#A8322A')
    for d in (-16, -8, 0, 8, 16):
        q = math.sqrt(25 ** 2 - d ** 2) - 1; a.line([(50 - q, 54 + d), (50 + q, 54 + d)], 3.2, '#EDBB6C'); a.line([(50 + d, 54 - q), (50 + d, 54 + q)], 3.2, '#F2C27A')
    for k in range(40): t = k * math.pi / 20; a.oval(50 + 27 * math.cos(t), 54 + 27 * math.sin(t), 2, '#EDBB6C')
    wedge(a, 50, 54, 30.2, -110, 10, '#86AECA')
    for t in (-110, -50, 10): a.line([(50, 54), (50 + 28.6 * math.cos(math.radians(t)), 54 + 28.6 * math.sin(math.radians(t)))], 1.2, '#A8322A')
    sx, sy = 63, 45; wedge(a, sx + 2, sy + 2.4, 29, -50, 10, '#B98A7A'); wedge(a, sx, sy, 29, -50, 10, '#E0A458'); wedge(a, sx, sy, 25, -50, 10, '#A8322A')
    for y0, x0, x1 in ((0, 1.5, 23.8), (-8, 6.7, 23.6), (-16, 13.4, 19.2)): a.line([(sx + x0, sy + y0), (sx + x1, sy + y0)], 3.2, '#EDBB6C')
    for x0, y0, y1 in ((8, -9.5, 1.4), (16, -19, 2.8)): a.line([(sx + x0, sy + y0), (sx + x0, sy + y1)], 3.2, '#F2C27A')
    for k in range(13): t = math.radians(-50 + k * 5); a.oval(sx + 27 * math.cos(t), sy + 27 * math.sin(t), 2, '#EDBB6C')
    a.line([(87, 33), (98, 18)], 3.4, '#8A5B32'); a.steam(70, 28, 10, '#FFFFFF', 1); a.steam(78, 26, 9, '#FFFFFF', 1)
    a.rect(0, 0, 100, 14, '#A8322A'); a.text('SECOND HELPINGS', 50, 7.4, 8.4, CREAM); return a
def c15():   # The Missing Mitten: one green mitten left on a fence post, small boots walking off without it
    a = Art('#6F86B4'); a.oval(80, 17, 6, '#F8EBC2'); a.oval(82.6, 15.4, 5.2, '#6F86B4'); a.flakes(15, 50, '#FFFFFF', (0, 0, 100, 80), (.3, .8))
    a.blob([(-20, 74), (20, 70), (55, 73), (85, 69), (120, 73), (120, 130), (-20, 130)], '#F2F5F8')
    for y in (64, 75): a.rect(0, y, 100, y + 3, '#D2C4A8')
    for x in range(2, 100, 12):
        t = 58 + 2 * math.sin(x); a.rect(x - 3.5, t, x + 3.5, 84, '#EDE3CF'); a.poly([(x - 3.5, t), (x, t - 4), (x + 3.5, t)], '#EDE3CF'); a.oval(x, t - 2.4, 3.6, '#FFFFFF', 1.5)
    a.blob([(-20, 82), (30, 80), (70, 83), (120, 80), (120, 130), (-20, 130)], '#F8FAFC')
    x, y, g = 50, 48, '#3F7F5A'
    a.blob([(x - 9, y + 2), (x - 9.6, y - 12), (x - 6, y - 21), (x, y - 23.5), (x + 6, y - 21), (x + 9.2, y - 12), (x + 9, y + 2)], g)
    a.blob([(x + 8, y - 4), (x + 13, y - 11), (x + 16.4, y - 9), (x + 14, y - 1), (x + 9, y + 1)], g)
    a.line([(x - 9, y - 3), (x + 9, y - 3)], 1, '#B9402F')
    for u, v in ((0, -14), (-4, -10), (4, -10), (0, -6), (-4, -18), (4, -18), (0, -10)): a.oval(x + u, y + v, 1, CREAM)
    a.rect(x - 10.4, y, x + 10.4, y + 9.6, CREAM, 2); [a.line([(x + q, y + 1.4), (x + q, y + 8.2)], .6, '#D8C49C') for q in (-7, -3.5, 0, 3.5, 7)]
    for k in range(6): a.oval(42 - k * 7.4, 85.4 - k * .3 + (1.4 if k % 2 else -1.4), 1.7, '#C3CFE0', 1)
    a.rect(0, 88, 100, 100, '#2E3F66'); a.text('THE MISSING MITTEN', 50, 94.2, 8, '#F8EBC2'); return a
def c16():   # Table by the Window: a candle and two cups, the town in the snow outside
    a = Art('#D6A15E'); [a.rect(x, 0, x + 4, 100, '#CC9655') for x in range(0, 100, 9)]
    a.rect(16, 8, 84, 64, CREAM, 1); a.rect(19, 11, 81, 61, NIGHT); a.oval(68, 21, 4.4, '#F8EBC2'); a.flakes(16, 40, '#E8EEF4', (19, 11, 81, 50), (.25, .6))
    a.poly([(19, 50), (34, 45), (52, 48), (70, 44), (81, 47), (81, 61), (19, 61)], '#DCE6F0')
    for x, y in ((25, 47), (38, 46), (60, 46.4)): a.rect(x, y - 6, x + 7, y, '#3A3550'); a.poly([(x - 1, y - 6), (x + 3.5, y - 9.6), (x + 8, y - 6)], '#F4F0E6'); a.rect(x + 2.4, y - 4.4, x + 4.6, y - 2, '#F8CE73')
    a.pine(75, 52, 14, '#1E2A40', '#DCE6F0')
    a.line([(50, 11), (50, 61)], 2, CREAM); a.line([(19, 36), (81, 36)], 2, CREAM); a.rect(13, 62, 87, 66, '#F3E6CB', .8)
    for s in (-1, 1): a.blob([(50 + s * 38, 6), (50 + s * 26, 6), (50 + s * 28, 28), (50 + s * 32, 42), (50 + s * 27, 64), (50 + s * 39, 64), (50 + s * 41, 36)], '#B9402F'); a.line([(50 + s * 30.6, 42), (50 + s * 39.6, 41)], 1.4, '#E5A93F')
    a.line([(6, 6), (94, 6)], 1.6, '#4A3226'); a.rect(0, 89, 100, 100, '#3A2420')
    a.rect(47, 74, 53, 88, '#5B341F'); a.oval(50, 88.4, 11, '#5B341F', 2); a.oval(50, 74, 32, '#7A4A2E', 4.6); a.oval(50, 73, 31, '#93603A', 3.8)
    a.rect(48.4, 61, 51.6, 73, CREAM, .6); a.blob([(50, 54.4), (51.8, 58.6), (50, 60.6), (48.2, 58.6)], '#F7A53A'); a.oval(50, 58.8, .9, '#FFE3A0', 1.4)
    for x, c in ((32, CREAM), (64, '#5E8CA8')): a.ring(x + 5.2, 68.4, 2.4, 1, c); a.rect(x - 4, 64, x + 4, 73, c, 1.2); a.steam(x - 1, 62, 7, '#F3E6CB', .9)
    a.text('TABLE BY THE WINDOW', 50, 95, 7.4, '#F8D27A'); return a
def c17():   # Pocketful of Stamps: four stamps tucked in a corduroy pocket, a fifth fallen out, the post office's mark beside them
    E = '#EBD9B4'; a = Art(E)
    for k in range(-1, 14): x = k * 8; a.poly([(x, 0), (x + 4, 0), (x + 1, 4), (x - 3, 4)], (RED, '#2F5A7A')[k % 2])
    a.ring(22, 21, 8, 1, '#5B4A6A'); a.ring(22, 21, 6, .5, '#5B4A6A'); a.text('POST', 22, 21, 3.4, '#5B4A6A', f='Bungee', wide=10)
    for v in (15, 19, 23, 27): a.line([(31 + k * 1.5, v + math.sin(k * .9) * 1.2) for k in range(22)], .7, '#5B4A6A')
    stamp(a, 82, 22, 13, 16, '#E5A93F', E); cabin(a, 82, 26.4, 3.4)
    stamp(a, 26, 44, 16, 20, RED, E); a.oval(24, 42, 2.6, CREAM); a.oval(28.2, 42, 2.6, CREAM); a.poly([(21.6, 43.2), (30.6, 43.2), (26.1, 49)], CREAM)
    stamp(a, 50, 42, 16, 20, PINE, E); a.pine(50, 50, 14, '#9CC7A8', '#FBF6EA')
    stamp(a, 74, 45, 16, 20, NIGHT, E); [a.line([(74 - 5 * math.cos(t), 44 - 5 * math.sin(t)), (74 + 5 * math.cos(t), 44 + 5 * math.sin(t))], .9, '#E8EEF4') for t in (math.pi / 2, math.pi / 6, 5 * math.pi / 6)]
    a.poly([(8, 51), (92, 51), (89, 100), (11, 100)], '#5E7D62'); [a.line([(x, 53), (x, 100)], .5, '#53705A') for x in range(11, 90, 3)]
    a.rect(8, 50, 92, 54, '#4F6A54', 1); [a.line([(x, 57), (x + 2, 57)], .5, '#E2C98F') for x in range(12, 88, 4)]
    a.text('Pocketful', 50, 72, 12, CREAM, wide=74); a.text('of STAMPS', 50, 86, 9, '#F8D27A', wide=60); return a
def c18():   # The Butter Dish: the lid lifted off, a cold pat on the plate, the knife ready
    a = Art('#A9C4D6'); [a.oval(x + (8 if y % 20 else 0), y, 1.1, '#BCD3E2') for y in range(24, 80, 10) for x in range(4, 100, 16)]
    a.rect(0, 78, 100, 100, '#F3E6CB'); [a.line([(0, y), (100, y)], 1.4, '#5E8CA8') for y in (83, 97)]
    a.oval(50, 76, 33, '#7F9CB0', 5.4); a.oval(50, 73, 32, '#FBF6EA', 6); a.oval(50, 72, 25, '#E8E1D2', 3.8)
    a.rect(33, 60, 61, 72, '#F7D77A'); a.poly([(33, 60), (61, 60), (68, 55), (40, 55)], '#FBE6A0'); a.poly([(61, 60), (68, 55), (68, 67), (61, 72)], '#E8BF55')
    a.line([(43, 57.6), (58, 57.6)], .5, '#E8C860'); a.blob([(48, 57), (52, 55.6), (56, 56.6), (53, 58.2)], '#FFF3C4')
    a.line([(14, 76), (36, 74.4)], 1.8, '#C5CCD6'); a.line([(4, 77), (14, 76)], 2.8, '#B9402F')
    T = -.28; R = lambda u, v: (64 + u * math.cos(T) - v * math.sin(T), 40 + u * math.sin(T) + v * math.cos(T))
    a.poly([R(23 * math.cos(t), 16 * math.sin(t)) for t in np.linspace(math.pi, 2 * math.pi, 33)] + [R(23, 2.4), R(-23, 2.4)], '#FBF6EA')
    a.poly([R(23 * math.cos(t), 16 * math.sin(t)) for t in np.linspace(1.6 * math.pi, 2 * math.pi, 17)] + [R(23, 2.4), R(10, 2.4)], '#E6DED0')
    a.line([R(-23, 1.2), R(23, 1.2)], 2.4, '#5E8CA8'); a.oval(*R(0, -17.4), 3, '#5E8CA8')
    for u, v in ((-11, -6), (0, -10), (11, -5)):
        cx, cy = R(u, v); [a.oval(cx + 1.8 * math.cos(k * 1.257), cy + 1.8 * math.sin(k * 1.257), 1.3, '#5E8CA8') for k in range(5)]; a.oval(cx, cy, .8, '#E5A93F')
    a.text('The Butter Dish', 50, 11, 11, '#2F4A6E'); return a
def c19():   # Borrowed Skates: a pair hung by their laces on the porch peg, a thank-you tag tied on, the pond behind
    a = Art('#BFD8E6'); a.flakes(19, 40, '#FFFFFF', (0, 16, 100, 70), (.3, .8))
    [a.pine(x, 76, h, '#4F7A86', '#F4F7F8') for x, h in ((7, 24), (17, 16), (85, 20), (95, 30))]
    a.blob([(-20, 76), (30, 73), (70, 75), (120, 72), (120, 130), (-20, 130)], '#E8F2F7'); a.arc(22, 84, 6, 200, 520, .6, '#A9C7D8'); a.arc(80, 86, 7, -40, 280, .6, '#A9C7D8')
    a.rect(0, 8, 100, 14, '#8A5B32'); a.rect(0, 13, 100, 15, '#6B4130'); a.oval(50, 11.5, 2.6, '#5B341F'); a.oval(50, 11, 1.4, '#7A4A2E')
    a.line([(50, 12), (38, 24), (29, 38)], .7, '#C23B30'); a.line([(50, 12), (62, 26), (71, 44)], .7, '#C23B30')
    skate(a, 16, 34, 1.6, 1); skate(a, 84, 40, 1.6, -1)
    a.line([(58, 21), (58.4, 23.4)], .4, INK); a.rect(52, 23, 66, 30, '#E2B878', 1); a.ring(54, 26.5, .9, .4, INK); a.text('thanks!', 60, 26.6, 3.6, INK, f='Bungee', wide=10)
    a.text('BORROWED', 50, 87, 12, '#2F5A7A'); a.text('skates', 50, 95.6, 7.5, '#4F7A96'); return a
def c20():   # Four O'Clock Local: the little train in at the halt as the station clock says four, the sun going down behind
    a = Art('#4A3A5C'); a.flakes(20, 30, '#B9A6C8', (0, 0, 100, 26), (.2, .5))
    for k, c in enumerate(('#5E4468', '#7A4E6E', '#A05A6A', '#C86E62', '#E98A5A', '#F2A55E')): a.rect(0, 26 + k * 7, 100, 33 + k * 7, c)
    a.oval(72, 62, 11, '#F8D27A'); a.blob([(-20, 64), (20, 58), (50, 63), (80, 57), (120, 63), (120, 90), (-20, 90)], '#8E7398')
    [a.pine(x, 70, h, '#4A3A5C') for x, h in ((6, 16), (12, 11), (88, 18), (96, 13))]
    a.rect(0, 72, 100, 100, '#EDE6EC'); a.flakes(21, 30, '#FFFFFF', (0, 30, 100, 70), (.25, .6))
    a.poly([(36, 57), (12, 51), (12, 63)], '#F6C98A')   # the headlamp's beam
    for x in range(0, 100, 6): a.rect(x, 73.4, x + 3.2, 75.8, '#7A5A4A')
    a.line([(0, 73.6), (100, 73.6)], .9, '#4A3A5C')
    for x, y, r in ((44, 44, 3.4), (50, 37.6, 4.4), (58, 32, 5.4), (68, 28, 6.2)): a.oval(x, y, r, '#E3D2DC')
    a.rect(66, 54, 97, 70, '#2F5A4A', 1.2); a.rect(65, 52, 98, 55, '#2B2330', 1); [a.rect(69 + k * 7, 57, 74 + k * 7, 62, '#F8CE73', .5) for k in range(4)]
    a.rect(36, 58, 55, 68, '#2B2330', 2); a.rect(40, 50, 45, 58, '#2B2330'); a.rect(38.6, 48.6, 46.4, 51.4, '#2B2330', .6); [a.line([(x, 58.4), (x, 67.6)], .7, '#E5A93F') for x in (42, 48)]
    a.rect(54, 52, 65, 70, RED, 1); a.rect(52.6, 50, 66.4, 53, '#2B2330', .6); a.rect(56.6, 55, 62.4, 60, '#F8CE73', .4)
    a.poly([(36, 66), (31, 72.6), (38, 72.6)], '#5B341F'); a.oval(36.6, 57, 2.4, '#F8CE73')
    for x, r in ((42, 3.4), (49.4, 3.4), (59.6, 4.2), (71, 2.6), (92, 2.6)): a.oval(x, 72.6 - r, r, RED); a.oval(x, 72.6 - r, r * .35, '#2B2330')
    a.rect(17, 48, 19.6, 74, '#2B2330'); a.oval(18.3, 42, 7.4, '#2B2330'); a.oval(18.3, 42, 6.2, CREAM)
    for k in range(12): t = k * math.pi / 6; a.line([(18.3 + 5 * math.cos(t), 42 + 5 * math.sin(t)), (18.3 + 5.6 * math.cos(t), 42 + 5.6 * math.sin(t))], .45, INK)
    t = math.radians(30); a.line([(18.3, 42), (18.3 + 3.2 * math.cos(t), 42 + 3.2 * math.sin(t))], .9, INK); a.line([(18.3, 42), (18.3, 37.2)], .6, INK); a.oval(18.3, 42, .7, RED)   # four o'clock
    a.text('FOUR O’CLOCK', 50, 86, 11.5, '#4A3A5C'); a.text('LOCAL', 50, 95.4, 8, '#A05A6A', f='Bungee', wide=40); return a
def c21():   # Lamp in the Loft: the hurricane lamp on its hook under the rafters, books and a quilt below, Biscuit asleep on it
    a = Art('#241B26')
    for r, c in ((46, '#30222C'), (36, '#46302E'), (27, '#664230'), (19, '#8C5A34'), (12, '#B47C40')): a.oval(50, 44, r, c)
    for s in (-1, 1): a.line([(50, 2), (50 + s * 60, 76)], 4.4, '#4A3226')
    a.line([(33, 22), (67, 22)], 3, '#4A3226')
    a.rect(0, 74, 100, 86, '#5B3E2E'); [a.line([(0, y), (100, y)], .5, '#4A3226') for y in (78, 82)]
    for x0, y0, x1, c in ((12, 70, 34, '#5E8C8A'), (14, 66, 32, '#E5A93F'), (11, 62, 30, '#B9402F')): a.rect(x0, y0, x1, y0 + 4, c, .6); a.line([(x0 + 1.4, y0 + 2), (x1 - 1.4, y0 + 2)], .3, CREAM)
    a.blob([(60, 75), (62, 66), (74, 63), (90, 65), (94, 75)], '#7A6A94'); a.rect(66, 68, 72, 72, '#E5A93F', .6); a.rect(80, 68, 86, 72, '#5E8C8A', .6)
    a.line([(84, 62), (90, 61), (91, 58)], 1.6, '#DD9447'); a.oval(80, 62, 7, '#DD9447', 3.8); a.oval(73.4, 61, 3.4, '#DD9447', 3); a.poly([(71, 59), (71.6, 56.4), (73.4, 58.4)], '#DD9447'); a.poly([(74.4, 58.2), (76, 56.2), (76.4, 59)], '#DD9447')
    a.arc(72.4, 61.4, .8, 20, 160, .35, INK); a.arc(74.8, 61.4, .8, 20, 160, .35, INK)
    a.line([(50, 22), (50, 24.4)], .6, '#2B2330'); a.arc(50, 31, 6.6, 180, 360, .6, '#2B2330')
    a.poly([(44, 35), (56, 35), (53, 30.6), (47, 30.6)], '#B9402F'); a.blob([(45, 35.4), (55, 35.4), (58, 42), (56, 50), (44, 50), (42, 42)], '#FCE6BA')
    a.blob([(50, 38.6), (52.4, 44), (50, 48), (47.6, 44)], '#F7A53A'); a.blob([(50, 41.6), (51.2, 44.6), (50, 46.6), (48.8, 44.6)], '#FFF3C4')
    for x in (44.6, 55.4): a.line([(x, 35.6), (x, 49.6)], .4, '#2B2330')
    a.rect(42, 50, 58, 54, '#B9402F', 1); a.oval(50, 55, 8, '#8E2C22', 2.5)
    a.rect(0, 86, 100, 100, '#241B26'); a.text('Lamp in the Loft', 50, 93, 9.4, '#F8D27A'); return a
def c22():   # Until the Kettle Sings: the red kettle on the hob, its steam turning into a tune
    a = Art('#3F7F7A'); [a.rect(0, y, 100, y + 5, '#3A7671') for y in range(0, 70, 10)]
    a.rect(0, 70, 100, 100, '#2E3440'); a.rect(0, 70, 100, 74, '#4A5260'); a.oval(46, 72, 18, '#C8472B', 2.2); a.oval(46, 72, 13, '#F28A3A', 1.2)
    a.blob([(28, 70), (26, 56), (32, 43), (46, 38.4), (60, 43), (66, 56), (64, 70)], '#C23B30'); a.blob([(31, 60), (32, 48), (38, 43), (36, 52), (35, 62)], '#E0705F')
    a.poly([(62, 56), (80, 40), (84, 42.4), (67, 64)], '#C23B30'); a.oval(82.2, 41, 2.4, '#A8322A', 1.6)
    a.line([(27.4, 62), (46, 64.4), (64.6, 62)], 1.8, CREAM)
    a.arc(46, 42, 16, 196, 344, 2.4, '#2B2330'); a.oval(46, 38.6, 9, '#A8322A', 2.6); a.oval(46, 35, 2.8, '#2B2330', 2)
    a.steam(84, 38, 10, CREAM, 1.3); a.steam(87, 30, 8, '#E8F0EE', 1)
    for x, y in ((72, 24), (86, 16), (60, 14)): note(a, x, y, '#F8E6AA')
    a.text('UNTIL THE KETTLE', 50, 82, 8.4, '#F8D27A'); a.text('Sings', 50, 92.6, 10.5, CREAM); return a
def c23():   # Cozy winter: the inn under the snow
    a = Art(NIGHT); a.oval(20, 24, 8, '#F8EBC2'); a.oval(23.4, 22, 7, NIGHT); [a.pine(x, 72, h, '#2A5148', '#E8EEF4') for x, h in ((10, 40), (24, 28), (80, 34), (93, 46))]
    a.blob([(-20, 72), (20, 68), (50, 71), (80, 67), (120, 72), (120, 130), (-20, 130)], '#E8EEF4'); a.poly([(57, 76), (65, 76), (82, 100), (44, 100)], '#CBD8E6'); cabin(a, 51, 77, 20)
    for k, (x, y, r) in enumerate(((64, 38, 3.4), (67, 31, 4.4), (72, 24, 5.4))): a.oval(x, y, r, ('#8C98B4', '#77849F', '#5F6C8C')[k])
    a.flakes(13, 70, '#FFFFFF', (0, 0, 100, 90)); a.text('Cozy winter', 50, 90.5, 12, '#2B3F66'); return a
def c24():   # Lofi winter: a snowman in headphones
    a = Art('#C9A2B8'); [a.rect(0, y, 100, y + 4, '#C197AF') for y in range(0, 80, 8)]; a.oval(50, 45, 36, '#E9C6B8'); a.rect(0, 80, 100, 100, '#F6F4F6')
    a.oval(50, 78, 25, '#DCE2EE', 20); a.oval(48.6, 77, 23.6, '#FBFBFD', 19); a.oval(50, 45, 18, '#DCE2EE'); a.oval(49, 44.4, 16.9, '#FBFBFD')
    a.arc(50, 44, 21, 188, 352, 3.6, '#4A3A5C')
    for x in (29.4, 70.6): a.rect(x - 4.8, 37, x + 4.8, 55, '#4A3A5C', 4); a.rect(x - 2, 40, x + 2, 52, '#E5A93F', 2)
    a.arc(43, 43, 3, 200, 340, 1.3, INK); a.arc(57, 43, 3, 200, 340, 1.3, INK); a.poly([(49, 46), (50, 50), (63, 50.4)], '#E27C35'); [a.oval(43 + k * 3.4, 54.4 + (1.2 if k in (1, 2, 3) else 0), .9, INK) for k in range(5)]
    a.rect(33, 58.6, 67, 65.6, '#3F7F7A', 3); a.rect(56, 62, 63, 81, '#3F7F7A', 1.4); a.rect(56, 75, 63, 77.4, '#F3E6CB'); a.oval(48, 74, 1.4, INK); a.oval(48, 82, 1.4, INK)
    for x, y in ((14, 30), (84, 24)): a.oval(x, y, 2.6, '#4A3A5C', 2); a.line([(x + 2.1, y), (x + 2.1, y - 10), (x + 6, y - 7.6)], 1, '#4A3A5C')
    a.text('LOFI WINTER', 50, 93, 9.5, '#4A3A5C', f='Bungee'); return a
def c25():   # Winter morning: the sun over the range
    a = Art('#F6C9A0')
    for r, c in ((46, '#F8D3A8'), (36, '#FADCB0'), (27, '#FCE6BA')): a.oval(50, 54, r, c)
    a.oval(50, 52, 17, '#F2894B'); a.poly([(-5, 70), (18, 36), (30, 52), (44, 40), (66, 70)], '#8E9CBC'); a.poly([(40, 72), (64, 44), (76, 55), (88, 38), (110, 72)], '#7586AC')
    for p in ([(11.6, 45.4), (18, 36), (24.8, 45), (20, 43.6), (17, 48), (14.6, 44)], [(37, 46), (44, 40), (50.6, 48.6), (46, 47), (43, 50), (40.6, 46)], [(57.6, 51.4), (64, 44), (70.6, 50), (66, 50.6), (62.6, 54)], [(81.4, 47.6), (88, 38), (94.4, 47.8), (90, 46.4), (87, 50), (84.6, 46)]): a.poly(p, '#FBF3EA')
    a.blob([(-20, 70), (20, 64), (50, 69), (80, 63), (120, 70), (120, 140), (-20, 140)], '#F4EDEE'); a.blob([(-20, 82), (25, 86), (60, 78), (120, 84), (120, 140), (-20, 140)], '#E0DCEA'); [a.pine(x, y, h, '#3F6470', '#FBF3EA') for x, y, h in ((10, 80, 22), (20, 83, 16), (84, 81, 26), (94, 84, 18))]
    a.text('WINTER', 50, 12, 14, '#B4502E'); a.text('morning', 50, 92.6, 9, '#4F6288'); return a


COVERS = [('One More by the Fire', c1, '#7E3D31', '#F8D27A'), ('All My Love, Ada', c2, '#A9BFB8', '#8E2C22'), ('Biscuit on Tiptoe', c3, '#2C4A5C', '#F6E2BE'), ('Soup for Six', c4, '#D9A441', '#2E3440'),
          ('Mittens on Main Street', c5, '#C23B30', CREAM), ('Tucked In Upstairs', c6, '#1D2A48', '#F8E6AA'), ('Cocoa Rings', c7, '#6A3B22', '#E9CFA0'), ('Paws in the Snow', c8, '#6F9BB8', '#17364B'),
          ('Last Ember', c9, '#241C24', '#F0903A'), ('Maple Stack', c10, '#7FB0A4', '#6A2B0E'), ('Red Sled', c11, '#F2D9B0', '#B32821'), ('Save Me a Seat', c12, '#3E5A4C', CREAM),
          ('Whiskers in the Flour', c13, PINE, CREAM), ('Second Helpings', c14, RED, CREAM),
          ('The Missing Mitten', c15, '#9CC7A8', INK), ('Table by the Window', c16, '#D6A15E', INK),
          ('Pocketful of Stamps', c17, '#EBD9B4', NIGHT), ('The Butter Dish', c18, '#A9C4D6', NIGHT),
          ('Borrowed Skates', c19, '#4F7A86', CREAM), ('Four O’Clock Local', c20, '#4A3A5C', CREAM),
          ('Lamp in the Loft', c21, NIGHT, GOLD), ('Until the Kettle Sings', c22, RED, CREAM),
          ('Cozy winter', c23, NIGHT, '#F4F0E6'), ('Lofi winter', c24, '#C9A2B8', '#4A3A5C'), ('Winter morning', c25, '#F2894B', '#FFF3DC')]
SPINE = CELL // 15   # 34 px a spine


def aged(im, seed, edge):
    """Card tooth, faint blotches and rubbed edges."""
    r = np.random.default_rng(seed); h, w = im.size[1], im.size[0]; px = np.asarray(im).astype(np.float32)
    soft = np.asarray(Image.fromarray((r.random((9, 9)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255 - .5
    px *= (1 + r.normal(0, .018, (h, w)) + soft * .07)[..., None]
    if edge:
        y, x = np.mgrid[0:h, 0:w]; d = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)); wear = np.clip(1 - d / (3 + 5 * r.random((h, w)) ** 3), 0, 1)[..., None] * .55
        px = px * (1 - wear) + np.array([228, 214, 188]) * wear
    return Image.fromarray(np.clip(px, 0, 255).astype(np.uint8))


atlas = Image.new('RGB', (CELL * 4, CELL * 7), '#D8C6A0')
for i, (title, fn, bg, fg) in enumerate(COVERS):
    atlas.paste(aged(fn().im.resize((CELL, CELL), Image.LANCZOS), i, True), (i % 4 * CELL, i // 4 * CELL))
    s = Image.new('RGB', (CELL * SS, SPINE * SS), bg); d = ImageDraw.Draw(s); f = ImageFont.truetype(os.path.join(FONTS, 'Ultra-Regular.ttf'), 21 * SS)
    d.text((s.width / 2, s.height / 2), title, font=f, fill=fg, anchor='mm')
    for x in (22, CELL - 22): d.rectangle([(x - 2) * SS, 0, (x + 2) * SS, s.height], fill=fg)
    cell = len(COVERS) + i // 15
    atlas.paste(aged(s.resize((CELL, SPINE), Image.LANCZOS), 50 + i, False), (cell % 4 * CELL, cell // 4 * CELL + i % 15 * SPINE))
atlas.save(OUT, optimize=True)
print('covers', OUT, atlas.size)
