class_name TownPlaces
## Named spots in Maplewood Falls for the townsfolk (town life, docs/superpowers/specs/2026-12-12-town-life-design.md), in
## town space (town.gd's own). `yaw` is the facing of a body standing there (Guest: atan2(dx, dz), +Z at 0); `pose` is
## stand, sit, lean or browse; `shop` is the shop.gd kind (or "gas") the place belongs to, "" outside; `hood` keeps each
## regular's day to one neighbourhood. Every place must sit on the baked town navmesh (town_nav.gd) and be walkable from
## the square: check_town_life.gd checks it. Shop places come from each shop's transform (town_layout.json `place`) and
## its own spots: the door's middle 1.2 m out and 1 m in, the counter (shop.gd `counter`; the diner's moved 0.5 m off
## its stools), and the clerk 0.5 m behind the counter's back edge, or the nearest spot behind it that connects to the
## shop floor (cafe: 1 m along). `"island": true` marks a spot the mesh can't reach from the floor, checked only for
## being on the mesh: the post office's, the record shop's and the hardware store's counters close off the space behind
## them, as do the pet store's and Summit Pies' (their clerks can't walk out until the counters get a flap in Blender: town life PR 2 frees them out of view
## behind it; before PR 2 the record and hardware clerks stood behind the back wall, out of sight), and the gas station's
## door doesn't open (customers pay at the pumps), so it has only `gas_door_out` and `gas_clerk` behind the register. Benches are the spot in front
## of the seat (the dock's bench fills the dock, so its spot is the planks' west edge by the open water, `water` high: Elias
## fishes there on his feet); homes the end of the walk from the square toward each house, by its door
## (house doors don't open in v1, and porches and drifts stop the mesh short of the step); the diner's outside spot is on
## its entry landing.

const PLACES := {
	"clothing_door_out": {"pos": Vector3(125.66, 0.12, -7.16), "yaw": -0.13, "pose": "stand", "shop": "clothing", "hood": "east"},
	"clothing_door_in": {"pos": Vector3(125.37, 0.47, -4.98), "yaw": -0.13, "pose": "stand", "shop": "clothing", "hood": "east"},
	"clothing_counter": {"pos": Vector3(122.95, 0.47, -1.27), "yaw": -0.13, "pose": "stand", "shop": "clothing", "hood": "east"},
	"clothing_clerk": {"pos": Vector3(122.72, 0.47, 0.47), "yaw": 3.01, "pose": "stand", "shop": "clothing", "hood": "east"},
	"cinema_door_out": {"pos": Vector3(179.91, 0.12, 15.22), "yaw": 1.58, "pose": "stand", "shop": "cinema", "hood": "east"},
	"cinema_door_in": {"pos": Vector3(182.11, 0.23, 15.20), "yaw": 1.58, "pose": "stand", "shop": "cinema", "hood": "east"},
	"cinema_counter": {"pos": Vector3(184.15, 0.23, 20.63), "yaw": 0.01, "pose": "stand", "shop": "cinema", "hood": "east"},
	"cinema_clerk": {"pos": Vector3(184.17, 0.23, 22.53), "yaw": -3.13, "pose": "stand", "shop": "cinema", "hood": "east"},
	"pets_door_out": {"pos": Vector3(178.21, 0.12, -0.78), "yaw": 1.68, "pose": "stand", "shop": "pets", "hood": "east"},
	"pets_door_in": {"pos": Vector3(180.40, 0.23, -1.02), "yaw": 1.68, "pose": "stand", "shop": "pets", "hood": "east"},
	"pets_counter": {"pos": Vector3(183.98, 0.23, -0.85), "yaw": -2.74, "pose": "stand", "shop": "pets", "hood": "east"},
	"pets_clerk": {"pos": Vector3(183.31, 0.23, -2.44), "yaw": 0.11, "pose": "stand", "shop": "pets", "hood": "east", "island": true},
	"police_door_out": {"pos": Vector3(150.04, 0.48, -5.55), "yaw": 0.10, "pose": "stand", "shop": "police", "hood": "east"},
	"police_door_in": {"pos": Vector3(150.26, 0.53, -3.36), "yaw": 0.10, "pose": "stand", "shop": "police", "hood": "east"},
	"police_counter": {"pos": Vector3(150.79, 0.53, -2.06), "yaw": 0.10, "pose": "stand", "shop": "police", "hood": "east"},
	"police_clerk": {"pos": Vector3(150.95, 0.53, -0.42), "yaw": -3.04, "pose": "stand", "shop": "police", "hood": "east"},
	"fire_door_out": {"pos": Vector3(154.21, 0.12, -18.63), "yaw": -3.02, "pose": "stand", "shop": "fire", "hood": "east"},
	"fire_door_in": {"pos": Vector3(153.94, 0.23, -20.81), "yaw": -3.02, "pose": "stand", "shop": "fire", "hood": "east"},
	"fire_counter": {"pos": Vector3(152.51, 0.23, -28.85), "yaw": 1.53, "pose": "stand", "shop": "fire", "hood": "east"},
	"fire_clerk": {"pos": Vector3(153.73, 0.23, -28.79), "yaw": -1.35, "pose": "stand", "shop": "fire", "hood": "east"},
	"burger_door_out": {"pos": Vector3(150.62, 0.12, 26.73), "yaw": -0.06, "pose": "stand", "shop": "burger", "hood": "east"},
	"burger_door_in": {"pos": Vector3(150.49, 0.23, 28.93), "yaw": -0.06, "pose": "stand", "shop": "burger", "hood": "east"},
	"burger_counter": {"pos": Vector3(150.87, 0.23, 32.86), "yaw": -0.06, "pose": "stand", "shop": "burger", "hood": "east"},
	"burger_clerk": {"pos": Vector3(150.77, 0.23, 34.55), "yaw": 3.08, "pose": "stand", "shop": "burger", "hood": "east"},
	"pizza_door_out": {"pos": Vector3(122.71, 0.12, 14.26), "yaw": 3.12, "pose": "stand", "shop": "pizza", "hood": "east"},
	"pizza_door_in": {"pos": Vector3(122.76, 0.47, 12.06), "yaw": 3.12, "pose": "stand", "shop": "pizza", "hood": "east"},
	"pizza_counter": {"pos": Vector3(122.68, 0.47, 7.55), "yaw": -2.66, "pose": "stand", "shop": "pizza", "hood": "east"},
	"pizza_clerk": {"pos": Vector3(121.80, 0.47, 5.88), "yaw": 0.44, "pose": "stand", "shop": "pizza", "hood": "east", "island": true},
	"doctor_door_out": {"pos": Vector3(152.24, 0.12, 15.20), "yaw": 3.09, "pose": "stand", "shop": "doctor", "hood": "east"},
	"doctor_door_in": {"pos": Vector3(152.35, 0.47, 13.01), "yaw": 3.09, "pose": "stand", "shop": "doctor", "hood": "east"},
	"doctor_counter": {"pos": Vector3(153.78, 0.47, 11.52), "yaw": 1.14, "pose": "stand", "shop": "doctor", "hood": "east"},
	"doctor_clerk": {"pos": Vector3(155.24, 0.47, 12.20), "yaw": -1.62, "pose": "stand", "shop": "doctor", "hood": "east"},
	"music_door_out": {"pos": Vector3(125.12, 0.12, -19.27), "yaw": 2.94, "pose": "stand", "shop": "music", "hood": "east"},
	"music_door_in": {"pos": Vector3(125.56, 0.18, -21.43), "yaw": 2.94, "pose": "stand", "shop": "music", "hood": "east"},
	"music_counter": {"pos": Vector3(125.37, 0.18, -25.50), "yaw": 1.37, "pose": "stand", "shop": "music", "hood": "east"},
	"music_clerk": {"pos": Vector3(127.18, 0.18, -25.13), "yaw": -1.77, "pose": "stand", "shop": "music", "hood": "east"},
	"grocery_door_out": {"pos": Vector3(-10.00, 0.12, 11.00), "yaw": -0.00, "pose": "stand", "shop": "grocery", "hood": "main"},
	"grocery_door_in": {"pos": Vector3(-10.00, 0.47, 13.20), "yaw": -0.00, "pose": "stand", "shop": "grocery", "hood": "main"},
	"grocery_counter": {"pos": Vector3(-10.40, 0.47, 16.60), "yaw": -0.00, "pose": "stand", "shop": "grocery", "hood": "main"},
	"grocery_clerk": {"pos": Vector3(-10.40, 0.47, 18.30), "yaw": 3.14, "pose": "stand", "shop": "grocery", "hood": "main"},
	"hardware_door_out": {"pos": Vector3(23.06, 0.12, -5.36), "yaw": 3.13, "pose": "stand", "shop": "hardware", "hood": "main"},
	"hardware_door_in": {"pos": Vector3(23.08, 0.17, -7.56), "yaw": 3.13, "pose": "stand", "shop": "hardware", "hood": "main"},
	"hardware_counter": {"pos": Vector3(24.50, 0.12, -9.15), "yaw": 3.13, "pose": "stand", "shop": "hardware", "hood": "main"},
	"hardware_clerk": {"pos": Vector3(24.50, 0.12, -10.60), "yaw": 0.00, "pose": "stand", "shop": "hardware", "hood": "main", "island": true},
	"records_door_out": {"pos": Vector3(46.10, 0.12, -19.60), "yaw": -1.57, "pose": "stand", "shop": "records", "hood": "square"},
	"records_door_in": {"pos": Vector3(43.90, 0.17, -19.60), "yaw": -1.57, "pose": "stand", "shop": "records", "hood": "square"},
	"records_counter": {"pos": Vector3(42.30, 0.12, -21.00), "yaw": -1.57, "pose": "stand", "shop": "records", "hood": "square"},
	"records_clerk": {"pos": Vector3(40.90, 0.12, -21.00), "yaw": 1.57, "pose": "stand", "shop": "records", "hood": "square", "island": true},
	"post_door_out": {"pos": Vector3(13.25, 0.12, -12.00), "yaw": 3.14, "pose": "stand", "shop": "post", "hood": "main"},
	"post_door_in": {"pos": Vector3(13.25, 0.17, -14.20), "yaw": 3.14, "pose": "stand", "shop": "post", "hood": "main"},
	"post_counter": {"pos": Vector3(15.40, 0.12, -16.20), "yaw": 3.14, "pose": "stand", "shop": "post", "hood": "main"},
	"post_clerk": {"pos": Vector3(15.40, 0.17, -18.00), "yaw": 0.00, "pose": "stand", "shop": "post", "hood": "main", "island": true},
	"diner_door_out": {"pos": Vector3(9.40, 0.80, 12.30), "yaw": -0.00, "pose": "stand", "shop": "diner", "hood": "main"},
	"diner_door_in": {"pos": Vector3(9.40, 0.73, 14.50), "yaw": -0.00, "pose": "stand", "shop": "diner", "hood": "main"},
	"diner_counter": {"pos": Vector3(6.60, 0.72, 16.90), "yaw": -0.00, "pose": "stand", "shop": "diner", "hood": "main"},
	"diner_clerk": {"pos": Vector3(6.60, 0.73, 19.15), "yaw": 3.14, "pose": "stand", "shop": "diner", "hood": "main"},
	"cafe_door_out": {"pos": Vector3(-8.05, 0.12, -11.00), "yaw": 3.14, "pose": "stand", "shop": "cafe", "hood": "main"},
	"cafe_door_in": {"pos": Vector3(-8.05, 0.47, -13.20), "yaw": 3.14, "pose": "stand", "shop": "cafe", "hood": "main"},
	"cafe_counter": {"pos": Vector3(-7.40, 0.47, -16.60), "yaw": 3.14, "pose": "stand", "shop": "cafe", "hood": "main"},
	"cafe_clerk": {"pos": Vector3(-6.40, 0.55, -18.50), "yaw": 0.00, "pose": "stand", "shop": "cafe", "hood": "main"},
	"bakery_door_out": {"pos": Vector3(-15.05, 0.12, -11.00), "yaw": 3.14, "pose": "stand", "shop": "bakery", "hood": "main"},
	"bakery_door_in": {"pos": Vector3(-15.05, 0.47, -13.20), "yaw": 3.14, "pose": "stand", "shop": "bakery", "hood": "main"},
	"bakery_counter": {"pos": Vector3(-15.60, 0.47, -14.70), "yaw": 3.14, "pose": "stand", "shop": "bakery", "hood": "main"},
	"bakery_clerk": {"pos": Vector3(-15.60, 0.47, -16.40), "yaw": 0.00, "pose": "stand", "shop": "bakery", "hood": "main"},
	"gas_door_out": {"pos": Vector3(-33.50, 0.12, 16.00), "yaw": -0.00, "pose": "stand", "shop": "gas", "hood": "main"},
	"gas_clerk": {"pos": Vector3(-30.60, 0.20, 18.10), "yaw": 3.14, "pose": "stand", "shop": "gas", "hood": "main", "island": true},
	"garage_door_out": {"pos": Vector3(-25.80, 0.14, 14.60), "yaw": 0.00, "pose": "stand", "shop": "gas", "hood": "main"},
	"garage_clerk": {"pos": Vector3(-27.75, 0.22, 21.95), "yaw": 1.57, "pose": "stand", "shop": "gas", "hood": "main"},
	"square": {"pos": Vector3(64.00, 0.20, -21.60), "yaw": 0.00, "pose": "stand", "shop": "", "hood": "square"},
	"bench_square_1": {"pos": Vector3(58.10, 0.20, -17.50), "yaw": 1.57, "pose": "sit", "shop": "", "hood": "square"},
	"bench_square_2": {"pos": Vector3(70.04, 0.20, -15.32), "yaw": -1.95, "pose": "sit", "shop": "", "hood": "square"},
	"bench_square_3": {"pos": Vector3(62.20, 0.20, -22.60), "yaw": 0.38, "pose": "sit", "shop": "", "hood": "square"},
	# the bandstand: the spot before Amos's stool on its boards, and where people stand to hear him (town_busker.gd)
	"bandstand": {"pos": Vector3(64.00, 0.73, -17.05), "yaw": 0.00, "pose": "sit", "shop": "", "hood": "square"},
	"listen_1": {"pos": Vector3(60.40, 0.20, -13.20), "yaw": 2.44, "pose": "stand", "shop": "", "hood": "square"},
	"listen_2": {"pos": Vector3(62.40, 0.20, -12.10), "yaw": 2.86, "pose": "stand", "shop": "", "hood": "square"},
	"listen_3": {"pos": Vector3(65.90, 0.20, -12.20), "yaw": -2.81, "pose": "stand", "shop": "", "hood": "square"},
	"listen_4": {"pos": Vector3(67.70, 0.20, -13.40), "yaw": -2.41, "pose": "stand", "shop": "", "hood": "square"},
	"bench_overlook_1": {"pos": Vector3(57.09, 0.20, -73.33), "yaw": -2.25, "pose": "sit", "shop": "", "hood": "north"},
	"bench_dock_1": {"pos": Vector3(57.12, 0.30, 25.75), "yaw": -1.57, "pose": "stand", "water": -0.45, "shop": "", "hood": "lake"},
	"bridge_rail": {"pos": Vector3(33.90, 0.80, 3.02), "yaw": 0.24, "pose": "lean", "shop": "", "hood": "main"},
	# the sidewalk strips cleared in the morning (town_chores.gd): the start of each, facing along it, the house on the left
	"path_house08": {"pos": Vector3(61.01, 0.20, -61.69), "yaw": -0.29, "pose": "stand", "shop": "", "hood": "square"},
	"path_house15": {"pos": Vector3(47.07, 0.20, 1.14), "yaw": -1.39, "pose": "stand", "shop": "", "hood": "lake"},
	"path_house14": {"pos": Vector3(25.54, 0.20, 4.50), "yaw": -1.58, "pose": "stand", "shop": "", "hood": "main"},
	"path_house12": {"pos": Vector3(81.60, 0.20, 12.97), "yaw": -1.97, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_bakery": {"pos": Vector3(-17.65, 0.20, -10.05), "yaw": 1.57, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_cafe": {"pos": Vector3(-10.65, 0.20, -10.05), "yaw": 1.57, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_grocery": {"pos": Vector3(-7.40, 0.20, 10.05), "yaw": -1.57, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_diner": {"pos": Vector3(12.00, 0.20, 9.90), "yaw": -1.57, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_post": {"pos": Vector3(10.65, 0.20, -10.10), "yaw": 1.57, "pose": "stand", "shop": "", "hood": "main"},
	"sweep_records": {"pos": Vector3(46.75, 0.20, -17.00), "yaw": 3.14, "pose": "stand", "shop": "", "hood": "square"},
	"home_house01": {"pos": Vector3(1.96, 0.20, -28.65), "yaw": -2.08, "pose": "stand", "shop": "", "hood": "lanes"},
	"home_house02": {"pos": Vector3(7.01, 0.20, -35.36), "yaw": -2.42, "pose": "stand", "shop": "", "hood": "lanes"},
	"home_house03": {"pos": Vector3(15.71, 0.20, -43.30), "yaw": -2.72, "pose": "stand", "shop": "", "hood": "lanes"},
	"home_house04": {"pos": Vector3(26.74, 0.20, -46.67), "yaw": -2.96, "pose": "stand", "shop": "", "hood": "lanes"},
	"home_house06": {"pos": Vector3(18.48, 0.20, -30.70), "yaw": 0.49, "pose": "stand", "shop": "", "hood": "lanes"},
	"home_house08": {"pos": Vector3(61.99, 0.20, -58.68), "yaw": 1.28, "pose": "stand", "shop": "", "hood": "north"},
	"home_house09": {"pos": Vector3(62.56, 0.20, -67.15), "yaw": 1.33, "pose": "stand", "shop": "", "hood": "north"},
	"home_house12": {"pos": Vector3(78.33, 0.20, 14.04), "yaw": -0.40, "pose": "stand", "shop": "", "hood": "square"},
	"home_house14": {"pos": Vector3(22.95, 0.20, 4.44), "yaw": -0.01, "pose": "stand", "shop": "", "hood": "main"},
	"home_house15": {"pos": Vector3(44.83, 0.20, 3.37), "yaw": 0.18, "pose": "stand", "shop": "", "hood": "square"},
	# the east side: plain lots (town_map.py LOTS_EAST) near the shops, nobody's windows
	"home_lot15": {"pos": Vector3(163.05, 0.20, 58.80), "yaw": 0.51, "pose": "stand", "shop": "", "hood": "east"},
	"home_lot17": {"pos": Vector3(116.25, 0.20, 27.13), "yaw": -0.07, "pose": "stand", "shop": "", "hood": "east"},
	"home_lot18": {"pos": Vector3(105.91, 0.20, 9.99), "yaw": 2.89, "pose": "stand", "shop": "", "hood": "east"},
	"home_lot22": {"pos": Vector3(166.69, 0.20, -26.78), "yaw": -1.68, "pose": "stand", "shop": "", "hood": "east"},
}

const SHOPS_CLOSE := 24.0   ## midnight, in sky hours
const DINER_CLOSE := 26.0   ## 2 AM
const OPENS := NightClock.WAKE   ## right when the keeper wakes (5 AM)


## Is a shop of `kind` open at sky hour `hour` (5-30)? The gas station, the police and the fire station never close; "" (the general store) keeps
## shop hours like the rest.
static func is_open(kind: String, hour: float) -> bool:
	if kind in ["gas", "garage", "police", "fire"]:
		return true
	return hour >= OPENS and hour < (DINER_CLOSE if kind == "diner" else SHOPS_CLOSE)


## For the map: "open until midnight", "closed until 5 AM", "always open"; "" for a place without hours (no clerk: the church, the library).
static func hours(kind: String, hour: float) -> String:
	if not TownFolk.CLERKS.has(kind):
		return ""
	if is_open(kind, OPENS - 1.0):
		return "always open"
	if not is_open(kind, hour):
		return "closed until 5 AM"
	return "open until 2 AM" if kind == "diner" else "open until midnight"
