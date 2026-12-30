"""The picture on "Call it a night?" (scripts/bed_ask.gd): the cabin on a clear night, one pixel per art pixel, every shape placed
by hand. Writes assets/ui/pixel/bed_night.png (its windows dark) and bed_lights.png (what the lamps add, one window beside the
other: left, right). Run from godot/: python tools/bake_bed_ask.py (Pillow)"""
from PIL import Image

W, H = 376, 76   # wider than the card ever is: it shows the middle, as wide as its buttons
OX = 80         # the shapes below are placed from here
XS = range(-OX, W - OX)
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in {
    "sky0": "10142B", "sky1": "161C3A", "sky2": "1E274B", "sky3": "29345E", "sky4": "374672", "star": "DCE7F3", "dim": "7C8DB8",
    "moon": "FFF1DC", "moon_lo": "E3CFB0", "halo": "2C3763", "far": "2B3760", "far_snow": "6F84B4", "far_mid": "4A5C8C", "hill": "1C2546",
    "pine": "10182C", "pine_hi": "1D2A44", "pine_snow": "A9BEDC", "snow": "8FA6CE", "snow_hi": "C9D9EE", "snow_lo": "6379A8", "snow_dk": "4B5E8C",
    "log": "4A2F2A", "log_hi": "65413A", "log_lo": "33201F", "edge": "1C1218", "trim": "2F4A3A", "glass": "1A2140", "glass_hi": "33406B",
    "stone": "565A70", "stone_hi": "7B8098", "stone_lo": "3B3E54", "door": "2C4436", "door_hi": "3D5C48",
    "lit": "F6C878", "lit_hi": "FFE9B5", "lit_lo": "D9963F", "pool": "C9A98C", "pool_lo": "9A8CA0"}.items()}
im = Image.new("RGBA", (W, H)); lights = [Image.new("RGBA", (W, H)) for _ in range(2)]


def put(x, y, c, a=None):
    if 0 <= x + OX < W and 0 <= y < H: (a or im).putpixel((x + OX, y), C[c])


def rect(x, y, w, h, c, a=None):
    for j in range(y, y + h):
        for i in range(x, x + w): put(i, j, c, a)


# the sky, darker as it rises, each step into the next through two woven rows
rows = [("sky0", 0), ("sky1", 13), ("sky2", 26), ("sky3", 37), ("sky4", 46)]
for y in range(H):
    c = [r for r in rows if r[1] <= y][-1]
    rect(-OX, y, W, 1, c[0])
    after = [r for r in rows if r[1] in (y + 1, y + 2)]
    if after:
        for x in XS:
            if (x + y) % 2 == 0 and (after[0][1] == y + 1 or x % 4 == 0): put(x, y, after[0][0])

for x, y in [(9, 7), (31, 15), (52, 5), (67, 20), (88, 9), (104, 17), (121, 6), (139, 14), (196, 8), (207, 21), (18, 26), (81, 28), (150, 4), (-12, 12), (-33, 6), (-51, 23), (-70, 10), (229, 9), (247, 19), (266, 6), (285, 15)]: put(x, y, "star")
for x, y in [(4, 18), (22, 4), (40, 22), (46, 12), (60, 12), (75, 3), (96, 24), (112, 11), (130, 22), (146, 24), (188, 17), (203, 3), (212, 13), (28, 31), (109, 29), (-6, 24), (-22, 17), (-42, 14), (-61, 4), (-74, 27), (222, 27), (238, 3), (256, 12), (274, 24), (291, 5)]: put(x, y, "dim")
for x, y in [(88, 9), (31, 15)]:   # two that shine
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)): put(x + d[0], y + d[1], "dim")

# the moon, a day or two short of full
mx, my = 171, 15
for y in range(-13, 14):
    for x in range(-13, 14):
        r = x * x + y * y
        if r <= 160 and ((x + y) % 2 == 0 or r <= 110): put(mx + x, my + y, "halo")
for y in range(-8, 9):
    for x in range(-8, 9):
        if x * x + y * y <= 68: put(mx + x, my + y, "moon" if (x + 2) ** 2 + (y + 1) ** 2 <= 58 else "moon_lo")
for x, y, w in [(-4, -3, 3), (-5, -2, 4), (-4, -1, 2), (2, 1, 3), (1, 2, 4), (2, 3, 2), (-2, 5, 2), (3, -5, 2)]: rect(mx + x, my + y, w, 1, "moon_lo")


def ridge(points):
    out = {}
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for x in range(x0, x1 + 1): out[x] = round(y0 + (y1 - y0) * (x - x0) / (x1 - x0))
    return out


# far peaks: the side of each toward the moon is bright, its snow running down in tongues
peaks = [(-80, 30), (-66, 38), (-49, 25), (-40, 29), (-31, 26), (-14, 40), (0, 37), (14, 27), (20, 30), (34, 19), (47, 31), (55, 28), (72, 41), (88, 33), (99, 38), (118, 24), (127, 30), (136, 27), (152, 40), (170, 34), (184, 39), (201, 27), (219, 39), (236, 30), (243, 33), (258, 22), (276, 37), (296, 29)]
top = ridge(peaks)
for (x0, y0), (x1, y1) in zip(peaks, peaks[1:]):
    lit = y1 > y0   # falling to the right
    for x in range(x0, x1):
        tongue = [6, 8, 9, 7, 5, 4, 6, 9, 11, 10, 7, 5][x % 12]
        for y in range(top[x], 60):
            d = y - top[x]
            put(x, y, ("far_snow" if lit else "far_mid") if d < tongue else "far")
top = ridge([(-80, 47), (-40, 51), (30, 45), (62, 51), (100, 46), (140, 50), (180, 45), (240, 50), (296, 46)])   # the wooded hill before them
for x in XS:
    t = top[x] - [0, 2, 3, 1, 0, 1, 4, 2, 0, 1, 2][x % 11]
    for y in range(t, 66): put(x, y, "hill")

# the yard: soft drifts, each with the night on its near side
g0 = ridge([(-80, 59), (-30, 61), (30, 60), (108, 59), (180, 60), (250, 61), (296, 59)])
for x in XS:
    for y in range(g0[x], H): put(x, y, "snow_hi" if y == g0[x] else "snow")
for x0, x1, y0, rise in [(-24, 66, 71, 4), (150, 244, 72, 5), (-110, -12, 73, 5), (232, 330, 73, 4)]:
    for x in range(x0, x1):
        k = (x - x0) / (x1 - x0); y = y0 - round(4 * rise * k * (1 - k))
        put(x, y, "snow_hi"); put(x, y - 1, "snow_lo")
        if x % 2: put(x, y - 2, "snow_lo")
for x, y, w in [(22, 73, 9), (70, 74, 7), (140, 73, 8), (186, 74, 11), (6, 70, 5), (206, 71, 5), (-40, 73, 8), (-66, 71, 6), (238, 73, 9), (270, 72, 6)]: rect(x, y, w, 1, "snow_lo")   # hollows


def pine(x, foot, h):
    """A pine: tiers of drooping boughs, snow heaped on some and not on others, its right side in the moon."""
    rect(x, foot - 2, 1, 3, "log_lo")
    y, tier = foot - h, 0
    while y < foot - 1:
        low = min(2 + tier, 8)
        for j in range(4):   # each tier widens as it hangs
            r = max(0, low - 3 + j) if tier else j // 2
            for i in range(-r, r + 1): put(x + i, y + j, "pine_hi" if i > 0 and i >= r - 1 - tier // 3 else "pine")
        for a, b, d in [[(-1, 1, 1)], [(-2, -1, 2), (1, 2, 2)], [(-3, -2, 3), (0, 2, 1)], [(-4, -2, 2), (2, 4, 3)], [(-5, -4, 3), (-1, 1, 1), (4, 5, 3)], [(-6, -3, 3), (1, 3, 2)], [(-7, -5, 3), (-1, 1, 1), (4, 7, 3)], [(-6, -3, 2), (2, 5, 2)]][min((tier + x % 2) if tier > 2 else tier, 7)]:
            for i in range(a, b + 1):
                if abs(i) <= low + 1: put(x + i, y + d, "pine_snow" if i > 0 or (i == 0 and tier < 2) else "snow_lo")
        y += 3 if h < 24 else 4; tier += 1
    put(x, foot - h - 1, "pine_snow")


for x, f, h in [(-8, 62, 21), (-34, 61, 18), (-58, 62, 25), (-73, 61, 19), (-21, 64, 30), (-46, 65, 33), (227, 61, 20), (252, 61, 18), (277, 62, 24), (240, 65, 31), (264, 64, 27), (290, 65, 32), (7, 62, 24), (47, 60, 17), (60, 61, 21), (156, 61, 19), (199, 61, 22), (211, 63, 28), (19, 65, 32), (36, 62, 25), (170, 62, 26), (184, 65, 33)]: pine(x, f, h)

# the cabin, gable to the front: chimney, walls of logs, the roof under its snow
L, R, EAVE, FOOT, PEAK = 78, 138, 45, 66, 25
rect(124, 22, 9, 18, "stone")
for x, y, w in [(124, 24, 4), (129, 26, 4), (125, 29, 5), (124, 32, 3), (129, 33, 4)]: rect(x, y, w, 1, "stone_lo")
for x, y in [(125, 23), (130, 24), (127, 27), (131, 30), (126, 31)]: rect(x, y, 2, 1, "stone_hi")
rect(123, 20, 11, 2, "snow_hi"); rect(123, 22, 11, 1, "snow_lo"); rect(123, 23, 1, 14, "edge"); rect(133, 23, 1, 14, "edge")
mid = (L + R) // 2
for y in range(PEAK + 4, FOOT):
    half = 30 if y >= EAVE else round((y - PEAK) * 30 / (EAVE - PEAK))
    k = (y - PEAK) % 4
    rect(mid - half, y, 2 * half + 1, 1, ["log_hi", "log", "log", "log_lo"][k])
for y in range(EAVE, FOOT):   # the log ends at the corners
    for x in (L - 2, R):
        k = (y - PEAK) % 4
        rect(x, y, 3, 1, ["log_hi", "log_hi", "log", "edge"][k])
for i in range(37):   # the eaves: a board, and the snow on it
    y = PEAK + round(i * 22 / 36)
    for s in (-1, 1):
        x = mid + s * i
        rect(x, y - 3, 1, 3, "snow_hi" if s > 0 else "snow"); put(x, y, "snow_lo"); put(x, y + 1, "log_hi"); put(x, y + 2, "edge")
for s in (-1, 1):   # it hangs over at the ends
    x = mid + s * 36
    rect(min(x, x + s), PEAK + 20, 2, 3, "snow"); put(x, PEAK + 23, "snow_lo")


def window(x, y, w, h, a):
    """Panes, a green frame and snow on the sill; `a` is the picture its light goes in."""
    rect(x - 1, y - 1, w + 2, h + 2, "trim"); rect(x, y, w, h, "glass")
    for i in range(3): put(x + 1 + i, y + 3 - i, "glass_hi")
    rect(x, y, w, h, "lit", a)
    rect(x, y, w, 1, "lit_lo", a); rect(x + w // 2 - 1, y + h - 3, 3, 3, "lit_hi", a)
    for i in range(h): put(x, y + i, "lit_lo", a); put(x + w - 1, y + i, "lit_lo", a)
    for pic in (None, a):   # the bars stand before the light
        rect(x + w // 2, y, 1, h, "trim", pic); rect(x, y + h // 2, w, 1, "trim", pic)
    rect(x - 2, y + h + 1, w + 4, 1, "snow_hi"); rect(x - 1, y + h + 2, w + 2, 1, "snow_lo")


window(83, 49, 13, 9, lights[0]); window(120, 49, 13, 9, lights[1])
window(mid - 3, 35, 7, 7, lights[0])   # the loft
rect(mid - 6, 48, 13, 18, "edge"); rect(mid - 5, 49, 11, 17, "door")   # the door
for x in (-2, 1): rect(mid + x, 50, 1, 16, "edge")
rect(mid - 5, 49, 11, 1, "door_hi"); put(mid + 4, 58, "lit_lo")
rect(mid - 8, 66, 17, 1, "log_hi"); rect(mid - 9, 67, 19, 1, "log_lo"); rect(mid - 10, 68, 21, 1, "snow_hi")   # the step
for x in range(L - 3, R + 4):   # snow drifted against the walls
    if not mid - 9 <= x <= mid + 9:
        d = [2, 3, 3, 2, 3, 4, 3, 2][x // 5 % 8]
        rect(x, FOOT - d, 1, d + 2, "snow"); put(x, FOOT - d, "snow_hi")
for i, w in enumerate((5, 6, 7, 8, 9, 9)):   # the trodden path
    rect(mid - w, 69 + i, 2 * w + 1, 1, "snow_lo")
    for dx in ((-3, 2), (1, -4), (-5, 3), (4, -2), (-3, 5), (2, -6))[i]: rect(mid + dx, 69 + i, 2, 1, "snow_dk")   # boot prints
for a, x in ((lights[0], 83), (lights[1], 120)):   # the light on the snow below each window
    for j, (o, w) in enumerate(((0, 13), (-1, 15), (-2, 17), (-3, 19), (-4, 21))):
        for i in range(w):
            if j < 2 or (x + o + i + j) % 2 == 0: put(x + o + i, 67 + j, "pool" if j < 3 else "pool_lo", a)

im.save("assets/ui/pixel/bed_night.png")
both = Image.new("RGBA", (W * 2, H)); both.paste(lights[0], (0, 0)); both.paste(lights[1], (W, 0)); both.save("assets/ui/pixel/bed_lights.png")
