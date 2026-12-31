extends Node
## Dev helper: `godot --path godot --audio-driver Dummy -- --inn --qa-light <existing dir>` from the keeper's own eyes, once the world has settled.
## QA_LIGHT picks the parts (all by default, comma-separated):
## `hearth`: stand by the fire and turn all the way round: prints how bright each view is (a light that drops out shows as a step);
## `shadow`: stand still with your back to the fire: how much the picture moves from frame to frame, and the most in one spot;
## `windows`: out of each window from several spots, with occlusion culling on and off: prints how many pixels only the culling takes away;
## `pop`: what stops being drawn with distance while it is still big on the screen, and every lamp's fade;
## `split`: which part of the shown town costs the most to prepare, from the road and from its street;
## `lane`: the drive's tracks under the night's snow; `lamps`: what lights the bed and the soup; `reveal`: what is not drawn yet along the road;
## `far`: the haze and the fog: over the valley, the yard and up the road, by hour and weather, in one sheet (`far.png`);
## `spot`: anywhere in the world: `QA_SPOT="13:228,47,0>190,14,380;17.6:..."` (hour, eye > target), `QA_HIDE=Road_apron,...` leaves those out (`spot_<n>.png`);
## `looks`: the inn, yard, road and town at set hours; `walk`: along the drive, a picture every 2 m; `car`: getting in and driving off, every slow frame.

const HOURS := {"dusk": 18.2, "night": 23.0, "dawn": 29.4, "noon": 12.0, "three": 15.0}
const LOOKS := [   # name, eye, target (the inn's space), hours
	["room_hearth", Vector3(1.6, 1.6, 1.9), Vector3(-0.4, 1.1, -2.6), ["night", "noon"]],
	["room_table", Vector3(1.0, 1.65, -1.2), Vector3(-3.0, 1.0, 1.6), ["night", "noon"]],
	["room_bed", Vector3(-1.2, 1.65, 0.6), Vector3(3.3, 0.9, 0.2), ["night"]],
	["bed_top", Vector3(2.0, 1.7, 0.4), Vector3(3.4, 0.5, 0.5), ["night", "noon"]],
	["bed_foot", Vector3(2.6, 1.5, 2.3), Vector3(3.4, 0.5, 0.3), ["night", "noon"]],
	["pot", Vector3(0.5, 1.6, -1.5), Vector3(0.38, 0.75, -2.45), ["night", "noon"]],
	["pot_in", Vector3(0.45, 1.45, -2.0), Vector3(0.38, 0.75, -2.45), ["night", "noon"]],
	["tracks_far", Vector3(3.0, 1.7, 9.5), Vector3(3.0, 0.0, 24.0), ["noon", "night"]],
	["tracks_mid", Vector3(3.0, 1.7, 13.0), Vector3(3.0, 0.0, 24.0), ["noon", "night"]],
	["tracks_near", Vector3(3.0, 1.7, 17.0), Vector3(3.0, 0.0, 24.0), ["noon", "night"]],
	["broom", Vector3(2.0, 1.5, 1.7), Vector3(2.9, 1.0, 2.9), ["night"]],
	["broom_top", Vector3(2.45, 1.75, 2.35), Vector3(2.89, 1.3, 2.93), ["night"]],
	["porch", Vector3(-2.5, 1.7, 9.5), Vector3(2, 1.4, 3.5), ["night", "dusk", "three"]],
	["yard", Vector3(9, 1.9, 17), Vector3(1, 1.9, 4), ["night", "dusk", "dawn", "noon", "three"]],
	["woods", Vector3(-3, 1.7, 12), Vector3(-16, 3.0, 22), ["night", "dusk", "noon", "three"]],
	["drive", Vector3(3, 1.7, 14), Vector3(5, 1.0, 40), ["night", "dusk", "noon"]],
	["grass", Vector3(5.6, 1.2, 10.9), Vector3(6.8, 0.1, 9.8), ["noon"]],
	["bend", Vector3(4.5, 1.7, 21), Vector3(1.5, 0.6, 38), ["noon", "night"]],
	["fire_front", Vector3(0.0, 1.2, -0.9), Vector3(0.0, 0.55, -2.9), ["night", "noon"]],
	["fire_side", Vector3(0.75, 0.75, -1.55), Vector3(-0.25, 0.4, -2.8), ["night", "noon"]],
	["plant", Vector3(0.6, 1.6, 0.6), Vector3(3.4, 1.0, 2.4), ["night", "noon"]],
	["gable_left", Vector3(0.5, 1.6, 0.6), Vector3(-4.1, 2.7, 0.3), ["noon"]],
	["gable_right", Vector3(-0.5, 1.6, -1.2), Vector3(4.1, 2.5, -1.4), ["noon"]],
	["front_wall", Vector3(-1.2, 1.6, -0.8), Vector3(-1.4, 1.6, 3.1), ["noon"]],
	["back_wall", Vector3(-0.5, 1.6, 1.6), Vector3(-1.5, 2.6, -3.1), ["noon"]],
	["peaks_n", Vector3(3, 2.5, 48), Vector3(3, 14, -52), ["noon", "night", "dusk"]],   # the ranges over the lane
	["peaks_e", Vector3(3, 2.5, 48), Vector3(103, 14, 48), ["noon"]],
	["peaks_s", Vector3(3, 2.5, 48), Vector3(3, 14, 148), ["noon"]],
	["peaks_w", Vector3(3, 2.5, 48), Vector3(-97, 14, 48), ["noon"]],
	["tower_n", Vector3.ZERO, Vector3(0, -8, -100), ["noon", "night"]],   # these from the lookout tower's roof, the target from there
	["tower_e", Vector3.ZERO, Vector3(100, -8, 0), ["noon"]],
	["tower_s", Vector3.ZERO, Vector3(0, -8, 100), ["noon"]],
	["tower_w", Vector3.ZERO, Vector3(-100, -8, 0), ["noon", "dusk"]],
	["rock", Vector3(1.9, 1.5, 9.9), Vector3(3.9, 0.35, 7.7), ["noon", "night"]],
	["clay_block", Vector3(2.0, 1.45, 8.2), Vector3(0.9, 0.35, 6.6), ["noon", "night"]],
	["clay_pile", Vector3(-1.4, 1.5, 6.4), Vector3(-3.4, 0.6, 4.2), ["noon"]],
	["clay_gram", Vector3(2.55, 1.5, -1.25), Vector3(3.55, 0.85, -2.35), ["noon", "night"]],
	["clay_chest", Vector3(0.4, 1.35, 1.2), Vector3(0.38, 0.3, 2.68), ["noon", "night"]],
	["clay_sign", Vector3(-0.6, 1.7, 54.6), Vector3(-2.0, 1.7, 50.6), ["noon", "night"]],
	["clay_dock", Vector3(0.9, 1.7, -4.9), Vector3(-1.3, 0.3, -7.6), ["noon", "night"]],
	["clay_shore", Vector3(-1.05, 1.6, -7.9), Vector3(-3.4, 0.2, -6.9), ["noon"]],
	["clay_path", Vector3(2.6, 1.7, 12.0), Vector3(2.0, 0.0, 8.6), ["noon"]],
	["clay_broom", Vector3(1.9, 1.4, 1.3), Vector3(2.89, 0.6, 2.73), ["noon"]],
	["clay_lamp", Vector3(3.2, 1.6, 13.6), Vector3(1.3, 1.5, 16.0), ["noon", "night"]],
	["rock_porch", Vector3(2.0, 1.6, 4.9), Vector3(3.9, 0.4, 7.7), ["noon"]],
	["bay", Vector3(5.0, 1.7, 21.0), Vector3(12.0, 0.8, 16.5), ["noon"]],
	["bird_stump", Vector3(0.45, 0.95, 7.3), Vector3(0.76, 0.6, 6.6), ["noon"]],   # the birds sit still for these
	["bird_rock", Vector3(3.2, 0.95, 8.3), Vector3(3.9, 0.6, 7.7), ["noon"]],
	["bird_gate", Vector3(2.7, 1.6, 11.8), Vector3(3.28, 1.33, 11.2), ["noon"]],
	["bird_post", Vector3(-7.1, 2.5, -2.7), Vector3(-7.7, 2.28, -3.4), ["noon"]],
	["frost_front", Vector3(-1.7, 1.55, 1.5), Vector3(-2.05, 1.5, 3.1), ["night", "noon"]],   # from here on every pane is frozen over
	["frost_left", Vector3(-2.7, 1.55, 0.5), Vector3(-4.1, 1.5, 0.3), ["night", "noon"]],
	["frost_out", Vector3(-2.6, 1.6, 6.4), Vector3(-2.05, 1.5, 3.1), ["night"]],
]

var dir := ""
var _p: CharacterBody3D
var _cam: Camera3D


func _ready() -> void:
	_go()


func _wants(k: String) -> bool:
	var only := OS.get_environment("QA_LIGHT")
	return only == "" or k in only.split(",")


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var w := get_tree().root.find_children("*", "World", true, false)
	while w.is_empty() or not w[0].settled():
		await get_tree().process_frame
		w = get_tree().root.find_children("*", "", true, false).filter(func(n): return n is World)
	await get_tree().create_timer(3.0).timeout
	_p = get_tree().get_first_node_in_group("player")
	print("QA settled at %.1f s" % (Time.get_ticks_msec() / 1000.0))
	var inn := get_parent().get_node("Inn") as Node3D
	if Wake.inst:   # night 1 starts with the hearth cold and the power off
		Wake.inst.all_for_you()
	for f in 10:
		await get_tree().process_frame
	inn.get_node("Fire").set_fire(80.0)
	print("QA fire %.0f, asleep %s, power %.1f" % [GameState.n.fire, Wake.asleep(), Wake.power()])
	if _wants("hearth"):
		await _hearth()
	if _wants("shadow"):
		await _shadow()
	if _wants("cat"):
		await _cat()
	if _wants("windows"):
		await _windows(inn)
	if _wants("looks"):
		await _looks(inn)
	if _wants("far"):
		await _far(inn)
	if OS.get_environment("QA_SPOT") != "":
		await _spots()
	if _wants("walk"):
		await _walk()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70
		add_child(_cam)
	if _wants("lane"):
		await _lane()
	if _wants("ruts"):
		await _ruts()
	if _wants("lamps"):
		await _lamps(inn)
	if _wants("spray"):
		await _spray(w[0])
	if _wants("split"):
		await _split(w[0])
	if _wants("reveal"):
		await _reveal(w[0])
	if _wants("pop"):
		_pop()
	if _wants("car"):
		await _car()
	get_tree().quit()


func _shot(name := "") -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if name:
		img.save_png(dir.path_join(name + ".png"))
	return img


static func _mean(img: Image) -> float:
	var i := img.duplicate() as Image
	i.convert(Image.FORMAT_RGB8)
	i.resize(32, 18, Image.INTERPOLATE_TRILINEAR)
	var s := 0.0
	for y in 18:
		for x in 32:
			s += i.get_pixel(x, y).get_luminance()
	return s / 576.0


func _stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p.rotation.y = yaw
	_p.cam.rotation.x = pitch


func _hearth() -> void:
	NightClock.hold = 23.0
	_p.cam.make_current()
	var sheet := Image.create(320 * 6, 180 * 4, false, Image.FORMAT_RGB8)
	for at in [Vector3(0.2, 0.05, -1.25), Vector3(0.2, 0.05, -0.6)]:
		_stand(at, 0.0)
		await get_tree().create_timer(2.0).timeout
		var row := []
		for i in 72:
			_stand(at, TAU * i / 72.0, -0.1)
			for f in 4:
				await get_tree().process_frame
			var img := await _shot()
			row.append(snappedf(_mean(img), 0.001))
			if i % 3 == 0:
				img.convert(Image.FORMAT_RGB8)
				img.resize(320, 180, Image.INTERPOLATE_TRILINEAR)
				sheet.blit_rect(img, Rect2i(0, 0, 320, 180), Vector2i((i / 3 % 6) * 320, (i / 18) * 180))
		print("QA hearth at %s, brightness by 5 degrees: %s" % [at, row])
		sheet.save_png(dir.path_join("hearth_turn_%.0f.png" % absf(at.z * 100)))


## Biscuit by the hearth, then in the middle of the room, from 1.2 m.
func _cat() -> void:
	NightClock.hold = 21.0
	var cat := get_tree().get_first_node_in_group("cat") as Node3D
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.make_current()
	for at in [Vector3(0.75, 0, -1.7), Vector3(-0.4, 0, -1.3), Vector3(0.5, 0, 0.6)]:
		var y := cat.global_position.y
		for _k in 90:   # held there: she would walk off
			cat.global_position = Vector3(at.x, y, at.z)
			cam.look_at_from_position(cat.global_position + Vector3(-0.35, 0.75, 1.1), cat.global_position + Vector3.UP * 0.12)
			await get_tree().process_frame
		await _shot("cat_%.1f_%.1f" % [at.x, at.z])


func _shadow() -> void:
	NightClock.hold = 23.0
	_p.cam.make_current()
	for v in [["back", PI, -0.55], ["side", PI * 0.5, -0.5], ["fire", 0.0, -0.5]]:
		_stand(Vector3(0.2, 0.05, -1.25), v[1], v[2])
		await get_tree().create_timer(2.0).timeout
		var a := await _shot("shadow_%s_0" % v[0])
		var sum := 0.0
		var most := 0.0
		for k in 12:
			await get_tree().create_timer(0.1).timeout
			var b := await _shot("shadow_%s_1" % v[0] if k == 5 else "")
			var x := a.duplicate() as Image
			var y := b.duplicate() as Image
			for i in [x, y]:
				i.convert(Image.FORMAT_RGB8)
				i.resize(96, 54, Image.INTERPOLATE_TRILINEAR)
			var gain := _mean(b) / maxf(_mean(a), 0.001)   # the flicker of the whole picture is not a moving shadow
			for py in 54:
				for px in 96:
					var d := absf(y.get_pixel(px, py).get_luminance() / gain - x.get_pixel(px, py).get_luminance())
					sum += d
					most = maxf(most, d)
			a = b
		print("QA shadow %s: moves %.5f on the whole, at most %.3f in one spot" % [v[0], sum / 12.0 / (96 * 54), most])


func _windows(inn: Node3D) -> void:
	_cam = Camera3D.new()
	_cam.fov = 70
	add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false   # the film grain too: only the culling may differ
	NightClock.hold = 12.0
	NightSky.cloud_hold = -1.0 if _event() else 0.1
	var steady := func():
		_cam.make_current()
		for f in 12:
			await get_tree().process_frame
		var img := await _shot()
		img.convert(Image.FORMAT_RGB8)
		img.resize(480, 270, Image.INTERPOLATE_TRILINEAR)
		return img
	var root := get_viewport()
	for w in InnDress.WINDOWS:
		var x_axis: bool = w[0] == "x"
		var side := signf(w[1])
		var where := "front" if x_axis else ("left" if side < 0 else "right")
		if not where.begins_with(OS.get_environment("QA_WIN")):   # `QA_WIN=left`: only that wall's
			continue
		var mid := Vector3(w[2], (w[4] + w[5]) / 2.0, w[1]) if x_axis else Vector3(w[1], (w[4] + w[5]) / 2.0, w[2])
		var out := Vector3(0, 0, side) if x_axis else Vector3(side, 0, 0)
		var along := Vector3(1, 0, 0) if x_axis else Vector3(0, 0, 1)
		for a in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			for back in [0.5, 1.4]:
				var eye: Vector3 = mid - out * back + along * a * back
				eye.y = 1.62
				_cam.look_at_from_position(inn.to_global(eye), inn.to_global(mid))
				root.use_occlusion_culling = true
				await get_tree().create_timer(0.3).timeout
				var on: Image = await steady.call()
				var on2: Image = await steady.call()
				root.use_occlusion_culling = false
				var off: Image = await steady.call()
				root.use_occlusion_culling = true
				var lost := 0
				var noise := 0
				for py in 270:
					for px in 480:
						var c := on.get_pixel(px, py).get_luminance()
						lost += int(absf(c - off.get_pixel(px, py).get_luminance()) > 0.08)
						noise += int(absf(c - on2.get_pixel(px, py).get_luminance()) > 0.08)
				var name := "win_%s_%+.0f_%.0f" % [where, a * 100, back * 100]
				on.save_png(dir.path_join(name + "_on.png"))
				off.save_png(dir.path_join(name + "_off.png"))
				print("QA %s: culling changes %d pixels of 129600 (two pictures with it on: %d)" % [name, lost, noise])
	NightClock.hold = -1.0


func _looks(inn: Node3D) -> void:
	_cam = Camera3D.new()
	_cam.fov = 70
	add_child(_cam)
	_cam.make_current()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	NightSky.cloud_hold = -1.0 if _event() else 0.1
	for l in LOOKS:
		if not Array(OS.get_environment("QA_LOOK").split(",")).any(func(k): return l[0].begins_with(k)):   # `QA_LOOK=yard,bed`: only those
			continue
		if l[0].begins_with("bird"):
			var bs := inn.get_node("Birds") as Birds
			bs.set_process(false)
			for i in 4:
				var p: Array = [Birds.PERCHES[0], Birds.PERCHES[1], Birds.PERCHES[3], Birds.PERCHES[5]][i]
				bs.birds[i].g.position = Vector3(p[0], Birds.top(p), p[2])
				bs.birds[i].g.rotation = Vector3(0, [-0.4, -0.9, -0.8, 0.7][i], 0)
				bs.birds[i].g.visible = true
				bs.wings(bs.birds[i], 0.0, 0.0)
		if l[0].begins_with("frost"):
			get_tree().call_group("frost", "cheat")
		for h in l[3]:
			NightClock.hold = HOURS[h]
			_event()
			_cam.look_at_from_position(inn.to_global(l[1]), inn.to_global(l[2]))
			if l[0].begins_with("tower"):
				var lt := get_tree().root.find_child("LookoutTowers", true, false) as LookoutTower
				var top: Vector3 = lt.global_transform * lt.towers[0] * Vector3(0, 21, 0)
				_cam.look_at_from_position(top, top + l[2])
			for f in 90:
				_cam.make_current()
				await get_tree().process_frame
			await _shot("look_%s_%s" % [l[0], h])
			print("QA look %s %s" % [l[0], h])
	NightClock.hold = -1.0


## `--event fog`: set again at every view, as the night picks its own. True if there is one.
func _event() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	return "--event" in args


func _spray(world: World) -> void:
	var road := world.road as Node3D
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	NightClock.hold = 12.0
	var falls := road.find_child("VFallsWaterSpray", true, false) as Node3D
	_cam.look_at_from_position(falls.global_position + Vector3(0, 60, 60), falls.global_position)
	print("QA spray village falls: %.1f ms" % await _cpu())
	var s: float = road.path_s[-1] * 0.6
	_cam.look_at_from_position(road.to_global(road._path_at(s) + Vector3.UP * 1.5), road.to_global(road._path_at(s + 25.0) + Vector3.UP * 1.5))
	print("QA spray hidden: %.1f ms" % await _cpu())
	world.keep_town = true
	world._show_town(true)
	while not world._reveal.is_empty():
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var sp := world.town.find_child("TownFallsSpray", true, false) as Node3D
	print("QA spray shown: %.1f ms, process %s, %s" % [await _cpu(), sp.can_process(), sp.global_transform])
	var gps := sp.find_children("*", "GPUParticles3D", true, false)
	var tries := {
		"set_process off": func(): for g in gps: g.set_process_internal(false),
		"set_physics off": func(): for g in gps: g.set_physics_process_internal(false),
		"interpolation off": func(): for g in gps: g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"restart": func(): for g in gps: g.restart(),
		"hide": func(): sp.visible = false,
		"show": func(): sp.visible = true,
		"material again": func(): for g in gps: g.process_material = g.process_material.duplicate(),
		"no collision": func(): for g in gps: g.process_material.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED,
		"no collider": func(): for n in sp.get_children(): if n is GPUParticlesCollisionBox3D: n.free(),
		"no preprocess": func(): for g in gps: g.preprocess = 0.0,
		"mesh again": func(): for g in gps: g.draw_pass_1 = g.draw_pass_1.duplicate(),
		"amount": func(): for g in gps: g.amount += 1,
	}
	for k in tries:
		tries[k].call()
		print("QA spray after %s: %.1f ms" % [k, await _cpu()])
	world.keep_town = false
	world._show_town(false)
	NightClock.hold = -1.0


func _split(world: World) -> void:
	var road := world.road as Node3D
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	NightClock.hold = 12.0
	for f in [0.6, 0.99]:
		var s: float = road.path_s[-1] * f
		_cam.look_at_from_position(road.to_global(road._path_at(s) + Vector3.UP * 1.5), road.to_global(road._path_at(s + (25.0 if f < 0.9 else -25.0)) + Vector3.UP * 1.5))
		print("QA split at %.2f, town hidden: %.1f ms" % [f, await _cpu()])
		world.keep_town = true
		world._show_town(true)
		while not world._reveal.is_empty():
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		print("QA split at %.2f, town shown: %.1f ms, draws %d" % [f, await _cpu(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		var at: Node = world.town
		for depth in 5:
			var base: float = await _cpu()
			var rows := []
			for n in at.get_children():
				if not n is Node3D or not n.visible:
					continue
				n.visible = false
				rows.append([base - await _cpu(), n])
				n.visible = true
			rows.sort_custom(func(a, b): return a[0] > b[0])
			print("QA split %s %.1f ms: %s" % [at.get_path(), base, rows.slice(0, 8).map(func(r): return "%s %.1f" % [r[1].name, r[0]])])
			if rows.is_empty() or rows[0][0] < 2.0:
				break
			at = rows[0][1]
		world.keep_town = false
		world._show_town(false)
	NightClock.hold = -1.0


## The median of what preparing one picture costs the processor, ms.
func _cpu() -> float:
	var ts := []
	for i in 14:
		_cam.make_current()
		await RenderingServer.frame_post_draw
		if i > 3:
			ts.append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
	ts.sort()
	return ts[ts.size() / 2]


## From the road, how much of the picture is only not there yet: the town, the lamps past their fade, what is past its draw distance.
func _reveal(world: World) -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	NightSky.cloud_hold = -1.0 if _event() else 0.1
	var road := world.road as Node3D
	var lamps := get_tree().root.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D and l.distance_fade_enabled)
	var ranged := get_tree().root.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.visibility_range_end > 0.0 and g.visibility_range_end < 1900.0 and g.visibility_range_end_margin > 0.0 and g.visibility_range_begin == 0.0 and g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
	var ends := ranged.map(func(g): return g.visibility_range_end)
	for h in ["noon", "night"]:
		NightClock.hold = HOURS[h]
		_event()
		for f in [0.03, 0.15, 0.3, 0.4, 0.5, 0.56, 0.7, 0.85]:
			var s: float = road.path_s[-1] * f
			_cam.look_at_from_position(road.to_global(road._path_at(s) + Vector3.UP * 1.5), road.to_global(road._path_at(s + 25.0) + Vector3.UP * 1.5))
			var take := func(n: String) -> Image:
				for k in 45:
					_cam.make_current()
					await get_tree().process_frame
				return await _shot("reveal_%s_%02d_%s" % [h, f * 100, n])
			world.keep_town = f > World.TOWN_LOAD
			world._show_town(f > World.TOWN_LOAD)
			var all: Image = await take.call("game")
			var out := {}
			if f < World.TOWN_LOAD:
				world.keep_town = true
				world._show_town(true)
				for k in 60:
					await get_tree().process_frame
				out["town"] = await take.call("town")
				world.keep_town = false
				world._show_town(false)
			if h == "night":
				for l in lamps:
					l.distance_fade_enabled = false
				out["lamps"] = await take.call("lamps")
				for l in lamps:
					l.distance_fade_enabled = true
			else:
				for g in ranged:
					g.visibility_range_end = 0.0
				out["ranges"] = await take.call("ranges")
				for i in ranged.size():
					ranged[i].visibility_range_end = ends[i]
			var line := ""
			for n in out:
				var px := 0
				for y in range(0, 1080, 4):
					for x in range(0, 1920, 4):
						px += int(absf(all.get_pixel(x, y).get_luminance() - out[n].get_pixel(x, y).get_luminance()) > 0.08)
				line += "  %s %d" % [n, px]
			print("QA reveal %s %.2f, pixels of 129600 not there yet:%s" % [h, f, line])
	NightClock.hold = -1.0


## The drive with a little, some and much of the night's snow in it, from three steps on: its tracks must look the same from each.
func _lane() -> void:
	NightClock.hold = 12.0
	var ds := get_tree().root.find_children("*", "", true, false).filter(func(n): return n is DriveSnow)[0] as DriveSnow
	var plain := StandardMaterial3D.new()   # as it was: it hid the tracks from afar
	plain.vertex_color_use_as_albedo = true
	plain.roughness = 1.0
	var snow := ds.material_override
	for l in [0.0, 0.04, 0.08, 0.16, 0.4]:
		var lv := ds.lv.duplicate()
		lv.fill(l)
		ds.lv = lv   # its own `lv.fill()` from here fills a copy
		ds._rebuild()
		for z in [14.0, 20.0, 26.0]:
			_cam.look_at_from_position(Vector3(Driveway.cx(z), 1.7, z), Vector3(Driveway.cx(34.0), 0.0, 34.0))
			for k in ["plain", "snow"]:
				ds.material_override = plain if k == "plain" else snow
				for f in 20:
					_cam.make_current()
					await get_tree().process_frame
				await _shot("lane_%02d_%.0f_%s" % [l * 100, z, k])
	ds.lv = PackedFloat32Array(range(ds.lv.size()).map(func(_i): return 0.0))
	NightClock.hold = -1.0


## The wagon's tracks from 12 m off, as they look from there (`far`) and with the ring round the keeper laid over them (`near`): what pops in as you walk up.
func _ruts() -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var st := SnowTrails.inst
	var ds := get_tree().root.find_children("*", "", true, false).filter(func(n): return n is DriveSnow)[0] as DriveSnow
	var fov := _cam.fov
	_cam.fov = 28.0
	for l in [0.0, 0.1, 0.4]:
		var lv := ds.lv.duplicate()
		lv.fill(l)
		ds.lv = lv
		ds._rebuild()
		for z in 40:
			for x in [-0.8, 0.8]:
				var a := 14.0 + z * 0.5
				st.press_tyre(Vector2(Driveway.cx(a) + x, a), Vector2(Driveway.cx(a + 0.5) + x, a + 0.5), z * 0.5, maxf(ds.level_at(a) * DriveSnow.DEPTH - 0.05, 0.0))
		var eye := Vector3(Driveway.cx(12.0), 1.7, 12.0)
		var at := Vector3(Driveway.cx(24.0), 0.0, 24.0)
		var top := -9.0
		for v in ds.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(v.z - 24.0) < 0.3:
				top = maxf(top, (ds.global_transform * v).y)
		print("QA ruts level %.2f: the ground %.3f, the fill's top %.3f, shown %s" % [l, st.ground_at(at.x, at.z), top, ds.is_visible_in_tree()])
		for h in ["noon", "night"]:
			NightClock.hold = HOURS[h]
			_event()
			for k in ["far", "near"]:
				st.set_process(true)
				_cam.look_at_from_position(eye, at)
				for f in 40:
					_cam.make_current()
					await get_tree().process_frame
				if k == "near":
					st.set_process(false)
					st.ring.global_position = Vector3(at.x, st.ring.global_position.y, at.z).snappedf(SnowTrails.STEP)
					st._globals(Vector2(st.ring.global_position.x, st.ring.global_position.z), true)
					for f in 5:
						await get_tree().process_frame
				await _shot("ruts_%02d_%s_%s" % [l * 100, h, k])
	st.set_process(true)
	_cam.fov = fov
	ds.lv = PackedFloat32Array(range(ds.lv.size()).map(func(_i): return 0.0))
	NightClock.hold = -1.0


## The bed and the soup with one lamp at a time taken away, to see what lights them.
func _lamps(inn: Node3D) -> void:
	NightClock.hold = 23.0
	var names := ["", "Hearth", "RoomFill", "CornerLight", "CandleLight", "EntryLight", "PantryLight", "WindowSpill", "PorchLight", "gi", "rim"]
	var env: Environment = get_viewport().world_3d.environment
	for l in LOOKS.filter(func(x): return x[0] in ["bed_top", "pot_in"]):
		for n in names:
			var lamp := inn.get_node_or_null(n) as Light3D if n else null
			if lamp:
				lamp.visible = false
			if n == "gi" and env:
				env.sdfgi_enabled = false
			if n == "rim":
				for mi: MeshInstance3D in inn.find_children("*", "MeshInstance3D", true, false):
					for i in mi.get_surface_override_material_count():
						var m := mi.get_active_material(i) as BaseMaterial3D
						if m:
							m.rim_enabled = false
			_cam.look_at_from_position(inn.to_global(l[1]), inn.to_global(l[2]))
			for f in 40:
				_cam.make_current()
				await get_tree().process_frame
			await _shot("lamp_%s_no_%s" % [l[0], n])
			if lamp:
				lamp.visible = true
			if n == "gi" and env:
				env.sdfgi_enabled = true
	NightClock.hold = -1.0


## Every draw distance in the world, by how tall the thing still is on a 1080 screen (70 degrees) where it goes, worst first.
func _pop() -> void:
	var rows := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if g.visibility_range_end <= 0.0 or g is GPUParticles3D or g is CPUParticles3D:
			continue
		var size := (g.global_transform.basis.get_scale().abs() * g.get_aabb().size)
		if g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh and g.multimesh.instance_count:
			size = g.multimesh.mesh.get_aabb().size * g.multimesh.get_instance_transform(0).basis.get_scale().abs()
		var px := size[size.max_axis_index()] / g.visibility_range_end * 771.0
		var key := "%s/%s" % [g.get_parent().name, String(g.name).rstrip("0123456789")]
		if not rows.has(key) or rows[key][0] < px:
			rows[key] = [px, "%4.0f px at %3.0f m (margin %.0f, mode %d, %.1f m) %s" % [px, g.visibility_range_end, g.visibility_range_end_margin, g.visibility_range_fade_mode, size[size.max_axis_index()], g.get_path()]]
	var list := rows.values()
	list.sort_custom(func(a, b): return a[0] > b[0])
	for r in list.slice(0, 70):
		print("QA pop ", r[1])
	var lamps := {}
	for l: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			continue
		var key := "%s fade %s %.0f+%.0f shadow %s %.0f range %.0f energy %.1f" % [String(l.get_path()).get_slice("/", 4), l.distance_fade_enabled, l.distance_fade_begin, l.distance_fade_length,
			l.shadow_enabled, l.distance_fade_shadow, l.omni_range if l is OmniLight3D else l.spot_range, l.light_energy]
		lamps[key] = lamps.get(key, 0) + 1
	for k in lamps:
		print("QA lamp %d x %s" % [lamps[k], k])




func _far(inn: Node3D) -> void:
	_cam = Camera3D.new()
	_cam.fov = 65
	add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	var views := [[Vector3(228, 47, 0), Vector3(190, 14, 380)], [inn.to_global(Vector3(9, 1.9, 17)), inn.to_global(Vector3(-6, 6, -14))],
		[Vector3(Driveway.cx(46.0), 2.2, 46.0), Vector3(Driveway.cx(46.0) + 60.0, 6.0, 130.0)]]
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	var rows := [[13.0, "clear"], [13.0, "fog"], [17.6, "clear"], [23.0, "clear"], [23.0, "fog"], [23.0, "blizzard"]]
	if OS.get_environment("QA_ROWS") != "":   # `QA_ROWS=9:clear,15:fog`: only these
		rows = Array(OS.get_environment("QA_ROWS").split(",")).map(func(r): return [float(r.get_slice(":", 0)), r.get_slice(":", 1)])
	var sheet := Image.create(640 * views.size(), 360 * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		NightClock.hold = rows[r][0]
		for v in views.size():
			GameState.n["event"] = rows[r][1]
			_cam.look_at_from_position(views[v][0], views[v][1])
			_cam.make_current()
			await get_tree().process_frame
			for k in 40:
				sky._fog_step(0.2)   # it eases in over seconds
			for f in 40:
				_cam.make_current()
				await get_tree().process_frame
			var img := await _shot()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(v * 640, r * 360))
	sheet.save_png(dir.path_join("far.png"))
	print("QA far done")
	NightClock.hold = -1.0


func _spots() -> void:
	_cam = Camera3D.new()
	_cam.fov = 65
	add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	for n in OS.get_environment("QA_HIDE").split(",", false):
		for g in get_tree().root.find_children(n, "GeometryInstance3D", true, false):
			g.visible = false
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var spots := OS.get_environment("QA_SPOT").split(";", false)
	for i in spots.size():
		NightClock.hold = spots[i].get_slice(":", 0).to_float()
		var ends := Array(spots[i].get_slice(":", 1).split(">")).map(func(e):
			var f: PackedFloat64Array = e.split_floats(",")
			return Vector3(f[0], f[1], f[2]))
		_cam.look_at_from_position(ends[0], ends[1])
		var ms := Vector2.ZERO   # what the view costs to draw
		for f in 90:
			_event()
			_cam.make_current()
			await get_tree().process_frame
			if f >= 60:
				ms += Vector2(RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)) / 30.0
		await _shot("spot_%d" % i)
		if OS.get_environment("QA_NEAR"):   # x,y,r in parts of the picture: what is drawn round there, biggest first
			_near(OS.get_environment("QA_NEAR").split_floats(","))
		print("QA spot %d: render cpu %.2f gpu %.2f ms, %d draw calls" % [i, ms.x, ms.y, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("QA spots done")
	NightClock.hold = -1.0


func _near(q: PackedFloat64Array) -> void:
	var size := get_viewport().get_visible_rect().size
	var found := []
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var at := g.global_transform * g.get_aabb().get_center()
		if _cam.is_position_behind(at) or (_cam.unproject_position(at) / size).distance_to(Vector2(q[0], q[1])) > q[2]:
			continue
		var far := at.distance_to(_cam.global_position)
		found.append([(g.global_basis * g.get_aabb().size).length() / far, "%s at %s, %.0f m off, on %s" % [g.get_path(), at.snapped(Vector3.ONE), far, g.material_override]])
	found.sort_custom(func(a, b): return a[0] > b[0])
	for f in found.slice(0, 25):
		print("QA near %.3f %s" % f)


## Down the drive from the yard, a picture every 2 m of the same stretch ahead.
func _walk() -> void:
	NightClock.hold = 12.0
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70
		add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	for i in 24:
		var z := 8.0 + i * 2.0
		_cam.look_at_from_position(Vector3(Driveway.cx(z), 1.7, z), Vector3(Driveway.cx(z + 12.0), 0.6, z + 12.0))
		for f in 30:
			_cam.make_current()
			await get_tree().process_frame
		await _shot("walk_%02d" % i)
	NightClock.hold = -1.0


func _car() -> void:
	NightClock.hold = 12.0
	var car := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	_p.cam.make_current()
	_stand(car.global_position + Vector3(2.4, 0.1, 0.0), PI * 0.5)
	await get_tree().create_timer(3.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _frames("on foot by the car", 3.0)
	GameState.g["carFuel"] = 1.0
	await car.warm(_p)   # as the loading screen does
	await _frames("on foot, the car warmed", 2.0)
	car.interact(_p)
	await _frames("getting in (first person)", 4.0)
	await _frames("sat at the wheel", 3.0)
	await _shot("car_seat")
	car._set_view(false)
	await _frames("chase view", 3.0)
	car._set_view(true)
	await _frames("first person again", 3.0)
	Input.action_press("forward")
	await _frames("driving off", 8.0)
	Input.action_release("forward")
	await _shot("car_drive")


func _frames(what: String, secs: float) -> void:
	var ts: Array = []
	var until := Time.get_ticks_msec() + secs * 1000.0
	while Time.get_ticks_msec() < until:
		var last := Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw   # and nothing asked of the renderer in between: with a render thread, that waits for it
		ts.append((Time.get_ticks_usec() - last) / 1000.0)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())   # the last frame's
	print("QA %-28s %s | gpu %.1f | draws %d | slow frames %s" % [what, load("res://tools/perf_walk.gd").spread(ts), gpu, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		ts.filter(func(t): return t > 25.0).map(func(t): return roundi(t))])
