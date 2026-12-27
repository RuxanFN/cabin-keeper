class_name TownHomes
## Who lives where behind a real window, and how their front room looks (town_home.gd). A house here needs `home=True` in
## blender/town_map.py. Positions are in the house's own space: x to the right seen from the street, y up from the room's
## floor, z = 0 at the front wall and negative going in (the room is 3.6 m deep, town_map.py HOME_RD). They are written
## for house 12, 8 m wide; `fit` moves them in for a narrower house.

## house -> [layout, wall colour]; the fabrics, curtains and whose things hang there are blender/build_homes_inside.py's, which reads these too
const HOUSES := {
	"house01": ["reading", Color("#9DA98F")],
	"house02": ["table", Color("#D9C08A")],
	"house03": ["hearth", Color("#C4B4A8")],
	"house04": ["reading", Color("#C79A6E")],
	"house06": ["table", Color("#E0BFB0")],
	"house08": ["hearth", Color("#A8A08C")],
	"house09": ["table", Color("#A9BBC4")],
	"house12": ["hearth", Color("#D8B98C")],
	"house14": ["reading", Color("#CDB4C0")],
	"house15": ["hearth", Color("#B7C2A8")],
}

## person key (TownFolk.everyone()) -> [seat in their house's layout, what they hold there (TownHold kind)]. When they
## are home, and when they go to bed, is their timetable's (data/town_folk.gd): nothing here says an hour.
const PEOPLE := {
	"bram": ["right", "mug"], "amos": ["left", "mug"],
	"pip": ["left", "mug"], "grocery_clerk": ["right", "mug"],
	"post_clerk": ["left", "knit"],
	"hardware_clerk": ["right", "mug"], "music_clerk": ["left", "mug"],
	"bakery_clerk": ["left", "mug"],
	"otto": ["left", ""], "clothing_clerk": ["right", "knit"],
	"gas_clerk": ["left", "mug"], "garage_clerk": ["right", ""],
	"hazel": ["left", "knit"], "cafe_clerk": ["right", "mug"],
	"mara": ["left", "mug"], "diner_clerk": ["right", "mug"],
	"elias": ["left", ""], "records_clerk": ["right", ""],
}
const GLOW := 0.75   ## game hours an upstairs window stays lit after someone goes up

## Room layouts. `seats`: [chair's position, its yaw, seat height]. `in`: from the door to a seat's front. `to_bed`: from
## there to the inner door's way (its own x and the hall are added by town_home.gd). `glow`:
## the stove's firelight. The furniture stands there in clay_<house>_in.glb: move a seat here and it has to move there.
const LAYOUTS := {
	"hearth": {
		"seats": {"left": [Vector3(-2.35, 0, -1.8), 0.55, 0.43], "right": [Vector3(2.35, 0, -1.8), -0.55, 0.43]},
		"in": {"left": [Vector3(0, 0, -1.3), Vector3(-1.6, 0, -1.05)], "right": [Vector3(0, 0, -1.3), Vector3(1.6, 0, -1.05)]},
		"to_bed": {"left": [Vector3(-0.9, 0, -2.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(1.3, 0, -2.5)]},
		"glow": true,
	},
	"table": {   # a kitchen table with a chair at each end, under the left window
		"seats": {"left": [Vector3(-3.4, 0, -1.9), PI / 2, 0.47], "right": [Vector3(-1.6, 0, -1.9), -PI / 2, 0.47]},
		"in": {"left": [Vector3(-1.7, 0, -0.85), Vector3(-3.3, 0, -1.15)], "right": [Vector3(0, 0, -1.1), Vector3(-1.6, 0, -1.15)]},
		"to_bed": {"left": [Vector3(-1.7, 0, -0.85), Vector3(0, 0, -1.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(0, 0, -1.3), Vector3(1.3, 0, -2.5)]},
		"glow": true,
		"rigid": true,
	},
	"reading": {   # a rocker and an armchair among books and records
		"seats": {"left": [Vector3(-2.35, 0, -1.75), 0.6, 0.45], "right": [Vector3(2.35, 0, -1.75), -0.6, 0.43]},
		"in": {"left": [Vector3(0, 0, -1.3), Vector3(-1.6, 0, -1.0)], "right": [Vector3(0, 0, -1.3), Vector3(1.6, 0, -1.05)]},
		"to_bed": {"left": [Vector3(-0.9, 0, -2.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(1.3, 0, -2.5)]},
		"glow": false,
	},
}


## The front windows' middles, either side of the door, in a house `w` wide (town_map.py).
static func window_x(w: float) -> float:
	return minf(2.4, w / 2.0 - 1.15)


## A layout's position in a house `w` wide. What hugs a side wall (past 3 m) keeps its distance from it; what is nearer
## moves with the window, so a chair stays behind its glass. A `rigid` layout (a table and its chairs) moves as one.
static func fit(p: Vector3, w: float, rigid := false) -> Vector3:
	var x := absf(p.x)
	if x <= 1.2:
		return p
	var shift := (8.0 - w) / 2.0 if rigid or x > 3.0 else 2.4 - window_x(w)
	return Vector3(p.x - signf(p.x) * shift, p.y, p.z)


## The hour `f` (a TownFolk.everyone() entry) goes up for the night.
static func bedtime(f: Dictionary) -> float:
	for e in f.day:
		if e[2] == "bed" and float(e[0]) > 12.0:
			return float(e[0])
	return INF


## `f`'s seat, or "bed" while the timetable has them asleep.
static func spot(f: Dictionary, h: float) -> String:
	return "bed" if TownFolk.activity(f, h) == "bed" else PEOPLE[f.key][0]
