extends "res://scripts/static_collision.gd"
## A shop: its door swings for anyone close, and E at the counter opens the shop panel. The general store is the street's
## (main.tscn); Maplewood Falls has a grocery (pantry stock), a hardware store (the upgrade board), a record shop, a library and the
## post office (a supply crate by mail: Hob brings it up to the inn, as the upgrade board's Supplies row does).

const ITEMS := [
	{"id": "firewood", "name": "Firewood bundle", "price": 5},
	{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	{"id": "record", "name": "Record: Winter Lofi", "price": 15},
]
## hud._buy: "stock" adds pantry baskets (g.stock), "gift" sets g.gifts[...] (the record player plays once you own records)
const STOCK := {
	"grocery": [
		{"id": "basket", "name": "Pantry basket", "price": 6, "stock": 1},
		{"id": "crate", "name": "Crate of groceries", "price": 25, "stock": 5},
		{"id": "cocoa", "name": "Tin of cocoa", "price": 8},
	],
	"diner": [   # a coffee you drink at the counter (hud._buy); pies to go fill the pantry like the grocery's baskets
		{"id": "coffee", "name": "Cup of coffee", "price": 1, "drink": "coffee"},
		{"id": "pie", "name": "A pie to go", "price": 7, "stock": 1},
		{"id": "pies", "name": "Box of three pies", "price": 18, "stock": 3},
	],
	"cafe": [   # the coffee shop: cups drunk at the counter, pastries to go fill the pantry
		{"id": "coffee", "name": "Cup of coffee", "price": 2, "drink": "coffee", "line": "Strong and hot. Just what the cold called for."},
		{"id": "cappuccino", "name": "Cappuccino", "price": 3, "drink": "cappuccino", "line": "Warm foam on a snowy day. Lovely."},
		{"id": "pastries", "name": "Box of pastries", "price": 8, "stock": 1},
	],
	"bakery": [   # a roll eaten warm at the counter (hud._buy's "drink" path); bread and cookies to go fill the pantry
		{"id": "roll", "name": "Cinnamon roll", "price": 2, "drink": "roll", "line": "Still warm from the oven. Worth the drive."},
		{"id": "loaf", "name": "Loaf of bread", "price": 4, "stock": 1},
		{"id": "cookies", "name": "Box of cookies", "price": 9, "stock": 2},
	],
	"gas": [   # Hollis Oil & Gas's counter (gas_station.gd): a coffee or a slush drunk on the spot, snacks to go fill the pantry
		{"id": "coffee", "name": "Cup of gas station coffee", "price": 1, "drink": "coffee", "line": "Burnt, bitter and hot. Exactly right on a cold road."},
		{"id": "slush", "name": "Cherry slush", "price": 1, "drink": "slush", "line": "Brain freeze in a snowstorm. Worth it."},
		{"id": "snacks", "name": "Bag of road snacks", "price": 4, "stock": 1},
	],
	"icecream": [   # The Scoop on Shore Lane: a cone or a sundae eaten at the counter, a pint to go fills the pantry
		{"id": "cone", "name": "Soft-serve cone", "price": 2, "drink": "cone", "line": "Ice cream in a snowstorm. No regrets."},
		{"id": "sundae", "name": "Hot fudge sundae", "price": 4, "drink": "sundae", "line": "Hot fudge, cold hands. Perfect."},
		{"id": "shake", "name": "Maple milkshake", "price": 3, "drink": "shake", "line": "Thick enough to stand a spoon in. Tastes like the trees out front."},
		{"id": "pint", "name": "Pint to take home", "price": 5, "stock": 1},
	],
	"records": [
		{"id": "records", "name": "Records for the player", "price": 30, "gift": "record"},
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
	"cinema": [
		{"id": "ticket", "name": "Ticket for the matinee", "price": 3, "drink": "ticket", "line": "Front row for Snowed In. The moose steals every scene."},
		{"id": "popcorn", "name": "Tub of popcorn", "price": 4, "drink": "popcorn", "line": "Buttered to the very bottom. That's how you know they care."},
		{"id": "candy", "name": "Box of caramels to take home", "price": 5, "stock": 1},
	],
	"pets": [
		{"id": "puppy", "name": "Say hello to the puppies", "price": 0, "drink": "puppy", "line": "One fell asleep on my boot. I live here now."},
		{"id": "fish", "name": "Watch the fish tanks", "price": 0, "drink": "fish", "line": "Round and round they go. Best show in town, and no ticket."},
		{"id": "seed", "name": "Handful of seed for the birds", "price": 1, "drink": "seed", "line": "Scattered it out front. The chickadees had it gone in a minute."},
	],
	"police": [
		{"id": "donut", "name": "Take a donut", "price": 0, "drink": "donut", "line": "Maple glazed. The sign did say help yourself."},
		{"id": "notices", "name": "Read the notice board", "price": 0, "drink": "notices", "line": "Wanted: whoever keeps putting scarves on the statues. Reward: one scarf."},
		{"id": "lost", "name": "Look through the lost and found", "price": 0, "drink": "lost", "line": "Eleven left mittens and a trombone. Quiet week."},
	],
	"fire": [
		{"id": "chili", "name": "Bowl of station chili", "price": 1, "drink": "chili", "line": "Hot enough to need a fire crew. Handy, that."},
		{"id": "engine", "name": "Admire the engine", "price": 0, "drink": "engine", "line": "Polished so bright I can see my hat in it."},
	],
	"burger": [
		{"id": "burger", "name": "Lil Antler burger (no moose)", "price": 3, "drink": "burger", "line": "Two hands, three napkins. No moose were bothered."},
		{"id": "fries", "name": "Fries", "price": 2, "drink": "fries", "line": "Hot, salty, gone."},
		{"id": "sack", "name": "Sack of burgers to go", "price": 10, "stock": 2},
	],
	"pizza": [
		{"id": "slice", "name": "Slice of the Avalanche", "price": 2, "drink": "slice", "line": "The cheese just kept going. So did I."},
		{"id": "pie", "name": "An Avalanche to go", "price": 8, "stock": 1},
		{"id": "pies", "name": "Three pies for the inn", "price": 21, "stock": 3},
	],
	"music": [   # Loose Strings (shop_music.gd): the acoustic is the keeper's to play anywhere (guitar.gd)
		{"id": "guitar", "name": "Acoustic guitar (F to play)", "price": 60, "gift": "guitar"},
		{"id": "kazoo", "name": "A kazoo", "price": 1, "drink": "kazoo", "line": "Played it all the way to the door. Frankie held it open."},
		{"id": "drums", "name": "Have a go on the drums", "price": 0, "drink": "drums", "line": "One fill, two dropped sticks, one very polite round of applause."},
		{"id": "wanted", "name": "Read the band board", "price": 0, "drink": "wanted", "line": "Drummer wanted. Must own van. Under it: van wanted, must own drummer."},
	],
	"doctor": [
		{"id": "checkup", "name": "Have a check-up", "price": 0, "drink": "checkup", "line": "Fit as a fiddle. Doctor's orders: soup, sleep, and a hat."},
		{"id": "lolly", "name": "Take a lollipop", "price": 0, "drink": "lolly", "line": "Cherry. I was very brave."},
		{"id": "magazine", "name": "Read an old magazine", "price": 0, "drink": "magazine", "line": "Ten Tips for a Perfect Snowman. It's from eleven winters ago. Still sound."},
	],
}
const PROMPTS := {"cinema": "E: ask at the snack counter", "pets": "E: ask at the counter", "police": "E: ask at the front desk", "fire": "E: see what's cooking",
	"burger": "E: order at the counter", "pizza": "E: order at the counter", "music": "E: ask at the counter", "doctor": "E: ring the bell"}

## Dressing meshes nobody walks into (static_collision.gd build() skips names starting with these): their hulls slowed the
## town's streaming enough that the check's car reached the bay before the town (and its ground) was there.
const NO_COLLIDE := ["Nails", "Bolts", "CartonTape", "CartonPrint", "CartonLabels", "Sleeves", "CoverArt", "Posters", "PegHoles",
	"CandySticks", "PoShelfLabels", "PoShelfStamps", "PoParcelLabel", "PoShelfTwine", "PoParcelTwine", "PoNotes", "PoPins", "PoSortedMail",
	"CanLabels", "ToolHandles", "ToolSteel", "ToolGrips", "ToolLevel", "WallDisc", "GenreText", "SectionText", "PriceText", "CashierText"]

@export var title := "General Store"
@export var kind := ""   ## "" (ITEMS), "grocery", "diner", "cafe", "bakery", "library", "townhall", "icecream", "arcade", "church" or "records" (STOCK), the east side's eight (EAST), "hardware" (the upgrade board), "post" (a crate), "clothing" (the wardrobe)
@export var counter := Vector3(1.4, 0, -2.6)   ## where you stand to buy, in the shop's own space
@export var door_x := 0.0   ## the front door's middle along the front

## Town life PR 2: a shop with a TownFolk clerk keeps TownPlaces' hours. Its clerk greets you at the counter before the
## panel; at closing the sign on the door flips to Closed (the inn's Item_opensign), the lights go down and the door
## locks (it still opens from inside). The street's general store (kind "") has no clerk and never closes.
const CLOSED := "Closed, opens in the morning"
var door: DoorSwing
var sign: Node3D            ## the board's flip: rotation.y 0 shows Open, PI Closed
var clerk: Guest:
	get: return _clerk.body if _clerk else null
var closing: bool:
	get: return _clerk != null and _clerk.closing
var _clerk: TownClerk
var _lights := {}           ## OmniLight3D -> its open energy
var _was_open := true


func _ready() -> void:
	add_to_group("interactables")
	door = DoorSwing.new($Model.find_children("ShopDoor*", "", true, false)[0])   # Blender names the copies ShopDoor.001...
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


## The inn's door sign, hung on the outside of the shop door at eye height, its Open face outward.
func _build_sign(inward: Vector3) -> void:
	var lib := (load("res://assets/models/items.gltf") as PackedScene).instantiate()
	var src := lib.get_node_or_null("Item_opensign")
	if src == null:
		push_error("shop: no Item_opensign model")
		lib.free()
		return
	var c := AABB()
	for mi in door.hinge.find_children("*", "MeshInstance3D", true, false) + ([door.hinge] if door.hinge is MeshInstance3D else []):
		var b: AABB = Hands._rel(mi as Node3D, door.hinge) * (mi as MeshInstance3D).get_aabb()
		c = b if c.size == Vector3.ZERO else c.merge(b)
	var hang := Node3D.new()
	hang.name = "OpenSign"
	var out: Vector3 = door.hinge.global_basis.inverse() * ((get_parent() as Node3D).global_basis * -inward)   # out of the building, hinge space
	out = Vector3(out.x, 0, out.z).normalized()
	var thick := absf(c.size.dot(out.abs())) * 0.5
	hang.position = Vector3(c.get_center().x, c.position.y + c.size.y * 0.62, c.get_center().z) + out * (thick + 0.03)
	hang.basis = Basis.looking_at(-out, Vector3.UP)   # the board's Open face is its +Z
	door.hinge.add_child(hang)
	sign = Node3D.new()
	hang.add_child(sign)
	var m := src.duplicate()
	m.transform = Transform3D.IDENTITY
	sign.add_child(m)
	lib.free()


func prompt_for(player: Node3D) -> String:
	if not open_now():
		var p := player.global_position
		var near_door := p.distance_to(get_parent().to_global(TownPlaces.PLACES[kind + "_door_out"].pos)) < 2.5
		return CLOSED if near_door or p.distance_to(to_global(counter)) < 1.4 else ""
	if player.global_position.distance_to(to_global(counter)) >= 1.4:
		return ""
	if kind == "hardware":
		return "E: look at the upgrades" if _board() else ""
	if kind == "post":
		return "E: order a supply crate by mail (%d coins)" % Visitors.CRATE_COST if _visitors() else ""
	if kind == "diner" or kind == "cafe" or kind == "bakery" or kind == "icecream":
		return "E: order at the counter"
	if kind == "clothing":
		return "E: try something on"
	if PROMPTS.has(kind):
		return PROMPTS[kind]
	if kind == "library":
		return "E: ask at the desk"
	if kind == "townhall":
		return "E: ask at the clerk's window"
	if kind == "church":
		return "E: light a candle"
	if kind == "arcade":
		return "E: trade tickets for prizes (%d tickets)" % int(GameState.g.get("tickets", 0))
	return "E: browse the shelves"


func interact(_player: Node3D) -> void:
	if not open_now():
		return
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var life := get_parent().get_node_or_null("Life") as TownLife
	if TownFolk.CLERKS.has(kind) and life and mgr and mgr.convo and clerk:
		var C: Dictionary = TownFolk.CLERKS[kind]
		var first: bool = int(GameState.g.townMetDay.get(C.key, -1)) != int(GameState.g.night)
		life.meet(C.key)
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
			v.note("The porch can't take another crate yet." if v.crates_owed() >= Visitors.CRATE_MAX else "Not enough coins for a crate.")
		return
	if kind == "clothing":
		add_child(WardrobeScreen.new())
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


## The --check harness (world.gd): walk in through the front door from the step outside, then open the counter's panel.
## Puts the keeper back. "" when it works.
func walk_in_check(player: Node3D) -> String:
	var at := player.global_position
	player.global_position = to_global(Vector3(door_x, 0.3 + counter.y, 2.2))   # on the step outside the door (local +z is out front)
	player.rotation.y = global_rotation.y
	await get_tree().physics_frame
	Input.action_press("forward")
	for _k in 150:
		await get_tree().physics_frame
	Input.action_release("forward")
	var z := to_local(player.global_position).z
	var why := ""
	if z > -1.5:
		why = "%s: walking in from the door stopped %.2f m in (want past 1.5 m)" % [title, -z]
	else:
		player.global_position = to_global(counter) + Vector3(0, 0.3, 0)
		await get_tree().physics_frame
		if _clerk:
			_serve()   # the greeting before it is CheckTownLife.clerks'
		else:
			interact(player)
		var hud := get_tree().get_first_node_in_group("hud")
		var mirror := find_children("*", "WardrobeScreen", false, false)
		if not mirror.is_empty():
			mirror[0].close()
		elif hud == null or not hud._shop.visible:
			why = "%s: E at the counter opened no panel" % title
		else:
			hud.close_shop()
	player.global_position = at
	return why
