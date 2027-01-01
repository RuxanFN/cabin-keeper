"""The roads, water and buildings of the car's minimap and its routes (scripts/drive_map.gd, minimap_world.gd) -> data/drive_map.json. From the same sources as the
tourist map: the town's plan (blender/town_map.py), the lake (build_road.py), and the side roads typed in below. The drive,
the village lane and the pass are read from the road's own model in the game. Run again when any of them changes, from godot/:
  python tools/bake_drive_map.py"""
import json, math, re, sys
import numpy as np
BL = "../cabin-keeper/blender/"; sys.path.insert(0, BL)
from town_map_ridge import RIVER
src = open(BL + "town_map.py", encoding="utf8").read(); plan = {"np": np, "math": math, "SPK": 5.2}
exec(src[src.index("def catmull("):src.index("ALLR0, ALLR")], plan)   # only its plan: the roads' lines
src = open(BL + "build_road.py", encoding="utf8").read(); valley = {"np": np, "math": math}
exec(src[src.index("BASIN, FLOOR, BASIN_R ="):src.index("def lake_d(")], valley)   # only the lake's shore
# the three side roads build_road.py SPUR_DEF has and the road model carries no marks for: the carnival's off the drive's left, the Birch Hill road off its right
# (past the syrup mill to the mine), and the way to the ski hill off the first bend
FAIR_AT = [(17, 353), (30, 338), (58, 328), (74, 324), (112, 332), (140, 364), (143, 404), (148, 442), (152, 456)]
BIRCH_AT = [(68, 370), (65, 391), (74, 428), (48, 470), (14, 477), (-45, 490), (-125, 499), (-176, 506)]
SKI_AT = [(8, 162), (-5, 158), (-19, 154), (-24, 142), (-33, 129), (-46, 120), (-60, 121), (-72, 128), (-91, 140), (-97, 146)]
spur = {"FAIR": FAIR_AT, "BIRCH": BIRCH_AT, "SKI": SKI_AT}


def thin(P, step=4.0):
    """A line resampled every `step` metres, both ends kept."""
    P = np.asarray(P, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    t = np.linspace(0, s[-1], max(2, round(s[-1] / step) + 1))
    return [[round(float(np.interp(q, s, P[:, i])), 2) for i in (0, 1)] for q in t]


town = [thin([(-50, 0), (20, 0)])] + [thin(r.P, 1.6 if r.closed and len(r.P) < 90 else 4.0) for r in plan["ROADS"]]   # the small loops round
pond = [[round(55 + math.cos(a) * 12, 2), round(30.5 + math.sin(a) * 8, 2)] for a in (i * math.tau / 20 for i in range(20))]
spurs = {k.lower(): thin(plan["catmull"](P)[0]) for k, P in spur.items()}
spurs["ski"] = [[28.06, 157.03], [18.0, 161.3]] + spurs["ski"]   # the plan starts it on the shoulder: on to the middle of the road

# ---------------------------------------------------------------- what stands there: [the mini (blender/build_minimap.py), x, z, turned], in the road's own space
b = open("assets/models/mountain_road.glb", "rb").read(); N = json.loads(b[20:20 + int.from_bytes(b[12:16], "little")])["nodes"]
marks = lambda kind: [(t[0], t[2]) for _, t in sorted((int(n["name"].split("_")[1]), n["translation"]) for n in N if n.get("name", "").startswith(kind + "_"))]
tx, _, tz = next(n["translation"] for n in N if n.get("name") == "TownAt")   # the town stands a quarter turned
there = lambda x, z: (round(tx - z, 2), round(tz + x, 2))
LAY = json.load(open("data/town_layout.json", encoding="utf8")); B = LAY["buildings"]
kinds = [b for b in B if b["key"].startswith("house")]; stand = [(b["key"], b["x"], b["z"], b["yaw"]) for b in B if not b["key"].startswith("lot")]
deep = {(b["x"], b["z"]): b["d"] / 2 for b in B}
for b in B:   # the empty lots' houses, as scripts/town_lots.gd picks them
    if b["key"].startswith("lot"):
        fit = [k for k in kinds if k["w"] <= b["w"] + .5 and k["d"] + k["porch"] <= b["d"] + .5]
        k = max(fit, key=lambda k: min(math.dist((b["x"], b["z"]), q[1:3]) for q in stand if q[0] == k["key"])); stand.append((k["key"], b["x"] - math.sin(b["yaw"]) * k["porch"], b["z"] - math.cos(b["yaw"]) * k["porch"], b["yaw"])); deep[stand[-1][1:3]] = b["d"] / 2   # its porch stays on the lot
stand = [(k, x + math.sin(yaw) * deep[x, z], z + math.cos(yaw) * deep[x, z], yaw) for k, x, z, yaw in stand]   # the plan has a house by its middle, its model by its front step
stand += [(k.lower(), q["x"], q["z"], q["yaw"]) for k, q in LAY["place"].items() if k != "SquareTree"]
stands = [[k, *there(x, z), round(yaw - math.pi / 2, 3)] for k, x, z, yaw in stand]
# outside town, each where the running game has it
stands += [["cabin", 0, 0, 0], ["station", 171, 762.81, 0], ["syrup", 27, 497.5, math.pi], ["lodge", -127, 137, 1.75], ["hut", -181.29, 294.42, .493], ["tower", -188.4, 336.96, 2.351],
           ["wheel", 211, 378, 0], ["carousel", 189, 359, 0], ["stand", 177, 367, 0], ["splash", 178, 390.2, math.pi], ["balloon_sunrise", 165.5, 471.76, -1.134], ["balloon_pines", 165.87, 457.49, -2.059], ["balloon_quilt", 177.77, 449.16, -3.002], ["balloon_stars", 191.51, 453.89, 2.339],
           ["mine_caba", -241.5, 491, .663], ["mine_caba", -228, 485, .14], ["mine_cabb", -197, 524, -2.705], ["mine_den", -250, 514, 1.571], ["mine_shop", -208, 491, 0], ["mine_tower", -220, 521, math.pi],
           ["way_barn", 120.81, 442.1, -1.724], ["way_farm", 93.23, 451.45, 1.377], ["way_gold", 116.61, 463.66, -1.804], ["way_rose", 111.74, 504.77, -1.612], ["way_sage", 85.95, 509.34, 1.54], ["way_slate", 86.96, 490.21, 1.485], ["way_teal", 90.08, 470.65, 1.333],
           ["village_bait", 98.44, 173.77, 1.466], ["village_cota", 122.98, 172.04, -1.658], ["village_cota", 101.41, 188.96, -2.304], ["village_cotb", 116.73, 142.14, -1.117], ["village_cotb", 116.57, 189.75, -2.042], ["village_cotc", 124.26, 162.52, -1.388],
           ["village_cotc", 104.92, 147.22, -.995], ["village_cotd", 121.4, 181.48, -2.016], ["village_netloft", 110.66, 161.42, -1.527], ["village_trawler", 90.63, 170.08, -1.676], ["village_sauna", 99.14, 144.75, -.873], ["village_smoke", 104.75, 183.65, -1.946], ["pine0", *there(LAY["place"]["SquareTree"]["x"], LAY["place"]["SquareTree"]["z"]), 0, 13]]
lift = ((-118, 162), (-203, 291)); stands += [["skitower", round(lift[0][0] + (lift[1][0] - lift[0][0]) * t, 1), round(lift[0][1] + (lift[1][1] - lift[0][1]) * t, 1), round(math.atan2(lift[1][0] - lift[0][0], lift[1][1] - lift[0][1]), 3)] for t in (1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6)]   # as SkiLine spaces them
piste = thin(plan["catmull"]([(-106, 168), (-128, 196), (-140, 222), (-166, 246), (-180, 274), (-194, 292)])[0], 5)
SLED = json.load(open("assets/models/sledcourse.json")); sled = thin(list(zip(SLED["x"], SLED["z"])), 5)

lake = [(float(x), float(z)) for x, z in valley["SHORE"][::6]]
out = {"town": town, "river": thin(RIVER, 6), "pond": pond, "lake": [[round(x, 1), round(z, 1)] for x, z in lake], "square": [[round(float(x), 2), round(float(z), 2)] for x, z in plan["rrect"](*plan["PLAZA"])], "spurs": spurs, "piste": piste, "sled": sled, "stands": stands}
json.dump(out, open("data/drive_map.json", "w"))
print({k: len(v) for k, v in out.items()})
