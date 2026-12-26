class_name FoodCounter
extends Node3D
## Ordering at a food place (shop.gd's diner, coffee shop, bakery, Scoop, Burger Moose, Summit Pies and picture house;
## gas_station.gd's counter). E, and whoever serves asks what you would like. E again picks the clay menu up off the counter:
## it comes up in both mittens, W/S, a number or the mouse picks a line, E or a click orders it. The menu goes back down, the
## keeper says the order aloud and the food is in their hands (town_food.gd). This node is where the menu lies.

const BOARDS := preload("res://assets/models/menus.glb")
const FAIR := ["fair", "popcart"]   ## the carnival's (carnival.gd), whose boards are in its own TownFood.FAIR
## Where each menu lies, in the shop's own space: clear of the till and whatever else is on that counter (`wrong`).
const LIES := {
	"diner": [Vector3(-0.2, 1.654, -4.36), 0.0], "cafe": [Vector3(0.3, 1.421, -5.12), 0.0], "bakery": [Vector3(-0.185, 1.341, -3.3), 0.0],
	"icecream": [Vector3(-0.05, 1.421, -5.2), 0.0], "burger": [Vector3(-0.7, 1.117, -5.55), 0.0], "pizza": [Vector3(2.04, 1.357, -6.12), 0.0],
	"fair": [Vector3(0.55, 1.10, 1.22), 0.0], "popcart": [Vector3(0.405, 0.985, 0.03), 0.0],
	"cinema": [Vector3(3.52, 1.116, -2.75), -PI / 2], "gas": [Vector3(-2.6, 1.266, -2.1), PI / 2]}
const PAGE := Rect2(-0.098, -0.088, 0.196, 0.236)   ## build_food.py's PAGE on the board, x across and z down it
const PAGE_UP := 0.0132      ## just over the board's blank page
const LEAVE := 3.5           ## m from the menu at which the offer lapses
const AWAY := 0.36           ## m in front of the eyes the menu is held, at the default field of view
const K := 1.14              ## and its size there
const TILT := -0.22
const RES := 3               ## the page's texture, against MenuPage's own units, while it is read

static var held := 0.0       ## 0..1, how far up a menu is in the hands: the notebook drops what they held (hands.drop)
var kind := ""
var place: Dictionary
var asked := false           ## they have asked what you would like
var open := false            ## the menu is in the keeper's hands
var page: MenuPage
var _vp: SubViewport
var _board: Node3D           ## the menu on the counter
var _rig: Node3D             ## and in the hands
var _k := 0.0
var _voice := []            ## who is serving: [name, role]
var _frame := -1


func _init(k: String) -> void:
	kind = k
	place = Menus.PLACES[k]
	name = "FoodCounter"
	position = LIES[k][0]
	rotation.y = LIES[k][1]


func _ready() -> void:
	ResourceLoader.load_threaded_request(TownFood.MODELS)   # in before the first order
	_vp = SubViewport.new()
	_vp.size = Vector2i(int(MenuPage.W), int(MenuPage.H))
	_vp.size_2d_override = _vp.size
	_vp.size_2d_override_stretch = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	page = MenuPage.new(place)
	_vp.add_child(page)
	add_child(_vp)
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = _vp.get_texture()
	paper.roughness = 0.9
	_board = _make_board(paper)
	_board.set_meta("moves", true)   # it is picked up (StaticBatch)
	add_child(_board)


func _make_board(paper: Material) -> Node3D:
	var all: Node = (load(TownFood.FAIR) if kind in FAIR else BOARDS).instantiate()
	var b := all.find_child("Menu_" + kind, true, false) as Node3D
	b.get_parent().remove_child(b)
	b.owner = null
	all.free()
	var q := MeshInstance3D.new()
	q.name = "Page"
	var m := PlaneMesh.new()
	m.size = PAGE.size
	q.mesh = m
	q.position = Vector3(PAGE.get_center().x, PAGE_UP, PAGE.get_center().y)
	q.material_override = paper
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(q)
	return b


func prompt() -> String:
	return "E: pick up the menu" if asked else "E: order at the counter"


## E at the counter. `hello` is the clerk's greeting, [] for nobody there: a voice from the back asks.
func use(who: String, role: String, hello: Array) -> void:
	if asked:
		pick_up()
		return
	_voice = [who if who != "" else "From " + place.off, role]
	_convo().start_voice(_voice[0], _voice[1], hello + [place.ask], func(): asked = true)


func _convo() -> Conversations:
	return (get_tree().get_first_node_in_group("guests_mgr") as Guests).convo


func _hands() -> Hands:
	return get_tree().get_first_node_in_group("player").hands


# ---------------------------------------------------------------- the menu in the hands

func pick_up() -> void:
	if open or GameState.ui_open:
		return
	if _rig == null:
		_build_rig()
	open = true
	_frame = Engine.get_process_frames()
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("page_up")
	page.said = ""
	page.sel = 0
	_draw_page(RES)


func put_down() -> void:
	if not open:
		return
	open = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Sfx.play("page_down")


func _draw_page(res: int) -> void:
	_vp.size = Vector2i(int(MenuPage.W), int(MenuPage.H)) * res
	page.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## In the hands' own 3D world, straight before the eyes: the board, and a mitten on each of its edges as on the notebook.
func _build_rig() -> void:
	var hands := _hands()
	_rig = Node3D.new()
	_rig.visible = false
	hands.view_root().add_child(_rig)
	var paper := ShaderMaterial.new()
	paper.shader = load("res://shaders/nb_sheet.gdshader")
	paper.set_shader_parameter("front_tex", _vp.get_texture())
	var b := _make_board(paper)
	b.rotation.x = PI / 2   # its face to the reader
	b.scale = Vector3.ONE * K
	var clay := (b as MeshInstance3D).get_active_material(0).duplicate() as BaseMaterial3D
	clay.emission_enabled = true   # held up it faces away from the hands' lamp: only their blue sky lit it, and wood went black
	clay.emission_texture = clay.albedo_texture
	clay.emission_energy_multiplier = 0.55
	(b as MeshInstance3D).set_surface_override_material(0, clay)
	_rig.add_child(b)
	for s in [1.0, -1.0]:
		var at := Vector3(s * 0.108 * K, -0.07 * K, 0.006)
		_rig.add_child(hands._make_arm({"at": at, "dir": Vector3(s * 0.12, -0.34, 0.42), "along": Vector3.UP, "back": Vector3(s, 0, -0.35),
			"pose": "book", "scale": Hands.ARM_SCALE * 0.76}, s < 0.0))


func _exit_tree() -> void:   # the town unloads as you drive off
	put_down()
	if is_instance_valid(_rig):
		_rig.queue_free()
		held = 0.0


func _process(dt: float) -> void:
	if asked and not open and _hands().get_parent().global_position.distance_to(global_position) > LEAVE:
		asked = false
	if _k == 0.0 and not open:
		return
	_k = clampf(_k + (dt / 0.36 if open else -dt / 0.28), 0.0, 1.0)
	var hands := _hands()
	var e := smoothstep(0.0, 1.0, _k)
	held = e
	_board.visible = _k == 0.0
	_rig.visible = _k > 0.0
	var wide := tan(deg_to_rad(hands.view_camera().fov * 0.5)) / tan(deg_to_rad(34.0))
	_rig.position = Vector3(0, 0.0 - (1.0 - e) * 0.5, -AWAY / wide)
	_rig.rotation.x = TILT - (1.0 - e) * 0.8
	if _k == 0.0:
		page.sel = -1
		_draw_page(1)


## The line under the mouse, -1 off the list.
func _hover() -> int:
	var mp := get_viewport().get_mouse_position()
	var i := row_at(_hands().view_camera().project_ray_origin(mp), _hands().view_camera().project_ray_normal(mp))
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if i >= 0 else Input.CURSOR_ARROW)
	return i


## The line of the menu a ray through the hands' world meets, -1 for none.
func row_at(from: Vector3, dir: Vector3) -> int:
	var q := (_rig.find_child("Page", true, false) as Node3D).global_transform.affine_inverse()
	var at = Plane(Vector3.UP, 0.0).intersects_ray(q * from, q.basis * dir)
	if at == null:
		return -1
	return page.row_at(Vector2(at.x / PAGE.size.x + 0.5, at.z / PAGE.size.y + 0.5) * page.size)


func select(i: int) -> void:
	page.sel = posmod(i, place.items.size())
	page.said = ""
	Sfx.play("tick")
	_draw_page(RES)


func _unhandled_input(e: InputEvent) -> void:
	if not open or Engine.get_process_frames() == _frame:
		return
	if e.is_action_pressed("ui_cancel"):
		put_down()
	elif e is InputEventKey and e.pressed and not e.echo:
		var key: int = e.physical_keycode
		if key >= KEY_1 and key < KEY_1 + place.items.size():
			select(key - KEY_1)
		elif key == KEY_W or key == KEY_UP:
			select(page.sel - 1)
		elif key == KEY_S or key == KEY_DOWN:
			select(page.sel + 1)
		elif e.is_action_pressed("interact") or key == KEY_ENTER or key == KEY_SPACE:
			order(page.sel)
	elif e is InputEventMouseMotion:
		var i := _hover()
		if i >= 0 and i != page.sel:
			select(i)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _hover()
		if i >= 0:
			order(i)
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the order

## Puts the menu down and says it aloud. False (and the menu says so) when the purse is short.
func order(i: int) -> bool:
	var it: Dictionary = place.items[i]
	if int(GameState.g.coins) < int(it.price):
		page.sel = i
		page.said = "Not enough coins for that"
		Sfx.play("ui_no")
		_draw_page(RES)
		return false
	put_down()
	var script := [{"you": it.say}, place.served, {"do": _hand_over.bind(it)}]
	if it.has("watch"):
		script.append({"you": it.line})
	return _convo().start_voice(_voice[0], _voice[1], script)


func _hand_over(it: Dictionary) -> void:
	GameState.g.coins = int(GameState.g.coins) - int(it.price)
	Sfx.play("coins")
	if place == Menus.PLACES.burger or place == Menus.PLACES.diner:
		Sfx.play("order_bell")
	if it.id == "popcorn":
		Sfx.play("popcorn_scoop")
	if it.has("watch"):   # the matinee: seen on the spot, nothing to hold
		GameState.save_game()
	else:
		TownFood.give(it)


## The --check harness: the menu lies on this counter, on nothing else, and nothing stands on it. "" when it does.
func wrong(shop: Node3D) -> String:
	var lo := INF
	var hi := -INF
	var foot := AABB(Vector3(-0.12, -0.3, -0.2), Vector3(0.24, 0.8, 0.37))
	var tris := []
	for mi: MeshInstance3D in shop.find_children("*", "MeshInstance3D", true, false):
		if is_ancestor_of(mi):
			continue
		var xf := global_transform.affine_inverse() * mi.global_transform
		if (xf * mi.get_aabb()).intersects(foot):
			var f := xf * mi.mesh.get_faces()
			for i in range(0, f.size(), 3):
				if AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2]).intersects(foot):
					tris.append_array([f[i], f[i + 1], f[i + 2]])
	for x in range(-11, 12, 3):
		for z in range(-19, 17, 3):
			var top := -INF
			var from := Vector3(x * 0.01, 0.5, z * 0.01)
			for i in range(0, tris.size(), 3):
				var h = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, tris[i], tris[i + 1], tris[i + 2])
				if h != null:
					top = maxf(top, h.y)
			lo = minf(lo, top)
			hi = maxf(hi, top)
	if lo < -0.012 or hi > 0.006:
		return "the %s menu doesn't lie flat on its counter: what is under it is %.3f to %.3f m off" % [kind, lo, hi]
	return ""
