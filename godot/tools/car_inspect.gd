extends Node
## Dev helper: `godot --path godot -- --inn --car-inspect <existing dir> [--hour 13] [--only name,name]` sits the keeper in the
## parked car and photographs the cabin from every seat and corner (a camera of its own, car-local views in VIEWS), for
## hunting clipping, floating parts and odd shapes. Writes one png per view and inspect_sheet.png, then quits.

var dir := ""
## name: [eye (car-local, Godot axes: +X right, +Y up, -Z forward), look-at (car-local), fov]
const VIEWS := {
	"out_snow": [Vector3(-2.2, 2.2, -3.2), Vector3(0, 0.9, -0.6), 45.0],   # the roof and hood snow from outside
	"fwd": [Vector3(-0.36, 1.27, 0.36), Vector3(-0.36, 1.05, -1.0), 72.0],
	"left_door": [Vector3(-0.36, 1.27, 0.36), Vector3(-1.0, 0.9, 0.25), 72.0],
	"right": [Vector3(-0.36, 1.27, 0.36), Vector3(0.9, 0.9, 0.2), 72.0],
	"console": [Vector3(-0.36, 1.27, 0.36), Vector3(0.0, 0.55, 0.1), 72.0],
	"pedals": [Vector3(-0.36, 1.27, 0.36), Vector3(-0.36, 0.45, -0.35), 72.0],
	"roof": [Vector3(-0.36, 1.27, 0.36), Vector3(0.0, 1.5, -0.4), 72.0],
	"from_pass": [Vector3(0.36, 1.25, 0.36), Vector3(-0.5, 0.95, -0.2), 72.0],
	"glovebox": [Vector3(0.3, 1.15, 0.1), Vector3(0.36, 0.85, -0.45), 60.0],
	"rear_fwd": [Vector3(0.0, 1.25, 1.35), Vector3(0.0, 0.95, -0.6), 72.0],
	"back": [Vector3(-0.2, 1.3, 0.3), Vector3(0.0, 0.7, 1.6), 80.0],
	"cargo": [Vector3(0.0, 1.35, 1.2), Vector3(0.0, 0.5, 2.0), 80.0],
	"dials": [Vector3(-0.36, 1.12, 0.05), Vector3(-0.36, 0.92, -0.3), 45.0],
	"radio": [Vector3(-0.05, 1.1, 0.0), Vector3(0.0, 0.85, -0.3), 50.0],
	"cups": [Vector3(0.15, 1.05, 0.3), Vector3(0.0, 0.55, 0.1), 55.0],
	"mitt_side": [Vector3(0.1, 1.1, 0.2), Vector3(-0.4, 1.0, -0.05), 55.0],
	"door_open": [Vector3(-1.8, 1.4, 0.6), Vector3(-0.3, 0.9, 0.0), 65.0],
	"stalk": [Vector3(-0.05, 1.08, 0.15), Vector3(-0.3, 0.98, -0.1), 50.0],
	"hip": [Vector3(0.3, 1.0, 0.0), Vector3(-0.25, 0.7, 0.2), 60.0],
	"hip2": [Vector3(0.05, 1.3, 0.75), Vector3(-0.2, 0.65, 0.1), 60.0],
	"floor_back": [Vector3(0.0, 1.2, 0.6), Vector3(0.0, 0.42, 1.3), 75.0],
	# underneath: `--lift` holds the car up off the ground, `--lift flex` with a wheel up, a wheel down and the steering over
	"u_front": [Vector3(-0.9, -0.25, -2.6), Vector3(0.0, 0.35, -1.1), 55.0],
	"u_mid": [Vector3(-0.3, -0.75, 0.6), Vector3(0.0, 0.35, 0.0), 75.0],
	"u_rear": [Vector3(0.9, -0.3, 2.7), Vector3(0.0, 0.35, 1.2), 55.0],
	"u_wheel": [Vector3(-2.0, 0.75, -1.9), Vector3(-0.75, 0.5, -1.15), 40.0],
	"u_wheel_rear": [Vector3(-2.0, 0.75, 1.9), Vector3(-0.75, 0.5, 1.15), 40.0],
	"u_side": [Vector3(-3.4, 0.5, 0.0), Vector3(0.0, 0.7, 0.0), 65.0],
	# the cockpit extras (`--extras` puts them all in): the thermos, Biscuit, the dash trinket, the tape deck
	"x_thermos": [Vector3(-0.2, 0.95, 0.45), Vector3(0.0, 0.66, 0.27), 50.0],
	"x_cat": [Vector3(0.05, 1.3, 1.25), Vector3(0.36, 0.7, 0.3), 55.0],
	"x_cat_side": [Vector3(-0.05, 1.0, -0.05), Vector3(0.36, 0.72, 0.35), 60.0],
	"x_trinket": [Vector3(-0.36, 1.27, 0.36), Vector3(0.16, 1.07, -0.36), 40.0],
	"x_trinket_close": [Vector3(0.05, 1.12, -0.1), Vector3(0.16, 1.07, -0.36), 45.0],
	"x_tape": [Vector3(0.3, 0.8, 0.05), Vector3(0.12, 0.685, -0.2), 45.0],
	"x_driver": [Vector3(-0.36, 1.27, 0.36), Vector3(0.0, 0.85, -0.6), 72.0],
}
var _cam: Camera3D
var _sheet: Image
var _n := 0


func _ready() -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	await get_tree().create_timer(3.0).timeout
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var xa := OS.get_cmdline_user_args()
	if "--extras" in xa:   # the thermos full, Biscuit aboard, a trinket on the dash, the mixtape in the deck (never saved: the tool quits)
		GameState.g.thermos = 4
		GameState.g.carCat = true
		GameState.g.gifts.tapes = true
		car.trinkets.show_id(xa[xa.find("--extras") + 1] if xa.find("--extras") + 1 < xa.size() and not xa[xa.find("--extras") + 1].begins_with("--") else "moose")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	pl.global_position = car.to_global(Vector3(-1.6, 0.15, 0.55))
	await get_tree().physics_frame
	car.interact(pl)
	await get_tree().create_timer(3.0).timeout
	if "--sip" in xa:   # the driver's own view, mid-sip from the thermos, then quit
		car.thermos.sip()
		for at in [0.4, 0.9, 1.4, 2.1]:
			await get_tree().create_timer(at - (car.thermos.t if car.thermos.t > 0.0 else 0.0)).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("sip_%.1f.png" % at))
		get_tree().quit()
		return
	if "--no-driver" in OS.get_cmdline_user_args():
		car.cockpit.set_shown(false)
	if "--lift" in xa:
		car.set_physics_process(false)
		car.freeze = true
		car.global_position.y += 1.2
		var lamp := OmniLight3D.new()   # a work lamp on the ground, or it is all black under there
		lamp.position = Vector3(-0.6, -1.0, -0.4)
		lamp.omni_range = 6.0
		lamp.light_energy = 3.0
		car.add_child(lamp)
		var fill := lamp.duplicate() as OmniLight3D
		fill.position = Vector3(-2.4, 0.2, -2.6)
		car.add_child(fill)
		if xa[(xa.find("--lift") + 1) % xa.size()] == "flex":
			var hubs: Array[Transform3D] = []
			for v in [Vector3(-0.83, 0.42, -1.2), Vector3(0.83, 0.27, -1.2), Vector3(-0.83, 0.25, 1.2), Vector3(0.83, 0.43, 1.2)]:
				hubs.append(Transform3D(Basis(Vector3.UP, 0.6 if v.z < 0.0 else 0.0), v))
			car.chassis.fit(hubs, 0.6, 0.0, 0.0)
			for i in 4:
				car._pivots[i].transform = hubs[i]
	_cam = Camera3D.new()
	_cam.near = 0.02
	car.add_child(_cam)
	_cam.make_current()
	var only: Array = []
	var a := OS.get_cmdline_user_args()
	if "--only" in a:
		only = a[a.find("--only") + 1].split(",")
	var names := VIEWS.keys().filter(func(k): return only.is_empty() or k in only)
	_sheet = Image.create(640 * 3, 360 * ceili(names.size() / 3.0), false, Image.FORMAT_RGBA8)
	for k in names:
		var v: Array = VIEWS[k]
		if k == "door_open":
			car._door.rotation.y = car.DOOR_OPEN
		_cam.fov = v[2]
		_cam.transform = Transform3D(Basis.looking_at(v[1] - v[0], Vector3.UP), v[0])
		_cam.make_current()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join("in_%s.png" % k))
		if "--pick" in OS.get_cmdline_user_args():   # `--pick x,y` (pixels of the saved shot): which mesh is drawn there
			var xy: PackedStringArray = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--pick") + 1].split(",")
			_pick(k, Vector2(float(xy[0]), float(xy[1])) * Vector2(get_viewport().get_visible_rect().size) / Vector2(img.get_size()))
		img.convert(Image.FORMAT_RGBA8)
		img.resize(640, 360)
		_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % 3) * 640, (_n / 3) * 360))
		_n += 1
		car._door.rotation.y = 0.0
		print("saved in_%s.png" % k)
	_sheet.save_png(dir.path_join("inspect_sheet.png"))
	get_tree().quit()


## The nearest mesh triangle under a screen point, by name (finding what pokes through what).
func _pick(view: String, px: Vector2) -> void:
	var o := _cam.project_ray_origin(px)
	var d := _cam.project_ray_normal(px)
	var best := INF
	var who := ""
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.get_parent().name == &"SnowRing":   # the ground ring is lifted in its shader
			continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var lo: Vector3 = inv * o
		var ld: Vector3 = (inv.basis * d).normalized()
		if not mi.get_aabb().grow(0.01).intersects_ray(lo, ld):
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var h = Geometry3D.ray_intersects_triangle(lo, ld, f[i], f[i + 1], f[i + 2])
			if h != null:
				var t: float = (mi.global_transform * (h as Vector3)).distance_to(o)
				if t < best:
					best = t
					who = "%s (%s)" % [mi.name, mi.get_parent().name]
	print("PICK %s %s: %s at %.2f m" % [view, px, who, best])
