"""
The printed faces of the keeper's car's dials: `python gauge_faces.py` writes gauge_faces.png beside this script (needs
Pillow). The speedometer is the left half and the fuel gauge the right; car_cabin.py maps each
half onto its dial. One picture, so the ticks, the numerals and the words sit together and shrink cleanly with mipmaps.
Angles are degrees anticlockwise from three o'clock and lengths are shares of the dial's radius; the sweeps match
SPEED_A0/A1 and FUEL_A0/A1 in car_cabin.py.
"""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S, K = 1024, 3                                     # a face's size, and how much larger it is drawn before shrinking
INK, CREAM, TAN, RED = (38, 29, 25), (242, 230, 198), (222, 202, 156), (196, 62, 38)
FONT = os.path.join(HERE, '..', '..', 'godot', 'assets', 'fonts', 'nunito-latin-800-normal.woff2')


def face(a0, a1, ticks, red, labels, word):
    """ticks: (count, every nth long, every nth middling). labels: (share of the sweep, text, radius, height). word: (text, y, height)."""
    n = S * K; c = R = n / 2; im = Image.new('RGB', (n, n), CREAM); d = ImageDraw.Draw(im)
    at = lambda deg, r: (c + math.cos(math.radians(deg)) * r * R, c - math.sin(math.radians(deg)) * r * R)
    disc = lambda r, col: d.ellipse([c - r * R, c - r * R, c + r * R, c + r * R], fill=col)
    disc(.27, INK); disc(.258, TAN)
    if red:
        lo, hi = (a0 + (a1 - a0) * t for t in red)
        d.arc([c - .93 * R, c - .93 * R, c + .93 * R, c + .93 * R], -max(lo, hi), -min(lo, hi), fill=RED, width=int(.15 * R))
    count, big, mid = ticks
    for i in range(count + 1):
        deg = a0 + (a1 - a0) * i / count
        w, L = (.05, .14) if i % big == 0 else (.03, .12) if i % mid == 0 else (.022, .07)
        d.line([at(deg, .93), at(deg, .93 - L)], fill=INK, width=int(w * R))
    def text(t, x, y, h):   # set by its real ink, so it is centred where it is put
        f = ImageFont.truetype(FONT, 400); b = f.getbbox(t)
        f = ImageFont.truetype(FONT, int(400 * h * R / (b[3] - b[1]))); b = f.getbbox(t)
        d.text((x - (b[0] + b[2]) / 2, y - (b[1] + b[3]) / 2), t, font=f, fill=INK)
    for t, s, r, h in labels: text(s, *at(a0 + (a1 - a0) * t, r), h)
    text(word[0], c, c - word[1] * R, word[2])
    return im.resize((S, S), Image.LANCZOS)


if __name__ == '__main__':
    out = Image.new('RGB', (2 * S, S))
    out.paste(face(225, -45, (16, 4, 2), None, [(k / 4, str(k * 20), r, .215) for k, r in enumerate((.57, .50, .575, .50, .52))], ('MPH', -.68, .125)), (0, 0))
    out.paste(face(150, 30, (4, 4, 2), (0, .125), [(0, 'E', .56, .27), (1, 'F', .56, .27)], ('FUEL', -.45, .17)), (S, 0))
    out.save(os.path.join(HERE, 'gauge_faces.png'))
