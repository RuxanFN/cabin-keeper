class_name Visitors
extends Node3D
## Port PR 14, visitors outside. The host node (added by mountain_inn.gd, in the inn's frame like Guests): the supply crates
## by the porch steps (1.0 "Supply crates": placeCrates, takeCrate, unpackCrate, buyCrate), the people-shaped visitors
## (Hob and the Yeti are `Guest` bodies, so they walk, bend and reach like guests do), speech and wish bubbles, and the two
## visitors' own scripts: `mail` (MailCarrier) and `porch` (PorchVisitors). `prints` (NpcPrints) is every walker's footprints.

const CRATE_BASKETS := 4
const CRATE_COST := 12
const CRATE_MAX := 3
const CRATE_SPOTS := [[3.5, 0.0, 5.95, 0.2], [4.12, 0.0, 6.05, -0.15], [3.55, 0.38, 5.97, 0.35]]   ## beside the porch steps; the third sits on the first
const PANTRY_FRONT := Vector3(-3.1, 0.0, -2.15)
const COSTUMES := {   ## 1.0 COSTUMES: `keep` shows only those base parts, `hide` takes away what the costume replaces
	"snowman": {"keep": "^(Scarf|ScarfTail)$"},
	"yeti": {"keep": "^$"},
	"nutcracker": {"hide": "^(Hair_|Beard|Scarf|Button\\d|CoatDetail|BootCuff|Brow|Cheek|Smile)"},   # 2.0: + Smile, his jaw talks (NutJaw)
	"elf": {"hide": "^(Ear[LR]$|CoatHemBand|CoatBelt|CoatBuckle|Scarf|Button\\d|Boot[LR]$|Sole[LR]|BootCuff|BootLace)"},
	"jackfrost": {"hide": "^(Hair_|Scarf|Button\\d|CoatDetail|BootCuff|Brow)"},
	"toymaker": {"hide": "^(Scarf|Button\\d|CoatDetail)"},
	"hiker": {"hide": "^(Scarf|Backpack)"},
	"mailman": {"hide": "^(Button\\d|CoatPlacket)"},
	"fisherman": {"hide": "^(Hair_|Scarf|Button\\d|BootCuff)"},
	"musician": {"hide": "^(Hair_)"},
	"doctor": {"hide": "^(Scarf|Button\\d)", "lap": 0.1},   # lap: her lab coat's skirt hangs straight when she sits, so her mittens rest in front of it
	"chef": {"hide": "^(Hair_|Scarf|Button\\d|CoatDetail)"},
	"detective": {"hide": "^(Scarf|Button\\d|CoatDetail|Hair_)"},
	"hockey": {"hide": "^(Scarf|Button\\d|CoatDetail|Hair_)"},
	"farmer": {"hide": "^(Scarf|Button\\d|CoatDetail|BootCuff|BootLace)"},
}   # 1.0 COSTUMES (all of them; only three had been ported)
const SAY_FONT := preload("res://assets/fonts/nunito-latin-700-normal.woff2")

var inn: Node3D
var auto_start := true
var prints: NpcPrints
var mail: MailCarrier
var porch: PorchVisitors
var crates: Array[Node3D] = []
var spot_use: Array[Usable] = []
var _held_built := ""
static var _bubbles := {}


func _init(the_inn: Node3D = null, auto := true) -> void:
	inn = the_inn
	auto_start = auto
	name = "Visitors"


func _ready() -> void:
	add_to_group("visitors")
	global_transform = inn.global_transform
	prints = NpcPrints.new(inn)
	add_child(prints)
	mail = MailCarrier.new(self)
	add_child(mail)
	porch = PorchVisitors.new(self)
	add_child(porch)
	Hands.carried["crate"] = {"has": func(): return GameState.n.get("crate", false) == true, "build": _build_crate, "name": "Supply crate"}
	for i in CRATE_SPOTS.size():
		var u := Usable.new()
		u.position = Vector3(CRATE_SPOTS[i][0], 0.2, CRATE_SPOTS[i][2])
		u.radius = 1.7
		u.pick_radius = 0.55
		u.label = _crate_label.bind(i)
		u.used.connect(func(_p): take_crate(i))
		add_child(u)
		spot_use.append(u)
	var pantry := Usable.new()   # E at the pantry with a crate in your arms
	pantry.position = PANTRY_FRONT
	pantry.radius = 1.7
	pantry.pick_radius = 0.9
	pantry.pick_height = 1.0
	pantry.label = func(): return "E: unpack the crate" if GameState.n.get("crate") else ("" if TownFood.pile("togo").is_empty() else "E: put away the food from town")
	pantry.used.connect(func(_p):
		if not unpack_crate() and not TownFood.pile("togo").is_empty():
			Sfx.play("wood")
			_stocked(TownFood.stock_up()))
	add_child(pantry)
	place_crates()
	_find_floor.call_deferred()
	var args := OS.get_cmdline_user_args()
	if "--visitor-shots" in args:
		var shots: Node = load("res://tools/visitor_shots.gd").new()
		shots.dir = args[args.find("--visitor-shots") + 1]
		add_child(shots)
		return
	if auto_start and "--check" not in args:
		reset_night.call_deferred()


func _exit_tree() -> void:
	if Hands.carried.get("crate", {}).get("build", Callable()).get_object() == self:   # only ours, not a newer inn's
		Hands.carried.erase("crate")


## 1.0 mailReset() + porchReset(): at the start of a night, anything on order has Hob on his way; maybe someone comes to the porch.
func reset_night() -> void:
	mail.reset()
	porch.reset()


func now() -> float:
	return float(GameState.n.get("time", 0.0))


func note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


## The keeper's spot in this node's frame, flat.
func player_flat() -> Vector2:
	var p := player()
	if p == null:
		return Vector2(1e6, 1e6)
	var l := to_local(p.global_position)
	return Vector2(l.x, l.z)


# ---------------------------------------------------------------- the quest hook (PR 12)

## `Quests.event("crate")` / `("porch", {kind})` once scripts/quests.gd lands in port PR 12.
func quest_event(type: String, info := {}) -> void:
	# TODO(PR 12): Quests.event(type, info)
	var q := get_tree().root.get_node_or_null("Quests")
	if q and q.has_method("event"):
		q.event(type, info)


# ---------------------------------------------------------------- crates (1.0 placeCrates, takeCrate, unpackCrate, buyCrate)

## The yard under each crate spot (the terrain dips below 0 by the steps): found once the colliders are in, so the
## crates sit in the snow instead of hovering over it. The spots' own y is their height above that ground.
var _floor := [0.0, 0.0, 0.0]

func _find_floor() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	for i in CRATE_SPOTS.size():
		var at := to_global(Vector3(CRATE_SPOTS[i][0], 0, CRATE_SPOTS[i][2]))
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0)
		for k in 8:
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			if String(hit.collider.name).begins_with("Yard_terrain"):
				_floor[i] = to_local(hit.position).y - 0.02   # a touch down into the snow
				break
			q.exclude = q.exclude + [hit.rid]
	_floor[2] = _floor[0]   # the third sits on the first
	place_crates()


## CRATE_SPOTS[i] with its y on the ground: [x, y, z, yaw].
func crate_spot(i: int) -> Array:
	var s: Array = CRATE_SPOTS[i].duplicate()
	s[1] = float(s[1]) + float(_floor[i])
	return s


func place_crates() -> void:
	for c in crates:
		c.queue_free()
	crates.clear()
	var n := mini(CRATE_MAX, int(GameState.g.get("crates", 0)))
	for i in n:
		var m := Hands.clone_item("Item_shipcrate")
		if m == null:
			break
		var s: Array = crate_spot(i)
		m.position = Vector3(s[0], s[1], s[2])
		m.rotation.y = s[3]
		add_child(m)
		crates.append(m)


func _crate_label(i: int) -> String:
	if GameState.n.get("crate") or i >= int(GameState.g.get("crates", 0)):
		return ""
	if carrying_anything():
		return "A supply crate · your hands are full"
	return "E: pick up the crate"


func carrying_anything() -> bool:
	for c in inn.get_children():
		if c is Cooking:
			return c.carrying() > 0
	return false


func take_crate(_i := 0) -> bool:
	var n := GameState.n
	var g := GameState.g
	if n.get("crate") or int(g.get("crates", 0)) <= 0:
		return false
	if carrying_anything():
		note("The crate takes both arms. Put down what you are carrying first.")
		return false
	n["crate"] = true
	g["crates"] = maxi(0, int(g.crates) - 1)
	GameState.save_game()
	place_crates()
	note("Oof. A crate of potatoes, onions, carrots and oats. Carry it in to the pantry.")
	return true


func unpack_crate() -> bool:
	if not GameState.n.get("crate"):
		return false
	quest_event("crate")
	GameState.n["crate"] = false
	GameState.g["stock"] = int(GameState.g.get("stock", 0)) + CRATE_BASKETS
	GameState.save_game()
	_stocked(CRATE_BASKETS)
	return true


func _stocked(n: int) -> void:
	note("PANTRY STOCKED  +%d basket%s · %d in the pantry" % [n, "" if n == 1 else "s", int(GameState.g.stock)])


## Crates by the steps, in your arms and on order: the porch only has room for so many.
func crates_owed() -> int:
	return int(GameState.g.get("crates", 0)) + (1 if GameState.n.get("crate") else 0) + int(GameState.g.get("crateOrder", 0)) 		+ int(GameState.g.get("carCargo", 0))   # and those on the car's roof rack


## 1.0 buyCrate(): twelve coins, and Hob is on his way (straight away if it is night).
func buy_crate(live := true) -> bool:
	if int(GameState.g.coins) < CRATE_COST or crates_owed() >= CRATE_MAX:
		return false
	GameState.g.coins = int(GameState.g.coins) - CRATE_COST
	GameState.g["crateOrder"] = int(GameState.g.get("crateOrder", 0)) + 1
	GameState.save_game()
	if live and not GameState.n.is_empty():
		mail.due(6.0)
		note("Ordered a supply crate. Hob the mail carrier is bringing it up the road.")
	return true


## The shop's "Supplies" row for the upgrade board (B), from 1.0's markup: `<h4>Supplies</h4>` then one `.shop-item` (name,
## wording, a `.buy` button) in the general store panel.
static func supply_row(board: Node) -> Control:
	var host := board.get_tree().get_first_node_in_group("visitors") as Visitors
	var b := BuyBtn.new()   # .gm .buy
	var full := host != null and host.crates_owed() >= CRATE_MAX
	b.text = "Porch is full" if full else str(CRATE_COST)
	b.price = not full
	b.disabled = host == null or full or int(GameState.g.coins) < CRATE_COST
	var waiting := int(GameState.g.get("crates", 0)) + (1 if GameState.n.get("crate") else 0)
	var coming := int(GameState.g.get("crateOrder", 0))
	var live := not GameState.n.is_empty()
	var desc := "%d baskets of food for the pantry. Hob the mail carrier brings it up to the porch steps%s. You have %d in the pantry%s%s." % [
		CRATE_BASKETS, " in a minute or so" if live else " early tonight", int(GameState.g.get("stock", 0)),
		(", %d crate%s by the steps" % [waiting, "s" if waiting > 1 else ""]) if waiting else "",
		(", %d on the way" % coming) if coming else ""]
	b.pressed.connect(func():
		if host.buy_crate():
			board.call("_build"))
	var box := VBoxContainer.new()
	PixelUi.fit(box, Vector2.ZERO, 0)
	box.add_child(UpgradeBoard.h4("Supplies"))
	box.add_child(UpgradeBoard.item("Supply crate", desc, b, false, "up_crate"))
	return box


## 1.0 HANDS.crate: carried by its sides, open palms flat on the side boards, thumbs along the top.
func _build_crate(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var o := Hands.clone_item("Item_shipcrate")
	if o == null:
		return null
	o.scale = Vector3.ONE * 0.62
	o.position = Vector3(-0.2, -0.22, -0.12)
	o.rotation = Vector3(0.12, 0.1, 0.0)
	g.add_child(o)
	var arms := [{"at": Vector3(0.029, -0.14, -0.1), "dir": Vector3(0.35, -0.25, 1), "along": Vector3(0, -1, 0), "back": Vector3(1, 0, 0), "pose": "flat"},
		{"at": Vector3(-0.429, -0.14, -0.1), "dir": Vector3(-0.35, -0.25, 1), "along": Vector3(0, 1, 0), "back": Vector3(-1, 0, 0), "pose": "flat"}]
	for i in 2:
		var arm := hands._make_arm(arms[i], i == 1)
		if arm:
			g.add_child(arm)
	return g


# ---------------------------------------------------------------- people-shaped visitors

## A `Guest` body for Hob or the Yeti: walks and bends like a guest, but is none (not in the "guests" group, no seat or needs).
func make_person(look: Dictionary, key: String, costume := "") -> Guest:
	var g := Guest.new()
	look = look.duplicate()
	if not look.has("coat"):
		look["coat"] = 0x3F5E4A   # Guest._dress wants one; a costume that hides the coat never shows it
	if costume != "":
		look["costume"] = costume   # Guest.gait and NpcPrints read it (hop, bare-foot prints)
	g.data = {"look": look, "key": key, "name": key}
	g.visible = false
	add_child(g)
	g.build()
	g.remove_from_group("guests")
	if costume != "":
		apply_costume(g, costume)
	return g


## 1.0 makePersonGLB's costume step: its own groups shown, the base parts it replaces hidden.
static func apply_costume(g: Guest, costume: String) -> void:
	if g.tripo:   # a Tripo model is the costume already
		g.lap_fwd = float(COSTUMES.get(costume, {}).get("lap", 0.0))
		return
	for n in g.person.find_children("Costume_*", "Node3D", true, false):
		var s := String(n.name)
		n.visible = s == "Costume_" + costume or s.begins_with("Costume_" + costume + "_")
	var C: Dictionary = COSTUMES.get(costume, {})
	var keep_re := RegEx.create_from_string(C.keep) if C.has("keep") else null
	var hide_re := RegEx.create_from_string(C.hide) if C.has("hide") else null
	for mi in g.person.find_children("*", "MeshInstance3D", true, false):
		var mine := false
		var keep := false
		var drop := false
		var a: Node = mi
		while a != null and a != g.person:
			if String(a.name).begins_with("Costume_"):
				mine = true
			if keep_re and keep_re.search(String(a.name)):
				keep = true
			if hide_re and hide_re.search(String(a.name)):
				drop = true
			a = a.get_parent()
		if mine:
			continue
		if (not keep) if keep_re else drop:
			(mi as MeshInstance3D).visible = false
	# the talking/eating mouth and the face rig were made before the costume: a costume that took the plain mouth away (the
	# snowman's coal smile, the nutcracker's jaw) must not get it back when they talk or eat
	var mid := g.person.find_child("SmileMid", true, false) as Node3D
	if mid and not mid.visible:
		if g.mouth:
			g.mouth.queue_free()
			g.mouth = null
		g.smile = []
	g.lap_fwd = float(C.get("lap", 0.0))
	g.jaw = g.person.find_child("NutJaw", true, false) as Node3D if costume == "nutcracker" else null
	if g.jaw:
		g.jaw_y = g.jaw.position.y
	if g.face:
		g.face.refresh()


## Where a character's hand really is (the Yeti's paws hang lower and wider than a mitten): found once, from the hand's mesh.
func hand_off(g: Guest, i: int) -> Vector3:
	var key := "hand_off_%d" % i
	if g.has_meta(key):
		return g.get_meta(key)
	if g.tripo:
		return g.hand_offs[i]
	var el: Node3D = g.elbows[i]
	var found := Guest.HAND_OFF
	for mi in el.find_children("*", "MeshInstance3D", true, false):
		var s := String(mi.name)
		if mi.visible and (s.contains("Hand") or s.contains("Mitt")):
			var box: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			found = el.to_local(box.get_center())
			break
	g.set_meta(key, found)
	return found


## 1.0 logbookMeet(): the notebook's logbook entry fills in the first time you meet someone (G.logbook[key] = the night).
func logbook_meet(key: String, nm: String, announce: bool) -> void:
	var lb: Dictionary = GameState.g.logbook
	if lb.has(key):
		return
	lb[key] = GameState.g.night
	if announce:
		note("New in the logbook: %s." % nm)
	GameState.save_game()


## 1.0 hopGait(): the snowman has no legs, so he hops. Both ends of him leave the ground together, one hop for every HOP_LEN
## of ground; he moves forward only in the air (W.pace is the speed multiplier for whoever walks him), squashes on landing,
## stretches on take-off, and leaves a round dent where he lands.
const HOP_LEN := 0.42
const HOP_AIR := 0.68


static func hop_gait(g: Guest, W: Dictionary, dt: float, vel: float) -> void:
	var amp := MailCarrier.smooth01(vel / 0.45)
	W["ph"] += dt * maxf(vel, 0.22) / HOP_LEN   # W.ph counts hops
	var f := fmod(W.ph, 1.0)
	var air := f < HOP_AIR
	var x := f / HOP_AIR
	var gr := 0.0 if air else (f - HOP_AIR) / (1.0 - HOP_AIR)
	var h := 4.0 * x * (1.0 - x) * 0.13 * maxf(amp, 0.45) if air else 0.0
	if not air and W.get("inAir", false):
		NpcPrints.foot_down(g, g.torso, 0.0, 0, 0.8, "hop")   # a round dent where he lands, and a soft thump
	W["inAir"] = air
	var sq: float = (1.0 + 0.05 * sin(x / 0.25 * PI) if x < 0.25 else 1.0) if air else 1.0 - 0.1 * sin(gr * PI) * maxf(amp, 0.5)   # stretch on take-off, squash on landing
	W["pace"] = 1.0 / HOP_AIR * (0.55 + 0.45 * sin(x * PI)) / 0.836 if air else 0.0   # the mean over a hop is 1
	g.torso.position = Vector3(0, h, 0)
	g.torso.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
	g.torso.rotation = Vector3(0.06 + 0.05 * sin(x * PI) if air else 0.03, 0, 0)   # leans into the hop
	g.head.rotation = Vector3(-0.08 * cos(x * PI) if air else 0.06 * sin(gr * PI), 0, 0)   # the head lags a beat
	var up := sin(x * PI) if air else 0.0
	var k := 1.0 - exp(-dt * 16.0)
	for i in 2:   # the twig arms fly up and out in the air
		var sd := -1.0 if i else 1.0
		var a: Node3D = g.arms[i]
		a.rotation = Vector3(a.rotation.x + (-0.15 * up - a.rotation.x) * k, a.rotation.y + (0.0 - a.rotation.y) * k, a.rotation.z + (sd * ((float(g.get("arm_hang")) if "arm_hang" in g else 0.07) + 0.55 * up) - a.rotation.z) * k)
		g.elbows[i].rotation.x = -0.15
		g.elbows[i].rotation.y = 0.0


# ---------------------------------------------------------------- bubbles and speech

## The wish bubble: a cream rounded speech bubble with a pixel icon in it (1.0 porchBubbleTex), billboarded over the head.
func make_bubble(icon: String) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = bubble_tex(icon)
	s.pixel_size = 0.42 / 128.0
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.visible = false
	add_child(s)
	return s


static func bubble_tex(icon: String) -> ImageTexture:
	if _bubbles.has(icon):
		return _bubbles[icon]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var ink := Color("33241F")
	var paper := Color("FFF6E8")
	for y in 128:
		for x in 128:
			var qx := absf(x - 64.0) - 30.0
			var qy := absf(y - 50.0) - 18.0
			var d := Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - 24.0
			if d <= 0.0:
				img.set_pixel(x, y, ink if d > -5.0 else paper)
			elif y >= 86 and y < 118:   # the little tail
				var half := (118.0 - y) / 32.0 * 14.0
				var dx := absf(x - 64.0)
				if dx <= half:
					img.set_pixel(x, y, paper if (dx < half - 5.0 and y < 112 and y > 88) else ink)
	var src := load("res://assets/px/%s.png" % icon) as Texture2D
	if src:
		var ic := src.get_image()
		ic.convert(Image.FORMAT_RGBA8)
		ic.resize(64, 64, Image.INTERPOLATE_NEAREST)
		img.blend_rect(ic, Rect2i(0, 0, 64, 64), Vector2i(32, 18))
	var t := ImageTexture.create_from_image(img)
	_bubbles[icon] = t
	return t


## Words over a visitor's head, typed in line by line (1.0 speak/drawOverhead for someone who is not a guest).
class Say extends Label3D:
	const CPS := 38.0
	var who := "Hob"     ## whose voice (TalkType.CAST)
	var lines: Array = []
	var _line := ""
	var _shown := 0.0
	var _left := 0.0

	func _init() -> void:
		font = SAY_FONT   # 1.0 speaks in 700 Nunito, like the guests' bubbles
		font_size = 28
		pixel_size = 0.0045
		outline_size = 10
		outline_modulate = Color("#2A1D17")
		modulate = UiStyle.CREAM
		billboard = BaseMaterial3D.BILLBOARD_ENABLED
		no_depth_test = true
		fixed_size = false
		width = 520.0
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		visible = false

	func say(text: Array) -> void:
		lines = text.duplicate()
		_next()

	func active() -> bool:
		return _line != ""

	func stop() -> void:
		lines.clear()
		_line = ""
		visible = false

	func _next() -> void:
		if lines.is_empty():
			stop()
			return
		_line = lines.pop_front()
		_shown = 0.0
		_left = maxf(3.4, TalkType.secs(_line, CPS) + 2.2)
		visible = true

	func tick(dt: float) -> void:
		if _line == "":
			return
		_shown = TalkType.step(_line, _shown, dt, CPS, global_position, TalkType.voice(who))
		text = _line.substr(0, int(_shown))
		_left -= dt
		if _left <= 0.0:
			_next()


# ---------------------------------------------------------------- the check's view of it

func _process(dt: float) -> void:
	if GameState.n.is_empty():
		return
	mail.tick(dt)
	porch.tick(dt)
