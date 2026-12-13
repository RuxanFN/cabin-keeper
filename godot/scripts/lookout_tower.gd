class_name LookoutTower
extends Node3D
## The lookout tower on the high pass (Kevin 2026-12-13: on the mountain where you sightsee, a clear view of the town;
## build_road.py places it beside the saddle's turnaround, build_roadside.py Road_tower, mountain_road.gd plants it at
## PropAt_tower_*). Drive up the pass, then climb the zigzag stair on its front to the deck and the cab. Coin binoculars stand on the town-side walkway: E stoops you to them, the view narrows to FOV
## inside a pair of round lenses (shaders/bino_ring.gdshader), the wheel zooms (ZOOM_IN..ZOOM_OUT), the mouse slows to match,
## and E or walking stands you up.
## While the keeper is up on the deck the town streams in (world.gd `_town_wanted`: `LookoutTower.up`), so all of Maplewood
## Falls is there to look at, and the pines in its line of sight are never planted (`cut()`, road_scatter.gd).
## Everything here is in zone space (a child of the road zone).

const BINO := Vector3(-3.05, 14.4, 0.0)    ## tower-local: the binoculars' post on the deck (Road_tower BinoAt)
const STOOP := Vector3(-2.55, 14.4, 0.0)   ## tower-local: where you stand bent to the eyepieces
const EYE := 1.45                          ## at the eyepieces, over the deck's rail (the binoculars' own mesh hides while you look)
const FOV := 16.0                          ## where the binoculars start: the whole of Maplewood Falls fits the lenses
const ZOOM_IN := 3.0                       ## the mouse wheel zooms between these fields of view
const ZOOM_OUT := 34.0
const ZOOM_STEP := 1.2                     ## each wheel click
const UP_Y := 10.0                        ## above the tower's foot by this much counts as up top
const TOWN_MID := Vector3(45, 0, -27)     ## town space: the middle of Maplewood Falls (town_layout.json box)
const CUT_FROM := 6.0                     ## no pines in the town's line of sight from this far out from the tower...
const CUT_HALF := 0.2                     ## ...within this many radians either side of the town's middle

static var up := false                    ## the keeper is up on a tower
static var _k := 0.0                      ## 0 naked eye .. 1 at the binoculars (eased)
static var zoom := FOV                     ## the binoculars' field of view now (eased toward _zoom_to)
static var _zoom_to := FOV

var towers: Array = []                    ## zone-space transforms
var seated := false
var _stand_at := Vector3.ZERO
var _ring: ColorRect
var _noted := false
var _binos: Array[Node3D] = []           ## the binoculars' meshes (Road_tower NoColBino), hidden while you look through them
var _hud_was := false
var _hands_shown := true                     ## the HUD was hidden before you stooped to the binoculars


## The binoculars narrow the view (player.gd asks here, after Scope)...
static func fov(base: float) -> float:
	return lerpf(base, zoom, _k * _k * (3.0 - 2.0 * _k))


## ...and slow the mouse to match.
static func sens() -> float:
	return lerpf(1.0, zoom / float(GameState.settings.get("fov", 68.0)), _k)


## Whether a pine at zone-space `p` would stand in a tower's line of sight to the town.
static func cut(xfs: Array, town_at: Transform3D, p: Vector3) -> bool:
	var town := town_at * TOWN_MID
	for xf: Transform3D in xfs:
		var to := Vector2(town.x - xf.origin.x, town.z - xf.origin.z)
		var d := Vector2(p.x - xf.origin.x, p.z - xf.origin.z)
		if d.length() < CUT_FROM + 4.0:   # the ground round the tower stays clear
			return true
		if d.length() < to.length() - 40.0 and absf(d.angle_to(to)) < CUT_HALF:
			return true
	return false


func _init(xfs: Array = []) -> void:
	towers = xfs
	name = "LookoutTowers"


func _ready() -> void:
	up = false
	_k = 0.0
	for i in towers.size():
		var xf: Transform3D = towers[i]
		var u := Usable.new()
		u.position = xf * BINO
		u.radius = 1.8
		u.pick_height = 1.45
		u.pick_radius = 0.5
		u.label = func(): return "E: stand up" if seated else "E: look through the binoculars"
		u.used.connect(func(p): _use(p, i))
		add_child(u)
	var layer := CanvasLayer.new()
	layer.layer = 3
	_ring = ColorRect.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bino_ring.gdshader")
	_ring.material = m
	layer.add_child(_ring)
	add_child(layer)
	if "--tower-shots" in OS.get_cmdline_user_args():
		_shots.call_deferred(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--tower-shots") + 1])


func _exit_tree() -> void:
	up = false
	_k = 0.0


func _use(p: Node3D, i: int) -> void:
	if seated:
		stand(p)
		return
	var xf: Transform3D = global_transform * towers[i]
	var at := xf * STOOP
	var town: Vector3 = get_parent().global_transform * get_parent().town_at * TOWN_MID
	var to := town - (at + Vector3.UP * EYE)
	_stand_at = p.global_position
	seated = true
	zoom = FOV
	_zoom_to = FOV
	p.sit(at, atan2(-to.x, -to.z), EYE)
	p.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	var hud := get_tree().get_first_node_in_group("hud")
	_hud_was = hud.ui_off if hud else false
	get_tree().call_group("hud", "toggle_ui", true)
	Sfx.play("creak_small", at, 0.4)
	if not _noted:
		_noted = true
		get_tree().call_group("hud", "note", "You drop a coin in. Maplewood Falls, the whole of it. Look round with the mouse, scroll to zoom; E or move to stand up.")


## The mouse wheel zooms the binoculars (and is kept from the hands' item scroll meanwhile).
func _input(e: InputEvent) -> void:
	if not seated or GameState.ui_open or not (e is InputEventMouseButton and e.pressed):
		return
	if e.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom_to = maxf(ZOOM_IN, _zoom_to / ZOOM_STEP)
	elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom_to = minf(ZOOM_OUT, _zoom_to * ZOOM_STEP)
	else:
		return
	get_viewport().set_input_as_handled()


func stand(p: Node3D) -> void:
	seated = false
	get_tree().call_group("hud", "toggle_ui", _hud_was)
	if p.seated:
		p.stand(_stand_at)


func _process(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	up = false
	for xf: Transform3D in towers:
		var g: Transform3D = global_transform * xf
		var l := g.affine_inverse() * p.global_position
		if l.y > UP_Y and absf(l.x) < 4.5 and absf(l.z) < 4.5:
			up = true
	var on: bool = seated and p.seated
	if seated and not p.seated:
		seated = false   # something else stood the keeper up
		get_tree().call_group("hud", "toggle_ui", _hud_was)
	if on and not GameState.ui_open and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO:
		stand(p)
		on = false
	_k = clampf(_k + (1.0 if on else -1.0) * dt * 3.5, 0.0, 1.0)
	zoom = lerpf(zoom, _zoom_to, 1.0 - pow(0.0001, dt))   # eased, so a turn of the wheel glides in
	_ring.visible = _k > 0.0
	_ring.material.set_shader_parameter("uOn", _k)
	_ring.material.set_shader_parameter("uSize", Vector2(get_viewport().get_visible_rect().size))
	if _binos.is_empty() and _k > 0.0:   # (planted after this node's _ready: looked up when first needed)
		for b in get_parent().find_children("NoColBino", "MeshInstance3D", true, false):
			_binos.append(b)
	for b in _binos:
		b.visible = _k == 0.0   # you are at the eyepieces: the barrels and hood aren't in your eye
	var shown := _k == 0.0
	if p.hands and shown != _hands_shown:   # the mittens and what they hold stay out of the eyepieces (they fill a narrow view)
		_hands_shown = shown
		p.hands.set_shown(shown)


# ---------------------------------------------------------------- the climb: `-- --road --tower-shots <dir>` and --road --check
# (check_lookout.gd); shots: tower_far/side/stair_foot/cab/under, tower_deck_town/lake, tower_binoculars(_zoom)

const LX := 2.6                           ## build_roadside.py: the stair's landings at x = +-LX...
const LANES := [3.9, 4.9]                 ## ...its lanes (tower-local z; Blender -y)
const FLIGHTS := 8


## The way up, tower-local: the foot of the stair, each landing (crossing to the other lane), the deck, the binoculars.
func climb_path() -> Array:
	var pts := [Vector3(-LX - 1.2, 0, LANES[0] + 1.2), Vector3(-LX, 0, LANES[0])]
	for k in FLIGHTS:
		var dr := 1.0 if k % 2 == 0 else -1.0
		var y := (k + 1) * 14.4 / FLIGHTS
		pts.append(Vector3(dr * LX, y, LANES[k % 2]))
		if k < FLIGHTS - 1:
			pts.append(Vector3(dr * LX, y, LANES[(k + 1) % 2]))
	pts.append(Vector3(-LX, 14.4, 2.8))
	pts.append(Vector3(STOOP.x + 0.3, 14.4, 1.2))
	return pts


## Walk the keeper up the stair with the real controls (forward held, turned to each point). "" or what went wrong.
func walk_up(p: Node3D, i := 0) -> String:
	var xf: Transform3D = global_transform * towers[i]
	var pts := climb_path()
	p.global_position = xf * pts[0] + Vector3.UP * 0.3
	await get_tree().create_timer(0.5).timeout
	for k in range(1, pts.size()):
		var goal: Vector3 = xf * pts[k]
		var t := 0.0
		Input.action_press("forward")
		while Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > 0.25:
			var to: Vector3 = goal - p.global_position
			p.rotation.y = atan2(-to.x, -to.z)
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if t > 8.0:
				Input.action_release("forward")
				return "lookout tower: stuck on the way to point %d %s (at %s)" % [k, pts[k], xf.affine_inverse() * p.global_position]
		Input.action_release("forward")
		if absf(p.global_position.y - goal.y) > 0.6:
			return "lookout tower: at point %d the keeper's feet are at %.2f, the stair's at %.2f" % [k, p.global_position.y, goal.y]
	await get_tree().create_timer(1.0).timeout
	if not up:
		return "lookout tower: on the deck but LookoutTower.up is off"
	return ""


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var p := get_tree().get_first_node_in_group("player")
	while p == null:
		await get_tree().process_frame
		p = get_tree().get_first_node_in_group("player")
	await get_tree().create_timer(2.0).timeout
	var xf: Transform3D = global_transform * towers[0]
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	var list := [
		["tower_far.png", xf * Vector3(6, 1.6, 22), xf * Vector3(0, 8, 0)],
		["tower_side.png", xf * Vector3(-10, 1.7, 26), xf * Vector3(0, 9, 0)],
		["tower_stair_foot.png", xf * Vector3(-5.5, 1.6, 7.5), xf * Vector3(-1, 3, 3)],
		["tower_cab.png", xf * Vector3(4.5, 16.5, 5.5), xf * Vector3(0, 15.4, 0)],
		["tower_under.png", xf * Vector3(1.5, 0.8, 1.5), xf * Vector3(0, 14, 0)],
		["tower_inside.png", xf * Vector3(-0.85, 16.05, 1.9), xf * Vector3(0.6, 14.9, -1.0)],
		["tower_inside_stove.png", xf * Vector3(-1.2, 16.0, 0.6), xf * Vector3(1.4, 14.8, -1.4)],
		["tower_inside_desk.png", xf * Vector3(-0.6, 15.9, -0.4), xf * Vector3(1.6, 15.0, 1.0)],
		["tower_trail.png", xf * Vector3(-4.0, 18.0, 30.0), xf * Vector3(-3.0, 0.0, 10.0)],
		["tower_roof.png", xf * Vector3(5.5, 19.0, 5.5), xf * Vector3(0, 17.2, 0)],
	]
	for s in list:
		cam.make_current()
		cam.look_at_from_position(s[1], s[2])
		for k in 10:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[0]))
		print("saved ", s[0])
	p.cam.make_current()
	var err: String = await walk_up(p)
	print("climb: ", err if err else "OK")
	var w: Node = self
	while w and not (w is World):
		w = w.get_parent()
	while w and w.town == null:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var town: Vector3 = get_parent().global_transform * get_parent().town_at * TOWN_MID
	var to: Vector3 = town - p.cam.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	for k in 10:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("tower_deck_town.png"))
	p.rotation.y += 1.6
	p.cam.rotation.x = -0.25
	for k in 10:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("tower_deck_lake.png"))
	_use(p, 0)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(dir.path_join("tower_binoculars.png"))
	_zoom_to = ZOOM_IN * 1.5
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(dir.path_join("tower_binoculars_zoom.png"))
	print("saved tower_deck_town/lake, tower_binoculars")
	get_tree().quit()
