"""The wagon's broken windshield, drawn once: `python godot/tools/bake_windshield.py` writes
godot/assets/car/windshield_crack_{1,2,3}.png (a stone chip, a few long cracks, a real break), read by
shaders/windshield_crack.gdshader. The same break grows from picture to picture.
R the crack line, G crushed glass and the broken faces seen through the pane, BA how those faces tilt (0.5 flat).
Laminated glass: a crushed pit, cracks that wander, fork at shallow angles and die out. Never rings: those read as a web."""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1.28, 0.577            # the pane, m (car_parts.gd _glass)
OUT_W = 2048
SS = 2                        # drawn this much bigger, then shrunk
PX = OUT_W * SS / W           # pixels a metre
AT = (0.80, 0.215)            # the stone, m from the pane's lower left: low on the passenger's side
CLEAR = 0.50                  # nothing further left than this: the driver looks through there
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'car')
STEP = 0.0035                 # m


def px(p):
    return (p[0] * PX, (H - p[1]) * PX)


def inside(p):
    return CLEAR + .012 < p[0] < W and 0 < p[1] < H


def walk(rng, p, ang, length, wide, stage, out, depth=0):
    """One crack: a lazy bend with small kinks, thinning to nothing, now and then forking."""
    pts, bend, gone, first = [p], rng.gauss(0, .6), 0., ang
    while gone < length and inside(p):
        bend += rng.gauss(0, 1.1) - bend * .06
        ang += bend * STEP * .75 - (ang - first) * .012      # it wanders, but never turns back on itself
        if rng.random() < .05:
            ang += rng.gauss(0, .16)          # a kink
        p = (p[0] + math.cos(ang) * STEP, p[1] + math.sin(ang) * STEP)
        pts.append(p); gone += STEP
        if depth < 2 and gone > .02 and rng.random() < (.028 if depth == 0 else .014):
            walk(rng, p, ang + rng.choice((-1, 1)) * rng.uniform(.3, .75), (length - gone) * rng.uniform(.2, .6), wide * .7, stage, out, depth + 1)
    out.append((pts, wide, stage, inside(p), rng.randrange(1 << 30)))


def cracks():
    rng = random.Random(41)
    out = []
    # the long ones: uneven angles and lengths. (degrees, m, stage it first shows at)
    for deg, length, stage in ((158, .37, 2), (63, .5, 2), (-14, .4, 2), (112, .3, 3), (31, .42, 3), (196, .27, 3), (87, .2, 3), (-62, .3, 3), (232, .2, 3), (139, .16, 3)):
        a = math.radians(deg); r = rng.uniform(.004, .009)
        walk(rng, (AT[0] + math.cos(a) * r, AT[1] + math.sin(a) * r), a, length, rng.uniform(.0012, .0018), stage, out)
    # hairs round the pit, bunched, never evenly spread
    for stage, n, far in ((1, 7, .014), (2, 9, .03), (3, 22, .06)):
        for _ in range(n):
            a = rng.uniform(0, math.tau); r = rng.uniform(.002, .007)
            walk(rng, (AT[0] + math.cos(a) * r, AT[1] + math.sin(a) * r), a + rng.gauss(0, .25), far * rng.uniform(.35, 1.), rng.uniform(.0005, .0008), stage, out, 1)
    return out


def draw(stage, lines):
    size = (OUT_W * SS, round(OUT_W * H / W) * SS)
    line, crush = Image.new('L', size, 0), Image.new('L', size, 0)
    tx, ty = Image.new('L', size, 128), Image.new('L', size, 128)
    dl, dc, dx, dy = (ImageDraw.Draw(i) for i in (line, crush, tx, ty))

    def face(pts, bright, tilt):
        q = [px(p) for p in pts]
        dc.polygon(q, fill=int(bright * 255)); dx.polygon(q, fill=int(128 + 127 * tilt[0])); dy.polygon(q, fill=int(128 + 127 * tilt[1]))

    for pts, wide, first, ran_out, seed in lines:
        if first > stage or len(pts) < 3:
            continue
        rng = random.Random(seed); n = len(pts) - 1
        # the broken face behind the line: glass is thick, so a slanting crack shows as a ribbon that catches light in stretches
        side = rng.choice((-1, 1)); deep = rng.uniform(1.4, 3.6) * wide; i = 0
        while i < n:
            j = min(n, i + rng.randint(3, 14))
            a, b = pts[i], pts[j]; dxy = (b[0] - a[0], b[1] - a[1]); ln = math.hypot(*dxy) or 1.
            nrm = (-dxy[1] / ln * side, dxy[0] / ln * side); g = deep * (1 - i / n * .8) * rng.uniform(.5, 1.2)
            h = deep * (1 - j / n * .8) * rng.uniform(.5, 1.2)
            face(pts[i:j + 1] + [(b[0] + nrm[0] * h, b[1] + nrm[1] * h), (a[0] + nrm[0] * g, a[1] + nrm[1] * g)],
                 rng.uniform(.2, .75), (nrm[0] * rng.uniform(.3, .9), nrm[1] * rng.uniform(.3, .9)))
            i = j
        for i in range(n):
            t = i / n
            w = wide * ((1 - t) ** .6 if ran_out else 1 - t * .45)
            lum = .95 - .35 * t - .25 * (rng.random() < .15)
            dl.line([px(pts[i]), px(pts[i + 1])], fill=int(255 * lum), width=max(1, round(w * PX)))

    # the pit: glass crushed to splinters, thickest in the middle
    rng = random.Random(5); R = (.008, .014, .027)[stage - 1]
    for _ in range((220, 600, 2100)[stage - 1]):
        a, r = rng.uniform(0, math.tau), abs(rng.gauss(0, R * .55))
        r *= 1 + .45 * math.sin(a * 3 + 1.1) + .25 * math.sin(a * 5 + .4)      # ragged, not a disc
        c = (AT[0] + math.cos(a) * r, AT[1] + math.sin(a) * r); s = rng.uniform(.0006, .0024); turn = rng.uniform(0, math.tau)
        tri = [(c[0] + math.cos(turn + k) * s * rng.uniform(.5, 1.3), c[1] + math.sin(turn + k) * s * rng.uniform(.5, 1.3)) for k in (0, 2.0, 4.1)]
        face(tri, max(.25, 1 - r / (R * 2.2)) * rng.uniform(.5, 1.), (rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if rng.random() < .4:
            dl.line([px(tri[0]), px(tri[1])], fill=rng.randint(130, 255), width=2)
    small = (size[0] // SS, size[1] // SS)
    chans = [i.filter(ImageFilter.GaussianBlur(.6)).resize(small, Image.LANCZOS) for i in (line, crush, tx, ty)]
    Image.merge('RGBA', chans).save(os.path.join(OUT, f'windshield_crack_{stage}.png'))
    return np.asarray(chans[0])


os.makedirs(OUT, exist_ok=True)
LINES = cracks()
for s in (1, 2, 3):
    got = draw(s, LINES)
    assert got[:, :int(CLEAR / W * OUT_W) - 4].max() == 0, 'a crack reached the driver\'s side'
    print('stage', s, 'covers %.2f%%' % (100 * (got > 60).mean()))
