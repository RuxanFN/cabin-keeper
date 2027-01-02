class_name Carnival
extends Node3D
## The carnival outside town (data/map_sites.json `carnival`): an arch by the parking, a midway under strings of bulbs, the big wheel, a
## carousel and a chair swing to ride (fair_ride.gd), a food stand and a popcorn cart (food_counter.gd), Splash Alley (fair_water.gd), its people
## (fair_people.gd) and an organ playing. Local x is east, z south, the middle of the lot at 0. Open 9 AM to midnight.

const RIDES := preload("res://assets/models/carnival_rides.glb")
const STALLS := preload("res://assets/models/carnival_stalls.glb")
const POLE_TOP := 3.9
## ride -> [x, z, its lever and board: x, z, yaw]
const PLACES := {"wheel": [24.0, 0.0, 18.6, 3.0, -PI / 2], "carousel": [2.0, -19.0, 5.2, -11.6, 0.0], "swing": [3.0, 20.0, 5.6, 11.0, PI]}
const SIGNS := {"wheel": "SignWheel", "carousel": "SignCarousel", "swing": "SignSwing"}

var rides := {}                    ## kind -> FairRide
var water: FairWater
var counters := {}                 ## "fair" and "popcart" -> FoodCounter
var people: FairPeople
var hud: FairHud
var walks: Array = []              ## the visitors' paths, for the check: [[points], ...]
var _solid := StaticBody3D.new()
var _ground: Callable
var _lamps: Array = []
var _hour := -99.0
var _organ: AudioStreamPlayer3D
var _booth: Node3D
var _tables: Array = []


## Everything on the lot, off the tree (the zone's worker thread).
func build(ground: Callable) -> void:
	name = "Carnival"
	_ground = ground
	var o := MapSites.at("carnival")
	position = Vector3(o.x, ground.call(o.x, o.y), o.y)
	add_child(_solid)
	var rl := RIDES.instantiate()
	var lib := STALLS.instantiate()
	Fair.dress(rl)
	Fair.dress(lib)
	_midway(lib)
	for k in PLACES:
		var r := FairRide.new(k, rl)
		r.position = at(PLACES[k][0], PLACES[k][1])
		Fair.cast(r)
		add_child(r)
		rides[k] = r
		_ride_front(k, lib)
	_fences(lib)
	_stalls(lib)
	rl.free()
	lib.free()


## A point of the lot on the ground, in the carnival's own space.
func at(x: float, z: float) -> Vector3:
	return Vector3(x, float(_ground.call(position.x + x, position.z + z)) - position.y, z)


func _put(lib: Node, part: String, x: float, z: float, yaw := 0.0) -> Node3D:
	var n := Fair.piece(lib, part)
	n.position = at(x, z)
	n.rotation.y = yaw
	Fair.cast(n)
	add_child(n)
	return n


func _block(x: float, z: float, size: Vector3, yaw := 0.0, up := 0.0) -> void:
	Fair.block(_solid, at(x, z) + Vector3.UP * up, size, yaw)


func _midway(lib: Node) -> void:
	_put(lib, "Gate", -19.0, 0.0, -PI / 2)
	for s in [-1.0, 1.0]:
		_block(-19.0, 3.6 * s, Vector3(1.0, 4.0, 1.0))
	_lamps.append(Fair.lamp(self, at(-20.2, 0.0) + Vector3.UP * 3.6, 3.0, 11.0))
	for x in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for z in [-4.0, 4.0]:
			_put(lib, "Pole", x, z)
			_block(x, z, Vector3(0.24, 4.0, 0.24))
	for x in [-12.0, -4.0, 4.0, 12.0]:
		for z in [-4.0, 4.0]:
			_put(lib, "String", x, z).position.y += POLE_TOP
	for x in [-16.0, 0.0, 16.0]:
		_put(lib, "String", x, 0.0, PI / 2).position.y += POLE_TOP
	for x in [-8.0, 8.0]:
		_put(lib, "Bunting", x, 0.0, PI / 2).position.y += POLE_TOP
	for x in [-12.0, 0.0, 12.0]:
		_lamps.append(Fair.lamp(self, at(x, 0.0) + Vector3.UP * 3.1, 1.9, 9.5))
	for l in [[-24.0, -7.0], [-24.0, 7.0], [12.6, -9.0], [12.6, 9.0], [-17.0, 12.0], [-17.0, -13.0]]:
		_put(lib, "Lamppost", l[0], l[1])
		_block(l[0], l[1], Vector3(0.3, 3.2, 0.3))
		_lamps.append(Fair.lamp(self, at(l[0], l[1]) + Vector3.UP * 2.9, 1.7, 8.0))
	_put(lib, "ParkSign", -26.5, -5.4, -PI / 2)
	_block(-26.5, -5.4, Vector3(0.3, 2.0, 0.3))
	for z in [-16.0, -12.6, -9.2, 9.2, 12.6, 16.0]:   # what a wagon noses up to
		_put(lib, "Log", -22.6, z, PI / 2).position.y -= 0.05
		_block(-22.6, z, Vector3(0.4, 0.35, 2.3))
	for t in [[-4.4, -8.6, 0.2], [6.0, -6.8, -0.15], [-2.4, 8.4, 0.1]]:
		_tables.append(_put(lib, "Table", t[0], t[1], t[2]))
		_block(t[0], t[1], Vector3(1.8, 0.76, 1.75), t[2])
	for b in [[-6.2, -7.0], [7.8, -5.6], [-4.6, 7.4], [-17.4, -3.0]]:
		_put(lib, "Bin", b[0], b[1]).position.y -= 0.05
		_block(b[0], b[1], Vector3(0.6, 0.95, 0.6))
	for b in [[-17.9, 5.2, 0.3], [-17.6, 6.6, -0.2], [-17.8, -5.3, 1.2], [14.6, 6.2, 0.5], [15.0, -6.4, 0.1]]:
		_put(lib, "Bale", b[0], b[1], b[2]).position.y -= 0.07   # settled into the snow
		_block(b[0], b[1], Vector3(1.1, 0.55, 0.65), b[2])


## The way in to a ride: its lever, and the board with its name and price.
func _ride_front(k: String, lib: Node) -> void:
	var p: Array = PLACES[k]
	var yaw: float = p[4]
	var side := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	_put(lib, "Lever", p[2], p[3], yaw)
	_block(p[2], p[3], Vector3(0.5, 1.2, 0.5), yaw)
	_put(lib, SIGNS[k], p[2] + side.x * 1.5, p[3] + side.z * 1.5, yaw)
	_block(p[2] + side.x * 1.5, p[3] + side.z * 1.5, Vector3(1.0, 1.6, 0.3), yaw)
	var c: Vector3 = rides[k].position
	match k:
		"wheel":
			for s in [-1.0, 1.0]:
				for z in [-4.5, 4.5]:
					Fair.block(_solid, c + Vector3(1.75 * s, 0, z), Vector3(0.7, 3.0, 0.9))
			Fair.block(_solid, c + Vector3(-2.28, 0, 0), Vector3(2.64, 0.60, 3.4))   # the deck, and its steps
			for i in 3:
				Fair.block(_solid, c + Vector3(-3.6 - 0.16 - i * 0.32, 0, 0), Vector3(0.34, 0.45 - i * 0.15, 1.7))
			for z in [-1.72, 1.72]:
				Fair.block(_solid, c + Vector3(-2.28, 0.6, z), Vector3(2.64, 1.0, 0.12))
			Fair.block(_solid, c + Vector3(-0.93, 0.6, 0), Vector3(0.1, 1.0, 3.4))   # nobody walks off the deck under a car
			_lamps.append(Fair.lamp(self, c + Vector3(-3.0, 4.0, 0), 2.4, 12.0))
			var hub := Fair.lamp(self, c + Vector3(-5.0, 11.75, 0), 4.5, 17.0)   # the whole wheel aglow, seen from the road
			hub.distance_fade_begin = 260.0
			hub.distance_fade_length = 60.0
			_lamps.append(hub)
		"carousel":
			for q in [[5.95, 0.2], [5.35, 3.4]]:
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = q[0]
				cy.height = q[1]
				cs.shape = cy
				cs.position = c + Vector3.UP * q[1] / 2.0
				_solid.add_child(cs)
			_lamps.append(Fair.lamp(self, c + Vector3(0, 3.0, 0), 3.0, 10.0))
			_lamps.append(Fair.lamp(self, c + Vector3(1.6, 3.0, 7.2), 2.2, 8.0))   # the front: the horses going by, and Percival
		"swing":
			Fair.block(_solid, c, Vector3(3.0, 4.0, 3.0))
			_lamps.append(Fair.lamp(self, c + Vector3(0, 5.2, 0), 3.2, 12.0))


func _fences(lib: Node) -> void:
	var f := func(x: float, z: float, yaw: float):
		_put(lib, "Fence", x, z, yaw)
		_block(x, z, Vector3(2.0, 1.1, 0.14), yaw)
	for i in 12:   # the front, either side of the arch
		f.call(-19.0, -5.2 - i * 2.0, PI / 2)
		f.call(-19.0, 5.2 + i * 2.0, PI / 2)
	for i in 26:   # a ring round the chairs, outside the furthest they fly
		var a := i * TAU / 26.0
		f.call(3.0 + sin(a) * 8.25, 20.0 + cos(a) * 8.25, a)
	for i in 11:   # round the wheel, open at its deck
		f.call(27.6, -10.0 + i * 2.0, PI / 2)
		if absf(-10.0 + i * 2.0) > 2.2:
			f.call(20.6, -10.0 + i * 2.0, PI / 2)
	for x in [21.6, 23.6, 25.6]:
		f.call(x + 0.5, -11.0, 0.0)
		f.call(x + 0.5, 11.0, 0.0)


func _stalls(lib: Node) -> void:
	var stand := _put(lib, "Stand", -10.0, -11.0)
	_block(-10.0, -9.8, Vector3(4.8, 1.1, 0.5))
	for x in [-12.35, -7.65]:
		_block(x, -11.0, Vector3(0.14, 2.8, 2.7))
	_block(-10.0, -12.3, Vector3(4.8, 2.8, 0.14))
	_lamps.append(Fair.lamp(self, stand.position + Vector3(0, 2.3, 0.4), 2.6, 7.5))
	_lamps.append(Fair.lamp(self, stand.position + Vector3(0, 3.4, 3.2), 1.6, 5.0))   # and one on its sign
	var cart := _put(lib, "PopCart", 0.8, -8.0)
	_block(0.8, -8.0, Vector3(1.5, 2.2, 0.85))
	_lamps.append(Fair.lamp(self, cart.position + Vector3(0, 1.5, 0.9), 1.4, 5.0))
	_booth = _put(lib, "WaterBooth", -9.0, 12.2, PI)
	_block(-9.0, 12.2, Vector3(6.0, 3.2, 3.6))
	_lamps.append(Fair.lamp(self, _booth.position + Vector3(0, 2.5, -0.9), 2.6, 7.0))
	_lamps.append(Fair.lamp(self, _booth.position + Vector3(0, 3.6, -3.6), 1.6, 5.0))
	water = FairWater.new(lib)
	_booth.add_child(water)
	for i in 6:   # what there is to win
		var pl := Fair.piece(lib, "Plush")
		pl.position = Vector3(-2.2 + i * 0.88, 2.52, 0.9)
		pl.rotation.y = 0.15 * sin(i * 2.3)
		_booth.add_child(pl)
	for k in ["fair", "popcart"]:
		var c := FoodCounter.new(k)
		(stand if k == "fair" else cart).add_child(c)
		counters[k] = c


# ---------------------------------------------------------------- in the tree

func open() -> void:
	hud = FairHud.new()
	add_child(hud)
	water.hud = hud
	water.open()
	for k in rides:
		rides[k].hud = hud
	_organ = AudioStreamPlayer3D.new()
	_organ.stream = Sfx.looped("res://assets/sfx/fair/organ.wav")
	_organ.bus = "Music"
	_organ.unit_size = 7.0
	_organ.max_distance = 95.0
	_organ.volume_db = -5.0
	_organ.attenuation_filter_cutoff_hz = 6500.0
	_organ.position = rides.carousel.position + Vector3.UP * 2.4
	add_child(_organ)
	_crowd()
	_uses()


func _use(where: Vector3, radius: float, pick: float, label: Callable, does: Callable) -> void:
	var u := Usable.new()
	u.position = where
	u.radius = radius
	u.pick_radius = pick
	u.label = label
	u.used.connect(does)
	add_child(u)


const SHUT := "The fair opens again at nine"

func _uses() -> void:
	for k in rides:
		var r: FairRide = rides[k]
		var p: Array = PLACES[k]
		var ask := func(): return "" if r.rider else (SHUT if not Fair.hours() else "E: ride the %s (%d coin%s)" % [r.spec.name, r.spec.price, "" if r.spec.price == 1 else "s"])
		_use(at(p[2], p[3]) + Vector3.UP * 1.1, 2.0, 0.5, ask, func(q): r.board(q))
		_use(at(p[2], p[3]) + Vector3.RIGHT.rotated(Vector3.UP, p[4]) * 1.5 + Vector3.UP * 1.0, 2.0, 0.6, ask, func(q): r.board(q))
	_use(rides.wheel.position + Vector3(-1.1, 1.5, 0), 2.2, 0.9, func(): return "" if rides.wheel.rider or not Fair.hours() else "E: ride the Sky Wheel (2 coins)", func(q): rides.wheel.board(q))
	_use(_booth.transform * (Vector3(FairWater.GUNS[FairWater.MINE], 0, 0) + FairWater.PIVOT), 2.0, 0.9,
		func(): return "" if water.player else (SHUT if not Fair.hours() else "E: play Splash Alley (%d coin)" % FairWater.PRICE), func(q): water.play(q))
	var clerks := {"fair": ["Bertie Crumb", "Fair food", "Hello there! Smells good, doesn't it?"], "popcart": ["Milo Pocket", "Popcorn", "Fresh out of the kettle, mind your mittens!"]}
	for k in counters:
		var c: FoodCounter = counters[k]
		var who: Array = clerks[k]
		_use(to_local(c.global_position) + Vector3.UP * 0.25, 2.6, 0.9, func(): return "" if c.open else (SHUT if not Fair.hours() else c.prompt()), func(_q): c.use(who[0], who[1], [who[2]]))


func _crowd() -> void:
	people = FairPeople.new()
	people.name = "FairPeople"
	people.road = get_parent()
	people.place = self
	var stand: Vector3 = at(-10.0, -11.0)
	people.staff = [
		{"look": FairPeople.look("clementine"), "name": "Clementine Rook", "role": "Runs the Sky Wheel", "at": at(17.6, 1.9), "yaw": -PI / 2, "say": [
			["Evening! She's twelve cars and one squeak, and I know every spoke by name.", "Two coins at the lever, and she'll stop a while for you at the top."],
			["On a clear night you can see your own chimney from up there.", "Look for the smoke. That's how I find mine."],
			["I painted the bulbs myself. Four hundred and some. I lost count twice."]]},
		{"look": FairPeople.look("percival"), "name": "Percival Thistle", "role": "Carousel keeper", "at": at(3.9, -11.7), "yaw": 0.0, "say": [
			["Fifty-one winters I've turned this carousel. The horses are younger than they look.", "The white one's called Sugar. She always comes round to the front."],
			["The organ only knows three tunes, and it plays them in the order it likes."],
			["One coin. Hold the pole, sit up straight, and you're six years old again."]]},
		{"look": FairPeople.look("zeke"), "name": "Zeke Marlowe", "role": "Runs the chair swing", "at": at(4.0, 10.7), "yaw": PI, "say": [
			["This one flies! Hat off, or it's in the trees by the second lap."],
			["Two coins and you'll feel it right in the knees. In a good way!", "Corn dog after. Not before. Trust me."]]},
		{"look": FairPeople.look("bertie"), "name": "Bertie Crumb", "role": "Fair food", "at": Vector3(-9.6, stand.y + 0.12, -10.45), "yaw": 0.0, "lean": true, "say": [
			["Funnel cake first, corn dog second, and then you go on the rides. No, wait. The other way round."]]},
		{"look": FairPeople.look("milo"), "name": "Milo Pocket", "role": "Popcorn", "at": at(0.8, -8.95), "yaw": 0.0, "lean": true, "say": [
			["Listen to it! That's the best sound in the whole fair.", "The cinema gets its corn from the same farm. Mine's fresher."]]},
		{"look": FairPeople.look("delphine"), "name": "Delphine Waters", "role": "Splash Alley", "at": at(-12.9, 10.0), "yaw": PI - 0.3, "say": [
			["Aim for the back row, and keep an eye out for the golden one. She's worth six!"],
			["A coin a round. Forty points wins a moose off the top rail.", "They're very good moose. I stuffed them myself."],
			["The ducks don't mind. They've told me so."]]}]
	var out := TownFolk.OUTFITS
	people.walkers = [
		{"look": FairPeople.look("hugo"), "name": "Hugo Fenn", "role": "Visitor", "path": [Vector2(-14.5, 1.6), Vector2(-10.6, -8.0), Vector2(-5.2, -1.6), Vector2(1.4, -6.3), Vector2(2.0, 1.0)],
			"stops": {1: [PI, 9.0], 3: [PI, 7.0]}, "say": [["I came for the wheel, and I've had three funnel cakes.", "I'll ride it tomorrow."], ["Is there sugar on my chin? There is, isn't there."]]},
		{"look": FairPeople.look("georgie"), "kid": true, "speed": 1.15, "name": "Georgie", "role": "Six and three quarters", "path": [Vector2(10.8, -2.0), Vector2(9.8, -11.2), Vector2(10.4, 0.0), Vector2(7.6, 9.6), Vector2(5.6, 2.2)],
			"stops": {1: [-PI * 0.75, 8.0], 3: [-PI / 4, 6.0]}, "say": [["I've been on the deer FOUR times. It's not a horse, it's a DEER."], ["If you hit the gold duck it goes PLOP. I've seen it."]]},
		{"look": FairPeople.look("sunny"), "name": "Sunny Lark", "role": "Visitor", "path": [Vector2(-13.0, -1.6), Vector2(-8.0, 8.4), Vector2(-1.6, 2.6), Vector2(1.4, 9.9), Vector2(2.0, 1.4)],
			"stops": {1: [0.0, 9.0], 3: [0.0, 7.0]}, "say": [["Listen, you can hear the organ all the way from the road. We just followed it."], ["Thirty-one at Splash Alley. I'm not leaving till I get my moose."]]},
		{"look": FairPeople.look("wilhelmina"), "speed": 0.7, "name": "Wilhelmina Ash", "role": "Visitor", "path": [Vector2(-3.0, -1.5), Vector2(15.4, -1.8), Vector2(12.0, 1.6)],
			"stops": {1: [PI / 2, 14.0]}, "say": [["My husband asked me to marry him at the top of that wheel. A different wheel. The same squeak."], ["You keep the little cabin up the road, don't you? I can tell by the wood smoke."]]},
		{"look": out[2], "path": [Vector2(-14.8, -2.0), Vector2(9.4, 1.8), Vector2(-3.0, 2.0)], "stops": {1: [0.0, 5.0]}},
		{"look": out[8], "path": [Vector2(12.0, -2.4), Vector2(-4.6, -3.0), Vector2(-9.6, -8.0), Vector2(-12.4, -4.4), Vector2(-4.0, -1.0)], "stops": {2: [PI, 10.0]}}]
	people.sitters = []
	for s in [["wheel", 1, 4], ["wheel", 8, 9], ["carousel", 2, 1], ["carousel", 6, 10], ["carousel", 12, 5], ["swing", 1, 11], ["swing", 3, 7], ["swing", 8, 0]]:
		people.sitters.append({"look": out[s[2]], "on": rides[s[0]].seats[s[1]], "astride": s[0] == "carousel"})
	for s in [[0, 0.72, PI, 12], [2, -0.72, 0.0, 6]]:   # two with their supper at the tables
		var n := Node3D.new()
		n.position = Vector3(-0.35, 0.455, s[1])
		n.rotation.y = s[2]
		_tables[s[0]].add_child(n)
		people.sitters.append({"look": out[s[3]], "on": n})
	for w in people.walkers:
		walks.append(w.path)
	add_child(people)


func _process(_dt: float) -> void:
	var h := NightClock.sky_hour()
	if absf(h - _hour) > 0.02:
		_hour = h
		Fair.light(_lamps, h)
	var p := Fair.player(self)
	var play := Fair.hours() and p != null and p.global_position.distance_to(_organ.global_position) < 100.0
	if play != _organ.playing:
		_organ.playing = play
