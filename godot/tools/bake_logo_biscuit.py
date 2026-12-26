"""The Biscuit logo: big cut letters under snow, the cabin and Biscuit asleep on top of them.
Shapes are drawn large, then cut to whole pixels once (no soft edges); all colour and light is placed per pixel after that.
python godot/tools/bake_logo_biscuit.py -> godot/assets/ui/logo/*.png, the title's logo and its moving parts (ui/biscuit_logo.gd).
python godot/tools/bake_logo_biscuit.py <dir> -> every whole logo there, at 1x and 8x, for Steam and other art. (Pillow, numpy)"""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from PIL import ImageDraw, ImageFilter
from logo_kit import *

PAL.update({k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in {
    "6": "#FFD596", "7": "#9A4B22", "8": "#6E3219", "9": "#F2A95C",      # Biscuit: lit fur, deep stripe, inner line, warm fur
    "u": "#FFF3C9", "U": "#F7DD98", "v": "#E9C478",                      # moon
    "V": "#E8AC52", "Y": "#FFD98A", "Z": "#96B4D6", "T": "#EAF2FB"}.items()})   # KEEPER's foot and face; snow's blue and half tone
Q = 8
CALM = False      # the simple logos: Biscuit, a plain cabin and the name, nothing else (Kevin, 2026-12-24: "too much going on")

BREATH = EAR = TAIL = 0   # how Biscuit lies in the frame being drawn: her back 0-2 pixels up, her far ear 0-2 back, her tail tip 0-2 out

class Pen:
    """Draws one shape at 8x, hands back its whole-pixel mask."""
    def __init__(s, w, h): s.w, s.h = w, h; s.im = Image.new("L", (w * Q, h * Q)); s.d = ImageDraw.Draw(s.im)
    def poly(s, pts, v=255): s.d.polygon([(x * Q, y * Q) for x, y in pts], fill=v); return s
    def oval(s, cx, cy, rx, ry, v=255): s.d.ellipse([(cx - rx) * Q, (cy - ry) * Q, (cx + rx) * Q, (cy + ry) * Q], fill=v); return s
    def box(s, x0, y0, x1, y1, r=0, v=255): s.d.rounded_rectangle([x0 * Q, y0 * Q, x1 * Q, y1 * Q], r * Q, fill=v); return s
    def line(s, pts, r0, r1=None, v=255):
        """A brush stroke along a smooth curve through `pts`, r0 thick at the start and r1 at the end."""
        r1 = r0 if r1 is None else r1; c = curve(pts)
        for i, (x, y) in enumerate(c): r = r0 + (r1 - r0) * i / (len(c) - 1); s.oval(x, y, r, r, v)
        return s
    def turn(s, deg, cx, cy): s.im = s.im.rotate(deg, Image.BICUBIC, center=(cx * Q, cy * Q)); s.d = ImageDraw.Draw(s.im); return s
    def mask(s, soft=0):
        im = s.im.filter(ImageFilter.GaussianBlur(soft * Q)).point(lambda v: 255 if v > 127 else 0) if soft else s.im
        return np.asarray(im.resize((s.w, s.h), Image.BOX)) > 127

def curve(pts, n=40):
    """Catmull-Rom through the points."""
    p = [pts[0], *pts, pts[-1]]; out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(n):
            t = i / n; out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return out + [pts[-1]]

def deep(m, n):
    """Mask shrunk by n pixels, corners kept round."""
    for i in range(n):
        q = m & shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1)
        if i % 2: q &= shift(m, 1, 1) & shift(m, -1, 1) & shift(m, 1, -1) & shift(m, -1, -1)
        m = q
    return m

def grow(m, n=1):
    for i in range(n):
        q = m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
        if i % 2: q |= shift(m, 1, 1) | shift(m, -1, 1) | shift(m, 1, -1) | shift(m, -1, -1)
        m = q
    return m

def paint(a, m, k): a.a[m] = PAL[k]
def rim(a, m, k="#"): a.a[grow(m) & ~m] = PAL[k]
XY = lambda a: np.mgrid[0:a.h, 0:a.w]

# ---- lettering: drawn 40 high ----------------------------------------------------------------------
def g_C(p): p.oval(18, 20, 18, 20.5); p.oval(19, 20, 7.4, 9.6, 0); p.poly([(20, 14.8), (40, 9), (40, 31), (20, 25.2)], 0); return 34
def g_A(p): p.poly([(11.5, 0), (24.5, 0), (37, 40), (24, 40), (22, 33), (14, 33), (12, 40), (-1, 40)]); p.poly([(18, 9.5), (22.4, 25), (13.6, 25)], 0); return 36
def g_B(p): p.box(0, 0, 29, 23, 10); p.box(0, 17, 32, 40, 11); p.box(0, 0, 14, 40, 1); p.box(12, 8.4, 19, 14.4, 2.6, 0); p.box(12, 24.6, 21, 31.4, 3, 0); return 32
def g_I(p): p.poly([(1, 0), (13, 0), (14, 40), (0, 40)]); return 14
def g_N(p): p.poly([(0, 0), (12, 0), (24, 21), (24, 0), (36, 0), (36, 40), (25, 40), (12, 18), (12, 40), (0, 40)]); return 36
def g_K(p): p.poly([(0, 0), (12.5, 0), (12.5, 14), (21.5, 0), (36, 0), (24, 18.5), (37, 40), (22.5, 40), (12.5, 25), (12.5, 40), (0, 40)]); return 36
def g_E(p): p.poly([(0, 0), (28, 0), (27.4, 10.5), (12.5, 10.5), (12.5, 15.4), (24, 15.4), (24, 24.8), (12.5, 24.8), (12.5, 29.5), (28.4, 29.5), (29, 40), (0, 40)]); return 29
def g_P(p): p.box(0, 0, 32, 27.5, 13); p.box(0, 0, 14, 27, 1); p.poly([(0, 0), (12.5, 0), (13, 40), (0, 40)]); p.box(12.3, 9.4, 20.4, 18, 3.6, 0); return 32
def g_R(p): p.box(0, 0, 32, 26, 12.4); p.box(0, 0, 14, 26, 1); p.poly([(12, 22), (24, 20), (35, 40), (21, 40), (12.5, 26)]); p.poly([(0, 0), (12.5, 0), (12.5, 40), (0, 40)]); p.box(12.3, 8.8, 20.4, 17, 3.4, 0); return 34
GLYPH = dict(C=g_C, A=g_A, B=g_B, I=g_I, N=g_N, K=g_K, E=g_E, P=g_P, R=g_R)

def lettering(w, h, word, cx, base, size, gap, bow=0, tilt=None, hop=None):
    """One mask per letter: `size` high, standing on `base`, fanned a little and rounded at the corners."""
    k = size / 40; ws = [GLYPH[c](Pen(1, 1)) * k for c in word]; total = sum(ws) + gap * (len(word) - 1); x = cx - total / 2; out = []
    for i, (c, lw) in enumerate(zip(word, ws)):
        u = (x + lw / 2 - cx) / (total / 2); y = base - size + bow * u * u + (hop[i] if hop else 0)
        p = Pen(w, h); real = p.poly, p.oval, p.box
        f = lambda px, py: (x + px * k, y + py * k)
        p.poly = lambda pts, v=255: real[0]([f(*q) for q in pts], v)
        p.oval = lambda a, b, rx, ry, v=255: real[1](*f(a, b), rx * k, ry * k, v)
        p.box = lambda a, b, a2, b2, r=0, v=255: real[2](*f(a, b), *f(a2, b2), r * k, v)
        GLYPH[c](p)
        if tilt: p.turn(tilt[i], x + lw / 2, y + size / 2)
        out.append(p.mask(1.5)); x += lw + gap
    return out

def wave(i, seed, a=9.0, b=4.1): return math.sin(i * 2 * math.pi / a / 1.9 + seed) * 0.62 + math.sin(i * 2 * math.pi / b / 2.3 + seed * 2.3) * 0.38

def snowcap(a, m, high=6, hang=4, seed=0, reach=8):
    """A thick, soft cap of snow on shape `m`: heaped in the middle, dripping over the front."""
    s = np.zeros_like(m); xs = np.nonzero(m.any(0))[0]
    if not len(xs): return s
    top = {x: int(m[:, x].argmax()) for x in xs}; hi = min(top.values()); runs = []; run = []
    for x in range(xs[0], xs[-1] + 2):
        if x in top and top[x] <= hi + reach and (not run or abs(top[x] - top[run[-1]]) <= 4): run.append(x)
        else:
            if len(run) > 4: runs.append(run)
            run = [x] if x in top and top[x] <= hi + reach else []
    for r in runs:
        n = len(r); H = min(high, n * 0.42)
        for j, x in enumerate(r):
            e = min(j, n - 1 - j); u = abs(2 * (j + 0.5) / n - 1); up = H * (1 - u ** 3.2) ** 0.5 + wave(x, seed, 13) * 0.9 * (1 - u)
            dn = hang * (0.62 + 0.5 * math.sin(x / 2.35 + seed)) * min(1, (e + 1) / 3) + 1
            s[max(0, round(top[x] - up)):round(top[x] + dn) + 1, x] = True
    im = Image.fromarray((s * 255).astype(np.uint8)).resize((a.w * 4, a.h * 4), 0).filter(ImageFilter.GaussianBlur(3.6)); s = np.asarray(im.resize((a.w, a.h), Image.BOX)) > 122
    return s

def paint_snow(a, s, line=True, shade=None):
    """Snow: white, a cool belly, a blue hem, and its shadow on what it lies on."""
    if shade is not None:
        for d in (1, 2): sh = shift(s, 0, d) & shade & ~s; a.a[sh] = (a.a[sh] * np.array([.72, .66, .66, 1])).astype(np.uint8)
    paint(a, s, "s"); paint(a, s & ~shift(s, -1, -4), "T"); paint(a, s & ~shift(s, -1, -2), "t"); paint(a, s & ~shift(s, 0, -1), "b")
    if line: rim(a, s)

def draw_letters(a, ms, col, thick=8, seed=0, cap=6, hang=4, bare=()):
    """The letters from the outside in: outline, the cut side, the face with its bevel, then snow (not on the `bare` ones, where Biscuit lies)."""
    allm = np.zeros((a.h, a.w), bool); side = allm.copy()
    for m in ms:
        allm |= m
        for d in range(thick + 1): side |= shift(m, 0, d)
    paint(a, grow(side, 2), "#")
    out = np.zeros_like(side); out[0] = out[-1] = out[:, 0] = out[:, -1] = True; free = ~grow(side, 1)
    while (q := (grow(out) & free) | out).sum() > out.sum(): out = q
    paint(a, ~out & ~side & ~grow(side, 1) | (~out & deep(~out, 3) & ~side), col["under"])   # see no sky through the counters
    yy, xx = XY(a)
    for n, m in enumerate(ms):
        body = np.zeros_like(m)
        for d in range(1, thick + 1): body |= shift(m, 0, d)
        body &= ~m; paint(a, body, col["side"])
        low = body & ~shift(body | m, 0, -2); 
        if not CALM: paint(a, low, col["under"]); paint(a, body & shift(m, 0, 1), col["lip"])
        top = int(np.nonzero(m.any(1))[0][0]); size = int(m.any(1).sum())
        paint(a, m, col["face"]); cut = top + size * 0.52 + np.sin(xx / 5.2 + n * 1.3) * 1.6
        cut2 = top + size * 0.8 + np.sin(xx / 4.4 + n) * 1.2
        if not CALM: paint(a, m & (yy < cut), col["top"]); paint(a, m & (yy > cut2), col["foot"])
        d1, d2 = m & ~shift(m, -1, -1), m & ~shift(m, -2, -2); paint(a, d2 & ~shift(m, 0, -2) & m, col["dark"]); paint(a, m & ~shift(m, -2, 0), col["dark"]); paint(a, m & ~shift(m, 0, -1), col["edge"])
        paint(a, m & ~shift(m, 1, 0), col["lit"]); paint(a, m & ~shift(m, 1, 1) & ~(m & ~shift(m, 0, -1)), col["lit"]); paint(a, m & ~shift(m, 0, 1), col["lit"])
    for n, m in enumerate(ms):
        if n in bare or not cap: continue
        s = snowcap(a, m, cap, hang, seed + n * 1.7); paint_snow(a, s, True, allm | side)

CABIN = dict(top="y", face="p", foot="q", lit="s", dark="r", edge="k", side="d", under="M", lip="L")
KEEPER = dict(top="G", face="Y", foot="g", lit="y", dark="V", edge="o", side="O", under="X", lip="L")

# ---- Biscuit -----------------------------------------------------------------------------------------
def fur(a, m, k="a", lit="9", glow="6", dark="A", rl=4, rd=3):
    paint(a, m, k); paint(a, m & ~shift(m, 2, rl), lit); paint(a, m & ~shift(m, 1, 2), glow); paint(a, m & ~shift(m, -2, -rd), dark)

def stripes(a, m, lines, x, y):
    for pts, r0, r1 in lines:
        t = Pen(a.w, a.h).line([(x + px, y + py) for px, py in pts], r0, r1).mask() & m
        was = np.all(a.a == PAL["A"], -1); paint(a, t, "A"); paint(a, t & was, "7")

def biscuit(a, x, y, hang=True):
    """Asleep on her paws, facing us; x, y is her box's corner, her bed line is y + 57. Her tail hangs down (`hang`) or lies round her."""
    P = lambda: Pen(a.w, a.h); bed = y + 57; yy, xx = XY(a)
    def draw_tail(T, r0, r1, bands, tip_from):
        t = P().line(T, r0, r1).mask(0.5); paint(a, grow(t), "#"); fur(a, t, rl=1, rd=1); c = curve(T); n = len(c)
        for q in bands:
            k = int(n * q); cx, cy = c[k]; dx, dy = c[k + 4][0] - c[k - 4][0], c[k + 4][1] - c[k - 4][1]; L = math.hypot(dx, dy); nx, ny = -dy / L * 8, dx / L * 8
            stripes(a, t, [([(cx - nx, cy - ny), (cx + dx / L * 1.5, cy + dy / L * 1.5), (cx + nx, cy + ny)], 1.7, 1.7)], 0, 0)
        e = P().line(c[int(n * tip_from)::12] + [c[-1]], 8, 8).mask() & t; paint(a, e, "y"); paint(a, e & ~shift(t, -1, -1), "r")
    if hang: draw_tail([(x + 98, y + 50), (x + 112, y + 51), (x + 118, y + 61), (x + 116 + TAIL * .5, y + 73), (x + 120 + TAIL * 1.5, y + 82 - TAIL)], 6.4, 5, (.34, .52, .7), .93)
    body = P().oval(x + 70, y + 39 - BREATH / 2, 39, 28 + BREATH / 2).box(x + 40, y + 40, x + 107, y + 58, 9).mask(1.5) & (yy <= bed)
    paint(a, grow(body), "#"); fur(a, body, rl=5, rd=4)
    stripes(a, body, [([(57, 10), (60, 18), (57, 27)], 3, 1), ([(70, 8), (74, 18), (72, 30)], 3.4, 1), ([(84, 11), (89, 20), (89, 30)], 3.4, 1), ([(97, 19), (102, 26), (103, 34)], 3, 1)][1 if CALM else 0:], x, y - BREATH)
    haunch = P().oval(x + 88, y + 48, 19, 14).mask(0.8) & body; line = haunch & ~shift(haunch, 1, 1) & deep(body, 2) & (yy < bed - 1); 
    fur(a, haunch & (yy <= bed), rl=2, rd=2); stripes(a, haunch, [] if CALM else [([(82, 36), (84, 42)], 1.8, .8), ([(91, 36), (94, 42)], 1.8, .8), ([(100, 39), (102, 45)], 1.8, .8)], x, y); paint(a, line, "7")
    foot = P().oval(x + 80, y + 55.5, 10, 4.2).mask() ; paint(a, grow(foot), "#"); paint(a, foot, "y"); paint(a, foot & ~shift(foot, 0, -1), "r")
    if not hang: draw_tail([(x + 101, y + 43), (x + 110, y + 50), (x + 101, y + 56.5), (x + 85, y + 56), (x + 70, y + 54)], 6.2, 4.8, (.34, .52, .7), .92); q = P().oval(x + 98, y + 42, 7, 7).mask() & deep(body, 3); paint(a, q, "a")
    # paws: one tucked, one hanging over the edge
    for pts, r in (([(x + 17, y + 51), (x + 16, y + 56)], 7), ([(x + 43, y + 50), (x + 44, y + 63)], 6.6)):
        p = P().line(pts, r, r - 0.4).mask(0.6); paint(a, grow(p), "#"); fur(a, p, rl=1, rd=1); end = pts[1][1]
        sock = p & (yy > end - 1 + ((xx // 2) % 2)); paint(a, sock, "y"); paint(a, sock & ~shift(p, -1, -1), "r")
        for dx in (-2, 2): a.rect(round(pts[1][0]) + dx, round(end + 3), 1, 3, "k")
    head = P().oval(x + 30, y + 33, 28, 20.5).poly([(x - 1, y + 41), (x + 8, y + 32), (x + 9, y + 45)]).poly([(x + 61, y + 41), (x + 52, y + 32), (x + 51, y + 45)]).mask(0.8)
    ears = [P().poly([(x + 5, y + 27), (x + 5, y + 1), (x + 9, y - 1), (x + 27, y + 14)]).mask(1.2), P().poly([(x + 33, y + 14), (x + 51 + EAR * 2, y - 1 + EAR * 1.5), (x + 55 + EAR * 2, y + 1 + EAR * 1.5), (x + 55, y + 27)]).mask(1.2)]
    skull = head | ears[0] | ears[1]; paint(a, grow(skull), "#")
    for e, pts in zip(ears, ([(8, 20), (8, 6), (19, 14)], [(41, 14), (52 + EAR * 1.7, 6 + EAR * 1.5), (52, 20)])):
        fur(a, e, rl=1, rd=1); inn = P().poly([(x + px, y + py) for px, py in pts]).mask(0.7); paint(a, inn, "P"); paint(a, inn & ~shift(inn, 0, 2), "7")
    fur(a, head, rl=4, rd=3); paint(a, head & ears[0] & (yy < y + 17), "9"); paint(a, head & ears[1] & (yy < y + 17), "9")
    stripes(a, head, [([(30, 11), (30, 21)], 2, .8), ([(22, 12), (24, 20)], 1.9, .7), ([(38, 12), (36, 20)], 1.9, .7), ([(1, 31), (8, 32)], 1.7, .6), ([(59, 31), (52, 32)], 1.7, .6), ([(3, 25), (10, 27)], 1.7, .6), ([(57, 25), (50, 27)], 1.7, .6)][:5 if CALM else 7], x, y)
    muz = P().oval(x + 23.5, y + 42.5, 9, 6.6).oval(x + 36.5, y + 42.5, 9, 6.6).oval(x + 30, y + 47, 8, 5.4).oval(x + 30, y + 35, 4, 8).mask(0.8) & head
    paint(a, muz, "y"); paint(a, muz & ~shift(muz, -1, -2), "q")
    for ex in (16, 44):          # eyes shut: two smiling lids, thick in the middle
        a.map(x + ex - 5, y + 32, ["#.........#", "##.......##", ".##.....##.", "..#######..", "....###...."])
    a.map(x + 26, y + 37, ["8PPPPPPP8", ".8PPPPP8.", "..88888..", "....8....", "....8....", "#...8...#", "##.888.##", ".###.###."])
    a.map(x + 28, y + 37, ["yP"])
    for bx in (7, 47): b = P().oval(x + bx + 3, y + 41, 3.6, 2).mask(); paint(a, b & head, "P")
    for sx, d in () if CALM else ((14, -1), (46, 1)): a.put(x + sx, y + 44, "k"); a.put(x + sx + d * -3, y + 46, "k"); a.put(x + sx + d * -3, y + 42, "k")

# ---- the cabin -----------------------------------------------------------------------------------------
def glow_pane(a, x, y, w, h, cross=True):
    a.rect(x - 2, y - 2, w + 4, h + 4, "x"); a.rect(x - 1, y - 1, w + 2, h + 2, "h"); a.rect(x, y, w, h, "g"); a.rect(x, y, w, h * 2 // 3, "G"); a.rect(x + 1, y + 1, w // 2 - 1, h // 3, "y")
    if cross: a.rect(x + w // 2, y, 1, h, "l"); a.rect(x, y + h // 2, w, 1, "l")

def big_cabin(a, cx, base):
    P = lambda: Pen(a.w, a.h); yy, xx = XY(a); W, wall, gab, ov = 27, 23, 27, 8; eave = base - wall; L, R = cx - W, cx + W
    ch = P().box(cx + 12, eave - 40, cx + 23, eave - 5).mask(); paint(a, grow(ch), "#"); paint(a, ch, "D")
    for j in range(36):
        for i in range(12):
            X, Y = cx + 12 + i, eave - 40 + j; row = j // 5; k = ("n" if j % 9 == 8 else "D") if CALM else "n" if j % 5 == 4 or (i + row * 4) % 7 == 6 else "N" if j % 5 == 0 or (i + row * 4) % 7 == 0 else "D"
            if ch[Y, X]: a.put(X, Y, k if i < 9 or k == "n" else "D" if k == "N" else "n")
    c = P().box(cx + 10, eave - 43, cx + 25, eave - 39).mask(); paint(a, grow(c), "#"); paint(a, c, "D"); paint(a, c & ~shift(c, 0, 1), "N")
    s = P().box(cx + 10, eave - 48, cx + 25, eave - 42, 3).mask(1); paint(a, grow(s), "#"); paint(a, s, "s"); paint(a, s & ~shift(s, -1, -2), "t"); paint(a, s & ~shift(s, 0, -1), "b")
    wallm = P().poly([(L, base), (L, eave), (cx, eave - gab), (R + 1, eave), (R + 1, base)]).mask(); paint(a, grow(wallm), "#")
    for y in range(eave - gab, base):
        j = (y - eave) % 6; row = wallm & (yy == y); paint(a, row, "wwwwwl"[j] if CALM else "hwwwmx"[j])
        for s0 in range(L - 5, R, 17): X = s0 + ((y - eave) // 6 * 11) % 17; [a.put(X + i, y, "m") for i in range(6) if not CALM and j == 2 and wallm[y, X + i]]
    glow = np.full((a.h, a.w), 99.0)
    for gx, gy, r in ((cx - 17, base - 11, 5), (cx + 17, base - 11, 5), (cx, eave - 9, 4)): glow = np.minimum(glow, np.hypot(xx - gx, yy - gy) - r)
    for f, t in (("h", "i"), ("w", "W"), ("m", "M"), ("x", "X")): hit = wallm & (glow < (-99 if CALM else 5)) & np.all(a.a == PAL[f], -1); paint(a, hit, t)
    for j in () if CALM else range(0, wall - 3, 6):
        for X in (L - 2, R + 2): e = P().oval(X + 0.5, eave + j + 3, 3.4, 3).mask(); paint(a, grow(e), "#"); paint(a, e, "c"); paint(a, deep(e, 1), "C"); a.rect(X, eave + j + 2, 1, 2, "d")
    glow_pane(a, cx - 21, base - 16, 9, 9); glow_pane(a, cx + 13, base - 16, 9, 9)
    for X in () if CALM else (cx - 23, cx + 11): a.rect(X, base - 5, 13, 2, "s"); a.rect(X, base - 4, 13, 1, "b")
    o = P().oval(cx + 0.5, eave - 9 + 0.5, 6, 6).mask() & (not CALM); paint(a, o, "x"); q = deep(o, 1); paint(a, q, "g"); paint(a, q & (yy < eave - 8), "G")
    if not CALM: a.rect(cx, eave - 14, 1, 11, "l"); a.rect(cx - 5, eave - 9, 11, 1, "l"); a.rect(cx - 3, eave - 12, 2, 1, "y")
    d = P().box(cx - 6, base - 20, cx + 7, base + 6, 6).mask() & (yy < base); paint(a, grow(d) & (yy < base), "x"); paint(a, d, "f")
    for X in () if CALM else (cx - 3, cx + 1, cx + 4): paint(a, d & (xx == X), "R")
    paint(a, d & ~shift(d, 1, 1) & (yy < base), "F"); a.rect(cx - 3, base - 15, 7, 5, "x"); a.rect(cx - 2, base - 14, 5, 3, "G"); a.rect(cx + 3, base - 7, 2, 2, "G")
    # roof: boards, then a deep quilt of snow
    slope = gab / W; top = eave - gab
    def band(t0, t1, o_): return [(cx + .5, top - t1), (cx + .5 + W + o_, top - t1 + (W + o_) * slope), (cx + .5 + W + o_, top - t0 + (W + o_) * slope), (cx + .5, top - t0), (cx + .5 - W - o_, top - t0 + (W + o_) * slope), (cx + .5 - W - o_, top - t1 + (W + o_) * slope)]
    sh = P().poly(band(-6, 0, ov)).mask() & wallm; a.a[sh] = PAL["x"]
    b = P().poly(band(-3.4, 3, ov)).mask(); paint(a, grow(b), "#"); paint(a, b, "w"); paint(a, b & ~shift(b, 0, -2), "l"); paint(a, b & ~shift(b, 0, 3), "h")
    p = P()
    for sgn in (-1, 1):
        for i in range(0, 90): u = i / 89; q = u * (W + ov + 1); th = 5.6 + 0.8 * math.sin(i / 7 + sgn) - 1.4 * u; X = cx + .5 + sgn * q; p.oval(X, top + q * slope - 5.4, th, th)
        for u in (0.3, 0.55, 0.78, 0.99): q = u * (W + ov); p.oval(cx + .5 + sgn * q, top + q * slope - 1, 3, 3.6)
    s = p.mask(0.8); paint(a, grow(s), "#"); paint(a, s, "s"); right = xx > cx
    paint(a, s & ~shift(s, -1, -5), "T"); paint(a, s & ~shift(s, -1, -3), "t"); paint(a, s & right & ~shift(s, -2, -5), "t"); paint(a, s & ~shift(s, 0, -1), "b"); paint(a, s & right & ~shift(s, -1, -2), "b")

def smoke_big(a, puffs):
    p = Pen(a.w, a.h)
    for x, y, r in puffs: p.oval(x, y, r, r * .92)
    m = p.mask(0.6); paint(a, grow(m), "#"); paint(a, m, "b")
    for x, y, r in puffs: q = Pen(a.w, a.h).oval(x - r * .12, y - r * .16, r * .86, r * .78).mask(); paint(a, q & m, "t")
    for x, y, r in puffs: q = Pen(a.w, a.h).oval(x - r * .24, y - r * .3, r * .62, r * .54).mask(); paint(a, q & m, "s")

def big_pine(a, cx, base, h=60, seed=0):
    """A fir with drooping skirts, snow lying in clumps along each."""
    P = lambda: Pen(a.w, a.h); yy, xx = XY(a); n = 5 if h > 45 else 4; st = .825 / n; a.rect(cx - 2, base - 6, 5, 6, "#"); a.rect(cx - 1, base - 6, 3, 6, "l"); fulls = np.zeros((a.h, a.w), bool); tiers = []
    for t in range(n):
        y0 = base - h + t * h * st - (1 if t else 0); y1 = base - h + (t + 1.75) * h * st * (.93 if n == 4 else 1) + 2; w = h * (.075 + .34 / n * t); pts = [(cx + .5, y0)]
        for i in range(7): u = 1 - i / 3; pts += [(cx + .5 + u * w, y1 - 2.4 * (1 - abs(u)) * 0 - abs(u) * 2.2), (cx + .5 + (u - 1 / 6) * w, y1 - 4 - abs(u) * 2)] if i < 6 else [(cx + .5 + u * w, y1 - abs(u) * 2.2)]
        tiers.append(P().poly(pts).mask(0.35)); fulls |= tiers[-1]
    paint(a, grow(fulls), "#")
    for t in reversed(range(n)):
        m = tiers[t]
        if t < n - 1: sh = shift(m, 1, 2) & fulls & ~m; paint(a, sh, "J")
        paint(a, m, "j"); paint(a, m & (xx < cx - 1 - (yy + seed) % 3), "K"); paint(a, m & ~shift(m, -2, -1) & (xx > cx), "J")
        ys = np.nonzero(m.any(1))[0]; y1 = ys[-1]; w = m[y1 - 3].sum() / 2
        for i, u in enumerate((-.78, -.3, .22, .7) if t else (0,)):
            r = (3.6 if t else 3) * (0.7 + t * .1) * (1 - .12 * ((i + t + seed) % 3)); X = cx + .5 + u * w; Y = y1 - 4.4 - (1 - abs(u)) * 2.4 if t else ys[0] + 3
            c = P().oval(X, Y, r, r * .62).oval(X - r * .5, Y + 1, r * .5, r * .5).mask() & m; paint(a, c, "s"); paint(a, c & ~shift(c, -1, -1), "b" if u > 0 else "t")

def moon(a, cx, cy, r):
    m = Pen(a.w, a.h).oval(cx, cy, r, r).mask(); paint(a, grow(m, 2), "#"); paint(a, m, "U")
    paint(a, m & Pen(a.w, a.h).oval(cx - r * .14, cy - r * .14, r * .9, r * .9).mask(), "u")
    for dx, dy, q in ((-.52, -.38, .17), (.44, -.55, .12), (.62, -.12, .16), (-.66, .12, .1), (-.12, -.72, .08)):
        c = Pen(a.w, a.h).oval(cx + dx * r, cy + dy * r, q * r, q * r * .92).mask() & m; paint(a, c, "U"); paint(a, c & ~shift(c, 1, 1), "v")

def ridge(a, x, y, half):
    """The snow bank everything stands on: it thins out at both ends and stops behind the letters."""
    yy, xx = XY(a); c = curve([(x - half, y + 19), (x - half + 5, y + 12), (x - half + 22, y + 6), (x - half * .6, y + 1), (x - half * .2, y - 1), (x + half * .3, y), (x + half * .7, y + 2), (x + half - 20, y + 7), (x + half - 5, y + 13), (x + half, y + 19)])
    m = Pen(a.w, a.h).poly([*c, (x + half - 12, y + 23), (x - half + 12, y + 23)]).mask(1.5) & (yy < (y + 15 if CALM else a.h)); paint(a, grow(m), "#"); top = np.where(m.any(0), m.argmax(0), 0); d = 6 + 1.6 * np.sin(xx / 9.0) + np.sin(xx / 3.7)
    paint(a, m, "s")
    if not CALM: paint(a, m & (yy > top + d), "T"); paint(a, m & (yy > top + d + 3), "t")
    paint(a, m & ~shift(m, 0, -2), "b")

def layer(a, draw):
    """Draw on a sheet of its own, give the whole thing a second line of outline, lay it down."""
    o = Art(a.w, a.h); draw(o); m = o.mask; rim(o, m); a.blit(o); return m

def scene(a, x, y, half=120, firs=()):
    """Moon, firs, smoke and cabin on their ridge; x is the middle, y the ridge's top."""
    def draw(o):
        moon(o, x - 6, y - 42, 51)
        for dx, dy, h, sd in ((-91, 6, 62, 1), (-107, 13, 42, 2), (105, 12, 50, 0), *firs): big_pine(o, x + dx, y + dy, h, sd)
        smoke_big(o, [(x - 38, y - 73, 3.4), (x - 35, y - 78, 4.8), (x - 29, y - 84, 6.2), (x - 20, y - 90, 7.6), (x - 8, y - 94, 6)])
        ridge(o, x, y, half); big_cabin(o, x - 56, y + 3)
        for j in range(7):      # lamplight on the step
            for i in range(-6 - j, 8 + j):
                if j < 5 and o.mask[y + 4 + j, x - 56 + i]: o.put(x - 56 + i, y + 4 + j, "G" if j < 2 and abs(i) < 7 else "u")
    layer(a, draw)

def lay_biscuit(a, x, y, hang=True):
    """Bed her into the snow, then lay her down with her shadow under her."""
    s = Art(a.w, a.h); yy, xx = XY(a); m = Pen(a.w, a.h).box(x + (10 if CALM else 2), y + 49, x + 111, y + 74, 5).mask() & (yy < y + (67 if CALM else 65) + (1.4 if CALM else 2.4) * np.sin((xx - x) / 3.1 + 2.6) * (0.7 + 0.3 * np.sin(xx / 6.0)) - 5 * np.abs((xx - x - 56) / 55.0) ** 6)
    for q in (1, 2): sh = shift(m, 0, q) & a.mask & ~m; a.a[sh] = (a.a[sh] * np.array([.8, .76, .76, 1])).astype(np.uint8)
    paint(a, m, "s"); paint(a, m & ~shift(m, 0, -3), "T"); paint(a, m & ~shift(m, 0, -2), "t"); paint(a, m & ~shift(m, 0, -1), "b"); rim(a, m)
    o = Art(a.w, a.h); biscuit(o, x, y, hang); b = o.mask; rim(o, b); f = o.mask
    snow = m & ~f; paint(a, snow & shift(f, 0, 3), "t"); paint(a, snow & shift(f, 0, 2), "b")      # her shadow, blue on the snow
    q = (shift(f, 0, 2) | shift(f, -1, 1)) & a.mask & ~f & ~m & (yy > y + 58); a.a[q] = (a.a[q] * np.array([.8, .76, .76, 1])).astype(np.uint8); a.blit(o)

def stacked():
    a = Art(290, 260); cx = 144
    scene(a, cx, 111)
    low = lettering(a.w, a.h, "KEEPER", cx, 226, 42, 3.6); top = lettering(a.w, a.h, "CABIN", cx, 167, 52, 3.6, bow=4)
    draw_letters(a, low, KEEPER, 7, 2.0, 6, 4); draw_letters(a, top, CABIN, 7, 0.4, 7, 4.6, (2, 3, 4))
    lay_biscuit(a, cx - 16, 59)
    return a

def wide():
    a = Art(510, 190); cx = 245
    scene(a, cx, 105, 178, ((-140, 10, 50, 3), (-158, 15, 36, 1), (134, 12, 62, 2), (154, 16, 40, 1)))
    n = lettering(a.w, a.h, "CABIN", 122, 164, 48, 3.6); k = lettering(a.w, a.h, "KEEPER", 362, 164, 48, 3.6)
    draw_letters(a, n, CABIN, 7, 0.4, 7, 4.6); draw_letters(a, k, KEEPER, 7, 2.0, 7, 4.6, (0, 1))
    lay_biscuit(a, cx - 16, 59, False)
    return a

def calm(f):
    def g():
        global CALM
        CALM = True
        try: return f()
        finally: CALM = False
    return g

def plain_scene(a, x, y, half, cab):
    def draw(o): ridge(o, x, y, half); big_cabin(o, x + cab, y + 3)
    layer(a, draw)

@calm
def simple_stacked():
    """Biscuit, the cabin, the name."""
    a = Art(290, 260); cx = 144
    plain_scene(a, cx - 10, 111, 92, -46)
    low = lettering(a.w, a.h, "KEEPER", cx, 222, 42, 3.6); top = lettering(a.w, a.h, "CABIN", cx, 167, 52, 3.6, bow=4)
    draw_letters(a, low, KEEPER, 6, cap=0); draw_letters(a, top, CABIN, 6, 0.4, 7, 3, (2, 3, 4)); lay_biscuit(a, cx - 16, 59); return a

@calm
def simple_wide():
    a = Art(510, 190); cx = 245
    plain_scene(a, cx, 107, 125, -56)
    n = lettering(a.w, a.h, "CABIN", 122, 164, 48, 3.6); k = lettering(a.w, a.h, "KEEPER", 362, 164, 48, 3.6)
    draw_letters(a, n, CABIN, 6, 0.4, 7, 3); draw_letters(a, k, KEEPER, 6, 2.0, 7, 3, (0, 1)); lay_biscuit(a, cx - 16, 59, False); return a

ALL = [("biscuit-simple-stacked", simple_stacked), ("biscuit-simple-wide", simple_wide), ("biscuit-stacked", stacked), ("biscuit-wide", wide)]

# ---- the title's moving parts (ui/biscuit_logo.gd holds the same numbers) ----------------------------------
BOX = (101, 14, 124, 98)      # the part of the logo Biscuit moves in
POSES = [(0, 0), (1, 0), (2, 0), (0, 1), (0, 2)]   # ear, tail: a row each, three breaths across
SMOKE = (40, 52, 24)          # a frame's width and height, how many

def pose(breath, ear, tail):
    global BREATH, EAR, TAIL
    BREATH, EAR, TAIL = breath, ear, tail
    try: return simple_stacked()
    finally: BREATH = EAR = TAIL = 0

def smoke_frame(f):
    """One plume from the chimney's mouth (bottom, 30 across), leaning away from Biscuit: big and small puffs by turns run into each
    other, swell as they climb and thin out to wisps. The strip loops: over it every puff takes the place of the next but one."""
    w, h, n = SMOKE; k = 8; body, lit = Pen(w, h), Pen(w, h)
    for i in range(k):
        u = (i + 2 * f / n) / k
        if u >= 1: continue
        r = (3.2 + 4.6 * min(1, u * 2)) * (1 if i % 2 else .74) * min(1, (1 - u) / .5) ** .8; x = 30 - 18 * u ** 1.2 + 2.6 * math.sin(u * 7.5) + (1.4 if i % 2 else -1.4) * u; y = h + 3 - (h - 5) * u
        if r > .9: body.oval(x, y, r, r * .92); lit.oval(x - r * .28, y - r * .34, r * .62, r * .5)
    a = Art(w, h); m = body.mask(.5); q = lit.mask() & m
    paint(a, m, "t"); paint(a, m & ~shift(m, -1, -2), "b"); paint(a, m & ~shift(m, 0, -1), "Z"); paint(a, q, "s"); rim(a, m); return a.img()

def game():
    out = os.path.join(os.path.dirname(__file__), "../assets/ui/logo"); os.makedirs(out, exist_ok=True)
    first = pose(0, 0, 0); ys, xs = np.nonzero(first.mask); x0, y0 = xs.min() - 2, ys.min() - 2; size = (xs.max() + 3 - x0, ys.max() + 3 - y0)
    cut = lambda a: a.img().crop((x0, y0, x0 + size[0], y0 + size[1]))
    base = cut(first); bx, by, bw, bh = BOX; sheet = Image.new("RGBA", (bw * 3, bh * len(POSES)))
    base.paste((0, 0, 0, 0), (bx, by, bx + bw, by + bh))
    for row, (ear, tail) in enumerate(POSES):
        for breath in range(3):
            im = cut(pose(breath, ear, tail)); sheet.paste(im.crop((bx, by, bx + bw, by + bh)), (breath * bw, row * bh))
            im.paste((0, 0, 0, 0), (bx, by, bx + bw, by + bh)); assert im.tobytes() == base.tobytes(), "Biscuit moves outside BOX"
    base.save(out + "/logo.png"); sheet.save(out + "/biscuit.png"); smoke(out); print("logo", *map(int, size))

def smoke(out):
    w, h, n = SMOKE; strip = Image.new("RGBA", (w * n, h))
    for f in range(n): strip.paste(smoke_frame(f), (f * w, 0))
    strip.save(out + "/smoke.png")

if __name__ == "__main__":
    if len(sys.argv) < 2: game()
    for name, f in ALL if len(sys.argv) > 1 else ():
        a = f().crop(2); a.img().save(f"{sys.argv[1]}/{name}.png"); a.img(8).save(f"{sys.argv[1]}/{name}@8x.png"); print(name, a.w, a.h)
