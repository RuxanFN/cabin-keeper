class_name Vinyl
extends Node3D
## The record shelf and the gramophone (Kevin, 2026-12-25). E at the shelf leans in: A/D (or the wheel) slides one sleeve after
## another out and turns its cover to you, E takes it, Esc leans back. The record is then in your hands (`n.vinyl`), and E at the
## gramophone puts it on; the one that was on comes back to your hands. The sleeve of the record that is on (`g.platter`) stands on top of
## the shelf. Both are in the cabin from the first night. Models: blender/build_vinyl_shelf.py. Added by inn.gd,
## in the inn's own space. Leaning in is a menu to the rest of the game (`GameState.ui_open`): the clock waits.

const MODEL := preload("res://assets/models/vinyl_shelf.glb")
const AT := Vector3(2.92, 1.45, -2.93)          ## the shelf's middle on the back wall, over Biscuit's basket
const PLAYER_AT := Vector3(3.55, 0, -2.35)      ## the gramophone (InnDress.PLACES)
const FIRST := "Cocoa Rings"                    ## the record that comes with the player
const PITCH := 0.0204                           ## from one record to the next (build_vinyl_shelf.py): 3 mm between 17.4 mm sleeves
const HALF := 0.131                             ## half a sleeve
const EYE := Vector3(0, 0.30, 1.2)              ## where you lean in to, from the shelf
const LOOK := Vector3(0, 0.255, 0.5)
const FOV := 44.0
const LAMP := 0.5
const LEAN := 0.45                              ## s
const FLIP := 4.5                               ## how fast a sleeve comes out, 1/s

var browsing := false
var pick := 0
var shelf: Node3D
var sleeves: Array[Node3D] = []
var _inner: Array = []           ## per sleeve [its inside, its disc, its cover]
var _titles: Array = Sfx.RECORDS.keys()
var _out: Array[float] = []      ## 0 in its place on the shelf .. 1 in front of you, per sleeve
var _taken := -1                 ## the sleeve on its way into your hands
var _take_k := 0.0
var _view := 0.0
var _cam: Camera3D
var _lamp: OmniLight3D           ## pale light on the covers while you lean in: by the fire's alone blue is black
var _body: CollisionShape3D
var _ui: CanvasLayer
var _name_box: VBoxContainer
var _shown := ""                 ## what the hint shows, and at which size
var deck: VinylDeck              ## the gramophone
var _rest: Node3D                ## the little stand its arm lies on
var _lift: Node3D                ## the brass tab its arm is held by
var _held_title := ""


func _ready() -> void:
	add_to_group("vinyl")
	name = "Vinyl"
	_build_shelf()
	deck = VinylDeck.new(self)
	add_child(deck)
	var gram := get_parent().find_child("Decor_gramophone", true, false) as Node3D
	if gram:
		deck.build(gram, _lift)
		gram.add_child(_rest)   # shown with it
	var at_shelf := _usable(AT + Vector3(0, 0.15, 0.25), 1.75, 0.3)
	at_shelf.label = shelf_prompt
	at_shelf.used.connect(func(p): use_shelf(p))
	var at_player := _usable(PLAYER_AT + Vector3(0, 0.85, 0), 1.8, 0.3)
	at_player.label = player_prompt
	at_player.used.connect(func(p): use_player(p))
	Hands.carried["vinyl"] = {"has": func(): return in_hand() != "", "build": _build_held, "name": in_hand}
	_place_sleeves(0.0)


func _exit_tree() -> void:
	if browsing or deck.open:
		_close()
	if Hands.carried.get("vinyl", {}).get("build", Callable()).get_object() == self:   # the title's backdrop inn leaves after the game's inn registered its own
		Hands.carried.erase("vinyl")


func _usable(at: Vector3, radius: float, pick_r: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_r
	add_child(u)
	return u


# ---------------------------------------------------------------- what is where

## The record on the player, "" for none. A save from before the shelf, or one that names a song that is gone, has the first.
static func platter() -> String:
	var t := str(GameState.g.get("platter", FIRST))
	return t if t == "" or Sfx.RECORDS.has(t) else FIRST


static func in_hand() -> String:
	return str(GameState.n.get("vinyl", ""))


func _on_shelf(i: int) -> bool:
	return _titles[i] != platter() and _titles[i] != in_hand()


# ---------------------------------------------------------------- the prompts and E

func shelf_prompt() -> String:
	if browsing or deck.open or _view > 0.0:
		return ""
	return "E: put the record back (%s)" % in_hand() if in_hand() != "" else "E: choose a record"


func player_prompt() -> String:
	if browsing or deck.open or _view > 0.0:
		return ""
	if in_hand() != "":
		return "E: put the record on (%s)" % in_hand()
	if platter() == "":
		return "Choose a record from the shelf"
	return ("E: take the record off (%s)" if Sfx.record_on() else "E: play the record (%s)") % platter()


func use_shelf(p: Node3D) -> void:
	if shelf_prompt() == "":
		return
	if in_hand() != "":
		_out[_titles.find(in_hand())] = 1.0   # from your hands: in front of the shelf, and in it goes
		GameState.n["vinyl"] = ""
		Sfx.play("lp_return", to_global(AT), 0.44)
		return
	browsing = true
	_taken = -1
	GameState.ui_open = true
	if not _on_shelf(pick):
		_step(1)
	Sfx.play("lp_cover", to_global(AT), 0.31)
	if "hands" in p:
		p.hands.set_shown(false)


func use_player(p: Node3D) -> void:
	if not player_prompt().begins_with("E: "):
		return
	deck.start()
	GameState.ui_open = true
	if "hands" in p:
		p.hands.set_shown(false)


# ---------------------------------------------------------------- choosing

## The next record on the shelf in direction `d`, round the ends.
func _step(d: int) -> void:
	for k in _titles.size():
		pick = posmod(pick + d, _titles.size())
		if _on_shelf(pick):
			return


func flip(d: int) -> void:
	_step(d)
	Sfx.play("lp_flip", to_global(AT), 0.33, 1.04 if d > 0 else 0.94)


func take() -> void:
	GameState.n["vinyl"] = _titles[pick]
	_taken = pick
	_take_k = 0.0
	Sfx.play("lp_take", to_global(AT), 0.43)
	_close()


func _close() -> void:
	if browsing and _taken == -1:
		Sfx.play("lp_return", to_global(AT), 0.29)
	browsing = false
	if deck.open:
		deck.close()
	GameState.ui_open = false


## The deck is done: back to your own eyes.
func lean_back() -> void:
	_close()


## A sleeve like the one on the shelf, for the deck's hands: empty, its record is the player's own disc.
func sleeve_of(title: String) -> Node3D:
	var i := _titles.find(title)
	var s := sleeves[i].duplicate() as Node3D
	s.visible = true
	s.find_child("SleeveInside*", true, false).visible = true
	s.find_child("SleeveDisc*", true, false).visible = false
	return s


## While you are leaning in every key and the mouse are the shelf's, or the player's.
func _input(e: InputEvent) -> void:
	if not (browsing or deck.open) or not (e is InputEventKey or e is InputEventMouse or e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if browsing:
		flip_input(e)
	else:
		deck_input(e)


func deck_input(e: InputEvent) -> void:
	var click: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	if e.is_action_pressed("ui_cancel") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		_close()
	elif click and e.pressed:
		deck.grab()
	elif click or e is InputEventMouseMotion and not e.button_mask & MOUSE_BUTTON_MASK_LEFT:   # or let go of while the window was away
		deck.drop()
	elif e is InputEventMouseMotion:
		deck.drag(e.relative)
	elif e.is_action_pressed("interact"):
		deck.press()
	elif e.is_action_released("interact"):
		deck.release()


func flip_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		_close()
	elif e.is_action_pressed("left", true) or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
		flip(-1)
	elif e.is_action_pressed("right", true) or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		flip(1)
	elif e.is_action_pressed("interact") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		take()


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 6400.0:
		return   # nobody within 80 m to see it
	_place_sleeves(dt)
	_lean(dt)
	_hint()
	if _held_title != "" and in_hand() != _held_title:   # another record in the same mittens
		_held_title = in_hand()
		var p := get_tree().get_first_node_in_group("player")
		if p and "hands" in p and p.hands.held_key == "vinyl":
			p.hands.held_key = ""


# ---------------------------------------------------------------- the shelf

func _build_shelf() -> void:
	var lib := MODEL.instantiate()
	shelf = InnDress.bit("VinylShelf")
	shelf.position = AT
	add_child(shelf)
	for i in _titles.size():
		var s := lib.get_node("Sleeve_%02d" % i) as Node3D
		s.owner = null
		lib.remove_child(s)
		shelf.add_child(s)
		sleeves.append(s)
		_out.append(0.0)
		_inner.append(["SleeveInside*", "SleeveDisc*", "SleeveCover*"].map(func(n): return s.find_child(n, true, false)))   # Blender numbers the later ones
	_rest = lib.get_node("ArmRest")
	_rest.owner = null
	lib.remove_child(_rest)
	_lift = lib.get_node("FingerLift")
	_lift.owner = null
	lib.remove_child(_lift)
	lib.free()
	var body := StaticBody3D.new()   # its own, not in the baked colliders: only there with the player
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(0.54, 0.5, 0.32)
	_body.position = AT + Vector3(0, 0.12, 0.16)
	body.add_child(_body)
	add_child(body)


## In its place: foot on the board, spine to the room, leaning a little on its neighbour.
## Neighbours' leans differ by at most .0075 rad, so their tops (26 cm up) close the 3 mm gap by 2 mm at most.
static func _home(i: int) -> Transform3D:
	var lean := -0.030 - 0.004 * sin(i * 2.4)
	return Transform3D(Basis(Vector3.BACK, lean) * Basis(Vector3.UP, PI / 2), Vector3((i - (Sfx.RECORDS.size() - 1) / 2.0) * PITCH - 0.004, 0.001, 0.0125 + HALF))


## Out `k` of the way: up over the lip and straight out with its spine first, then the cover comes round to you.
## It keeps its lean until it is clear of its neighbours (.30 * a past the sleeve's 26.2 cm at a > .88): 3 mm leaves no room to straighten.
static func _pose(i: int, k: float) -> Transform3D:
	var home := _home(i)
	var a := smoothstep(0.0, 0.5, k)
	var b := smoothstep(0.45, 1.0, k)
	var at := home.origin + Vector3(0, 0.02 * smoothstep(0.0, 0.12, k), 0.30 * a)
	at = at.lerp(Vector3(home.origin.x * 0.35, 0.17, 0.50), b)
	return Transform3D(Basis(Vector3.RIGHT, -0.05 * b) * Basis(Vector3.BACK, lerpf(home.basis.get_euler(EULER_ORDER_ZXY).z, 0.0, smoothstep(0.88, 1.0, a))) * Basis(Vector3.UP, PI / 2 * (1.0 - b)), at)


## The record that is on: its sleeve stands on top against the rail, face out.
static func _stand() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.24), Vector3(0, 0.303, 0.207))


func _place_sleeves(dt: float) -> void:
	for i in sleeves.size():
		var s := sleeves[i]
		var t: String = _titles[i]
		if i == _taken:   # past you, down into your hands
			_take_k += dt / 0.22
			s.transform = _pose(i, 1.0).translated(Vector3(0, -0.05, 0.55) * _take_k * _take_k)
			s.visible = _take_k < 1.0
			if _take_k >= 1.0:
				_taken = -1
				_out[i] = 0.0
			continue
		s.visible = t != in_hand() and t != deck.aside and not (t == deck.title and deck.t < 3.0)
		var want := 1.0 if browsing and i == pick else 0.0
		if want > 0.0:   # one at a time in front of the shelf
			for j in sleeves.size():
				if j != i and _out[j] > 0.45:
					want = 0.0
		_out[i] = move_toward(_out[i], want, dt * FLIP)
		s.transform = _stand() if t == platter() else _pose(i, _out[i])
		var near := _out[i] > 0.0 or t == platter()
		_inner[i][0].visible = near   # on the shelf the open side faces the wall
		_inner[i][1].visible = near and t != platter()   # that one is on the player
		_inner[i][2].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The view glides from your eyes to the shelf and back (as Cooking._pot_view).
func _lean(dt: float) -> void:
	var was := _view
	_view = move_toward(_view, 1.0 if browsing or deck.open else 0.0, dt / LEAN)
	if _view == 0.0 and was == 0.0:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not "cam" in p:
		return
	if _view == 0.0:
		if _cam and _cam.current:
			p.cam.make_current()
		_lamp.visible = false
		p.hands.set_shown(true)
		deck.settled()
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color("fff0dc")
		_lamp.omni_range = 2.0
		_lamp.light_specular = 0.2
		add_child(_lamp)
	if was == 0.0:
		_cam.near = p.cam.near
		_cam.far = p.cam.far
		_cam.cull_mask = p.cam.cull_mask
		_cam.attributes = p.cam.attributes
		_cam.make_current()
	var e := smoothstep(0.0, 1.0, _view)
	_lamp.light_energy = LAMP * e
	_lamp.visible = true
	var there := Transform3D(Basis.looking_at(LOOK - EYE), AT + EYE)
	_lamp.position = AT + Vector3(-0.35, 0.62, 1.15)
	if deck.in_use():
		there = deck.transform * deck.eyes()
		_lamp.position = deck.transform * deck.lamp()
	there = global_transform.orthonormalized() * there
	_cam.global_transform = (p.cam.get_global_transform_interpolated() as Transform3D).orthonormalized().interpolate_with(there, e)
	_cam.fov = lerpf(p.cam.fov, FOV, e)


## The song's name and the keys, low on the screen while you choose.
func _hint() -> void:
	var say: Array = [_titles[pick], [["A D", "choose"], ["E", "take it"], ["ESC", "back"]]] if browsing else deck.hint() if deck.open else []
	var now := "%s|%s|%s" % [say, PixelHud.sizes(), get_viewport().get_visible_rect().size] if say else ""
	if now == _shown:
		return
	_shown = now
	if _ui == null:
		_ui = CanvasLayer.new()
		_ui.layer = 3
		add_child(_ui)
	if _name_box:
		_name_box.get_parent().queue_free()   # with its dark edge
		_name_box = null
	if now == "":
		return
	var p := PixelUi.px()
	_name_box = PixelHud.column(4)
	_name_box.add_child(PixelHud.text(String(say[0]), PixelUi.GOLD))
	var keys := PixelHud.row(6)
	for pr in say[1]:
		var pair := PixelHud.row(2)
		pair.add_child(PixelHud.key(pr[0]))
		pair.add_child(PixelHud.text(pr[1]))
		keys.add_child(pair)
	_name_box.add_child(keys)
	for c in _name_box.get_children():
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var edge := PixelHud.rimmed(_ui)
	edge.material.set_shader_parameter("art", float(p))
	edge.add_child(_name_box)
	_name_box.reset_size()
	var vp := get_viewport().get_visible_rect().size
	_name_box.position = (Vector2((vp.x - _name_box.size.x) / 2.0, vp.y - _name_box.size.y - 14 * p) / p).floor() * p


# ---------------------------------------------------------------- in the hands

## The sleeve in your right mitten, low and to the side, so you see the gramophone past it.
func _build_held(hands: Hands) -> Node3D:
	_held_title = in_hand()
	var i := _titles.find(_held_title)
	if i < 0:
		return null
	var g := Node3D.new()
	var s := sleeves[i].duplicate() as Node3D
	s.visible = true
	for m in s.get_children():
		m.visible = true
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.transform = Transform3D(Basis.from_euler(Vector3(-0.32, -0.30, -0.06)) * Basis.from_scale(Vector3.ONE * 0.86), Vector3(-0.03, -0.17, -0.12))
	g.add_child(s)
	var arm := hands._make_arm({"at": Vector3(0.082, -0.10, -0.075), "dir": Vector3(0.35, -0.45, 1), "along": Vector3(0, -1, 0), "back": Vector3(1, 0, 0), "pose": "flat"}, false)
	if arm:
		g.add_child(arm)
	return g
