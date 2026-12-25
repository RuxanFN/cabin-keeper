"""
The covers of the 15 records on the inn's shelf (vinyl.gd): flat winter prints in a few inks on toothy card, a little worn at the edges.
Writes record_covers.png beside this script, 4 x 4 cells of 512 px in vinyl order (Sfx.RECORDS); the last cell holds the 15 spines, one
under the other. build_vinyl_shelf.py maps the sleeves onto it.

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
def c13():   # Cozy winter: the inn under the snow
    a = Art(NIGHT); a.oval(20, 24, 8, '#F8EBC2'); a.oval(23.4, 22, 7, NIGHT); [a.pine(x, 72, h, '#2A5148', '#E8EEF4') for x, h in ((10, 40), (24, 28), (80, 34), (93, 46))]
    a.blob([(-20, 72), (20, 68), (50, 71), (80, 67), (120, 72), (120, 130), (-20, 130)], '#E8EEF4'); a.poly([(57, 76), (65, 76), (82, 100), (44, 100)], '#CBD8E6'); cabin(a, 51, 77, 20)
    for k, (x, y, r) in enumerate(((64, 38, 3.4), (67, 31, 4.4), (72, 24, 5.4))): a.oval(x, y, r, ('#8C98B4', '#77849F', '#5F6C8C')[k])
    a.flakes(13, 70, '#FFFFFF', (0, 0, 100, 90)); a.text('Cozy winter', 50, 90.5, 12, '#2B3F66'); return a
def c14():   # Lofi winter: a snowman in headphones
    a = Art('#C9A2B8'); [a.rect(0, y, 100, y + 4, '#C197AF') for y in range(0, 80, 8)]; a.oval(50, 45, 36, '#E9C6B8'); a.rect(0, 80, 100, 100, '#F6F4F6')
    a.oval(50, 78, 25, '#DCE2EE', 20); a.oval(48.6, 77, 23.6, '#FBFBFD', 19); a.oval(50, 45, 18, '#DCE2EE'); a.oval(49, 44.4, 16.9, '#FBFBFD')
    a.arc(50, 44, 21, 188, 352, 3.6, '#4A3A5C')
    for x in (29.4, 70.6): a.rect(x - 4.8, 37, x + 4.8, 55, '#4A3A5C', 4); a.rect(x - 2, 40, x + 2, 52, '#E5A93F', 2)
    a.arc(43, 43, 3, 200, 340, 1.3, INK); a.arc(57, 43, 3, 200, 340, 1.3, INK); a.poly([(49, 46), (50, 50), (63, 50.4)], '#E27C35'); [a.oval(43 + k * 3.4, 54.4 + (1.2 if k in (1, 2, 3) else 0), .9, INK) for k in range(5)]
    a.rect(33, 58.6, 67, 65.6, '#3F7F7A', 3); a.rect(56, 62, 63, 81, '#3F7F7A', 1.4); a.rect(56, 75, 63, 77.4, '#F3E6CB'); a.oval(48, 74, 1.4, INK); a.oval(48, 82, 1.4, INK)
    for x, y in ((14, 30), (84, 24)): a.oval(x, y, 2.6, '#4A3A5C', 2); a.line([(x + 2.1, y), (x + 2.1, y - 10), (x + 6, y - 7.6)], 1, '#4A3A5C')
    a.text('LOFI WINTER', 50, 93, 9.5, '#4A3A5C', f='Bungee'); return a
def c15():   # Winter morning: the sun over the range
    a = Art('#F6C9A0')
    for r, c in ((46, '#F8D3A8'), (36, '#FADCB0'), (27, '#FCE6BA')): a.oval(50, 54, r, c)
    a.oval(50, 52, 17, '#F2894B'); a.poly([(-5, 70), (18, 36), (30, 52), (44, 40), (66, 70)], '#8E9CBC'); a.poly([(40, 72), (64, 44), (76, 55), (88, 38), (110, 72)], '#7586AC')
    for p in ([(11.6, 45.4), (18, 36), (24.8, 45), (20, 43.6), (17, 48), (14.6, 44)], [(37, 46), (44, 40), (50.6, 48.6), (46, 47), (43, 50), (40.6, 46)], [(57.6, 51.4), (64, 44), (70.6, 50), (66, 50.6), (62.6, 54)], [(81.4, 47.6), (88, 38), (94.4, 47.8), (90, 46.4), (87, 50), (84.6, 46)]): a.poly(p, '#FBF3EA')
    a.blob([(-20, 70), (20, 64), (50, 69), (80, 63), (120, 70), (120, 140), (-20, 140)], '#F4EDEE'); a.blob([(-20, 82), (25, 86), (60, 78), (120, 84), (120, 140), (-20, 140)], '#E0DCEA'); [a.pine(x, y, h, '#3F6470', '#FBF3EA') for x, y, h in ((10, 80, 22), (20, 83, 16), (84, 81, 26), (94, 84, 18))]
    a.text('WINTER', 50, 12, 14, '#B4502E'); a.text('morning', 50, 92.6, 9, '#4F6288'); return a


COVERS = [('One More by the Fire', c1, '#7E3D31', '#F8D27A'), ('All My Love, Ada', c2, '#A9BFB8', '#8E2C22'), ('Biscuit on Tiptoe', c3, '#2C4A5C', '#F6E2BE'), ('Soup for Six', c4, '#D9A441', '#2E3440'),
          ('Mittens on Main Street', c5, '#C23B30', CREAM), ('Tucked In Upstairs', c6, '#1D2A48', '#F8E6AA'), ('Cocoa Rings', c7, '#6A3B22', '#E9CFA0'), ('Paws in the Snow', c8, '#6F9BB8', '#17364B'),
          ('Last Ember', c9, '#241C24', '#F0903A'), ('Maple Stack', c10, '#7FB0A4', '#6A2B0E'), ('Red Sled', c11, '#F2D9B0', '#B32821'), ('Save Me a Seat', c12, '#3E5A4C', CREAM),
          ('Cozy winter', c13, NIGHT, '#F4F0E6'), ('Lofi winter', c14, '#C9A2B8', '#4A3A5C'), ('Winter morning', c15, '#F2894B', '#FFF3DC')]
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


atlas = Image.new('RGB', (CELL * 4, CELL * 4), '#D8C6A0')
for i, (title, fn, bg, fg) in enumerate(COVERS):
    atlas.paste(aged(fn().im.resize((CELL, CELL), Image.LANCZOS), i, True), (i % 4 * CELL, i // 4 * CELL))
    s = Image.new('RGB', (CELL * SS, SPINE * SS), bg); d = ImageDraw.Draw(s); f = ImageFont.truetype(os.path.join(FONTS, 'Ultra-Regular.ttf'), 21 * SS)
    d.text((s.width / 2, s.height / 2), title, font=f, fill=fg, anchor='mm')
    for x in (22, CELL - 22): d.rectangle([(x - 2) * SS, 0, (x + 2) * SS, s.height], fill=fg)
    atlas.paste(aged(s.resize((CELL, SPINE), Image.LANCZOS), 50 + i, False), (3 * CELL, 3 * CELL + i * SPINE))
atlas.save(OUT, optimize=True)
print('covers', OUT, atlas.size)
