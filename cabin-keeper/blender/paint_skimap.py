"""
The ski hill's painted trail map, step 2 of 2: paints build_skimap.py's plates into godot/assets/models/ski_map.png, as a resort's old poster.
    python paint_skimap.py <plates dir> <out.png>
Needs numpy, scipy and Pillow. The three cards sit under build_skihill.py's Mark_* rings: x -.58, 0, .58, z .24 on a board 1.84 by 1.14 m.
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); D, OUT = sys.argv[1:3]
W, H = 4096, 2538; PX = W / 1.84
CREAM, INK, RED, TEAL, GOLD, PAPER = (243, 231, 203), (58, 40, 34), (178, 58, 44), (38, 92, 108), (214, 154, 62), (232, 217, 184)
def font(n, size): return ImageFont.truetype(os.path.join(HERE, 'fonts', n + '-Regular.ttf'), size)
def paint(a, r, q=8):   # Kuwahara in eight soft sectors: flat dabs with clean edges, as gouache lies
    a = a.astype('float32')
    n = np.arange(-r, r + 1); x, y = np.meshgrid(n, n); g = np.exp(-(x * x + y * y) / (2 * (r * .5) ** 2)); t = np.arctan2(y, x); num = 0; den = 0; S = a.shape[:2]
    pad = np.pad(a, ((r, r), (r, r), (0, 0)), 'reflect'); full = tuple(s + 2 * r for s in S); F = np.fft.rfft2(pad, axes=(0, 1)); F2 = np.fft.rfft2(pad * pad, axes=(0, 1))
    for i in range(8):
        c = np.cos(t - i * math.pi / 4); k = g * np.clip(c - .55, 0, None); k[r, r] = g[r, r] * .3; k /= k.sum(); K = np.zeros(full, 'float32'); K[:2 * r + 1, :2 * r + 1] = k; K = np.roll(K, (-r, -r), (0, 1)); fk = np.fft.rfft2(K)[..., None]
        m = np.fft.irfft2(F * fk, s=full, axes=(0, 1))[r:-r, r:-r]; v = np.clip(np.fft.irfft2(F2 * fk, s=full, axes=(0, 1))[r:-r, r:-r] - m * m, 0, None).sum(-1, keepdims=True); w = 1 / (1e-4 + v * 60) ** (q / 2); num = num + m * w; den = den + w
    return num / den
def noise(h, w, cell, seed):
    r = np.random.default_rng(seed); g = r.standard_normal((h // cell + 4, w // cell + 4)); return nd.zoom(g, cell, order=3)[:h, :w]
def grade(a):   # warmer lights, bluer shade, a little more colour: poster inks
    l = a.mean(-1, keepdims=True); a = l + (a - l) * 1.45; a = np.clip((a - .5) * 1.10 + .5, 0, 1); lo, hi = np.array([.10, .20, .33]), np.array([1.0, .965, .88]); return np.clip(lo * .34 * (1 - l) ** 2 + a * (hi * l + (1 - l)), 0, 1)
def load(n): return Image.open(os.path.join(D, n))
hill = paint(np.asarray(load('hill.png').convert('RGB'), float) / 255, 5); hill = paint(hill, 3); im = Image.fromarray((grade(hill) * 255).astype('uint8')).resize((W, H), Image.LANCZOS)
J = json.load(open(os.path.join(D, 'hill.json'))); K = W / J['size'][0]; S = 2   # drawn twice as large, then brought down: smooth edges
over = Image.new('RGBA', (W * S, H * S), (0, 0, 0, 0)); d = ImageDraw.Draw(over); sc = lambda P: [(x * K * S, y * K * S) for x, y in P]
def stroke(P, w, col):
    d.line(P, fill=col, width=int(w), joint='curve'); [d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=col) for x, y in (P[0], P[-1])]
run = np.array(sc(J['run'])); run = np.stack([nd.gaussian_filter1d(run[:, i], 2.0, mode='nearest') for i in (0, 1)], 1); P = [tuple(p) for p in run]
stroke(P, 50, CREAM + (235,)); stroke(P, 27, TEAL + (255,))
L = np.r_[0, np.cumsum(np.hypot(*np.diff(run, axis=0).T))]
for f in (.16, .40, .64, .86):   # arrows down it
    i = int(np.searchsorted(L, f * L[-1])); a = run[min(i + 3, len(run) - 1)] - run[i - 3]; a /= np.hypot(*a); n = np.array([-a[1], a[0]]); c = run[i]; d.polygon([tuple(c + a * 46), tuple(c - a * 30 + n * 44), tuple(c - a * 12), tuple(c - a * 30 - n * 44)], fill=CREAM + (255,), outline=TEAL + (255,), width=8)
lift = sc(J['lift']); a, b = np.array(lift[0]), np.array(lift[-1]); a = a + (b - a) * .11; stroke([tuple(a), tuple(b)], 17, CREAM + (215,)); stroke([tuple(a), tuple(b)], 8, RED + (255,))
def plaque(x, y, t, col, size=62, lead=None):   # a name on a little painted board, a line to its place
    f = font('Bungee', size * S); x, y = x * S, y * S; w = d.textlength(t, font=f) / 2 + 34 * S; h = size * S * .78
    if lead: d.line([(x, y), (lead[0] * S, lead[1] * S)], fill=INK + (255,), width=5 * S); r = 9 * S; d.ellipse((lead[0] * S - r, lead[1] * S - r, lead[0] * S + r, lead[1] * S + r), fill=INK + (255,))
    d.rounded_rectangle((x - w, y - h, x + w, y + h), 16 * S, fill=INK + (255,)); d.rounded_rectangle((x - w + 5 * S, y - h + 5 * S, x + w - 5 * S, y + h - 5 * S), 12 * S, fill=col + (255,)); d.rounded_rectangle((x - w + 12 * S, y - h + 12 * S, x + w - 12 * S, y + h - 12 * S), 8 * S, outline=CREAM + (255,), width=3 * S); d.text((x, y), t, font=f, fill=CREAM + (255,), anchor='mm')
at = lambda n: (J[n][0] * K, J[n][1] * K); q = at('lodge'); plaque(q[0] + 470, q[1] - 60, 'LODGE', GOLD, lead=q); q = at('lookout'); plaque(q[0] + 520, q[1] - 40, 'LOOKOUT', TEAL, lead=q); m = (a + b) / 2 / S; plaque(m[0] + 420, m[1] - 60, 'LIFT', RED, lead=(m[0], m[1])); i = int(len(run) * .60); i += int(np.argmin(run[i:int(len(run) * .92), 0])); r = run[i] / S; plaque(r[0] - 480, r[1] - 40, 'SKI RUN', TEAL, lead=tuple(r))
# the title on a ribbon
f = font('Ultra', 190 * S); t = 'SKI HILL TRAILS'; w = d.textlength(t, font=f) / 2 + 130 * S; cx, cy, h = W * S / 2, 205 * S, 135 * S
for g in (-1, 1): d.polygon([(cx + g * (w - 60 * S), cy - h + 46 * S), (cx + g * (w + 190 * S), cy - h + 46 * S), (cx + g * (w + 110 * S), cy + 46 * S), (cx + g * (w + 190 * S), cy + h + 46 * S), (cx + g * (w - 60 * S), cy + h + 46 * S)], fill=(128, 38, 30, 255), outline=INK + (255,), width=6 * S); d.polygon([(cx + g * w, cy + h), (cx + g * (w - 60 * S), cy + h), (cx + g * (w - 60 * S), cy + h + 46 * S)], fill=INK + (255,))
d.rectangle((cx - w, cy - h, cx + w, cy + h), fill=RED + (255,), outline=INK + (255,), width=6 * S); [d.line([(cx - w + 20 * S, cy + g * (h - 24 * S)), (cx + w - 20 * S, cy + g * (h - 24 * S))], fill=CREAM + (255,), width=5 * S) for g in (-1, 1)]; d.text((cx + 7 * S, cy + 8 * S), t, font=f, fill=INK + (255,), anchor='mm'); d.text((cx, cy), t, font=f, fill=CREAM + (255,), anchor='mm')
over = over.resize((W, H), Image.LANCZOS); sh = Image.new('RGBA', (W, H)); sh.putalpha(over.getchannel('A').filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * .38))); im = im.convert('RGBA'); im.alpha_composite(sh, (0, 0)); im.alpha_composite(over)
def sheet(w, h, edge, seed):   # a card's torn-soft edge
    y, x = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) + edge * noise(h, w, 24, seed) * .5; return Image.fromarray((np.clip((e - 6) / 2, 0, 1) * 255).astype('uint8'))
for i, (n, t, sky) in enumerate((('garage', 'GARAGE', (233, 178, 112)), ('mine', 'MINE', (126, 168, 186)), ('bait', 'BAIT SHOP', (204, 196, 164)))):   # a postcard of each place
    cw, ch = int(.47 * PX), int(.335 * PX); c = Image.new('RGBA', (cw, ch), CREAM + (255,)); e = ImageDraw.Draw(c); m = 26; pw, ph = cw - 2 * m, int(ch * .765); y = np.linspace(0, 1, ph)[:, None, None]; x = np.linspace(0, 1, pw)[None, :, None]
    bg = (np.array(sky) * (1 - y * .0) * (1 - y) + np.array(CREAM) * y) / 255; bg = np.repeat(bg, pw, 1); far = .50 + .16 * np.abs(((x * 2.3 + .17 * i) % 1) * 2 - 1) + .02 * noise(1, pw, 30, i)[..., None]; bg = np.where(y > 1.12 - far, np.array([.55, .66, .74]) + .25 * (y - .4), bg); land = .80 + .03 * np.sin(x * 7 + i * 2); bg = np.where(y > land, np.array([.95, .96, .97]) - .10 * (y - land) / .2, bg)
    v = np.asarray(load(n + '.png').convert('RGBA'), float) / 255; A = v[..., 3] > .02; ys, xs = np.where(A); v = v[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; s = min(ph * .90 / v.shape[0], pw * .84 / v.shape[1]); v = Image.fromarray((v * 255).astype('uint8')).resize((int(v.shape[1] * s), int(v.shape[0] * s)), Image.LANCZOS)
    p = Image.fromarray((np.clip(bg, 0, 1) * 255).astype('uint8')).convert('RGBA'); px, py = (pw - v.width) // 2, int(ph * .95) - v.height; dk = Image.new('RGBA', p.size); ImageDraw.Draw(dk).ellipse((px - 10, py + v.height - 46, px + v.width + 40, py + v.height + 22), fill=(60, 84, 110, 120)); p.alpha_composite(dk.filter(ImageFilter.GaussianBlur(14))); p.alpha_composite(v, (px, py))
    p = Image.fromarray((grade(paint(np.asarray(p.convert('RGB'), float) / 255, 3)) * 255).astype('uint8')); c.paste(p, (m, m)); e.rectangle((m, m, m + pw - 1, m + ph - 1), outline=INK, width=5); e.text((cw / 2, m + ph + (ch - m - ph) / 2), t, font=font('Bungee', 92), fill=RED, anchor='mm')
    c.putalpha(sheet(cw, ch, 3, i)); c = c.rotate((1.6, -1.0, 1.3)[i], Image.BICUBIC, expand=True); X, Y = int(W / 2 + (i - 1) * .58 * PX - c.width / 2), int(H - .222 * PX - c.height / 2); s_ = Image.new('RGBA', (W, H)); s_.paste((30, 40, 60, 150), (X + 10, Y + 14), c.getchannel('A')); im.alpha_composite(s_.filter(ImageFilter.GaussianBlur(14))); im.alpha_composite(c, (X, Y))
    b = ImageDraw.Draw(im); b.ellipse((X + c.width / 2 - 17, Y + 12, X + c.width / 2 + 17, Y + 46), fill=(96, 70, 38), outline=INK, width=4); b.ellipse((X + c.width / 2 - 8, Y + 17, X + c.width / 2 + 2, Y + 27), fill=(214, 176, 104))
# the sheet it is printed on: a border, a grain, folds, a stain, rubbed corners
b = ImageDraw.Draw(im); M = 34; y, x = np.mgrid[0:H, 0:W]; e = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y)); a = np.asarray(im.convert('RGB'), float) / 255; pap = np.array(PAPER) / 255
k = np.clip((M + 22 - e) / 2, 0, 1)[..., None]; a = a * (1 - k) + pap * k; k = (np.abs(e - M - 24) < 5)[..., None]; a = np.where(k, np.array(INK) / 255, a); k = (np.abs(e - M - 4) < 3)[..., None]; a = np.where(k, np.array(RED) / 255, a)
g = noise(H, W, 3, 1) * .014 + noise(H, W, 9, 2) * .010; a = a * (1 + g[..., None]); a = a * (.93 + .07 * np.array([1, .97, .86])) + .07 * pap * .5
fold = 0
for ax, at_ in ((x, W / 4), (x, W / 2), (x, W * 3 / 4), (y, H / 2)): u = ax - at_ + 2.2 * noise(H, W, 90, int(at_)); fold = fold + np.exp(-(u / 3) ** 2) * .30 * np.clip(.6 + noise(H, W, 40, 7) * .6, 0, 1); a = a * (1 - .10 * np.exp(-np.abs(u) / 26) * (u > 0))[..., None]
a = a * (1 - fold[..., None]) + pap * fold[..., None]; age = np.clip(1 - e / 420, 0, 1) ** 2 * (.5 + .25 * noise(H, W, 160, 5)); a = a * (1 - .22 * np.clip(age, 0, 1)[..., None] * np.array([.35, .7, 1.1]))
Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8')).save(OUT); print('MAP OK', W, H)
