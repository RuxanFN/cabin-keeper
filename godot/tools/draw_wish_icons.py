"""The golden guest's wishes as pixel pictures: a snowball, a hushed speech bubble, a plain bowl (scripts/golden_guest.gd).
16 px over their heads (assets/px/<name>.png), 28 x 29 px on the card (it_<name>.png).  python tools/draw_wish_icons.py"""
from PIL import Image
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'px')
C = {'.': (0, 0, 0, 0), 'o': (0x2E, 0x1E, 0x1A, 255), 'O': (0x24, 0x15, 0x0F, 255), 'w': (255, 251, 242, 255), 'b': (0xC9, 0xD6, 0xE6, 255), 'd': (0x93, 0xA9, 0xC6, 255),
     's': (0xE3, 0xEA, 0xF2, 255), 'e': (0x5A, 0x6E, 0x90, 255), 'c': (0xF2, 0xE4, 0xC8, 255), 'r': (0xDB, 0x55, 0x47, 255), 'R': (0xB9, 0x3A, 0x36, 255), 'k': (0x50, 0x3E, 0x31, 255)}


def ball(n, r, cx, cy, edge, h=None):
    im = Image.new('RGBA', (n, h or n))
    for y in range(h or n):
        for x in range(n):
            dx, dy = x + .5 - cx, y + .5 - cy
            q = (dx * dx + dy * dy) ** .5
            if q > r:
                continue
            lit = (dx * .55 + dy * .83) / r   # light from the upper left, as on every other icon
            k = edge if q > r - 1.05 else 'w' if lit < -.05 else 's' if lit < .3 else 'b' if lit < .62 else 'd'
            im.putpixel((x, y), C[k])
    return im


def dots(im, at, k):
    for x, y in at:
        im.putpixel((x, y), C[k])


def bubble(w, h, x0, y0, x1, y1, edge, tail):
    im = Image.new('RGBA', (w, h))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            m = min(x - x0, x1 - x) + min(y - y0, y1 - y)
            if m < 2:
                continue
            on = x in (x0, x1) or y in (y0, y1) or m == 2
            im.putpixel((x, y), C[edge if on else 'c' if y > y1 - 3 else 'w'])
    for i in range(tail):
        for x in range(tail - i + 1):
            im.putpixel((x0 + 4 + x, y1 + i), C[edge if x in (0, tail - i) or i == tail - 1 else 'c'])
    return im


def stroke(im, x0, y0, n, t):
    for i in range(n):
        for j in range(t):
            im.putpixel((x0 + i + j, y0 - i), C['R' if j == t - 1 else 'r'])


a = ball(16, 6.6, 8, 8.2, 'e')
dots(a, [(5, 5), (9, 7), (6, 10)], 'b')
a.save(OUT + '/snowball.png')
a = ball(28, 11.6, 14, 13.5, 'o', 29)
dots(a, [(9, 8), (10, 8), (16, 11), (17, 11), (11, 16), (19, 17), (14, 20)], 'b')
dots(a, [(9, 7), (16, 10), (11, 15)], 'w')
for x in range(7, 22):
    a.putpixel((x, 26), C['O'])
a.save(OUT + '/it_snowball.png')
a = bubble(16, 16, 1, 2, 14, 10, 'k', 3)
stroke(a, 4, 9, 7, 2)
a.save(OUT + '/hush.png')
a = bubble(28, 29, 2, 3, 25, 19, 'o', 5)
for x in (8, 13, 18):
    for d in (0, 1):
        for e in (0, 1):
            a.putpixel((x + d, 11 + e), C['k'])
stroke(a, 6, 18, 14, 3)
for x in range(5, 23):
    a.putpixel((x, 26), C['O'])
a.save(OUT + '/it_hush.png')
b = Image.open(OUT + '/it_bowl.png').convert('RGBA').crop((1, 6, 27, 27)).resize((15, 12), Image.NEAREST)
a = Image.new('RGBA', (16, 16))
a.paste(b, (0, 2), b)
a.save(OUT + '/plainbowl.png')
