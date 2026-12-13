class_name LookoutBench
extends Node3D
## The lookout's benches on the mountain road (build_road.py PropAt_bench_*, Road_bench in build_roadside.py) as a place to
## stop: park, get out, E on a bench sits you down facing the valley. The view eases over the frozen lake, the HUD fades,
## a few soft wind-chime notes and a gust play, and your mittens hold the thermos cup (thermos.glb, build_thermos.py) with
## steam curling off it; the thermos stands on the seat beside you. Sit SKETCH_AFTER seconds and once a night the keeper
## pencils a note and a little sketch of the valley into the notebook's Notes (`nbNotes` entry with `sketch`, drawn by
## `sketch()`). E or walking gets you up. mountain_road.gd adds this in prepare_zone; everything here is in zone space.

const THERMOS := preload("res://assets/models/thermos.glb")
const SEAT := Vector3(0.12, 0.0, 0.03)     ## bench-local: where the keeper sits (its feet), a little right of the middle
const SEAT_TOP := 0.55                     ## bench-local y of the snow on the seat
const EYE := 1.27                          ## seated eye over the ground
const FLASK_AT := Vector3(-0.5, 0.535, 0.0) ## bench-local: the thermos stands on the seat at the sitter's right, sunk in the snow
const SKETCH_AFTER := 20.0                 ## seconds sat before the note goes in
const HIGH_Y := 15.0                       ## a bench this high (zone space) is up on the high pass (the road tops out at 11.6 m)
const VIEW := Vector3(80, -13, 166)        ## where the eye eases to: the frozen lake (mountain_road.gd VALLEY), a little above
const THIGH := 0.3                         ## people.gltf (car_cockpit.gd): hip to knee, knee to sole
const SHIN := 0.34

static var seated := false                 ## the keeper is on a bench now (the cup is in their mittens)
static var _flask_src: Node3D

var benches: Array = []                    ## zone-space transforms
var sat_for := 0.0
var _bench := -1                           ## the one you are on
var _player: Node3D
var _stand_at := Vector3.ZERO
var _was := {}                             ## what you held and whether the HUD was hidden, put back when you get up
var _uses: Array[Usable] = []
var _sitter: KeeperBody                    ## your body on the bench (the walking one hides while seated)


func _init(xfs: Array = []) -> void:
	benches = xfs
	name = "LookoutBenches"


func _ready() -> void:
	for i in benches.size():
		var xf: Transform3D = benches[i]
		var f := _flask("Item_thermos")
		if f:
			f.transform = xf * Transform3D(Basis(Vector3.UP, 0.6), FLASK_AT)
			add_child(f)
		var u := Usable.new()
		u.position = xf * Vector3(0, 0, 0.1)
		u.radius = 1.7
		u.pick_height = 0.5
		u.pick_radius = 0.6
		u.label = func(): return "E: get up" if seated and _bench == i else ("" if seated else "E: sit on the bench")
		u.used.connect(func(p): _use(p, i))
		add_child(u)
		_uses.append(u)
	Hands.carried["thermos"] = {"has": func(): return seated, "build": _build_cup, "name": "Thermos cup"}
	if "--lookout-shots" in OS.get_cmdline_user_args():
		_shots.call_deferred(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--lookout-shots") + 1])


func _exit_tree() -> void:
	if seated and _player:
		stand()
	if Hands.carried.get("thermos", {}).get("build") == Callable(self, "_build_cup"):
		Hands.carried.erase("thermos")
	if _flask_src:   # a static Node left at quit crashed the exit
		_flask_src.free()
		_flask_src = null


static func _flask(part: String) -> Node3D:
	if _flask_src == null:
		_flask_src = THERMOS.instantiate()
	var n := _flask_src.find_child(part, false, false)
	return n.duplicate() as Node3D if n else null


func _use(p: Node3D, i: int) -> void:
	if seated:
		stand()
	else:
		sit(p, i)


func sit(p: Node3D, i: int) -> void:
	if seated or p.seated:
		return
	var xf: Transform3D = global_transform * benches[i]
	_player = p
	_bench = i
	_stand_at = p.global_position
	seated = true
	sat_for = 0.0
	var n: Dictionary = GameState.n
	var hud := get_tree().get_first_node_in_group("hud")
	_was = {"sel": n.get("sel"), "free": n.get("handsFree", false), "hud": hud.ui_off if hud else false}
	var to := (VIEW - xf.origin) * Vector3(1, 0, 1)
	p.sit(xf * SEAT, atan2(-to.x, -to.z), EYE)
	p.cam.rotation.x = atan2(VIEW.y - (xf.origin.y + EYE), to.length()) * 0.4   # the eye settles over the fence, the lake low in the view
	get_tree().call_group("hud", "toggle_ui", true)
	_seat_body(xf)
	Sfx.play("creak_small", xf.origin + Vector3.UP * 0.5, 0.6)
	_sting()


func stand() -> void:
	if not seated:
		return
	seated = false
	if _sitter:
		_sitter.queue_free()
		_sitter = null
	var p := _player
	if p and p.seated:
		p.stand(_stand_at)
	var n: Dictionary = GameState.n
	n["sel"] = _was.get("sel")   # what you held before, back in your hands
	n["handsFree"] = _was.get("free", n.get("sel") == null)
	get_tree().call_group("hud", "toggle_ui", _was.get("hud", false))
	Sfx.play("creak_small", p.global_position if p else global_position, 0.5)
	_bench = -1


## A soft sting as you settle: a gust over the valley and four wind-chime notes, rising, far apart.
func _sting() -> void:
	Sfx.play("gust_out", null, 0.45)
	for k in 4:
		get_tree().create_timer(0.9 + k * 0.75).timeout.connect(func():
			if seated:
				Sfx.play("windchime%d" % [0, 2, 1, 4][k], null, 0.35, 0.92))


func _process(dt: float) -> void:
	if not seated or _player == null:
		return
	if not _player.seated:   # something else stood you up (the car, a cutscene)
		stand()
		return
	# the prompt rides just ahead of your eye, so "E: get up" shows whichever way you look over the valley
	var cam: Camera3D = _player.cam
	var u := _uses[_bench]
	u.global_position = cam.global_position - cam.global_basis.z * 0.8 - Vector3.UP * u.pick_height
	if not GameState.ui_open and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO:
		stand()   # walking gets you up, as at the telescope
		return
	if _sitter:
		var fp := cam.current
		_sitter.head.visible = not fp   # your own head, scarf and chest stay out of your eyes
		for m in _sitter._upper:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sat_for += dt
	if sat_for >= SKETCH_AFTER and not GameState.n.get(_note_key(), false):
		_write_note()


## Up on the high pass (build_road.py: its benches stand 15-50 m over the road) the note is about the climb, not the lake.
func _high() -> bool:
	return _bench >= 0 and (benches[_bench] as Transform3D).origin.y > HIGH_Y


func _note_key() -> String:
	return "passSketch" if _high() else "lookoutSketch"


## Once a night: a pencilled line and a little sketch of the valley in the notebook's Notes.
func _write_note() -> void:
	var n: Dictionary = GameState.n
	n[_note_key()] = true
	var h := NightClock.sky_hour()
	var line := "Coffee at the lookout. "
	if h < 19.0:
		line += "The lake still white in the last of the sun, smoke from every chimney in the village."
	elif h < 21.0:
		line += "Dusk over the valley, the village lights coming on one by one."
	elif h < 27.0:
		line += "The lake under the moon, and the village asleep but for one window."
	else:
		line += "Stars over the far ridges. Quiet enough to hear the ice."
	if _high():
		line = "Coffee up on the pass. "
		if h < 19.0:
			line += "The whole valley below: the road like a thread, the lake a white coin, the town's chimneys smoking."
		elif h < 21.0:
			line += "The peaks went pink, then blue. Down in the valley the town lit up, street by street."
		elif h < 27.0:
			line += "Moonlight on the switchbacks. The town's lights so small you could cup them in your mittens."
		else:
			line += "Nothing up here but the wind, the hut's chimney and more stars than I can count."
	get_tree().call_group("notebook", "add_note", line)
	var L: Array = n.get("nbNotes", [])
	if L.size() > 0 and L[0].text == line:
		L[0]["sketch"] = true
	Sfx.play("scribble", null, 0.7)


## The keeper sitting on the bench (car_cockpit.gd's driver, without the car): hips in the seat's snow, the legs bent down
## to boots in the snow ahead (two-bone IK), forearms resting forward. Seen whole from other cameras; in your own eyes only
## the legs show, looking down.
func _seat_body(xf: Transform3D) -> void:
	_sitter = KeeperBody.new(_player)
	add_child(_sitter)
	_sitter.global_transform = xf * Transform3D(Basis(Vector3.UP, PI), SEAT + Vector3(0, SEAT_TOP - 0.64, 0))   # -Z faces the valley
	for i in 2:
		var hip := Vector3(KeeperBody.HIP_X * (-1 if i == 0 else 1), 0.64, 0)
		var heel := Vector3(hip.x * 1.3, 0.64 - SEAT_TOP + 0.04, -0.3)   # boots on the snow, a little ahead of the knees
		var t := heel - hip
		var fwd := -t.z
		var d := clampf(Vector2(fwd, t.y).length(), 0.05, THIGH + SHIN - 0.001)
		var phi := atan2(fwd, -t.y)
		var al := acos(clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1, 1))
		var be := acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1, 1))
		_sitter.legs[i].rotation = Vector3(-(phi + al), 0, 0.06 * (1 if i == 0 else -1))
		_sitter.knees[i].rotation = Vector3(PI - be, 0, 0)
		_sitter.arms[i].rotation = Vector3(-0.35, 0, 0.12 * (1 if i == 0 else -1))
		_sitter.elbows[i].rotation = Vector3(-1.1, 0, 0)
	for m in _sitter.person.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ---------------------------------------------------------------- the cup in your mittens (Hands.carried "thermos")

func _build_cup(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var o := _flask("Item_thermoscup")
	if o == null:
		return null
	o.scale = Vector3.ONE * 1.35
	o.position = Vector3(-0.06, -0.02, 0.06)
	o.rotation.y = 0.18   # handle to the right, across your forearm, as the dawn mug (cocoa.gd _build_mug)
	g.add_child(o)
	var spec := hands._seat_spec(g, g, {"part": "CupHandle", "upright": true, "body": "CupBody", "scale": 1.45,
		"armDir": Vector3(0.62, -0.5, 0.6), "backDir": Vector3(1, 0.15, -0.55)})
	var arm := hands._make_arm(spec, false) if not spec.is_empty() else null
	if arm:
		g.add_child(arm)
	var tea := o.find_child("CupTea", true, false) as Node3D
	o.add_child(_steam(Vector3(0, tea.position.y if tea else 0.058, 0) + Vector3.UP * 0.004))
	return g


## Steam off the coffee: soft puffs that rise, widen and fade, drifting a little.
static func _steam(at: Vector3) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.name = "Steam"
	s.local_coords = true   # rides with the cup in the hands' own view
	s.position = at
	s.amount = 14
	s.lifetime = 2.2
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.022
	s.direction = Vector3.UP
	s.spread = 12.0
	s.gravity = Vector3(0.004, 0.035, 0.0)
	s.initial_velocity_min = 0.025
	s.initial_velocity_max = 0.045
	s.angular_velocity_min = -40.0
	s.angular_velocity_max = 40.0
	s.scale_amount_min = 0.6
	s.scale_amount_max = 1.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.6))
	s.scale_amount_curve = c
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.15, Color(1, 1, 1, 0.32))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	s.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.96, 0.95, 0.93, 1))
	gr.set_color(1, Color(0.96, 0.95, 0.93, 0))
	tex.gradient = gr
	m.albedo_texture = tex
	q.material = m
	s.mesh = q
	return s


# ---------------------------------------------------------------- the sketch in the notebook (nb_page.gd _notes)

const SKETCH_ROWS := 3

## A pencil sketch of the valley under a note, `SKETCH_ROWS` rules tall from `row`: the far ridges, the lake's oval with
## its shore, a few pines down the near slope and the village's cabins with smoke. Returns the row after it.
static func sketch(x: NbInk, left: float, right: float, row: int) -> int:
	var top := NbInk.rule(row) - NbInk.LH + 18.0
	var h := NbInk.LH * SKETCH_ROWS - 12.0
	var w := minf(right - left, h * 2.4)
	var o := Vector2(left, top)
	var k := NbInk.PENCIL
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(o + Vector2(p.x * w, p.y * h))
		return out
	x.poly(P.call([Vector2(0, .42), Vector2(.12, .2), Vector2(.2, .3), Vector2(.34, .06), Vector2(.47, .26), Vector2(.58, .14),
		Vector2(.72, .32), Vector2(.86, .12), Vector2(1, .36)]), k, 2.2)   # the far ridges
	x.poly(P.call([Vector2(.3, .14), Vector2(.34, .06), Vector2(.39, .15)]), Color(k, 0.5), 1.4)   # snow on the tall peak
	var lake := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		lake.append(o + Vector2((.55 + cos(a) * .27) * w, (.66 + sin(a) * .1) * h))
	x.poly(lake, k, 2.0)
	for i in 3:   # ice lines on the lake
		var y := .63 + i * .045
		x.line(o + Vector2((.42 + i * .05) * w, y * h), o + Vector2((.58 + i * .06) * w, (y - .01) * h), Color(k, 0.45), 1.2)
	x.poly(P.call([Vector2(0, .62), Vector2(.15, .7), Vector2(.26, .78), Vector2(.4, .86), Vector2(.7, .9), Vector2(1, .84)]), Color(k, 0.6), 1.5)   # the valley floor
	for p in [Vector2(.08, .74), Vector2(.14, .8), Vector2(.05, .86), Vector2(.92, .72), Vector2(.97, .8)]:
		x.pine(o.x + p.x * w, o.y + p.y * h, h * .22)
	for i in 3:   # the village by the shore: three little cabins, smoke from one
		var c := Vector2(.76 + i * .05, .62 - i * .015)
		var b := o + Vector2(c.x * w, c.y * h)
		x.poly(PackedVector2Array([b + Vector2(-7, 0), b + Vector2(-7, -8), b + Vector2(0, -15), b + Vector2(7, -8), b + Vector2(7, 0), b + Vector2(-7, 0)]), k, 1.6)
		if i == 1:
			x.poly(NbInk.quad(b + Vector2(3, -14), b + Vector2(-4, -26), b + Vector2(6, -36), 8), Color(k, 0.5), 1.2)
	return row + SKETCH_ROWS


# ---------------------------------------------------------------- shots: `-- --road --lookout-shots <dir>`

func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var p := get_tree().get_first_node_in_group("player")
	while p == null or benches.is_empty():
		await get_tree().process_frame
		p = get_tree().get_first_node_in_group("player")
	await get_tree().create_timer(2.0).timeout
	var xf: Transform3D = global_transform * benches[0]
	p.global_position = xf * Vector3(0, 0.3, 1.4)
	await get_tree().create_timer(0.5).timeout
	sit(p, 0)
	await get_tree().create_timer(1.5).timeout
	var cam := Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	var up := Vector3.UP
	var b := xf.basis
	var at := xf * SEAT
	var list := [
		["lookout_sit_view.png", null, null],
		["lookout_sit_down.png", "down", null],
		["lookout_keeper.png", at + b.z * 2.0 + b.x * 0.9 + up * 1.2, at + up * 0.7],
		["lookout_keeper_side.png", at - b.x * 1.8 + b.z * 0.5 + up * 0.8, at + up * 0.6],
		["lookout_thermos.png", xf * (FLASK_AT + Vector3(0.0, 0.25, 0.55)), xf * (FLASK_AT + Vector3(0, 0.15, 0))],
		["lookout_from_behind.png", at - b.z * 1.6 + up * 1.7, VIEW],
	]
	for s in list:
		if s[1] == null:
			p.cam.make_current()
		elif s[1] is String:
			p.cam.make_current()
			p.cam.rotation.x = -0.75
		else:
			cam.make_current()
			cam.look_at_from_position(s[1], s[2])
		p.hands.set_shown(s[1] == null or s[1] is String)   # the mittens are drawn over every camera: only in your own eyes
		for k in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[0]))
		print("saved ", s[0])
	p.cam.make_current()
	sat_for = SKETCH_AFTER
	await get_tree().create_timer(0.5).timeout
	var nb := get_tree().get_first_node_in_group("notebook")
	if nb:
		nb.open_book()
		await get_tree().create_timer(1.2).timeout
		nb.go_tab(2)   # Notes
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png(dir.path_join("lookout_note.png"))
		print("saved lookout_note.png")
		nb.close()
	stand()
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(dir.path_join("lookout_stood.png"))
	get_tree().quit()
