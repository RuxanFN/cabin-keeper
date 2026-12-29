class_name TownFood
extends Node
## Food bought in town, in the keeper's hands (data/menus.gd says what is sold, food_counter.gd sells it). `g.food` is what is
## eaten or drunk with F, a mouthful at a time: [{id, left, line}], the last one in hand. `g.togo` is what is carried home:
## ids of boxes that fill the pantry with E there (visitors.gd). Both are in the save, since they are paid for.
## The clay models are food.glb (blender/build_food.py): `<id>_0`, `_1`, `_2` are the whole thing and what each bite leaves;
## a cup is `_0` with its drink, `<id>_fill`, which sinks as you sip.

const MODELS := "res://assets/models/food.glb"
const FAIR := "res://assets/models/carnival_food.glb"   ## the carnival's own food (carnival.gd)
const MOUTHFULS := 3
const EAT := {"popcorn": "eat_crunch", "kettlecorn": "eat_crunch", "corndog": "eat_crunch", "candyapple": "eat_crunch", "fries": "eat_crunch", "cone": "eat_crunch", "lolly": "eat_crunch", "chili": "eat_soup",
	"slush": "eat_straw", "soda": "eat_straw", "shake": "eat_straw", "float": "eat_straw"}   ## its sound; the rest are "eat_drink" or "eat_soft"
const MOUTH := Vector3(-0.13, 0.1, 0.2)   ## how far what you hold comes up to your mouth
## How each thing is held: "mug" by its handle, "two" between both palms, "palm" on one open hand, "fist" by its stick.
## `k` is its size in the hand against real life (held things are drawn a little large), `turn` a turn on the spot.
const HOLD := {
	"dinercoffee": {"by": "mug", "k": 1.35, "sip": true}, "cafecoffee": {"by": "mug", "k": 1.35, "sip": true},
	"cappuccino": {"by": "mug", "k": 1.35, "sip": true}, "cocoa": {"by": "mug", "k": 1.35, "sip": true},
	"float": {"by": "mug", "k": 1.1, "sip": true},
	"papercoffee": {"by": "two", "k": 1.2, "sip": true}, "slush": {"by": "two", "k": 1.1, "sip": true}, "soda": {"by": "two", "k": 1.05, "sip": true},
	"shake": {"by": "two", "k": 1.0, "sip": true}, "chili": {"by": "two", "k": 1.2, "sip": true, "tip": 0.35},
	"sundae": {"by": "two", "k": 1.0}, "popcorn": {"by": "two", "k": 1.1}, "burger": {"by": "two", "k": 1.25, "tip": 0.2}, "fries": {"by": "two", "k": 1.2},
	"pancakes": {"by": "palm", "k": 1.2}, "pieslice": {"by": "palm", "k": 1.25}, "cinnamonroll": {"by": "palm", "k": 1.3}, "muffin": {"by": "palm", "k": 1.3},
	"croissant": {"by": "palm", "k": 1.3}, "donut": {"by": "palm", "k": 1.3}, "grilledcheese": {"by": "palm", "k": 1.15, "turn": PI},
	"hotdog": {"by": "palm", "k": 1.2}, "slice": {"by": "palm", "k": 1.1}, "knots": {"by": "palm", "k": 1.2},
	"cone": {"by": "fist", "k": 1.25, "at": 0.05, "r": 0.0172}, "lolly": {"by": "fist", "k": 1.35, "at": 0.03},
	"pie": {"by": "two", "k": 0.85, "tip": 0.45}, "pies": {"by": "two", "k": 0.75, "tip": 0.2}, "pastries": {"by": "two", "k": 0.9, "tip": 0.45},
	"cookies": {"by": "two", "k": 0.9, "tip": 0.45}, "loaf": {"by": "two", "k": 0.9, "tip": 0.3}, "pint": {"by": "two", "k": 1.15}, "sack": {"by": "two", "k": 1.1},
	"pizzabox": {"by": "two", "k": 0.75, "tip": 0.55}, "pizzaboxes": {"by": "two", "k": 0.7, "tip": 0.3}, "caramels": {"by": "two", "k": 1.3, "tip": 0.45},
	"snackbag": {"by": "two", "k": 1.15},
	"corndog": {"by": "fist", "k": 1.25, "at": 0.04}, "cottoncandy": {"by": "fist", "k": 1.0, "at": 0.06, "r": 0.0092}, "candyapple": {"by": "fist", "k": 1.25, "at": 0.04},
	"funnelcake": {"by": "palm", "k": 1.1}, "pretzel": {"by": "palm", "k": 1.15}, "cider": {"by": "two", "k": 1.15, "sip": true}, "kettlecorn": {"by": "two", "k": 1.1},
}

static var inst: TownFood
static var _lib: Node        ## food.glb, instanced once and cloned from
var _raise := 0.0            ## 0..1, up at the mouth
var _tw: Tween
var _parts := {}             ## what is built in the hands now: {stages: [Node3D], fill: Node3D}


func _ready() -> void:
	inst = self
	Hands.carried["food"] = {"has": func(): return not pile("food").is_empty(), "build": _build_food, "name": func(): return _name("food") + " · F"}
	Hands.carried["togo"] = {"has": func(): return not pile("togo").is_empty(), "build": _build_togo, "name": func(): return _name("togo")}


func _exit_tree() -> void:
	for k in ["food", "togo"]:
		if Hands.carried.get(k, {}).get("build", Callable()).get_object() == self:   # only ours, not a newer inn's
			Hands.carried.erase(k)
	if inst == self:
		inst = null


static func pile(k: String) -> Array:
	return GameState.g.get_or_add(k, [])


## The id of the one in hand ("food" or "togo").
static func top(k: String) -> String:
	return pile("food")[-1].id if k == "food" else pile("togo")[-1]


static func _name(k: String) -> String:
	if k == "togo" and top(k) == "groceries":
		return "Bag of groceries"
	return Menus.item(top(k)).get("name", {"chili": "Station chili", "lolly": "Lollipop"}.get(top(k), ""))


static func model(part: String) -> Node3D:
	if _lib == null:
		_lib = (load(MODELS) as PackedScene).instantiate()
		_lib.add_child((load(FAIR) as PackedScene).instantiate())
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): _lib.free())   # never in the tree, as Hands._roots
	var src := _lib.find_child(part, true, false)
	return src.duplicate() as Node3D if src else null


## Into the keeper's hands: `it` is an item of a menu, or a shop panel's row with "food" (shop.gd EAST).
static func give(it: Dictionary) -> void:
	assert(HOLD.has(it.id), "no such food: " + it.id)
	var k := "togo" if it.has("stock") else "food"
	pile(k).append(it.id if k == "togo" else {"id": it.id, "left": MOUTHFULS, "line": it.line})
	GameState.save_game()
	Sfx.play("cup_lift" if HOLD[it.id].by == "mug" else "pickup")
	var h := inst._hands()
	h.select_slot(k)
	h.held_key = "~"   # Hands._process sees a different key and builds again


## Everything carried home goes in the pantry. The baskets it added.
static func stock_up() -> int:
	var n := 0
	for id in pile("togo"):
		n += int(Menus.item(id).stock) if id != "groceries" else 0
	GameState.g.togo = pile("togo").filter(func(id): return id == "groceries")   # that bag is unpacked a thing at a time (ShopBasket.unpack)
	Pantry.add(n)
	GameState.save_game()
	return n


func _hands() -> Hands:
	return get_tree().get_first_node_in_group("player").hands


# ---------------------------------------------------------------- F: a bite or a sip

func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open or not (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F):
		return
	if _hands().held_key_now() == "food" and not get_tree().get_nodes_in_group("player_car").any(func(c): return c.driving):   # at the wheel the hands are on it
		eat()
		get_viewport().set_input_as_handled()   # F is also the car's: eating comes first


func eat() -> void:
	if _tw and _tw.is_running():
		return
	_tw = create_tween()
	_tw.tween_property(self, "_raise", 1.0, 0.32).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(_mouthful)
	_tw.tween_interval(0.14)
	_tw.tween_property(self, "_raise", 0.0, 0.36).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(_swallowed)


func _mouthful() -> void:
	var f: Dictionary = pile("food")[-1]
	f.left = int(f.left) - 1
	Sfx.play(EAT.get(f.id, "eat_drink" if HOLD[f.id].get("sip", false) else "eat_soft"))
	_show(int(f.left))


func _swallowed() -> void:
	var f: Dictionary = pile("food")[-1]
	if int(f.left) > 0:
		return
	pile("food").pop_back()
	GameState.save_game()
	_hands().held_key = "~"
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr == null or mgr.convo == null or not mgr.convo.start_voice("You", "", [{"you": f.line}]):
		get_tree().call_group("hud", "note", f.line)


## The model as it is with `left` mouthfuls to go.
func _show(left: int) -> void:
	var gone := MOUTHFULS - left
	var stages: Array = _parts.stages
	if stages.size() > 1:
		for i in stages.size():
			stages[i].visible = i == gone
	elif _parts.fill:
		var fill: Node3D = _parts.fill
		fill.visible = left > 0
		fill.position.y = _parts.rest.origin.y - gone * _parts.deep / 4.0
		fill.scale = _parts.rest.basis.get_scale() * Vector3(1.0 - 0.05 * gone, 1, 1.0 - 0.05 * gone)   # cups narrow toward the foot


var _seat: Node3D   ## the bag of groceries beside you as you drive

func _seat_bag() -> void:
	var car: Node3D = null
	if "groceries" in pile("togo"):
		for c in get_tree().get_nodes_in_group("player_car"):
			if c.driving:
				car = c
	if car == null or is_instance_valid(_seat) and _seat.get_parent() != car:
		if is_instance_valid(_seat):
			_seat.queue_free()
		_seat = null
	if car and _seat == null:
		_seat = ShopBasket.build_bag(GameState.g.get("bag", []))
		car.add_child(_seat)
		var at: Node3D = car.get_node("Model").find_child("CatSeat")
		_seat.global_transform = Transform3D(car.global_basis * Basis(Vector3.UP, PI), at.global_position if at else car.to_global(CarCat.SEAT))
	if _seat:
		_seat.visible = car.cat == null   # Biscuit has the seat when she rides along: the bag is in the back


func _process(_dt: float) -> void:
	_seat_bag()
	var h := _hands()
	if h.held == null or h.held_key != "food":
		return
	var H: Dictionary = HOLD[top("food")]
	var mug: bool = H.by == "mug"
	h.held.position = (Hands.MUG_LOW if mug else Vector3.ZERO).lerp(MOUTH, _raise)
	h.held.rotation.x = lerpf(Hands.MUG_TIP if mug else 0.0, 0.75 if H.get("sip", false) else 0.25, _raise)


# ---------------------------------------------------------------- in the hands

func _build_food(hands: Hands) -> Node3D:
	var f: Dictionary = pile("food")[-1]
	var g := _build(hands, f.id)
	_show(int(f.left))
	return g


func _build_togo(hands: Hands) -> Node3D:
	return ShopBasket.hold_bag(hands) if top("togo") == "groceries" else _build(hands, top("togo"))


## The cafe's hot chocolate is the inn's: its marshmallows are loose, so they float about (liquids.gd). food.glb's are one piece with the drink.
func _cocoa() -> Node3D:
	var mug := Hands.clone_item("Item_mug")
	var top_ := mug.find_child("CocoaTop", true, false) as Node3D
	top_.owner = null
	top_.get_parent().remove_child(top_)
	mug.free()
	top_.name = "cocoa_fill"
	top_.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.915), Vector3(0, -0.0064, 0))   # that mug is a little narrower
	return top_


func _build(hands: Hands, id: String) -> Node3D:
	var H: Dictionary = HOLD[id]
	var k: float = H.k
	var g := Node3D.new()
	var o := Node3D.new()
	g.add_child(o)
	_parts = {"stages": [], "fill": _cocoa() if id == "cocoa" else model(id + "_fill"), "deep": 0.0, "rest": Transform3D.IDENTITY}
	for i in MOUTHFULS:
		var m := model("%s_%d" % [id, i])
		if m:
			m.rotation.y += H.get("turn", 0.0)
			m.visible = i == 0
			o.add_child(m)
			_parts.stages.append(m)
	if _parts.fill:
		o.add_child(_parts.fill)
		_parts.deep = (_parts.fill as MeshInstance3D).get_aabb().position.y
		_parts.rest = _parts.fill.transform
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var box: AABB = (_parts.stages[0] as MeshInstance3D).get_aabb()
	o.scale = Vector3.ONE * k
	match H.by:
		"mug":
			o.position = Vector3(-0.06, -0.03, 0.06)
			o.rotation.y = 0.18   # its handle to the right, across the forearm
			var bar := o.transform * Vector3(box.end.x - 0.008, minf(box.size.y, 0.09) * 0.5, 0)
			_arm(g, hands, {"at": bar, "dir": Vector3(0.62, -0.5, 0.6), "along": Vector3.UP, "back": Vector3(1, 0.15, -0.55), "pose": "grip", "r": 0.007 * k, "scale": 1.45}, false)
		"palm":
			o.position = Vector3(-0.05, 0.0, 0.03)
			o.rotation = Vector3(0.45, -0.35, 0)   # tipped toward you
			_arm(g, hands, {"at": Vector3(0.0, -0.035, 0.05), "dir": Vector3(0.35, -0.35, 1), "roll": 3.39, "pose": "flat"}, false)
		"fist":
			o.position = Vector3(-0.05, -0.06, 0.04)
			o.rotation = Vector3(-0.12, 0, 0.14)
			_arm(g, hands, {"at": o.transform * Vector3(0, H.at, 0), "dir": Vector3(0.62, -0.5, 0.6), "along": Vector3.UP, "back": Vector3(1, 0.15, -0.55), "pose": "grip", "r": H.get("r", 0.0033) * k, "scale": 1.45}, false)
		"two":
			o.position = Vector3(-0.2, -0.1, 0.0)
			o.rotation.x = H.get("tip", 0.12)
			var mid := o.transform * Vector3(0, box.size.y * 0.42, box.get_center().z)
			for s in [1.0, -1.0]:
				_arm(g, hands, {"at": mid + Vector3(s * (box.size.x * 0.5 * k + 0.004), 0, 0), "dir": Vector3(s * 0.35, -0.3, 1),
					"along": Vector3(0, -s, 0), "back": Vector3(s, 0, 0), "pose": "flat"}, s < 0.0)
	return g


func _arm(g: Node3D, hands: Hands, spec: Dictionary, left: bool) -> void:
	g.add_child(hands._make_arm(spec, left))
