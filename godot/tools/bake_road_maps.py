"""Bakes what shaders/road_surface.gdshaderinc reads, into assets/roads/. Run after mountain_road.glb, town_street.glb or
town_ground.glb changes shape: python tools/bake_road_maps.py (from godot/). Needs Pillow and numpy.
  grain.png               2.5 m of asphalt, tiling: rg the slope, b each stone's tone, a the height
  edge_mountain/_town.png how far inside the asphalt's edge a point is (0..EDGE m), from above in the zone's own space
Prints each edge map's rectangle; road_look.gd holds the same numbers and --road --check tests them (RoadLook.check)."""
import json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT, MODELS = Path("assets/roads"), Path("assets/models")
EDGE, CELL = 4.0, 0.25   # m: the furthest distance kept, and a texel


def grain(n=1024, size=2.5, cells=150):
    rng = np.random.default_rng(7)
    px = np.arange(n) * cells / n
    x, y = np.meshgrid(px, px)
    off = rng.uniform(0.1, 0.9, (cells, cells, 2)); big = rng.uniform(0.5, 1.0, (cells, cells)); tone = rng.normal(0, 1, (cells, cells))
    f1, f2, who = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n), int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = np.floor(x).astype(int) + dx, np.floor(y).astype(int) + dy
            ix, iy = cx % cells, cy % cells
            d = np.hypot(cx + off[iy, ix, 0] - x, cy + off[iy, ix, 1] - y)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d)); who = np.where(near, iy * cells + ix, who); f1 = np.minimum(f1, d)
    r = big.ravel()[who]
    stone = np.clip((f2 - f1) * 2.2, 0, 1) ** 0.6 * r   # a stone set in tar: rounded, sunk by its own amount
    q = np.fft.fftfreq(n) * n; k2 = q[:, None] ** 2 + q[None, :] ** 2
    soft = lambda a, s: np.fft.ifft2(np.fft.fft2(a) * np.exp(-k2 * s)).real
    lump = soft(rng.standard_normal((n, n)), 1 / 40 ** 2); lump /= np.abs(lump).max()
    h = np.clip(soft(stone, 1 / 330 ** 2) * 0.85 + 0.12 + lump * 0.12, 0, 1)
    m = size / n
    sx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.005 / (2 * m); sy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.005 / (2 * m)
    t = np.clip(0.5 + tone.ravel()[who] * 0.13 * np.clip(stone * 1.6, 0, 1) - 0.16 * (1 - np.clip(stone * 2, 0, 1)), 0, 1)
    img = np.stack([sx * 0.5 + 0.5, sy * 0.5 + 0.5, soft(t, 1 / 420 ** 2), h], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "grain.png")


def triangles(file, mats, moved=False):   # (n, 3, 2) x z of every triangle of those materials
    b = (MODELS / file).read_bytes(); n = struct.unpack("<I", b[12:16])[0]
    j, blob = json.loads(b[20:20 + n]), b[28 + n:]
    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]; w = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        assert v.get("byteStride", 0) in (0, dt().itemsize * w)
        return np.frombuffer(blob, dt, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    out = []
    for nd in j["nodes"]:
        if "mesh" not in nd: continue
        for p in j["meshes"][nd["mesh"]]["primitives"]:
            if j["materials"][p["material"]]["name"] in mats:
                assert moved or not {"translation", "rotation", "scale", "matrix"} & nd.keys(), nd["name"]
                at = np.array(nd.get("translation", [0, 0, 0]))[[0, 2]]
                out.append((read(p["attributes"]["POSITION"])[:, [0, 2]] + at)[read(p["indices"]).ravel()].reshape(-1, 3, 2))
    return np.concatenate(out)


def edge(name, tris, also=()):
    lo = np.floor(tris.min((0, 1))) - 2; hi = np.ceil(tris.max((0, 1))) + 2
    ss = 4; px = CELL / ss   # drawn four times as fine
    w, h = ((hi - lo) / CELL).astype(int)
    im = Image.new("L", (int(w * ss), int(h * ss))); d = ImageDraw.Draw(im)
    for t in (*tris, *also): d.polygon([tuple(p) for p in (np.asarray(t) - lo) / px - 0.5], fill=255, outline=255)
    a = np.asarray(im.resize((int(w) * 2, int(h) * 2), Image.BOX)) > 127
    px *= 2; R = int(EDGE / px)
    g = np.where(a, 1e3, 0.0)   # to the nearest bare cell in its column, then across the rows
    for i in range(1, g.shape[0]): g[i] = np.minimum(g[i], g[i - 1] + 1)
    for i in range(g.shape[0] - 2, -1, -1): g[i] = np.minimum(g[i], g[i + 1] + 1)
    g = np.minimum(g, R) ** 2; best = np.full(g.shape, float(R * R))
    for k in range(-R, R + 1): best = np.minimum(best, np.roll(g, k, 1) + k * k)
    dist = np.maximum(np.sqrt(best) - 0.5, 0) * px
    dist = dist.reshape(h, 2, w, 2).mean((1, 3))
    Image.fromarray((np.clip(dist / EDGE, 0, 1) * 255 + 0.5).astype(np.uint8), "L").save(OUT / f"edge_{name}.png")
    print(name, "Rect2(%d, %d, %d, %d)" % (*lo, *(hi - lo)), "texels", w, h)


OUT.mkdir(exist_ok=True)
grain()
# no edge where the asphalt only hands over to something else: the driveway's snow, the bridge's deck (12 m between two of the
# road's rows, found below), the street and the two forecourts at its end (build_road.py GAS_PAD, ARC_PAD)
road = triangles("mountain_road.glb", {"RoadAsphalt"})
pts = road.reshape(-1, 2); deck = triangles("mountain_road.glb", {"BridgePlank"}, moved=True).reshape(-1, 2)
c = (deck.min(0) + deck.max(0)) / 2; near = pts[np.hypot(*(pts - c).T) < 11.0]   # the road runs along z there
ends = []
for side in (near[near[:, 1] < c[1]], near[near[:, 1] > c[1]]):
    row = side[np.abs(side[:, 1] - c[1]) < np.abs(side[:, 1] - c[1]).min() + 1.5]
    ends += sorted([row[row[:, 0].argmin()], row[row[:, 0].argmax()]], key=lambda q: q[0], reverse=bool(ends))
assert len(ends) == 4
edge("mountain", road, [[(0.2, 44), (5.8, 44), (5.8, 53), (0.2, 53)], [(84, 519), (112, 519), (112, 560), (84, 560)], ends])
edge("town", np.concatenate([triangles("town_street.glb", {"Asphalt"}), triangles("town_ground.glb", {"Asphalt"})]), [[(-26, -3), (-19, -3), (-19, 6.2), (-26, 6.2)]])
