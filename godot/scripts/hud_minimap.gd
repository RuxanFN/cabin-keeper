class_name HudMinimap
extends Control
## The car's minimap (Kevin, 2027-01-01), bottom right while you drive, in either view: the tourist map stood up in 3D (minimap_world.gd), seen
## from behind and above the car and turning with it, in the gauges' wooden rim. The way to where the map's flag stands (`GameState.g.route`,
## drive_map.gd) lies on the roads, with the place's name and how far it is under it, and a 3D flag stands at its end: seen only once that is in
## the picture. Get there and the flag is taken down. Put away while the tourist map itself is up.

const RIM := 121         ## art pixels across (`dial_map`, tools/bake_ui_art.py), 3 clear rows over it
const FACE := 109        ## the hole in it
const FOOT := 4          ## art pixels under the line of words: lower than the HUD's own margin (Kevin, 2027-01-01)
const LOOK := 0.4        ## s between two looks for the way
const TILT := 0.66       ## rad the camera looks down
const FOV := 34.0
const NEAR := 74.0       ## m across the picture, standing
const FAR := 125.0       ## and at FAST
const FAST := 20.0       ## m/s
const OFF := 45.0         ## m: a goal further from the road than this has its flag out there
const AHEAD := 0.20      ## the car stands this much of the picture's width below its middle
const FINE := 2          ## the picture is drawn this many times as large and brought down: clean edges on thin roads and roofs
const FADE := 0.35       ## s it takes to come up

var way := PackedVector2Array()   ## the way in the world, from the car on
var words: PixelHud.Words
var world: MinimapWorld
var _vp: SubViewport
var _cam: Camera3D
var _task := -1
var _back := Transform3D.IDENTITY
var _wait := 0.0
var _tend := 0.0
var _full := false                 ## the whole valley is in, every tree too: nothing shows before that
var _sig := Vector2i.ZERO
var _wide := NEAR
var _turn := INF
var _rise := 0.0                   ## how high the truck stands, smoothed for the camera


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
		MinimapWorld.finish(_task)
		_task = -1
	if world and not world.is_inside_tree():
		world.free()


## Every frame, from hud.gd.
func show_when(on: bool, dt: float) -> void:
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	var map := DriveMap.of(get_tree()) if car else null
	if map:
		_ready_up(map, car, dt)
	on = on and map != null
	visible = on and _full
	if not on:
		_wait = 0.0
		_turn = INF
		modulate.a = 0.0
		return
	var at := Vector2(car.global_position.x, car.global_position.z)
	_wait -= dt
	if _wait <= 0.0:
		_wait = LOOK
		_find(map, at)
	elif way.size() > 1:
		way[0] = at
	if visible:
		modulate.a = move_toward(modulate.a, 1.0, dt / FADE)
		_lay_out()
		_look(car, dt)


## Long before the first drive, as soon as the road is there: the valley on a worker thread, then its trees, then one picture nobody sees, so the
## first drive finds everything in place (Kevin, 2027-01-01: things popped in as you got into the car). After that it keeps up with the trees.
func _ready_up(map: DriveMap, car: Node3D, dt: float) -> void:
	if world == null and _task < 0:
		var road: Node3D = get_tree().current_scene.get_node("World").road
		_back = road.global_transform.affine_inverse()
		var town: Transform3D = road.town_at
		_task = WorkerThreadPool.add_task(func(): world = MinimapWorld.new(map, _back, town))
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_vp.add_child(world)
	if world == null or not world.is_inside_tree():
		return
	_tend -= dt
	if _full and _tend > 0.0:
		return
	_tend = LOOK
	if world.grow(get_tree(), _back) and not _full:
		_full = true
		_lay_out()
		_look(car, 0.0)


func _lay_out() -> void:
	var p := PixelUi.px()
	if _sig != PixelHud.sizes():
		_sig = PixelHud.sizes()
		_vp.size = Vector2i.ONE * roundi(FACE * PixelHud.pixel() * FINE)
		$Face.position = Vector2(6, 9) * p
		$Face.size = Vector2(FACE, FACE) * p
		size = Vector2(RIM, RIM + 4 + 11) * p   # the line under it always has its place, so the map never jumps
	position = (PixelHud.area(self) / p).floor() * p - size - Vector2(PixelHud.MARGIN, FOOT) * p
	words.reset_size()
	words.position = Vector2(roundf((RIM * p - words.size.x) / 2.0 / p) * p, (RIM + 6) * p)


func _look(car: Node3D, dt: float) -> void:
	var at := _back * car.global_position
	at.y = world.high(Vector2(at.x, at.z))
	var ahead := _back.basis * -car.global_basis.z
	var yaw := atan2(-ahead.x, -ahead.z)
	_turn = yaw if _turn == INF else lerp_angle(_turn, yaw, 1.0 - exp(-dt * 6.0))   # a little behind the car, so a wobble of the wheel does not shake it
	var back := Basis(Vector3.UP, _turn).z
	_rise = at.y if dt == 0.0 or absf(_rise - at.y) > 8.0 else lerpf(_rise, at.y, 1.0 - exp(-dt * 5.0))
	world.drive(at, yaw, car.get("lights_on") == true)
	_cam.environment.background_color = world.shine(NightClock.sky_hour())
	var v: float = absf(car.forward_speed()) if car.has_method("forward_speed") else 0.0
	_wide = lerpf(_wide, lerpf(NEAR, FAR, clampf(v / FAST, 0.0, 1.0)), 1.0 - exp(-dt * 1.2))
	var basis := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -TILT)
	var mid := Vector3(at.x, _rise, at.z) - back * _wide * AHEAD / sin(TILT)
	_cam.transform = Transform3D(basis, mid + basis.z * _wide / 2.0 / tan(deg_to_rad(FOV) / 2.0))
	world.lie(Vector2(back.x, back.z), _wide)
	var near := PackedVector2Array()
	var run := 0.0
	for i in way.size():   # only as much of the way as shows
		var q := _back * Vector3(way[i].x, 0, way[i].y)
		near.append(Vector2(q.x, q.z))
		run += way[i].distance_to(way[i - 1]) if i > 0 else 0.0
		if run > _wide * 3.0:
			break
	world.lead(near)
	world.flag.visible = way.size() > 1 and not GameState.g.route.is_empty()
	if world.flag.visible:
		var to := Vector2(GameState.g.route.x, GameState.g.route.z)
		if to.distance_to(way[-1]) < OFF:
			to = way[-1]   # at the kerb, not in the shop; but out in the snow it stands where you put it
		var q := _back * Vector3(to.x, 0, to.y)
		world.flag.position = Vector3(q.x, world.high(Vector2(q.x, q.z)), q.z)
		world.flag.rotation.y = _turn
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
