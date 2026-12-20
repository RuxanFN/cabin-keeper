"""Find the painted eyes and smile on each Tripo head render (tools/tripo_faces.tscn) and write data/tripo_faces.gd.
   python find_faces.py <renders dir> <out .gd>
Eyes: the pair of dark, solid, roundish blobs level with each other and mirrored about the nose (a brow is long, glasses
are rings, hair is big). Smile: the lowest long dark mark centred under them (a moustache sits above it)."""
import sys, os
import numpy as np
from PIL import Image

PX, SIZE, UP = 600, 0.75, 0.2
NO_FACE = {'snowman'}   # coal and a carrot: no lids or talking mouth
M = PX / SIZE   # pixels per metre


def blobs(mask):
    lab = np.zeros(mask.shape, np.int32)
    out = []
    h, w = mask.shape
    n = 0
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n += 1
        st = [(y0, x0)]
        lab[y0, x0] = n
        ys, xs = [], []
        while st:
            y, x = st.pop()
            ys.append(y); xs.append(x)
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n
                    st.append((yy, xx))
        ys, xs = np.array(ys), np.array(xs)
        bw, bh = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
        out.append(dict(n=n, a=len(ys), cx=(xs.max() + xs.min()) / 2, cy=(ys.max() + ys.min()) / 2, w=bw, h=bh,
                        fill=len(ys) / (bw * bh), x0=xs.min(), x1=xs.max(), y0=ys.min(), y1=ys.max()))
    return out


def face(img):
    a = np.asarray(img.convert('RGB')).astype(np.float32)
    bg = (a[..., 0] > 200) & (a[..., 1] < 60) & (a[..., 2] > 200)
    lum = a @ np.array([.299, .587, .114])
    for lim in (55, 75, 95):   # the darkest marks first; looser for brown eyes
        bl = [b for b in blobs((lum < lim) & ~bg) if 40 < b['a'] < 4000 and .55 < b['h'] / b['w'] < 2.2 and b['fill'] > .55]
        best = None
        for i, l in enumerate(bl):
            for r in bl[i + 1:]:
                sep = abs(l['cx'] - r['cx'])
                if abs(l['cy'] - r['cy']) < 12 and abs(l['cx'] + r['cx'] - PX) < 30 and 40 < sep < 260 \
                        and .5 < l['a'] / r['a'] < 2:
                    sc = l['a'] + r['a'] - 4 * abs(l['cy'] - r['cy'])
                    if best is None or sc > best[0]:
                        best = (sc, l, r)
        if best:
            break
    if not best:
        return None
    _, l, r = best
    eyes = sorted([l, r], key=lambda b: -b['cx'])   # +x first (the left eye: the figure's own left is screen right)
    sep = abs(l['cx'] - r['cx'])
    ey = (l['cy'] + r['cy']) / 2
    # skin: a ring just outside each eye, not dark, not background
    yy, xx = np.mgrid[:PX, :PX]
    ring = np.zeros((PX, PX), bool)
    for e in eyes:
        d = np.hypot(xx - e['cx'], (yy - e['cy']) * e['w'] / e['h'])
        ring |= (d > e['w'] * .75) & (d < e['w'] * 1.1)
    ring &= ~bg & (lum > 90)
    skin = np.median(a[ring], 0) if ring.sum() > 20 else np.array([230, 180, 150])
    # the smile
    mo = [b for b in blobs((lum < 115) & ~bg) if abs(b['cx'] - PX / 2) < sep * .35 and b['cy'] > ey + sep * .3
          and b['cy'] < ey + sep * 1.6 and b['w'] > b['h'] * 1.4 and b['w'] < sep * 1.2 and b['a'] > 15]
    if mo:
        m = max(mo, key=lambda b: b['cy'])
        mouth = (m['cx'], m['cy'], max(m['w'], sep * .3), max(m['h'], 4))
    else:
        mouth = (PX / 2, ey + sep * .75, sep * .45, sep * .1)
    # what is around the smile (skin, or a beard): the patch that hides it while the mouth is open
    d = np.hypot((xx - mouth[0]) / (mouth[2] * .5 + 1), (yy - mouth[1]) / (mouth[3] * .5 + 1))
    near = (d > 1.25) & (d < 1.8) & ~bg & (lum > 90)
    around = np.median(a[near], 0) if near.sum() > 20 else skin
    return eyes, mouth, skin, around


def to_m(px, py, hy):
    return (px - PX / 2) / M, hy + UP - (py - PX / 2) / M


def main():
    d, out = sys.argv[1], sys.argv[2]
    heads = dict(l.split('\t') for l in open(os.path.join(d, 'heads.txt')).read().split('\n') if l)
    rows = []
    for k in sorted(heads):
        if k in NO_FACE:
            continue
        hy = float(heads[k])
        f = face(Image.open(os.path.join(d, k + '.png')))
        if f is None:
            print('no face', k)
            continue
        eyes, mouth, skin, around = f
        es = []
        for e in eyes:
            x, y = to_m(e['cx'], e['cy'], hy)
            es.append('[%.4f, %.4f, %.4f, %.4f]' % (x, y, e['w'] / M, e['h'] / M))
        mx, my = to_m(mouth[0], mouth[1], hy)
        rows.append('\t"%s": {"eyes": [%s], "mouth": [%.4f, %.4f, %.4f, %.4f], "skin": Color(%.3f, %.3f, %.3f), '
                    '"around": Color(%.3f, %.3f, %.3f)},'
                    % (k, ', '.join(es), mx, my, mouth[2] / M, mouth[3] / M, *[c / 255 for c in skin], *[c / 255 for c in around]))
        print(k, 'eyes', es, 'mouth %.3f %.3f' % (mx, my))
    open(out, 'w', encoding='utf8').write(
        '## The painted faces of the Tripo people (person space, metres): each eye [x, y, w, h], the smile [x, y, w, h], the skin\n'
        '## colour by the eyes, the colour around the smile. Found by tools/tripo/find_faces.py in tools/tripo_faces.tscn renders; rerun both after a stage3\n'
        '## or stage2 change (see README, "Tripo people").\nconst FACES := {\n' + '\n'.join(rows) + '\n}\n')


main()
