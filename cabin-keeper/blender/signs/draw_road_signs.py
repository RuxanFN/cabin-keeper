"""
Draws the road signs: the picture and the outline of each board, like draw_signs.py does for the shops (same helpers, same finish).
Every fingerboard is drawn twice, pointing right (<key>) and left (<key>_l): the words stay readable, the board turns round.
    python signs/draw_road_signs.py signs/road [key ...]
build_road_signs.py makes the models from them.
"""
import sys, os, json, math, random
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import draw_signs as ds
from draw_signs import T, P, C, E, R, G, poly, leaf, smooth
D = ds.D; D.clear()
ds.FONTS = 'Ribeye&family=Caprasimo&family=Rye&family=Lobster&family=Holtwood+One+SC&family=Patua+One&family=Alfa+Slab+One&family=Overpass:wght@800&family=Bree+Serif&family=Josefin+Sans:wght@700&family=Chango'
CR, GOLD = '#F6EBD2', '#E9B949'


def board(key, W, H, shape, words):
    """shape: the drawing pointing right. words(x): the lettering, x turns a place along the board round for the other side."""
    D[key] = (W, H, shape + words(lambda x: x))
    D[key + '_l'] = (W, H, G(f'translate({W} 0) scale(-1 1)', shape) + words(lambda x: W - x))
def rounded(p, r):   # a polygon with round corners
    o = []
    for i, b in enumerate(p):
        a_, c = p[i - 1], p[(i + 1) % len(p)]; f = lambda q: (b[0] + (q[0] - b[0]) * r / math.dist(b, q), b[1] + (q[1] - b[1]) * r / math.dist(b, q))
        u, v = f(a_), f(c); o.append(f'{"M" if not i else "L"}{u[0]:.1f},{u[1]:.1f} Q{b[0]:.1f},{b[1]:.1f} {v[0]:.1f},{v[1]:.1f}')
    return ' '.join(o) + 'Z'
def arrow(x0, y0, x1, y1, tip, r=46): return rounded([(x0, y0), (x1, y0), (tip, (y0 + y1) / 2), (x1, y1), (x0, y1)], r)   # a board with round corners and a blunt point on the right
def grain(q, x0, x1, y0, y1, step=30, seed=1, op=.35):
    r = random.Random(seed)
    return ''.join(P(f'M{x0},{y} C{x0 + (x1 - x0) * .3:.0f},{y + r.randint(-26, 26)} {x0 + (x1 - x0) * .6:.0f},{y + r.randint(-26, 26)} {x1},{y + r.randint(-14, 14)}', 'none', q, r.choice([3, 4, 6]), f'opacity="{op}"') for y in range(y0, y1, step))
def clip(i, d, s): return f'<defs><clipPath id="{i}"><path d="{d}"/></clipPath></defs><g clip-path="url(#{i})">{s}</g>'
def pine(x, y, h, q, lite, snow):   # three skirts, the lit side paler, a little snow lying on each
    o = R(x - h * .035, y - h * .1, h * .07, h * .12, '#5A3A26')
    for t, b, w in ((.42, .06, .33), (.70, .32, .26), (1.0, .58, .18)):
        ty, by, ww = y - h * t, y - h * b, h * w
        o += P(f'M{x},{ty} L{x + ww},{by} Q{x + ww * .5},{by + h * .045} {x},{by} Q{x - ww * .5},{by + h * .045} {x - ww},{by}Z', q, q, 10)
        o += P(f'M{x},{ty} L{x - ww},{by} Q{x - ww * .6},{by + h * .03} {x - ww * .35},{by - h * .01}Z', lite)
        o += P(f'M{x},{ty} L{x + ww * .45},{ty + (by - ty) * .45} Q{x + ww * .2},{ty + (by - ty) * .40} {x + ww * .06},{ty + (by - ty) * .56} Q{x - ww * .12},{ty + (by - ty) * .40} {x - ww * .45},{ty + (by - ty) * .45}Z', snow, snow, 6)
    return o
def peaks(pts, base, q, shade, snow, k=.36):   # a row of summits: (x, y, half width)
    o = ''
    for x, y, w in pts:
        h = base - y; o += P(f'M{x - w},{base} L{x},{y} L{x + w},{base}Z', q, q, 12) + P(f'M{x},{y} L{x + w},{base} L{x + w * .10},{base} L{x - w * .06},{y + h * .5}Z', shade)
        c = lambda f, s: (x + s * w * f, y + h * f)
        a, b = c(k, -1), c(k * .92, 1)
        o += P(f'M{x},{y} L{b[0]:.0f},{b[1]:.0f} L{x + w * .17:.0f},{y + h * k * .72:.0f} L{x + w * .05:.0f},{y + h * k * 1.12:.0f} L{x - w * .10:.0f},{y + h * k * .74:.0f} L{x - w * .2:.0f},{y + h * k * 1.05:.0f} L{a[0]:.0f},{a[1]:.0f}Z', snow, snow, 8)
    return o


# ---------------------------------------------------------------- each place its own board
# the carnival: a fairground arrow, its frame a run of bulbs, the big wheel standing behind it
a = arrow(60, 60, 1640, 560, 2080, 60); inner = arrow(118, 118, 1622, 502, 1962, 36)
stripes = ''.join(P(f'M{x},0 l92,0 l-150,700 l-92,0Z', '#C8433A') for x in range(60, 2300, 184))
board('carnival', 2140, 620, P(a, '#7A1B1E', '#7A1B1E', 18) + P(a, GOLD) + clip('cv', inner, R(0, 0, 2140, 620, '#A92A2A') + stripes) + P(inner, 'none', '#7A1B1E', 12),
      lambda X: T(X(960), 402, 'Carnival', 'Ribeye', 330, '#FFF1CF', 1340, (14, '#5E1216'), (22, '#5E1216'), ls=6))
def ring(n, r, f): return ''.join(f(i, 500 + r * math.cos(i * math.tau / n - math.pi / 2), 500 + r * math.sin(i * math.tau / n - math.pi / 2)) for i in range(n))
cars = ['#D8483C', '#E9B949', '#3E9C92', '#F6EBD2', '#5B7FC0', '#E58A3C']
D['carnival_wheel'] = (1000, 1000, ring(12, 410, lambda i, x, y: P(f'M{x - 52},{y - 4} L{x + 52},{y - 4} Q{x + 48},{y + 66} {x},{y + 66} Q{x - 48},{y + 66} {x - 52},{y - 4}Z', cars[i % 6], '#1B2547', 10) + P(f'M{x - 62},{y - 4} Q{x},{y - 74} {x + 62},{y - 4}Z', '#F6EBD2' if cars[i % 6] != '#F6EBD2' else '#D8483C', '#1B2547', 10))
    + C(500, 500, 392, '#1B2547') + C(500, 500, 352, '#26356A', GOLD, 16) + ring(12, 350, lambda i, x, y: P(f'M500,500 L{x:.0f},{y:.0f}', 'none', GOLD, 13)) + C(500, 500, 205, 'none', GOLD, 11) + C(500, 500, 70, '#D8483C', GOLD, 16)
    + ring(12, 410, lambda i, x, y: C(x, y - 8, 13, '#FFE9A8')))

# Pine Hollow: a green trail board, its trees behind it
a = arrow(50, 50, 1700, 560, 2070, 54); inner = arrow(98, 98, 1686, 512, 1976, 34)
board('pine', 2120, 610, P(a, '#17352B', '#17352B', 16) + P(a, '#2A5A46') + clip('pn', a, grain('#1E4636', 50, 2080, 80, 560, 30, 4, .6)) + P(inner, 'none', '#E3CC98', 11),
      lambda X: T(X(940), 330, 'Pine Hollow', 'Caprasimo', 250, CR, 1480, (8, '#12291F')) + T(X(940), 455, 'Ski hill and cabins', 'Caprasimo', 100, '#EFC766', 1200))
D['pine_trees'] = (900, 900, pine(180, 880, 610, '#1F4A3A', '#2F6B52', '#F1F5F8') + pine(720, 880, 540, '#1F4A3A', '#2F6B52', '#F1F5F8') + pine(445, 880, 840, '#28604A', '#3B7D60', '#F1F5F8') + R(60, 830, 780, 60, '#1F4A3A', 20))

# Birch Hill: a slab of birch with its bark left on, in the lettering of the syrup mill's sign
rn = random.Random(16)
slab = [(50, 90), (300, 56), (640, 74), (980, 50), (1320, 70), (1640, 52), (1760, 90), (1900, 200), (2050, 318), (1900, 440), (1760, 560), (1600, 590), (1240, 566), (900, 594), (540, 572), (220, 590), (46, 540), (72, 320)]
inn = [(112, 142), (420, 118), (820, 132), (1240, 112), (1600, 124), (1716, 146), (1840, 236), (1938, 318), (1840, 402), (1716, 498), (1500, 526), (1080, 510), (640, 528), (260, 520), (116, 488), (134, 320)]
bark = ''.join(P(f'M{x},{y} l{rn.randint(16, 58)},{rn.randint(-3, 3)}', 'none', '#3A332E', rn.choice([5, 8, 12])) for x, y in [(rn.randint(110, 1680), rn.choice([rn.randint(72, 100), rn.randint(545, 572)])) for _ in range(46)])
board('birch', 2110, 650, P(smooth(slab), '#F0EADC', '#B9AE9C', 10) + bark + P(smooth(inn), '#D9A45F', '#8A5A2E', 8) + clip('bi', smooth(inn), grain('#B97F42', 110, 1960, 150, 520, 26, 7, .5)),
      lambda X: T(X(1000), 338, 'Birch Hill', 'Rye', 215, '#4A2714', 1080) + T(X(1000), 462, 'Ridge view and mine', 'Rye', 88, '#A3361B', 1040) + leaf(X(290), 305, 1.25, '#C24A22', '#F0B25A', -8))

# the ski hill: an old wooden ski, tip first
sk = 'M60,150 Q40,150 40,176 L40,384 Q40,410 60,410 C500,392 900,384 1240,392 C1560,400 1760,432 1960,412 C2140,392 2250,330 2300,280 C2250,230 2140,168 1960,148 C1760,128 1560,160 1240,168 C900,176 500,168 60,150Z'
board('ski', 2340, 560, P(sk, '#5E1418', '#5E1418', 20) + P(sk, '#B4322E') + clip('sk', sk, grain('#8E2322', 40, 2300, 150, 420, 22, 9, .45) + ''.join(P(f'M{x},100 l70,0 l70,180 l-70,180 l-70,0 l70,-180Z', q) for x, q in ((1640, CR), (1750, GOLD), (1860, '#2E5E86'))) + R(100, 100, 40, 400, CR) + R(168, 100, 22, 400, GOLD)),
      lambda X: T(X(930), 356, 'Ski hill', 'Lobster', 250, CR, 1300, (8, '#4A0F12')))

# the cabins: a log wall that runs out into an arrow, a cabin's front with its window lit
logs = ['#8A5A36', '#7C4F2E', '#94633C', '#80522F']
bd = arrow(420, 330, 1760, 790, 2110, 30)
wall = clip('cb', bd, ''.join(R(300, 330 + i * 115, 1900, 115, logs[i]) + R(300, 330 + i * 115, 1900, 16, '#A9764A') + R(300, 330 + i * 115 + 99, 1900, 16, '#4E311C') for i in range(4)))
hut = ''.join(R(100, 380 + i * 82, 560, 82, logs[(i + 1) % 4], 38) + R(120, 386 + i * 82, 520, 14, '#A9764A', 7) + C(128, 421 + i * 82, 34, '#D9A45F', '#5A3A22', 8) + C(632, 421 + i * 82, 34, '#D9A45F', '#5A3A22', 8) for i in range(5))
hut += P('M140,400 L380,130 L620,400Z', '#7C4F2E', '#4E311C', 10) + R(505, 90, 84, 190, '#8D8A88', 8, '#5C5A5A', 10) + P('M494,86 q54,-46 106,0 l-4,22 l-98,0Z', '#F4F7FA') + P('M50,440 L380,96 L710,440', 'none', '#3E2616', 66) + P('M42,408 L380,58 L718,408', 'none', '#F4F7FA', 54)
hut += R(210, 520, 160, 150, '#3E2616', 10) + R(226, 536, 128, 118, '#FFD77A', 4) + P('M290,536 L290,654 M226,595 L354,595', 'none', '#3E2616', 12) + P('M440,790 L440,590 Q440,540 500,540 Q560,540 560,590 L560,790Z', '#2F6B52', '#3E2616', 14) + C(538, 680, 10, GOLD)
board('cabins', 2160, 850, P(bd, '#3E2616', '#3E2616', 22) + wall + hut, lambda X: T(X(1290), 655, 'Cabins', 'Caprasimo', 300, CR, 1040, (10, '#331E10'), (16, '#331E10')))

# the ridge view: dusk over the ridge, the board under it
a = arrow(50, 50, 1700, 500, 2070, 50)
board('ridge', 2120, 550, P(a, '#16233F', '#16233F', 18) + P(a, '#2B4570') + clip('rd', a, grain('#22385D', 50, 2080, 80, 500, 28, 12, .6) + P('M0,560 L0,452 C400,410 700,470 1100,432 C1500,396 1800,440 2120,410 L2120,560Z', '#1B2C4E')) + P(arrow(96, 96, 1686, 454, 1976, 32), 'none', '#F2B98A', 10),
      lambda X: T(X(930), 352, 'Ridge view', 'Bree Serif', 270, CR, 1420, (8, '#111C33')))
D['ridge_peaks'] = (1700, 620, peaks([(330, 190, 300), (1390, 240, 280)], 600, '#7C93BE', '#5E76A6', '#F9DCC4') + peaks([(1010, 130, 370)], 600, '#5F78A8', '#46608F', '#FFE8D3') + peaks([(640, 60, 420)], 600, '#4A6496', '#35507F', '#FFF3E4', .34) + R(60, 560, 1580, 50, '#35507F', 10))

# the mine: rough planks on an iron strap, a pick across the end
r = random.Random(5)
top = [(50 + i * 110, 60 + r.randint(-12, 14)) for i in range(15)]; bot = [(1590 - i * 110, 560 + r.randint(-14, 12)) for i in range(15)]
rough = poly(top + [(1700, 70), (1830, 170), (1860, 160), (2060, 312), (1880, 440), (1850, 434), (1700, 556)] + bot)
pick = P('M0,-190 L0,215', 'none', '#2A1B10', 58) + P('M0,-190 L0,215', 'none', '#C48A4E', 36) + P('M-215,-60 Q-120,-190 0,-196 Q120,-190 215,-60 Q110,-128 0,-130 Q-110,-128 -215,-60Z', '#C9D2D8', '#22292E', 16) + R(-40, -210, 80, 92, '#8A969E', 10, '#22292E', 12)
board('mine', 2120, 630, P(rough, '#1A2526', '#1A2526', 18) + clip('mn', rough, ''.join(R(0, y, 2120, h, q) for y, h, q in ((0, 218, '#3A5C5C'), (226, 170, '#33524F'), (404, 240, '#3F6362'))) + grain('#223A3B', 40, 2080, 70, 560, 22, 3, .7)) + ''.join(R(x, 40, 60, 540, '#2A2F33', 6) + C(x + 30, 130, 14, '#7D878C') + C(x + 30, 490, 14, '#7D878C') for x in (1560,)),
      lambda X: G(f'translate({X(300)} 318) rotate({28 if X(0) == 0 else -28})', pick) + T(X(1030), 380, 'Mine', 'Holtwood One SC', 255, '#F2E2B8', 900, (9, '#142021')) + T(X(1030), 500, 'Glimmer Hollow', 'Holtwood One SC', 78, '#E0A83E', 900))

# the high pass: a blue enamel road sign, the peak and its bends in a round at the end
a = arrow(250, 170, 1780, 650, 2130, 40); inner = arrow(300, 214, 1766, 606, 2042, 24)
round_ = clip('hp', 'M410,60 A350,350 0 1 0 411,60Z', R(0, 0, 900, 900, '#A9CBE4') + C(620, 220, 54, '#FFF0C2') + peaks([(200, 330, 260), (640, 300, 260)], 760, '#7E97B8', '#667FA3', '#F4F8FB') + peaks([(410, 150, 380)], 800, '#51698F', '#3C5277', '#FFFFFF', .40) + P('M190,770 C560,740 620,690 480,650 C330,610 300,586 420,560 C520,540 520,515 450,498', 'none', '#22304C', 62) + P('M190,770 C560,740 620,690 480,650 C330,610 300,586 420,560 C520,540 520,515 450,498', 'none', '#F2D489', 38))
board('pass', 2180, 820, P(a, '#F4EEDF', '#A9B2BC', 10) + P(inner, '#1F4E86') + C(410, 410, 384, '#F4EEDF', '#A9B2BC', 10) + C(410, 410, 354, '#1F4E86') + round_,
      lambda X: T(X(1335), 490, 'High Pass', 'Alfa Slab One', 215, '#FFFFFF', 930))

# ---------------------------------------------------------------- the traffic signs: the real ones' shapes, round corners and margins
ngon = lambda n, r, rot: [(500 + r * math.cos(rot + i * math.tau / n), 500 + r * math.sin(rot + i * math.tau / n)) for i in range(n)]
D['stop'] = (1000, 1000, P(rounded(ngon(8, 500, math.pi / 8), 42), '#F4F1EA') + P(rounded(ngon(8, 462, math.pi / 8), 36), '#B3242A') + T(500, 612, 'STOP', 'Overpass', 330, '#F7F4EC', 740, wt=800, ls=4))
bend = 'M500,740 L500,262 M500,500 L690,500'
board('junction', 1000, 1000, P(rounded(ngon(4, 490, 0), 78), '#EDB52E') + P(rounded(ngon(4, 446, 0), 60), 'none', '#1D1B1A', 18) + f'<path d="{bend}" fill="none" stroke="#1D1B1A" stroke-width="84"/>', lambda X: '')

if __name__ == '__main__':
    out = os.path.abspath(sys.argv[1]); ks = sys.argv[2:] or list(D); os.makedirs(out, exist_ok=True)
    with ThreadPoolExecutor(4) as x: done = list(x.map(ds.shot, ks))
    assert all(ok for _, ok in done), done
    ds.HERE = out; at = out + '/outlines.json'; O = json.load(open(at)) if os.path.exists(at) else {}
    O.update(ds.go(f'{ds.S}/art/{k}.png') for k in ks); json.dump(O, open(at, 'w'), separators=(',', ':')); print('road signs drawn:', *ks)
