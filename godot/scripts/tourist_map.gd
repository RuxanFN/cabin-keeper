class_name TouristMap
extends Node
## The keeper's fold-out tourist map of Maplewood Falls (M), once they have taken one from the stand at the station (station.gd, `g.hasMap`). It comes up folded in both mittens, cover first, pleats out sideways,
## drops its lower half and a red pin lands where the keeper is; M or Esc folds it away. Held as the notebook is (notebook.gd): in the hands' own
## world, the night going on behind it. The clay sheet and pin are build_tourist_map.py's, the picture bake_tourist_map.py's, what stands up on it bake_map_relief.py's.
##
## The map is drawn, not to scale, so the pin goes by `anchors`: places known both in the world and on the paper. Near one it
## stands on it, between them it is weighed from all, nearest most.
##
## At the wheel the mouse moves a pointer on it, and a click anywhere plants the flag there (`g.route`, drive_map.gd): the way is
## drawn on the map, and the minimap (hud_minimap.gd) leads you along it. A click on the flag's own place takes it down.

const ART := "res://assets/ui/map/"
const SIZE := Vector2(0.40, 0.25)   ## the sheet, in metres
const PANEL := 0.08
const SHUT := 1.52                  ## how far the pleats stand folded and opened out, radians
const FLAT := 0.10
const POSE_POS := Vector3(0, -0.008, -0.36)
const POSE_TILT := -0.24
const POSE_SCALE := 1.24
const HOLD := 0.012                 ## how far over the fold the mittens hold it, folded
const HELD := -0.048                ## and open, clear of Home
const OPEN_SECS := 2.0
const SHUT_SECS := 1.0
const CARD := 0.68                 ## how much of the screen's height the picture takes
const LOOK_SECS := 1.0              ## how long the first one, off the stand, stays unfolded

var hands: Hands
var open := false
var k := 0.0                        ## 0 lowered, folded .. 1 raised, unfolded
var rig: Node3D
var pin: Node3D
var pin_uv := Vector2(-1, -1)       ## where the pin stands on the sheet, 0..1
var _turn: Node3D
var _mat: ShaderMaterial
var _arms: Array = []
var _t := 0.0
var _glance := INF                  ## s until it folds itself away
var _heard := 0
var _data := {}
var _folds := []                    ## how far each of the five panels stands, radians
var _crease := PackedVector2Array()
var _phi := PI                      ## how far the lower half is folded up
var _curl := 0.0
var card: CanvasLayer               ## the map as a picture on the screen, where there are no mittens to hold it: at the wheel, on a lift or a ride
var _dot: Control
var _ink: Control                   ## the way, the flag and the pointer, drawn over the card
var _line_under: HBoxContainer      ## what a click does
var _mouse := Vector2.ZERO          ## the pointer, on the card
var _under := {}                    ## the place under it (DriveMap.pick)
var _way := PackedVector2Array()    ## the way, as drawn on the sheet
var _wait := 0.0
var _known := []                    ## `anchors`, once the road is there to be known: working them out took a frame of the opening


func _ready() -> void:
	add_to_group("tourist_map")
	_data = JSON.parse_string(FileAccess.get_file_as_string(ART + "tourist_map.json"))
	get_tree().create_timer(3.0).timeout.connect(func():   # built while the night settles in, as the notebook is, or the first M hitches
		if rig == null:
			_build()
		_warm())


func _notebook() -> Notebook:
	return get_tree().get_first_node_in_group("notebook") as Notebook


## `glance`: a look at it, and it goes away by itself.
func open_map(glance := false) -> void:
	if open or not GameState.g.hasMap or GameState.ui_open or _notebook() == null or _notebook().busy():
		return
	if _no_hands():
		_show_card()
		return
	if rig == null:
		_build()
	if rig == null:
		return
	open = true
	_glance = LOOK_SECS if glance else INF
	_heard = 0
	Sfx.play("page_up")
	pin_uv = locate()
	GameState.ui_open = true
	GameState.n["nbOpen"] = true   # the night clock keeps running, as while reading the notebook


## Draw the map once where it cannot be seen, so its shader and pictures are on the graphics card before the first M.
func _warm() -> void:
	while not _all_there():
		await get_tree().create_timer(2.0).timeout
	if rig == null or open or k > 0.0:
		return
	_places()
	pose(0.0)
	rig.position = Vector3(0, 0, -0.5)
	rig.scale = Vector3.ONE * 0.0001
	rig.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	rig.scale = Vector3.ONE
	if not open:
		rig.visible = false


func close() -> void:
	if not open:
		return
	open = false
	Sfx.play("page_down")
	GameState.ui_open = false
	GameState.n["nbOpen"] = false


## Your own hands are put away (in the car, on a ride). A taxi brings them back out for the map (taxi.gd).
func _no_hands() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.hands == null or player.hands._layer == null or player.hands._layer.visible and player.process_mode != Node.PROCESS_MODE_DISABLED:
		return false
	return get_tree().get_nodes_in_group("taxi").all(func(t): return t._sitter == null)


## Nothing stops for it: you drive on with it up, and the pin keeps up with you.
func _show_card() -> void:
	Sfx.play("page_up")
	card = CanvasLayer.new()
	card.layer = 3
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PixelUi.theme()
	card.add_child(root)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 5 * PixelUi.px())
	mid.add_child(col)
	var pic := TextureRect.new()
	pic.texture = load(ART + "tourist_map.png")
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size = Vector2(1.6, 1.0) * floorf(get_viewport().get_visible_rect().size.y * CARD)
	col.add_child(pic)   # the paper alone, no panel behind it (Kevin, 2027-01-01)
	_dot = PixelUi.fit(PixelUi.icon_rect("map_pin"), Vector2(9, 14)) as Control
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ink.draw.connect(_draw_ink)
	pic.add_child(_ink)
	pic.add_child(_dot)
	_line_under = PixelHud.row(4)
	_line_under.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_line_under.modulate.a = 0.0   # until there is somewhere to go: the road may still be on its way in
	_line_under.add_child(PixelHud.key("Click"))
	_line_under.add_child(PixelHud.text(""))
	col.add_child(_line_under)
	_mouse = pic.custom_minimum_size / 2.0
	_wait = 0.0
	add_child(card)
	_place_dot()
	_step_back(true)


func _place_dot() -> void:
	pin_uv = locate()
	var pic := _dot.get_parent() as Control
	_dot.position = (pin_uv * pic.custom_minimum_size - _dot.get_combined_minimum_size() * Vector2(0.5, 1.0)).round()   # on its point


func _step_back(on: bool) -> void:
	var car := get_tree().get_first_node_in_group("player_car")
	if car:
		car.step_back(on)


func _drop_card() -> void:
	_step_back(false)
	Sfx.play("page_down")
	card.queue_free()
	card = null


func _build() -> void:
	var player := get_tree().get_first_node_in_group("player")
	hands = (player.hands as Hands) if player else null
	if hands == null:
		return
	var root: Node = (load("res://assets/models/tourist_map.glb") as PackedScene).instantiate()
	rig = Node3D.new()
	rig.visible = false
	hands.view_root().add_child(rig)
	_turn = Node3D.new()
	_turn.scale = Vector3.ONE * POSE_SCALE
	rig.add_child(_turn)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet := root.find_child("Map_sheet", true, false) as MeshInstance3D
	pin = root.find_child("Map_pin", true, false)
	for n in [sheet, pin]:
		n.get_parent().remove_child(n)
		n.owner = null
		_turn.add_child(n)
	root.free()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/tourist_map.gdshader")
	_mat.set_shader_parameter("front_tex", load(ART + "tourist_map.png"))
	_mat.set_shader_parameter("relief_tex", load(ART + "tourist_map_relief.png"))
	_mat.set_shader_parameter("back_tex", load(ART + "tourist_map_back.png"))
	sheet.material_override = _mat
	sheet.lod_bias = 128.0   # the flat sheet's own simplified levels bend differently, and its layers cut through each other
	sheet.custom_aabb = AABB(Vector3(-0.25, -0.15, -0.15), Vector3(0.5, 0.3, 0.3))
	for s: float in [1.0, -1.0]:   # the notebook's own mittens, thumb over the front
		var a: Node3D = hands._make_arm(_grip(s, Vector3(s * SIZE.x / 2 * POSE_SCALE, 0, 0)), s < 0.0)
		if a:
			rig.add_child(a)
			_arms.append([s, a])


## A mitten with the paper's edge at `edge` (in the rig) between thumb and palm.
func _grip(s: float, edge: Vector3) -> Dictionary:
	var at := edge + Vector3(-s * 0.004, 0, 0.012)
	var shoulder := Basis.from_euler(Vector3(POSE_TILT, 0, 0)).inverse() * (Vector3(s * 0.2, -0.36, 0.08) - POSE_POS)
	return {"at": at, "dir": shoulder - at, "along": Vector3(0, 1, 0), "back": Vector3(s, 0, -0.35), "pose": "book", "scale": Hands.ARM_SCALE * 0.76}


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_t += dt
	if card:
		if GameState.ui_open or not _no_hands() or GameState.n.is_empty() or GameState.n.get("over", false):   # a menu, or you got out
			_drop_card()
		else:
			_place_dot()
			_follow(dt)
	if open and (GameState.n.is_empty() or GameState.n.get("over", false)):
		close()   # the night ended under it
	if k <= 0.0 and not open or rig == null:
		return
	if open and k >= 1.0:
		_glance -= dt
		if _glance <= 0.0:
			close()
	k = clampf(k + (minf(dt, 1.0 / 30.0) / OPEN_SECS if open else -dt / SHUT_SECS), 0.0, 1.0)   # capped steps, so a slow frame cannot make it jump
	var nb := _notebook()
	hands.drop = maxf(Notebook._smoother(clampf(k * 3.0, 0.0, 1.0)), maxf(FoodCounter.held, Notebook._smoother(nb.k) if nb else 0.0)) * 0.5
	rig.visible = k > 0.0
	pose(k)
	var step := 0 if k < 0.26 else 1 if k < 0.60 else 2 if k < 0.95 else 3   # a rustle as it spreads and as it drops open, a tap for the pin
	if open and step > _heard:
		_heard = step
		if step < 3:
			Sfx.play("flip")


## 0 before `a`, 1 after `b`, and no jerk at either end.
static func _part(x: float, a: float, b: float) -> float:
	return Notebook._smoother(clampf((x - a) / (b - a), 0.0, 1.0))


## The whole unfolding from one number. Every part starts before the last has finished, so the paper is never at a stop: up (to 0.45),
## the pleats drawn out one after another (0.16 to 0.68), the lower half falling open once they are near flat (0.49 to 0.90) and
## settling, the pin.
func pose(x: float) -> void:
	var up := _part(x, 0.0, 0.45)
	var turn := _part(x, 0.14, 0.54)
	var drop := _part(x, 0.49, 0.90)
	_folds.clear()
	for c in 5:   # from the right hand's side across to the left's
		_folds.append(lerpf(SHUT, FLAT, _part(x, 0.16 + 0.03 * (4 - c), 0.56 + 0.03 * (4 - c))))
	_crease = creases(_folds)
	var s := clampf((x - 0.80) / 0.20, 0.0, 1.0)
	_phi = PI * (1.0 - drop) - 0.3 * sin(PI * s) * s * (1.0 - s)   # it swings a little past flat, and back
	_curl = -0.7 * sin(PI * drop) * drop                           # its free edge trails behind
	_mat.set_shader_parameter("crease", _crease)
	_mat.set_shader_parameter("phi", _phi)
	_mat.set_shader_parameter("curl", _curl)
	_mat.set_shader_parameter("belly", 0.007 * sin(PI * _part(x, 0.16, 0.95)))   # paper bends as it is pulled
	var sway: float = hands._sway.x
	rig.position = POSE_POS + Vector3(sway * 0.4, -(1.0 - up) * 0.42 + sin(_t * 1.3) * 0.002, (1.0 - turn) * 0.03)
	rig.basis = Basis.from_euler(Vector3(POSE_TILT - (1.0 - up) * 0.9 + sin(_t * 0.9) * 0.005, sway * 0.6, sin(_t * 0.7) * 0.004))
	_turn.rotation.y = -PI / 2 * (1.0 - turn)   # shut, the pleats stand edge on: turned so the cover faces you
	_turn.position.y = -SIZE.y / 4 * POSE_SCALE * (1.0 - drop)   # half as tall while folded: kept in the middle
	for a in _arms:   # each mitten keeps to the sheet's own edge, just over the fold; the thumb lets the lower half by and takes hold of it
		var q: Vector2 = _crease[5 if a[0] > 0.0 else 0]
		var edge := _turn.transform * Vector3(q.x, lerpf(HOLD, HELD, drop), q.y)
		var g := _grip(a[0], edge + Vector3(a[0] * 0.012 * sin(PI * drop), 0, 0))
		hands._aim_arm(a[1], g.at, g.dir, g.along, false, g.scale, g.back)
	var land := _part(x, 0.88, 1.0)
	pin.visible = land > 0.0
	pin.position = fold(pin_uv) + Vector3(0, 0, 0.0009) + Vector3(0, 0.02, 0.05) * (1.0 - land)   # on the clay's face
	pin.rotation = Vector3(-0.55, 0.30, 0)


## The six fold lines down the sheet (x and z), each panel standing at its own angle, the whole centred.
static func creases(folds: Array) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO])
	for c in 5:
		out.append(out[c] + Vector2(cos(folds[c]), sin(folds[c]) * (-1.0 if c % 2 == 0 else 1.0)) * PANEL)
	var mid := (out[0] + out[5]) * 0.5
	for i in 6:
		out[i] -= mid
	return out


## Where a spot on the sheet is, folded as it is now: the shader's own sum (without the belly, which is gone by the time the pin lands).
func fold(uv: Vector2) -> Vector3:
	var c := clampi(int(uv.x * 5.0), 0, 4)
	var q := _crease[c].lerp(_crease[c + 1], uv.x * 5.0 - c)
	var y := (0.5 - uv.y) * SIZE.y
	if y >= 0.0:
		return Vector3(q.x, y, q.y)
	var a := _phi + _curl * -y / (SIZE.y * 0.5)
	return Vector3(q.x, y * cos(a), q.y - y * sin(a))


# ---------------------------------------------------------------- you are here

## The keeper's place on the sheet.
func locate() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return place(player.global_position, _places())


func _places() -> Array:
	if not _known.is_empty():
		return _known
	if not _all_there():
		return anchors()
	_known = anchors()
	return _known


## Whether everything `anchors` asks about has loaded.
func _all_there() -> bool:
	var w := get_tree().current_scene.get_node_or_null("World")
	return w != null and w.road != null and not w.road.path.is_empty() and get_tree().get_first_node_in_group("sled_run") != null


static func place(at: Vector3, known: Array) -> Vector2:
	var sum := Vector2.ZERO
	var all := 0.0
	for a in known:
		var w := 1.0 / pow(maxf(Vector2(at.x, at.z).distance_squared_to(a[0]), 0.25), 2.0)
		sum += a[1] * w
		all += w
	return sum / all


## [world x and z, place on the sheet], for whatever of the world is there yet.
func anchors() -> Array:
	var out := []
	var inn := get_parent() as Node3D
	_know(out, inn.global_position, _uv(_data.home))
	var run := get_tree().get_first_node_in_group("sled_run")
	if run:
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SledRun.COURSE))
		_line(out, range(c.x.size()).map(func(i): return run.to_global(Vector3(c.x[i], 0, c.z[i]))), _data.sled, 8)
	var w := get_tree().current_scene.get_node_or_null("World")
	var road = w.road if w else null
	if road == null or road.path.is_empty():
		return out
	var world := func(P): return P.map(func(p): return road.to_global(p))
	var town: Transform3D = road.global_transform * road.town_at
	for s in stretches(road, _data):
		_line(out, s[0], s[1], 9)
	_line(out, world.call(road.lane_path), _data.village, 10)
	_line(out, world.call(road.pass_path), _data["pass"], 16)
	for k in ["ski", "slope", "fair", "birch"]:   # the way to the ski hill, the hill itself, the carnival's road, and the one past the syrup mill to the mine
		_line(out, _data[k + "_at"].map(func(q): return road.to_global(Vector3(q[0], 0, q[1]))), _data[k], 10)
	for k in _data.lots:
		_know(out, road.to_global(Vector3(MapSites.at(k).x, 0, MapSites.at(k).y)), _uv(_data.lots[k]))
	_know(out, road.to_global(road.VALLEY), _uv(_data.lake))
	for q in _data.town:   # its roads, drawn to scale
		_know(out, town * Vector3(q[0], 0, q[1]), Vector2(q[2], q[3]))
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layout.json")).place
	for key in _data.places:
		_know(out, town * Vector3(shops[key].x, 0, shops[key].z), _uv(_data.places[key]))
	return out


## The drive in stretches, so its five turnings sit where they are drawn: [its points in the world, the same as drawn].
static func stretches(road: Node3D, data: Dictionary) -> Array:
	var way: Array = Array(road.path).map(func(p): return road.to_global(p))
	var town: Transform3D = road.global_transform * road.town_at
	var cut := [0, _near(way, road.to_global(Vector3(data.ski_at[0][0], 0, data.ski_at[0][1]))), _near(way, road.to_global(road.lane_path[0])), _near(way, road.to_global(road.pass_path[0])),
		_near(way, road.to_global(Vector3(data.fair_at[0][0], 0, data.fair_at[0][1]))), _near(way, road.to_global(Vector3(data.birch_at[0][0], 0, data.birch_at[0][1]))), _near(way, town * Vector3(data.town[0][0], 0, 0))]
	var drawn: Array = data.drive
	var pts := drawn.map(func(q): return Vector3(q[0], 0, q[1]))
	var turn := func(q): return _near(pts, Vector3(q[0], 0, q[1]))
	var at := [0, turn.call(data.ski[0]), turn.call(data.village[0]), turn.call(data["pass"][0]), turn.call(data.fair[0]), turn.call(data.birch[0]), drawn.size() - 1]
	return range(6).map(func(i): return [way.slice(cut[i], cut[i + 1] + 1), drawn.slice(at[i], at[i + 1] + 1)])


static func _uv(q: Array) -> Vector2:
	return Vector2(q[0], q[1])


static func _know(out: Array, at: Vector3, uv: Vector2) -> void:
	out.append([Vector2(at.x, at.z), uv])


static func _near(P: Array, q: Vector3) -> int:
	var best := 0
	for i in P.size():
		if Vector2(P[i].x - q.x, P[i].z - q.z).length_squared() < Vector2(P[best].x - q.x, P[best].z - q.z).length_squared():
			best = i
	return best


## A way in the world and the same way as drawn, end to end, known at `n` + 1 places along it.
static func _line(out: Array, way: Array, drawn: Array, n: int) -> void:
	for i in n + 1:
		var t := float(i) / n
		var j := t * (drawn.size() - 1)
		var k := t * (way.size() - 1)
		_know(out, (way[int(k)] as Vector3).lerp(way[mini(int(k) + 1, way.size() - 1)], k - int(k)), _uv(drawn[int(j)]).lerp(_uv(drawn[mini(int(j) + 1, drawn.size() - 1)]), j - int(j)))


# ---------------------------------------------------------------- where to

## Only the one at the wheel plans the way.
func _picks() -> bool:
	var car := get_tree().get_first_node_in_group("player_car")
	return car != null and car.driving and DriveMap.of(get_tree()) != null


func _follow(dt: float) -> void:
	_line_under.modulate.a = 1.0 if _picks() else 0.0
	if not _picks():
		return
	var map := DriveMap.of(get_tree())
	var r: Dictionary = GameState.g.get("route", {})
	_under = map.pick(_mouse / _ink.size, _places()) if _ink.size.x > 0.0 else {}
	_wait -= dt
	if _wait <= 0.0:
		_wait = HudMinimap.LOOK
		var car := get_tree().get_first_node_in_group("player_car") as Node3D
		_way = map.way_drawn(Vector2(car.global_position.x, car.global_position.z), Vector2(r.x, r.z)) if not r.is_empty() else PackedVector2Array()
	var words := _line_under.get_child(1) as PixelHud.Words
	words.text = "Pick where to go" if _under.is_empty() else "Clear the route" if _is_flag(_under) else "Go here" if _under.name == "" else "Go to %s" % _under.name
	_ink.queue_redraw()


func _is_flag(p: Dictionary) -> bool:
	var r: Dictionary = GameState.g.get("route", {})
	return not r.is_empty() and r.name == p.name and (p.name != "" or ((Vector2(r.u, r.v) - p.uv) * DriveMap.WIDE).length() < 0.02)


func _click() -> void:
	if _under.is_empty():
		return
	if _is_flag(_under):
		GameState.g.route = {}
		Sfx.play("page_down")
	else:
		GameState.g.route = {"name": _under.name, "x": _under.at.x, "z": _under.at.y, "u": _under.uv.x, "v": _under.uv.y}
		Sfx.play("flip")
	_wait = 0.0


func _draw_ink() -> void:
	if not _picks():
		return
	var p := float(PixelUi.px())
	if _way.size() > 1:
		var line := PackedVector2Array()
		for q in _way:
			line.append(q * _ink.size)
		_ink.draw_polyline(line, MinimapWorld.WAY_EDGE, 4.5 * p, true)
		_ink.draw_polyline(line, MinimapWorld.WAY_INK, 3 * p, true)
	var r: Dictionary = GameState.g.get("route", {})
	if not r.is_empty():
		var flag := PixelUi.icon("map_flag")
		_ink.draw_texture(flag, (Vector2(r.u, r.v) * _ink.size - Vector2(p, flag.get_height())).round())   # its foot on the place
	_ink.draw_texture(PixelUi.icon("cursor"), _mouse.round())


# ---------------------------------------------------------------- input

## The card takes the mouse before the car does: you steer on, but do not look about or sip cocoa with it.
func _input(e: InputEvent) -> void:
	if card == null or not _picks() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if e is InputEventMouseMotion:
		_mouse = (_mouse + e.relative).clamp(Vector2.ZERO, _ink.size)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_click()
		get_viewport().set_input_as_handled()



func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_M and (open or not GameState.ui_open):
		if card:
			_drop_card()
		elif open:
			close()
		else:
			open_map()
		get_viewport().set_input_as_handled()
	elif (open or card) and e.is_action_pressed("ui_cancel"):
		if card:
			_drop_card()
		else:
			close()
		get_viewport().set_input_as_handled()
