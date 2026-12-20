class_name TownHomes
## Who lives where behind a real window, and what they do there (town_home.gd). A house here needs `home=True` in
## blender/town_map.py. Positions are in the house's own space: x to the right seen from the street, y up from the room's
## floor, z = 0 at the front wall and negative going in (the room is 3.6 m deep, town_map.py HOME_RD).

const HOUSES := {"house12": "hearth"}

## person key (TownFolk.everyone(), whose `home` is home_<house>) -> [[sky hour, spot, activity]]. The spot is one of the
## layout's seats, or "bed": gone by the inner door until the next day. Activities are TownFolk.PROPS'.
const DAYS := {
	"hazel": [[5.0, "armchair_left", "knit"], [27.75, "bed", ""]],
	"cafe_clerk": [[5.0, "armchair_right", "cocoa"], [28.25, "bed", ""]],
}
const GLOW := 0.75   ## game hours an upstairs window stays lit after someone goes up

## Room layouts. `seats`: [chair's position, its yaw, seat height]. `walk`: in from the door to a seat's front, and from
## there to the inner door and through it. `things`: [model, position, yaw, scale].
const LAYOUTS := {
	"hearth": {
		"seats": {"armchair_left": [Vector3(-2.35, 0, -1.8), 0.55, 0.43], "armchair_right": [Vector3(2.35, 0, -1.8), -0.55, 0.43]},
		"in": {"armchair_left": [Vector3(0, 0, -1.3), Vector3(-1.6, 0, -1.05)], "armchair_right": [Vector3(0, 0, -1.3), Vector3(1.6, 0, -1.05)]},
		"to_bed": {"armchair_left": [Vector3(-1.6, 0, -1.05), Vector3(-0.9, 0, -2.3), Vector3(1.3, 0, -2.5), Vector3(2.6, 0, -3.15)],
			"armchair_right": [Vector3(1.6, 0, -1.05), Vector3(1.3, 0, -2.5), Vector3(2.6, 0, -3.15)]},
		"hall": Vector3(2.6, 0, -4.3),
		"lamp": Vector3(3.35, 0, -0.8),
		"things": [
			["cabin:Item_stove", Vector3(0, 0, -3.3), 0.0, 1.0],
			["furniture:Item_armchair", Vector3(-2.35, 0, -1.8), 0.55, 1.0],
			["furniture:Item_armchair", Vector3(2.35, 0, -1.8), -0.55, 1.0],
			["cabin:Item_rug", Vector3(0, 0.012, -2.1), 0.0, 1.0],
			["decor:Decor_lamp", Vector3(3.35, 0, -0.8), 0.0, 1.0],
			["decor:Decor_frame", Vector3(-1.5, 1.7, -3.58), 0.0, 1.0],
			["decor:Decor_clock", Vector3(1.2, 1.85, -3.58), 0.0, 1.0],
			["cabin:Item_shelf", Vector3(-3.53, 0, -2.75), 0.0, 1.0],
			["decor:Decor_plantTall", Vector3(-3.4, 0, -0.6), 0.0, 1.0],
		],
		"curtains": [-2.4, 2.4],
	},
}


## [spot, activity] for `key` at sky hour `h`.
static func now(key: String, h: float) -> Array:
	var day: Array = DAYS[key]
	var out: Array = day[0]
	for e in day:
		if float(e[0]) <= h:
			out = e
	return [out[1], out[2]]


## The hour `key` goes up.
static func bedtime(key: String) -> float:
	for e in DAYS[key]:
		if e[1] == "bed":
			return float(e[0])
	return INF
