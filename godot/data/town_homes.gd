class_name TownHomes
## Who lives where behind a real window, and how their front room looks (town_home.gd). A house here needs `home=True` in
## blender/town_map.py. Positions are in the house's own space: x to the right seen from the street, y up from the room's
## floor, z = 0 at the front wall and negative going in (the room is 3.6 m deep, town_map.py HOME_RD). They are written
## for house 12, 8 m wide; `fit` moves them in for a narrower house.

## house -> [layout, wall colour, chair fabric, curtain colour, picture (Decor.paint_landscape)]
const HOUSES := {
	"house01": ["reading", Color("#9DA98F"), Color("#3F5E7A"), Color("#C9822E"), "lake"],
	"house02": ["table", Color("#D9C08A"), Color("#4F6B5A"), Color("#8E3B35"), "dusk"],
	"house03": ["hearth", Color("#C4B4A8"), Color("#3F5E7A"), Color("#5B4A7A"), "lake"],
	"house04": ["reading", Color("#C79A6E"), Color("#4F6B5A"), Color("#3E5A4A"), "dusk"],
	"house06": ["table", Color("#E0BFB0"), Color("#8A5A2A"), Color("#B86A7A"), "lake"],
	"house08": ["hearth", Color("#A8A08C"), Color("#6B4A32"), Color("#5A4632"), "dusk"],
	"house09": ["table", Color("#A9BBC4"), Color("#9A3A2E"), Color("#33507A"), "dusk"],
	"house12": ["hearth", Color("#D8B98C"), Color("#8E3B35"), Color("#8E3B35"), "lake"],
	"house14": ["reading", Color("#CDB4C0"), Color("#7A4A6A"), Color("#7A4A6A"), "dusk"],
	"house15": ["hearth", Color("#B7C2A8"), Color("#2F6F73"), Color("#2E3A5A"), "lake"],
}

## person key (TownFolk.everyone()) -> [seat in their house's layout, what they hold there (TownHold kind)]. When they
## are home, and when they go to bed, is their timetable's (data/town_folk.gd): nothing here says an hour.
const PEOPLE := {
	"bram": ["right", "mug"],
	"pip": ["left", "mug"], "grocery_clerk": ["right", "mug"],
	"post_clerk": ["left", "knit"],
	"hardware_clerk": ["right", "mug"],
	"bakery_clerk": ["left", "mug"],
	"otto": ["left", ""],
	"gas_clerk": ["left", "mug"], "garage_clerk": ["right", ""],
	"hazel": ["left", "knit"], "cafe_clerk": ["right", "mug"],
	"mara": ["left", "mug"], "diner_clerk": ["right", "mug"],
	"elias": ["left", ""], "records_clerk": ["right", ""],
}
const GLOW := 0.75   ## game hours an upstairs window stays lit after someone goes up

## Room layouts. `seats`: [chair's position, its yaw, seat height]. `in`: from the door to a seat's front. `to_bed`: from
## there to the inner door's way (its own x and the hall are added by town_home.gd). `things`: [model, position, yaw].
## `glow`: the stove's firelight.
const LAYOUTS := {
	"hearth": {
		"seats": {"left": [Vector3(-2.35, 0, -1.8), 0.55, 0.43], "right": [Vector3(2.35, 0, -1.8), -0.55, 0.43]},
		"in": {"left": [Vector3(0, 0, -1.3), Vector3(-1.6, 0, -1.05)], "right": [Vector3(0, 0, -1.3), Vector3(1.6, 0, -1.05)]},
		"to_bed": {"left": [Vector3(-0.9, 0, -2.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(1.3, 0, -2.5)]},
		"glow": true,
		"things": [
			["cabin:Item_stove", Vector3(0, 0, -3.3), 0.0],
			["furniture:Item_armchair", Vector3(-2.35, 0, -1.8), 0.55],
			["furniture:Item_armchair", Vector3(2.35, 0, -1.8), -0.55],
			["cabin:Item_rug", Vector3(0, 0.012, -2.1), 0.0],
			["decor:Decor_lamp", Vector3(3.35, 0, -0.8), 0.0],
			["decor:Decor_frame", Vector3(-1.5, 1.7, -3.58), 0.0],
			["decor:Decor_clock", Vector3(-2.6, 1.85, -3.58), 0.0],
			["cabin:Item_shelf", Vector3(-3.53, 0, -2.75), 0.0],
			["decor:Decor_plantTall", Vector3(-3.4, 0, -0.6), 0.0],
		],
	},
	"table": {   # a kitchen table with a chair at each end, under the left window
		"seats": {"left": [Vector3(-3.4, 0, -1.9), PI / 2, 0.47], "right": [Vector3(-1.6, 0, -1.9), -PI / 2, 0.47]},
		"in": {"left": [Vector3(-1.7, 0, -0.85), Vector3(-3.3, 0, -1.15)], "right": [Vector3(0, 0, -1.1), Vector3(-1.6, 0, -1.15)]},
		"to_bed": {"left": [Vector3(-1.7, 0, -0.85), Vector3(0, 0, -1.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(0, 0, -1.3), Vector3(1.3, 0, -2.5)]},
		"glow": true,
		"rigid": true,
		"things": [
			["cabin:Item_table", Vector3(-2.5, 0, -1.9), 0.0],
			["cabin:Item_chair", Vector3(-3.4, 0, -1.9), PI / 2],
			["cabin:Item_chair", Vector3(-1.6, 0, -1.9), -PI / 2],
			["cabin:Item_stove", Vector3(0, 0, -3.3), 0.0],
			["cabin:Item_shelf", Vector3(3.53, 0, -1.9), PI],
			["cabin:Item_bench", Vector3(2.6, 0, -0.55), 0.0],
			["cabin:Item_cauldron", Vector3(2.3, 0.91, -0.55), 0.0],
			["items:Item_basket", Vector3(2.95, 0.54, -0.55), 0.0],
			["cabin:Item_rug", Vector3(1.6, 0.012, -2.0), 0.0],
			["decor:Decor_spices", Vector3(-1.6, 1.5, -3.58), 0.0],
			["decor:Decor_frame", Vector3(-2.8, 1.7, -3.58), 0.0],
			["decor:Decor_lamp", Vector3(3.35, 0, -0.8), 0.0],
		],
	},
	"reading": {   # a rocker and an armchair among books and records
		"seats": {"left": [Vector3(-2.35, 0, -1.75), 0.6, 0.45], "right": [Vector3(2.35, 0, -1.75), -0.6, 0.43]},
		"in": {"left": [Vector3(0, 0, -1.3), Vector3(-1.6, 0, -1.0)], "right": [Vector3(0, 0, -1.3), Vector3(1.6, 0, -1.05)]},
		"to_bed": {"left": [Vector3(-0.9, 0, -2.3), Vector3(1.3, 0, -2.5)], "right": [Vector3(1.3, 0, -2.5)]},
		"glow": false,
		"things": [
			["furniture:Item_rocker", Vector3(-2.35, 0, -1.75), 0.6],
			["furniture:Item_armchair", Vector3(2.35, 0, -1.75), -0.6],
			["cabin:Item_rug", Vector3(0, 0.012, -2.0), 0.0],
			["cabin:Item_bench", Vector3(-1.9, 0, -3.35), 0.0],
			["decor:Decor_books", Vector3(-2.1, 0.7, -3.4), 0.0],
			["decor:Decor_candleL", Vector3(-1.45, 0.54, -3.35), 0.0],
			["decor:Decor_gramophone", Vector3(-0.1, 0, -3.3), 0.0],
			["cabin:Item_shelf", Vector3(-3.53, 0, -2.75), 0.0],
			["furniture:Item_coattree", Vector3(3.45, 0, -2.3), -PI / 2],
			["decor:Decor_frame", Vector3(-1.6, 1.7, -3.58), 0.0],
			["decor:Decor_clock", Vector3(-2.6, 1.85, -3.58), 0.0],
			["decor:Decor_catbed", Vector3(-3.2, 0, -0.7), 0.0],
			["decor:Decor_lamp", Vector3(3.35, 0, -0.8), 0.0],
		],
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
