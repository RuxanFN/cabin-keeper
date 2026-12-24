"""Our own signature lettering for the tourist map (bake_tourist_map.py): each letter is the path of a pen, in x-heights from the baseline, so a word is
one running line, thin going up and heavy coming down. Only the letters of "Welcome to Maplewood Falls"."""
import math
from PIL import Image, ImageDraw, ImageFilter

LOW = {   # letter: (how far on the next one starts, the pen's path)
    "e": (.66, [(0, .22), (.22, .42), (.46, .74), (.42, .98), (.22, .86), (.11, .42), (.24, .03), (.5, .14)]),
    "l": (.56, [(0, .22), (.24, .8), (.52, 1.75), (.52, 2.22), (.36, 2.12), (.2, 1.2), (.14, .34), (.27, .02), (.45, .16)]),
    "c": (.68, [(0, .22), (.24, .66), (.48, .95), (.54, .84), (.4, .96), (.18, .7), (.1, .3), (.26, .02), (.54, .16)]),
    "o": (.80, [(0, .24), (.2, .66), (.44, .95), (.2, .74), (.1, .3), (.26, .0), (.5, .22), (.58, .66), (.44, .95), (.42, .72), (.62, .66)]),
    "m": (1.10, [(0, .3), (.16, .95), (.14, .5), (.05, .0), (.2, .56), (.42, .97), (.47, .7), (.37, .0), (.54, .56), (.76, .97), (.82, .7), (.75, .2), (.84, .02), (.99, .15)]),
    "a": (.84, [(0, .22), (.26, .7), (.56, .94), (.32, .94), (.1, .48), (.14, .04), (.34, .14), (.56, .6), (.63, .92), (.55, .34), (.62, .02), (.76, .15)]),
    "p": (.86, [(0, .22), (.2, .7), (.3, 1.2), (.2, .4), (.02, -.6), (-.1, -1.25), (.0, -.7), (.18, .3), (.42, .9), (.6, .82), (.58, .34), (.36, .06), (.26, .16), (.5, .06), (.74, .18)]),
    "w": (1.12, [(0, .3), (.18, .94), (.12, .4), (.24, .02), (.42, .3), (.58, .9), (.54, .36), (.66, .02), (.84, .34), (.9, .92), (.88, .7), (1.0, .64)]),
    "d": (.86, [(0, .22), (.26, .7), (.56, .94), (.32, .94), (.1, .48), (.14, .04), (.36, .18), (.62, .9), (.92, 2.05), (.86, 2.1), (.66, 1.1), (.56, .32), (.64, .02), (.8, .2)]),
    "t": (.62, [(0, .22), (.28, .9), (.56, 1.86), (.36, 1.1), (.18, .34), (.26, .02), (.48, .16)]),
    "s": (.7, [(0, .22), (.26, .8), (.46, 1.2), (.44, .9), (.54, .5), (.44, .06), (.16, -.12), (.06, .06), (.36, .12), (.9, .5)])}
CAP = {   # letter: (advance, its strokes; the first is not joined to what follows)
    "W": (1.36, [[(-.36, 1.45), (-.1, 2.1), (.06, 2.25), (.02, 1.4), (.02, .3), (.1, -.35), (.3, .4), (.62, 1.5), (.74, 1.75), (.72, .9), (.8, .0), (.92, -.3), (1.14, .5), (1.46, 1.8), (1.72, 2.7), (1.84, 2.62)]]),
    "M": (1.52, [[(-.5, -.62), (-.24, .1), (.2, 1.35), (.56, 2.3), (.54, 1.5), (.52, .8), (.66, 1.0), (1.02, 1.9), (1.36, 2.75), (1.26, 1.9), (1.06, .6), (.98, -.3), (1.06, -.5)]]),
    "F": (1.02, [[(.98, 2.42), (.78, 1.7), (.52, .7), (.28, -.4), (.16, -.62)], [(.52, 1.16), (.2, 1.2), (-.04, 1.55), (.12, 2.1), (.62, 2.48), (1.3, 2.62), (1.86, 2.56), (1.94, 2.36), (1.78, 2.34)], [(.2, 1.05), (.66, 1.12), (1.22, 1.38)]])}


def curve(P, n=22):
    Q = [P[0]] + P + [P[-1]]
    return [tuple(.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1))
            for a, b, c, d in zip(Q, Q[1:], Q[2:], Q[3:]) for t in (i / n for i in range(n))] + [P[-1]]


def paths(text):
    out, x = [], 0.0
    for word in text.split(" "):
        run = []
        for i, ch in enumerate(word):
            if ch in CAP:
                adv, st = CAP[ch]; out += [[(x + a, b) for a, b in p] for p in st]; x += adv
            else:
                adv, p = LOW[ch]; run += [(x + a, b) for a, b in (p if not run else p[1:])]
                if ch == "t": out.append([(x - .34, 1.2), (.1 + x, 1.34), (x + .8, 1.42), (x + 1.4, 1.4), (x + 1.46, 1.3)])
                x += adv
        if run: out.append(run)
        x += .62
    return out


def signature(text, size, pen=.092, lean=.30, wide=1.30):
    """An L mask of `text`, `size` pixels an x-height; and where the baseline's left end falls in it."""
    P = [[(a * wide + b * lean, b) for a, b in curve(p)] for p in paths(text)]; xs, ys = [a for p in P for a, _ in p], [b for p in P for _, b in p]
    m = .4; w, h = int((max(xs) - min(xs) + 2 * m) * size), int((max(ys) - min(ys) + 2 * m) * size); im = Image.new("L", (w, h)); d = ImageDraw.Draw(im)
    X, Y = lambda a: (a - min(xs) + m) * size, lambda b: (max(ys) + m - b) * size
    for p in P:
        r = pen * .55; n = len(p) - 1
        for i, (a, b) in enumerate(zip(p, p[1:])):
            L = math.dist(a, b) or 1e-6; down = max(0.0, (a[1] - b[1]) / L); want = pen * (.40 + .62 * down ** 1.5) * min(1.0, .55 + i / 26, .45 + (n - i) / 40)
            k = max(1, int(L * size / 1.2))
            for q in range(k):
                r += (want - r) * min(1, L / k / .16); x, y = X(a[0] + (b[0] - a[0]) * q / k), Y(a[1] + (b[1] - a[1]) * q / k); d.ellipse([x - r * size, y - r * size, x + r * size, y + r * size], fill=255)
    return im.filter(ImageFilter.GaussianBlur(.7)), (X(0), Y(0))


if __name__ == "__main__":
    import sys
    c = Image.new("RGB", (1700, 760), "#C6E8DC")
    for t, s, y, k in (("Welcome to", 44, 10, "#2B2F63"), ("Maplewood Falls", 88, 210, "#D9533F")): m, _ = signature(t, s); c.paste(Image.new("RGB", m.size, k), (20, y), m)
    c.save(sys.argv[1])
