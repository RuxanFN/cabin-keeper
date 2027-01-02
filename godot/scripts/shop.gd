extends "res://scripts/static_collision.gd"
## A shop: its door opens with E (townsfolk just walk in), and E at the counter opens the shop panel. The general store is the street's
## (main.tscn); Maplewood Falls has a grocery (pantry stock), a hardware store (the upgrade board), a record shop, a library and the
## post office (a supply crate by mail: Hob brings it up to the inn, as the upgrade board's Supplies row does).

const ITEMS := [
	{"id": "firewood", "name": "Firewood bundle", "price": 5},
	{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	{"id": "record", "name": "Record: Winter Lofi", "price": 15},
]
## What cooks behind a counter, and where it stands (cabin-keeper/blender/build_*_inside.py): Sfx.bed loops, while it is open and you are in.
const COOKING := {"burger": {"fryer": Vector3(0.35, 1.0, -8.4), "grill": Vector3(-1.6, 1.0, -8.4)}, "diner": {"grill": Vector3(-2.4, 1.56, -6.5)}, "bakery": {"bakery": Vector3(0, 1.2, -5.9)}}
## The food places (diner, coffee shop, bakery...) sell off a menu instead: data/menus.gd, food_counter.gd.
## hud._buy: "stock" adds pantry baskets (g.stock), "food" goes in the keeper's hands (town_food.gd), "gift" sets g.gifts[...]
const STOCK := {
	"grocery": [
		{"id": "basket", "name": "Pantry basket", "price": 6, "stock": 1},
		{"id": "crate", "name": "Crate of groceries", "price": 25, "stock": 5},
		{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	],
	"records": [
		{"id": "tapes", "name": "Winter mixtape for the car", "price": 20, "gift": "tapes"},   # car_radio.gd: the tape deck
	],
	"library": [   # free: read on the spot (hud._buy's "drink" path), the keeper says a line
		{"id": "read", "name": "Read a chapter by the window", "price": 0, "drink": "read", "line": "A chapter of an old mountain mystery. The snow can wait."},
		{"id": "maps", "name": "Look through the old maps", "price": 0, "drink": "maps", "line": "Maps older than the mountain. Well. Nearly."},
	],
	"arcade": [   # the arcade's prize counter (arcade.gd): paid in tickets won at the cabinets, kept in g.prizes (hud._buy)
		{"id": "gumball", "name": "Gumball", "tickets": 5},
		{"id": "ball", "name": "Bouncy ball", "tickets": 10},
		{"id": "bracelet", "name": "Glow bracelet", "tickets": 20},
		{"id": "tincar", "name": "Little tin car", "tickets": 35},
		{"id": "moose", "name": "Moose plush", "tickets": 75},
		{"id": "globe", "name": "Snow globe of Maplewood Falls", "tickets": 120},
		{"id": "bear", "name": "Giant bear plush", "tickets": 250},
	],
	"church": [   # free, like the library: the votive candles by the chancel (church.gd), the keeper says a line
		{"id": "candle", "name": "Light a candle", "price": 0, "drink": "candle", "line": "One more little flame on the rack. It's warmer in here than it looks."},
		{"id": "pew", "name": "Sit a while in a pew", "price": 0, "drink": "pew", "line": "Quiet. Just the stove ticking and the snow on the windows."},
		{"id": "hymns", "name": "Read the hymn board", "price": 0, "drink": "hymns", "line": "214, 87 and 305. Someone's been practising 305 all week."},
	],
	"townhall": [   # free, like the library: things to look at in the lobby, the keeper says a line
		{"id": "notices", "name": "Read the notice board", "price": 0, "drink": "notices", "line": "Bake sale Saturday. Lost: one blue mitten. Skating on the lake when the flag is up."},
		{"id": "charter", "name": "Look at the town charter", "price": 0, "drink": "charter", "line": "Maplewood Falls, founded by six families and one very stubborn mule."},
		{"id": "visitors", "name": "Sign the visitors' book", "price": 0, "drink": "visitors", "line": "Signed it under a family from three valleys over. Nice handwriting, theirs."},
	],
}

## The east side (Christian 2026-12-24; blender/east_shops.py)
const EAST := {
	"pets": [
		{"id": "puppy", "name": "Say hello to the puppies", "price": 0, "drink": "puppy", "line": "One fell asleep on my boot. I live here now."},
		{"id": "fish", "name": "Watch the fish tanks", "price": 0, "drink": "fish", "line": "Round and round they go. Best show in town, and no ticket."},
		{"id": "seed", "name": "Handful of seed for the birds", "price": 1, "drink": "seed", "line": "Scattered it out front. The chickadees had it gone in a minute."},
	],
	"police": [
		{"id": "donut", "name": "Take a donut", "price": 0, "food": true, "line": "Maple glazed. The sign did say help yourself."},
		{"id": "notices", "name": "Read the notice board", "price": 0, "drink": "notices", "line": "Wanted: whoever keeps putting scarves on the statues. Reward: one scarf."},
		{"id": "lost", "name": "Look through the lost and found", "price": 0, "drink": "lost", "line": "Eleven left mittens and a trombone. Quiet week."},
	],
	"fire": [
		{"id": "rocket", "name": "Firework rocket", "price": 8, "rockets": 1},   # they sell them for a new hose: fireworks.gd
		{"id": "rockets", "name": "Box of six rockets", "price": 40, "rockets": 6},
		{"id": "chili", "name": "Bowl of station chili", "price": 1, "food": true, "line": "Hot enough to need a fire crew. Handy, that."},
		{"id": "engine", "name": "Admire the engine", "price": 0, "drink": "engine", "line": "Polished so bright I can see my hat in it."},
	],
	"music": [   # Loose Strings (shop_music.gd): the acoustic is the keeper's to play anywhere (guitar.gd)
		{"id": "guitar", "name": "Acoustic guitar (F to play)", "price": 60, "gift": "guitar"},
		{"id": "kazoo", "name": "A kazoo", "price": 1, "drink": "kazoo", "line": "Played it all the way to the door. Frankie held it open."},
		{"id": "drums", "name": "Have a go on the drums", "price": 0, "drink": "drums", "line": "One fill, two dropped sticks, one very polite round of applause."},
		{"id": "wanted", "name": "Read the band board", "price": 0, "drink": "wanted", "line": "Drummer wanted. Must own van. Under it: van wanted, must own drummer."},
	],
	"doctor": [
		{"id": "checkup", "name": "Have a check-up", "price": 0, "drink": "checkup", "line": "Fit as a fiddle. Doctor's orders: soup, sleep, and a hat."},
		{"id": "lolly", "name": "Take a lollipop", "price": 0, "food": true, "line": "Cherry. I was very brave."},
		{"id": "magazine", "name": "Read an old magazine", "price": 0, "drink": "magazine", "line": "Ten Tips for a Perfect Snowman. It's from eleven winters ago. Still sound."},
	],
}
const PROMPTS := {"pets": "E: ask", "police": "E: ask", "fire": "E: ask",
	"music": "E: ask", "doctor": "E: talk"}

## Dressing meshes nobody walks into (static_collision.gd build() skips names starting with these): their hulls slowed the
## town's streaming enough that the check's car reached the bay before the town (and its ground) was there.
const NO_COLLIDE := ["Nails", "Bolts", "CartonTape", "CartonPrint", "CartonLabels", "Sleeves", "CoverArt", "Posters", "PegHoles",
	"CandySticks", "PoShelfLabels", "PoShelfStamps", "PoParcelLabel", "PoShelfTwine", "PoParcelTwine", "PoNotes", "PoPins", "PoSortedMail",
	"CanLabels", "ToolHandles", "ToolSteel", "ToolGrips", "ToolLevel", "WallDisc", "GenreText", "SectionText", "PriceText", "CashierText"]

const NO_BELL := ["church", "police", "fire", "townhall", "library", "doctor"]   ## no welcome bell over these doors

@export var title := "General Store"
@export var kind := ""   ## "" (ITEMS), "grocery", "library", "townhall", "arcade", "church" or "records" (STOCK), "pets", "police", "fire", "music" or "doctor" (EAST), a food place (Menus.PLACES), "hardware" (the upgrade board), "post" (a crate), "clothing" (the wardrobe)
@export var counter := Vector3(1.4, 0, -2.6)   ## where you stand to buy, in the shop's own space
@export var door_x := 0.0   ## the front door's middle along the front

## Town life PR 2: a shop with a TownFolk clerk keeps TownPlaces' hours. Its clerk greets you at the counter before the
## panel; at closing the sign on the door flips to Closed (the inn's Item_opensign), the lights go down and the door
## locks (it still opens from inside). The street's general store (kind "") has no clerk and never closes.
const CLOSED := "Closed, opens in the morning"
var door: DoorSwing
var sign: Node3D            ## the board's flip: rotation.y 0 shows Open, PI Closed
const SIGN_BACK := 0.014    ## m from the board's middle to its back (build_clay_cabinbits.py, opensign)
const SIGN_TURN := 0.18     ## m, half its width: it comes this far off the door to turn over
## Where the board hangs: the nail's height on the door, and how far the door stands out under it: its glass, or the bars across the glass.
const SIGN_AT := [1.42, 0.008]
const SIGNS_AT := {"bakery": [1.2, 0.008], "police": [1.42, 0.026], "doctor": [1.42, 0.026]}   ## the bakery's: under its wreath
var clerk: Guest:
	get: return _clerk.body if _clerk else null
var closing: bool:
	get: return _clerk != null and _clerk.closing
var _clerk: TownClerk
var cart: ShopBasket        ## the grocery's: a basket, and things off the shelves
var food: FoodCounter       ## a food place's counter, with its menu
var _lights := {}           ## OmniLight3D -> its open energy
var _was_open := true


func _ready() -> void:
	add_to_group("interactables")
	door = DoorSwing.new($Model.find_children("ShopDoor*", "", true, false)[0])   # Blender names the copies ShopDoor.001...
	door.bell = not kind in NO_BELL
	if kind == "grocery":
		door.wide = 2.3   # at 1.5 its open leaf stood in the way to the left-hand shelves
	if TownFolk.CLERKS.has(kind):
		var o: Vector3 = TownPlaces.PLACES[kind + "_door_out"].pos   # town space; the door's middle is halfway to _door_in
		var n: Vector3 = (TownPlaces.PLACES[kind + "_door_in"].pos - o) * Vector3(1, 0, 1)
		door.inside_test = func(p: Vector3) -> bool: return (get_parent().to_local(p) - o).dot(n) > n.length_squared() * 0.5
		_build_sign(n)   # before DoorSwing swings the hinge open: the sign is placed on the shut door
		_clerk = TownClerk.new(kind)
		add_child(_clerk)
		for l in find_children("*", "OmniLight3D", false, false):
			_lights[l] = (l as OmniLight3D).light_energy
	add_child(door)
	if Menus.PLACES.has(kind):
		food = FoodCounter.new(kind)
		add_child(food)
	if kind == "grocery":
		cart = ShopBasket.new()
		add_child(cart)
	if kind == "pets":
		add_child(PetShop.new(self))
	if sign:
		sign.set_meta("moves", true)   # it turns over at closing time (StaticBatch)
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):   # real windows: you see the street from inside and in from out
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.resource_name.begins_with("ClearGlass"):
				var g := m.duplicate() as BaseMaterial3D
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.albedo_color.a = 0.14
				g.roughness = 0.05
				g.metallic_specular = 0.9
				mi.set_surface_override_material(i, g)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	super()


func open_now() -> bool:
	return not TownFolk.CLERKS.has(kind) or TownPlaces.is_open(kind, NightClock.sky_hour())


func _physics_process(dt: float) -> void:
	if sign == null:
		return
	var o := open_now()
	if o != _was_open:
		_was_open = o
		door.locked = not o
		for l in _lights:
			(l as OmniLight3D).light_energy = _lights[l] * (1.0 if o else 0.2)
	sign.rotation.y = move_toward(sign.rotation.y, 0.0 if o else PI, dt * 8.0)
	sign.position.z = absf(sin(sign.rotation.y)) * SIGN_TURN   # out of the door's way as it turns
	if o and COOKING.has(kind):
		var who := get_tree().get_first_node_in_group("player") as Node3D
		if who and who.global_position.distance_to(to_global(counter)) < 6.5:
			for bed in COOKING[kind]:
				Sfx.bed(bed, to_global(COOKING[kind][bed]), 0.9)
			_fry -= dt
			if kind == "burger" and _fry <= 0.0:   # the next basket goes down, or comes up
				_fry = randf_range(9.0, 22.0)
				Sfx.play("fry_drop" if randf() < 0.6 else "fry_basket", to_global(COOKING.burger.fryer), 0.9)


var _fry := 4.0   ## s to the next thing at the fryer


## The inn's door sign, hung flat on the outside of the shop door (SIGNS_AT) at eye height, its Open face outward.
func _build_sign(inward: Vector3) -> void:
	var c := AABB()
	for mi in door.hinge.find_children("*", "MeshInstance3D", true, false) + ([door.hinge] if door.hinge is MeshInstance3D else []):
		var b: AABB = Hands._rel(mi as Node3D, door.hinge) * (mi as MeshInstance3D).get_aabb()
		c = b if c.size == Vector3.ZERO else c.merge(b)
	var hang := Node3D.new()
	hang.name = "OpenSign"
	var out: Vector3 = door.hinge.global_basis.inverse() * ((get_parent() as Node3D).global_basis * -inward)   # out of the building, hinge space
	out = Vector3(out.x, 0, out.z).normalized()
	var at: Array = SIGNS_AT.get(kind, SIGN_AT)
	hang.position = Vector3(c.get_center().x, at[0], 0) + out * (at[1] + SIGN_BACK)
	hang.basis = Basis.looking_at(-out, Vector3.UP)   # the board's Open face is its +Z
	door.hinge.add_child(hang)
	sign = Node3D.new()
	hang.add_child(sign)
	sign.add_child(InnDress.bit("Item_opensign"))


func prompt_for(player: Node3D) -> String:
	if not open_now():
		var p := player.global_position
		var near_door := p.distance_to(get_parent().to_global(TownPlaces.PLACES[kind + "_door_out"].pos)) < 2.5
		return CLOSED if near_door or p.distance_to(to_global(counter)) < 1.4 else ""
	if player.global_position.distance_to(to_global(counter)) >= 1.4:
		return ""
	if kind == "hardware":
		return "E: upgrades" if _board() else ""
	if kind == "post":
		return "E: order supplies (%d coins)" % Visitors.CRATE_COST if _visitors() else ""
	if food:
		return food.prompt()
	if cart and cart.counter_prompt() != "":
		return cart.counter_prompt().strip_edges()
	if kind == "clothing":
		return "E: try on"
	if PROMPTS.has(kind):
		return PROMPTS[kind]
	if kind == "library":
		return "E: ask"
	if kind == "townhall":
		return "E: ask"
	if kind == "church":
		return "E: light"
	if kind == "arcade":
		return "E: prizes (%d tickets)" % int(GameState.g.get("tickets", 0))
	return "E: browse"


func interact(_player: Node3D) -> void:
	if not open_now() and not (cart and cart.paying()):
		return
	if cart and cart.counter_prompt() != "":
		cart.pay()
		return
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var life := get_parent().get_node_or_null("Life") as TownLife
	if food and (food.asked or clerk == null):   # the menu, or the clerk on a break
		food.use("", title, [])
		return
	if TownFolk.CLERKS.has(kind) and life and mgr and mgr.convo and clerk:
		var C: Dictionary = TownFolk.CLERKS[kind]
		var first: bool = int(GameState.g.townMetDay.get(C.key, -1)) != int(GameState.g.night)
		life.meet(C.key)
		if food:
			food.use(C.name, C.role, C.hello if first else C.again)
			return
		if mgr.convo.start_voice(C.name, C.role, C.hello if first else C.again, _serve):
			return
	_serve()


## The counter itself: the shop panel, the upgrade board, or the post office's crate.
func _serve() -> void:
	if kind == "hardware":
		var b := _board()
		if b:
			b.open()
		return
	if kind == "post":
		var v := _visitors()
		if v and not v.buy_crate():
			v.note("The porch is full of crates." if v.crates_owed() >= Visitors.CRATE_MAX else "Not enough coins for a crate.")
		return
	if kind == "clothing":
		var ws := WardrobeScreen.new()
		ws.shop = true
		add_child(ws)
		return
	get_tree().call_group("hud", "open_shop", title, EAST[kind] if EAST.has(kind) else STOCK.get(kind, ITEMS))


func _visitors() -> Visitors:
	return get_tree().get_first_node_in_group("visitors") as Visitors


## The mountain inn's upgrade board (mountain_inn.gd); the town is a zone of that scene.
func _board() -> UpgradeBoard:
	for n in get_tree().current_scene.get_children():
		if n is UpgradeBoard:
			return n
	return null


## The --check harness (world.gd): walk in through the front door from the step outside, then open the counter's panel
## (a food place: be asked for an order; check_town_food.gd does the rest). Puts the keeper back. "" when it works.
func walk_in_check(player: Node3D) -> String:
	var at := player.global_position
	player.global_position = to_global(Vector3(door_x, 0.3 + counter.y, 2.2))   # on the step outside the door (local +z is out front)
	player.rotation.y = global_rotation.y
	await get_tree().physics_frame
	for _k in 90:   # it stands open as the town loads
		await get_tree().physics_frame
	var others := get_tree().get_nodes_in_group("walkers").any(func(w): return w != player and (w as Node3D).global_position.distance_to(door.hinge.global_position) < DoorSwing.REACH + 1.5)
	var why := "" if others or not door.is_open() else "%s: its door opened by itself" % title
	if door.use.label.call() == "":
		why = "%s: nothing to press at the door" % title
	if not door.is_open():
		door.swing()
	Input.action_press("forward")
	for _k in 150:
		await get_tree().physics_frame
	Input.action_release("forward")
	var z := to_local(player.global_position).z
	if why != "":
		pass
	elif z > -1.5:
		why = "%s: walking in from the door stopped %.2f m in (want past 1.5 m)" % [title, -z]
	else:
		player.global_position = to_global(counter) + Vector3(0, 0.3, 0)
		await get_tree().physics_frame
		if food:
			interact(player)
		elif _clerk:
			_serve()   # the greeting before it is CheckTownLife.clerks'
		else:
			interact(player)
		var hud := get_tree().get_first_node_in_group("hud")
		var mirror := find_children("*", "WardrobeScreen", false, false)
		if food:
			var convo: Conversations = get_tree().get_first_node_in_group("guests_mgr").convo
			if not convo.on:
				why = "%s: E at the counter, and nobody asked for an order" % title
			convo.end()
		elif not mirror.is_empty():
			mirror[0].close()
		elif hud == null or not hud._shop.visible:
			why = "%s: E at the counter opened no panel" % title
		else:
			hud.close_shop()
	door.keeper_open = false
	player.global_position = at
	return why
