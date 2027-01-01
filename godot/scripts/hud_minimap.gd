class_name HudMinimap
extends Control
## The car's minimap (Kevin, 2027-01-01), bottom right while you drive, in either view: the tourist map stood up in 3D (minimap_world.gd), seen
## from behind and above the car and turning with it, in the gauges' wooden rim. The way to where the map's flag stands (`GameState.g.route`,
## drive_map.gd) lies on the roads, with the place's name and how far it is under it; a flag at the rim shows which way while it is further off
## than the picture goes. Get there and the flag is taken down. Put away while the tourist map itself is up.

const RIM := 121         ## art pixels across (`dial_map`, tools/bake_ui_art.py), 3 clear rows over it
const FACE := 109        ## the hole in it
const LOOK := 0.4        ## s between two looks for the way
const TILT := 0.66       ## rad the camera looks down
const FOV := 34.0
const NEAR := 74.0       ## m across the picture, standing
const FAR := 125.0       ## and at FAST
const FAST := 20.0       ## m/s
const OFF := 45.0         ## m: a goal further from the road than this has its flag out there
const AHEAD := 0.20      ## the car stands this much of the picture's width below its middle

var way := PackedVector2Array()   ## the way in the world, from the car on
var words: PixelHud.Words
var world: MinimapWorld
var _vp: SubViewport
var _cam: Camera3D
var _task := -1
var _back := Transform3D.IDENTITY
var _wait := 0.0
var _sig := Vector2i.ZERO
var _wide := NEAR
var _turn := INF
var _edge := Vector2.INF   ## where at the rim the flag is, art pixels


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.positional_shadow_atlas_size = 0
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 20.0
	_cam.far = 900.0
	var env := Environment.new()   # the inks as they are: no light, glow or tone curve of the game's
	env.background_mode = Environment.BG_COLOR
	env.background_color = MinimapWorld.SNOW
	_cam.environment = env
	_vp.add_child(_cam)
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = _vp.get_texture()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.show_behind_parent = true
	face.material = ShaderMaterial.new()
	face.material.shader = preload("res://shaders/minimap_face.gdshader")
	add_child(face)
	words = PixelHud.text("")
	add_child(words)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if world and not world.is_inside_tree():
		world.free()


## Every frame, from hud.gd.
func show_when(on: bool, dt: float) -> void:
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	var map := DriveMap.of(get_tree()) if on and car else null
	if map and world == null and _task < 0:   # the first drive: made on a worker thread, and there a moment later
		var road: Node3D = get_tree().current_scene.get_node("World").road
		_back = road.global_transform.affine_inverse()
		var town: Transform3D = road.town_at
		_task = WorkerThreadPool.add_task(func(): world = MinimapWorld.new(map, _back, town))
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_vp.add_child(world)
	visible = map != null and world != null and world.is_inside_tree()
	if map == null:
		_wait = 0.0
		_turn = INF
		return
	var at := Vector2(car.global_position.x, car.global_position.z)
	_wait -= dt
	if _wait <= 0.0:
		_wait = LOOK
		_find(map, at)
		if visible:
			world.grow(get_tree(), _back)
	elif way.size() > 1:
		way[0] = at
	if visible:
		_lay_out()
		_look(car, dt)


func _lay_out() -> void:
	var p := PixelUi.px()
	if _sig != PixelHud.sizes():
		_sig = PixelHud.sizes()
		_vp.size = Vector2i.ONE * FACE * PixelHud.pixel()   # a screen pixel a pixel
		$Face.position = Vector2(6, 9) * p
		$Face.size = Vector2(FACE, FACE) * p
		size = Vector2(RIM, RIM + 4 + 11) * p   # the line under it always has its place, so the map never jumps
	position = (PixelHud.area(self) / p).floor() * p - size - Vector2(PixelHud.MARGIN, PixelHud.MARGIN) * p
	words.reset_size()
	words.position = Vector2(roundf((RIM * p - words.size.x) / 2.0 / p) * p, (RIM + 6) * p)


func _look(car: Node3D, dt: float) -> void:
	var at := _back * car.global_position
	at.y = 0.0
	var ahead := _back.basis * -car.global_basis.z
	var yaw := atan2(-ahead.x, -ahead.z)
	_turn = yaw if _turn == INF else lerp_angle(_turn, yaw, 1.0 - exp(-dt * 6.0))   # a little behind the car, so a wobble of the wheel does not shake it
	var back := Basis(Vector3.UP, _turn).z
	world.drive(at, yaw, Vector2(back.x, back.z))
	var v: float = absf(car.forward_speed()) if car.has_method("forward_speed") else 0.0
	_wide = lerpf(_wide, lerpf(NEAR, FAR, clampf(v / FAST, 0.0, 1.0)), 1.0 - exp(-dt * 1.2))
	var basis := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -TILT)
	var mid := at - back * _wide * AHEAD / sin(TILT)
	_cam.transform = Transform3D(basis, mid + basis.z * _wide / 2.0 / tan(deg_to_rad(FOV) / 2.0))
	var near := PackedVector2Array()
	var run := 0.0
	for i in way.size():   # only as much of the way as shows
		var q := _back * Vector3(way[i].x, 0, way[i].y)
		near.append(Vector2(q.x, q.z))
		run += way[i].distance_to(way[i - 1]) if i > 0 else 0.0
		if run > _wide * 3.0:
			break
	world.lead(near)
	var was := _edge
	_edge = Vector2.INF
	world.flag.visible = way.size() > 1
	if way.size() > 1:
		var to := Vector2(GameState.g.route.x, GameState.g.route.z)
		if to.distance_to(way[-1]) < OFF:
			to = way[-1]   # at the kerb, not in the shop; but out in the snow it stands where you put it
		var q := _back * Vector3(to.x, 0, to.y)
		world.flag.position = q
		world.flag.rotation.y = _turn
		var far := (Basis(Vector3.UP, _turn).inverse() * (q - mid)) * Vector3(1, 0, sin(TILT)) / _wide
		var out := Vector2(far.x, far.z)
		if out.length() > 0.44:
			_edge = (Vector2(6, 9) + Vector2.ONE * FACE / 2.0 + out.normalized() * (FACE / 2.0 - 8.0)).round()
	if _edge != was:
		$Face.queue_redraw()
		queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _find(map: DriveMap, at: Vector2) -> void:
	var r: Dictionary = GameState.g.get("route", {})
	way = PackedVector2Array()
	words.text = ""
	if r.is_empty():
		return
	var to := Vector2(r.x, r.z)
	var P := map.way(at, to)
	var left := DriveMap.length(P)   # to where the road comes nearest
	if left < DriveMap.ARRIVE or at.distance_to(to) < DriveMap.ARRIVE:
		GameState.g.route = {}
		Sfx.play("sparkle")
		return
	way = P
	words.text = ("%s  %s" % [r.name, far(left)]).strip_edges()


## As the speedometer counts: in feet, then in tenths of a mile.
static func far(m: float) -> String:
	var ft := m * 3.281
	return "%d ft" % (roundi(ft / 50.0) * 50) if ft < 1000.0 else "%.1f mi" % (m / 1609.34)


func _draw() -> void:
	draw_texture(PixelUi.icon("dial_map"), Vector2.ZERO)
	if _edge != Vector2.INF:
		var t := PixelUi.icon("map_flag")
		draw_texture(t, ((_edge * PixelUi.px()) - t.get_size() / 2.0).snapped(Vector2.ONE * PixelUi.px()))
