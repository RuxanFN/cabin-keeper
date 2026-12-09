extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-town <dir>` streams Maplewood Falls in at once (no drive), then
## saves views of it (entrance, the square, the bridges, the falls, the lake...) at 5 PM and 9 PM as town_<view>_<hour>.png.
## With `--qa-snow` it saves only close-ups of the world's snow denting like the yard's (SnowTrails): a boot trail, a bear's
## paws and a tyre groove pressed into the town's ground and into the road's hillside, as snow_<where>.png.

var dir := ""
const VIEWS := {   # name -> [eye, look-at], in the town's own space (town_map.py)
	"entrance": [Vector3(-27, 2.0, 1.6), Vector3(10, 1.5, -6)],
	"cafe": [Vector3(-11, 1.7, -1.5), Vector3(-5, 2.6, -10)],
	"maple": [Vector3(5.5, 1.8, -12), Vector3(2, 2.2, -30)],
	"bridge": [Vector3(22, 2.2, 5), Vector3(40, 1.0, -4)],
	"square": [Vector3(50, 9, -1), Vector3(66, 0, -20)],
	"gazebo": [Vector3(60, 1.7, -10), Vector3(66, 2.5, -24)],
	"townhall": [Vector3(68, 1.8, -14), Vector3(70, 5, -38)],
	"covered": [Vector3(27, 2.0, -33), Vector3(38, 2.0, -42)],
	"falls": [Vector3(57, 2.6, -64), Vector3(50, 3.0, -81)],
	"mill": [Vector3(48, 2.2, -55), Vector3(38, 2.0, -66)],
	"lake": [Vector3(63, 3.0, 9), Vector3(58, 0.0, 30)],
	"chapel": [Vector3(94, 2.0, -27), Vector3(101, 6.0, -50)],
	"aerial": [Vector3(45, 70, 45), Vector3(45, 0, -25)],
	"squaretop": [Vector3(64, 30, 6), Vector3(64, 0, -17)],
	"mainjoin": [Vector3(38, 4.0, 4), Vector3(54, 0.5, -10)],
	"lakeloop": [Vector3(71, 7, 1), Vector3(62, 0, 15)],
	"diner": [Vector3(3.5, 1.7, -3.6), Vector3(8.5, 3.0, 8.5)],
	"sign": [Vector3(-22.6, 1.55, 6.4), Vector3(-18.4, 1.7, 9.2)],
	"signclose": [Vector3(-21.0, 1.9, 7.4), Vector3(-18.4, 1.9, 9.2)],
	"dinersign": [Vector3(5.0, 2.4, -2.0), Vector3(8.5, 4.4, 8.5)],
	"dinerleaf": [Vector3(5.5, 4.6, 1.2), Vector3(8.3, 4.6, 8.5)],
	"sidewalk": [Vector3(57.5, 1.5, 0.8), Vector3(61, 0, -3.5)],
	"nwcorner": [Vector3(50.0, 2.4, -22), Vector3(49, 0, -33)],
	"eastjoin": [Vector3(83, 2.2, -11), Vector3(77, 0, -18.5)],
	"fallsjoin": [Vector3(42, 2.4, -33), Vector3(49, 0, -42)],
}
const ONLY_ENV := "QA_TOWN_ONLY"   ## comma list of views to save (all when unset)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var root := get_parent()
	while root.get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = root.get_node("World")
	while w.road == null:
		await get_tree().process_frame
	w.keep_town = true
	w._stream(World.TOWN)
	var t0 := Time.get_ticks_msec()
	while w.town == null:
		if Time.get_ticks_msec() - t0 > 90000:
			push_error("QA TOWN: the town never streamed in")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD, tutorial card and the hands' overlay
		c.visible = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	w.town.add_child(cam)
	cam.current = true
	if "--qa-snow" in OS.get_cmdline_user_args():
		await _snow_views(w, cam)
		get_tree().quit(0)
		return
	for h in [17.0, 21.0]:
		NightClock.hold = h
		for k in VIEWS:
			if OS.get_environment(ONLY_ENV) != "" and not (k in OS.get_environment(ONLY_ENV).split(",")):
				continue
			cam.look_at_from_position(w.town.to_global(VIEWS[k][0]), w.town.to_global(VIEWS[k][1]), Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/town_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
	get_tree().quit(0)


## A walk, a bear and a tyre on the town's snowy ground and on the road's hillside, each shot close and low at 4 PM.
func _snow_views(w: World, cam: Camera3D) -> void:
	var st := SnowTrails.inst
	var np := get_tree().root.find_child("NpcPrints", true, false) as NpcPrints
	st.flush()
	NightClock.hold = 16.0
	var rp: Array = w.road.path
	var k := rp.size() / 3
	var r: Vector3 = (rp[k + 1] - rp[k - 1]).cross(Vector3.UP).normalized()
	var fwd: Vector3 = (rp[k + 1] - rp[k - 1]).normalized()
	var hill := Vector3.INF
	for lat in [6.0, -6.0, 8.0, -8.0, 10.0, -10.0]:
		var p: Vector3 = rp[k] + r * lat
		var g := st.ground_at(p.x, p.z)
		if not is_nan(g):
			hill = Vector3(p.x, g, p.z)
			break
	var t: Transform3D = w.town.global_transform
	var spots := {}
	var open := _open_snow(st, t)
	if open != Vector3.INF:
		spots["town"] = [open, t.basis * Vector3.FORWARD]
	if hill != Vector3.INF:
		spots["road"] = [hill, fwd]
	for where in spots:
		var c: Vector3 = spots[where][0]
		var f: Vector3 = spots[where][1]
		f = Vector3(f.x, 0, f.z).normalized()
		var side := f.cross(Vector3.UP)
		var yaw := atan2(-f.x, -f.z)
		var n := 0
		for j in 12:
			var s := -1.0 if j % 2 else 1.0
			var at := c + f * (j * 0.42 - 2.4) + side * 0.1 * s
			n += 1 if np.print_at("boot", at.x, at.z, yaw, s) else 0
			var b := c + f * (j * 0.5 - 2.6) - side * 0.9 + side * 0.15 * s
			np.print_at("paw", b.x, b.z, yaw, s)
		var a := c + side * 1.2 - f * 3.0
		st.press_tyre(Vector2(a.x, a.z), Vector2(a.x + f.x * 6.0, a.z + f.z * 6.0), 0.0)
		var a2 := a + side * 1.5
		st.press_tyre(Vector2(a2.x, a2.z), Vector2(a2.x + f.x * 6.0, a2.z + f.z * 6.0), 0.0)
		print("QA SNOW %s: %d of 12 boot prints dented the snow at %s" % [where, n, c])
		for v in [["low", c - f * 3.6 + side * 0.4 + Vector3.UP * 1.1, c + f * 1.0], ["top", c - f * 1.0 + Vector3.UP * 3.2, c + f * 0.8]]:
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/snow_%s_%s.png" % [dir, where, v[0]]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
			if v[0] == "low":   # the same without the dented ring, to see what it adds and that its edges blend in
				st.set_process(false)
				st.ring.visible = false
				RenderingServer.global_shader_parameter_set("snow_ring", Vector4.ZERO)
				for i in 10:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(path.replace("_low", "_noring"))
				st.set_process(true)


## The town spot nearest the street with open snow 8 m long and 5 m wide (along town -z), and nothing over it.
func _open_snow(st: SnowTrails, t: Transform3D) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var best := Vector3.INF
	for gz in range(-40, 21, 2):
		for gx in range(-16, 100, 2):
			var c := Vector2(gx, gz)
			if best != Vector3.INF:
				var bl := t.affine_inverse() * best
				if c.length() > Vector2(bl.x, bl.z).length():
					continue
			var ok := true
			for dz in [-4.0, -2.0, 0.0, 2.0, 4.0]:
				for dx in [-2.5, -1.25, 0.0, 1.25, 2.5]:
					var p := t * Vector3(gx + dx, 0, gz + dz)
					var g := st.ground_at(p.x, p.z)
					if is_nan(g) or not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, g + 3.0, p.z), Vector3(p.x, g + 0.08, p.z))).is_empty():
						ok = false
						break
				if not ok:
					break
			if ok:
				var p0 := t * Vector3(gx, 0, gz)
				best = Vector3(p0.x, st.ground_at(p0.x, p0.z), p0.z)
	return best
