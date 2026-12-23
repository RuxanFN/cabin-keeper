class_name SledRun
extends Node3D
## The sled run (2.0): a packed run down a snow hill in the woods west of the gate, out by the lane. E on the sled sits you down, W pushes
## off, A and D lean; the banks hold you in and a rub on one only costs time. The clock runs from the START gate to the FINISH one
## (`g.sledBest`, `g.sledRuns`). E at the bottom takes you and the sled back up, or you walk. Models: sledrun.glb
## (cabin-keeper/blender/build_sledrun.py). The hill is made here, over the ground as it lies, before SnowTrails maps it. Add under the Inn,
## after Forest (which keeps `on_run` clear of trees).

const PTS := [Vector2(-67, -36), Vector2(-62, -24), Vector2(-56.5, -13), Vector2(-52, -2), Vector2(-43, 7), Vector2(-34, 15), Vector2(-23, 19), Vector2(-14, 16.5), Vector2(-5, 18)]
const TOP := 10.4            ## m: the start's height
const STEP := 0.5           ## m between the run's samples
const LEAD := 4.0           ## m of flat at the start...
const RUNOUT := 13.0        ## ...and at the end, past FINISH
const HALF := 2.0           ## the packed lane's half width, to the banks' crests
const BANK := 0.55
const BACK := 13.0          ## the hill's back, behind the start
const ROLLS := [[0.36, 0.46], [0.52, 0.52], [0.69, 0.48]]   ## rollers: [share of the way, m high]
const EYE := 0.94           ## over the snow
const SEAT := Vector3(0, 0.31, 0.30)
const DRAG := 0.018
const SPLITS := [0.25, 0.5, 0.75]   ## shares of the timed way where the HUD says how you do against your best
const PAR := [12.8, 12.1]   ## s for two stars and for three; getting down is one
const SNOW := Color("EFF3FA")

static var _line := []      ## [x, z, heading's unit x, z] every STEP from BACK before the start

var h := PackedFloat32Array()   ## the run's height at each sample
var g_at := PackedFloat32Array()   ## and the ground's
var built := false
var sled: Node3D
var riding := false
var auto := INF             ## the check's and the pictures' lean (INF: the keys)
var s := LEAD               ## m along the run
var x := 0.0                ## m off its middle, right positive
var v := 0.0
var vx := 0.0
var y := 0.0
var vy := 0.0
var air := 0.0
var time := -1.0            ## s since START, -1 before it
var done := false           ## past FINISH
var hops := 0
var _keeper: Node3D
var _sitter: KeeperBody
var _arms: Array = []
var _spray: CPUParticles3D
var was_best := 0.0         ## the best before this ride
var stars := 0
var _splits: Array = []     ## s at each of SPLITS this ride (`g.sledSplits`: the best ride's)
var _sat := 0.0             ## s since sitting down
var _hud: HudSled
var _use: Usable


# ---------------------------------------------------------------- where it runs

static func line() -> Array:
	if _line.is_empty():
		var c := Curve2D.new()
		for i in PTS.size():
			var a: Vector2 = PTS[maxi(i - 1, 0)]
			var b: Vector2 = PTS[mini(i + 1, PTS.size() - 1)]
			var t := (b - a) / 6.0
			c.add_point(PTS[i], -t, t)
		c.bake_interval = 0.25
		var d0: Vector2 = (c.sample_baked(0.5) - c.sample_baked(0.0)).normalized()
		var l := -BACK
		while l <= c.get_baked_length():
			var p: Vector2 = c.sample_baked(l) if l >= 0.0 else (PTS[0] as Vector2) + d0 * l
			var d: Vector2 = (c.sample_baked(minf(l + 0.5, c.get_baked_length())) - c.sample_baked(maxf(l - 0.5, 0.0))).normalized() if l > 0.0 else d0
			_line.append([p.x, p.y, d.x, d.y])
			l += STEP
	return _line


static func length() -> float:
	return (line().size() - 1) * STEP - BACK


## Is inn (px, pz) on the run or its hill's sides, `r` m to spare? The woods, the dunes and the roadside trees keep off it.
static func on_run(px: float, pz: float, r := 0.0) -> bool:
	if px > 3.0 or pz < -68.0 or pz > 32.0 or px < -82.0:
		return false
	var L := line()
	for i in range(0, L.size(), 3):
		var k := float(i) / L.size()
		var reach := (lerpf(14.5, 4.2, smoothstep(0.1, 0.85, k))) + r
		if Vector2(px - L[i][0], pz - L[i][1]).length_squared() < reach * reach:
			return true
	return false


## A sample's index and share for `l` m along the run.
func _i(l: float) -> Array:
	var f := clampf((l + BACK) / STEP, 0.0, h.size() - 1.001)
	return [int(f), f - int(f)]


func height(l: float) -> float:
	var i := _i(l)
	return lerpf(h[i[0]], h[i[0] + 1], i[1])


## The snow's top `off` m right of the middle.
func top(l: float, off: float) -> float:
	return height(l) + _bank(l) * pow(minf(absf(off) / HALF, 1.0), 2.6)


func _bank(l: float) -> float:
	return BANK * smoothstep(1.0, LEAD + 3.0, l) * (1.0 - smoothstep(length() - 6.0, length() - 1.0, l))


## Place `l` m along and `off` m right of the middle, on the snow (inn space).
func at(l: float, off := 0.0) -> Vector3:
	var i := _i(l)
	var a: Array = line()[i[0]]
	var b: Array = line()[i[0] + 1]
	var r := Vector2(-a[3], a[2])   # right of the heading (x east, z south)
	return Vector3(lerpf(a[0], b[0], i[1]) + r.x * off, top(l, off), lerpf(a[1], b[1], i[1]) + r.y * off)


func yaw(l: float) -> float:
	var i := _i(l)
	var a: Array = line()[i[0]]
	var b: Array = line()[i[0] + 1]
	return lerp_angle(atan2(-a[2], -a[3]), atan2(-b[2], -b[3]), i[1])


# ---------------------------------------------------------------- the hill

func _ready() -> void:
	name = "SledRun"
	add_to_group("sled_run")
	for f in 2:
		await get_tree().physics_frame   # the ground's colliders are in from now on
	var n := line().size()
	h.resize(n)
	g_at.resize(n)
	for i in n:
		g_at[i] = _ground(line()[i][0], line()[i][1])
	var L := length()
	var foot := g_at[n - 1] + 0.10
	for i in n:
		var l := i * STEP - BACK
		var t := clampf((l - LEAD) / (L - LEAD - RUNOUT), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - smoothstep(0.0, 0.22, t) * t, 1.75)   # steepest early on, easing out
		var y0 := lerpf(TOP, foot, e)
		for r in ROLLS:
			y0 += r[1] * exp(-pow((l - LEAD - r[0] * (L - LEAD - RUNOUT)) / 1.6, 2.0))
		y0 = maxf(y0, lerpf(g_at[i] + 0.16, g_at[i] + 0.10, t))
		h[i] = y0 if l >= -2.5 else lerpf(g_at[i] - 0.3, TOP, smoothstep(-BACK, -2.5, l))
	for pass_ in 4:   # no kinks where it meets the ground
		var was := h.duplicate()
		for i in range(1, n - 1):
			h[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25
	_hill()
	_ice()
	_furniture()
	built = true
	home()


func _ground(px: float, pz: float) -> float:
	var from := to_global(Vector3(px, 40.0, pz))
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 80.0)
	for k in 10:
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return 0.0
		var nm := String(hit.collider.name)
		if nm.begins_with("Yard_") or nm.begins_with("Road_"):
			return to_local(hit.position).y
		q.exclude = q.exclude + [hit.rid]
	return 0.0


## One skin over the run: across it the packed lane between two banks, then the sides down to the ground.
func _hill() -> void:
	const LANE := [-1.0, -0.8, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
	const SIDE := [0.12, 0.27, 0.45, 0.64, 0.83, 1.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var cols := LANE.size() + SIDE.size() * 2
	var grid: Array[Vector3] = []
	var tint: Array[Color] = []
	var n := line().size()
	for i in n:
		var l := i * STEP - BACK
		var a: Array = line()[i]
		var r := Vector2(-a[3], a[2])
		var row := []
		for side in [-1.0, 1.0]:
			var part := []
			var crest: float = h[i] + _bank(l)
			var wide := 1.4 + maxf(crest - g_at[i], 0.0) * 1.45
			for k: float in SIDE:
				var off: float = side * (HALF + wide * k)
				var px: float = a[0] + r.x * off
				var pz: float = a[1] + r.y * off
				var gy := _ground(px, pz)
				var f := 1.0 - smoothstep(0.0, 1.0, k)
				var lump := (Drifts.g_noise(px * 0.13, pz * 0.13) - 0.5) * 0.7 * sin(k * PI)
				var py := lerpf(gy - 0.12, crest, f) + lump * clampf(crest - gy, 0.0, 1.2)
				part.append([Vector3(px, maxf(py, gy - 0.12), pz), Color.WHITE])
			if side < 0.0:
				part.reverse()
			row.append(part)
		var mid := []
		for k: float in LANE:
			var off: float = k * HALF
			var rut := -0.018 * (exp(-pow((absf(off) - 0.22) / 0.07, 2.0)))
			mid.append([Vector3(a[0] + r.x * off, h[i] + _bank(l) * pow(absf(k), 2.6) + rut, a[1] + r.y * off), Color.WHITE])
		for c in row[0] + mid + row[1]:
			grid.append(c[0])
			tint.append(c[1])
	for i in n - 1:
		for c in cols - 1:
			var a := i * cols + c
			for q in [a, a + cols, a + cols + 1, a, a + cols + 1, a + 1]:
				st.set_color(tint[q])
				st.set_uv(Vector2(grid[q].x, grid[q].z))
				st.add_vertex(grid[q])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SledRunSnow"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/snow.gdshader")
	m.set_shader_parameter("base_color", SNOW)
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("mode", 1)
	m.resource_name = "DressSnow"
	mi.material_override = m
	mi.layers = Fire.SNOW_LAYER
	add_child(mi)
	mi.create_trimesh_collision()
	for c in mi.get_children():
		c.name = "SledRunSnow_col"
	if SnowTrails.inst:
		SnowTrails.inst.add_ground(mi, 0, SNOW, false)


## The blue ice down the middle, worn smooth by runners: the fast line. Its own strip, since near you the trail ring covers the hill's skin.
func _ice() -> void:
	const COLS := [-0.62, -0.45, -0.22, 0.0, 0.22, 0.45, 0.62]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := LEAD + 0.5
	var to := length() - RUNOUT + 5.0
	var rows := int((to - from) / STEP)
	for i in rows + 1:
		var l := from + i * STEP
		var ends := smoothstep(from, from + 2.5, l) * (1.0 - smoothstep(to - 4.0, to, l))
		for c: float in COLS:
			var wander := 0.07 * sin(l * 0.9 + signf(c) * 1.7) * signf(c)   # its edge is not ruled
			st.set_color(Color(1, 1, 1, ends * (1.0 - smoothstep(0.42, 0.6, absf(c)))))
			st.set_uv(Vector2(c, l))
			st.add_vertex(at(l, c + wander) + Vector3.UP * 0.03)
	for i in rows:
		for c in COLS.size() - 1:
			var a := i * COLS.size() + c
			for q in [a, a + COLS.size(), a + COLS.size() + 1, a, a + COLS.size() + 1, a + 1]:
				st.add_index(q)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.60, 0.84, 1.0, 0.8)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.22
	m.emission_enabled = true   # lit from within a little, or at night it reads as a shadow
	m.emission = Color(0.16, 0.42, 0.72)
	m.emission_energy_multiplier = 0.22
	m.metallic_specular = 0.7
	var mi := MeshInstance3D.new()
	mi.name = "SledRunIce"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _furniture() -> void:
	var lib: Node = (load("res://assets/models/sledrun.glb") as PackedScene).instantiate()
	var put := func(part: String, xf: Transform3D) -> Node3D:
		var o := lib.find_child(part, true, false).duplicate() as Node3D
		o.transform = xf
		add_child(o)
		return o
	var L := length()
	for e in [["Run_start", LEAD + 2.0], ["Run_finish", L - RUNOUT]]:
		var xf := Transform3D(Basis(Vector3.UP, yaw(e[1])), Vector3(at(e[1]).x, height(e[1]) + 0.12, at(e[1]).z))
		put.call("Run_gate", xf)
		put.call(e[0], xf)
	put.call("Run_sign", Transform3D(Basis(Vector3.UP, 0.25), Vector3(-1.75, _ground(-1.75, 14.3), 14.3)))
	sled = put.call("Run_sled", Transform3D.IDENTITY)
	sled.name = "Sled"
	lib.free()
	var lamps: Node = Driveway.LIB.instantiate()
	var side := 1.0
	for k in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:   # lanterns down the banks, on alternate sides, to steer by
		var l := lerpf(LEAD - 1.0, L - RUNOUT + 3.0, k)
		var o := lamps.find_child("Drive_lantern", true, false).duplicate() as Node3D
		var p := at(l, side * (HALF + 0.75))
		p.y = height(l) + _bank(l) * 0.75 - 0.12
		o.transform = Transform3D(Basis(Vector3.UP, yaw(l) + (PI if side < 0.0 else 0.0)), p)
		add_child(o)
		var light := OmniLight3D.new()
		light.light_color = Driveway.LAMP_COL
		light.light_energy = 1.6
		light.omni_range = 9.0
		light.omni_attenuation = 1.4
		light.distance_fade_enabled = true
		light.distance_fade_begin = 55.0
		light.distance_fade_length = 15.0
		(o.find_child("LightAt", true, false) as Node3D).add_child(light)
		for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
			for f in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(f) as StandardMaterial3D
				if m and m.resource_name in ["LampGlass", "LuminFlame"]:
					m = m.duplicate()
					m.emission_enabled = true
					m.emission = Color(1.0, 0.78, 0.5)
					m.emission_energy_multiplier = 2.2
					mi.set_surface_override_material(f, m)
		side = -side
	lamps.free()
	_use = Usable.new()
	_use.position = Vector3(0, 0.3, 0)
	_use.radius = 1.9
	_use.pick_radius = 0.6
	_use.label = _label
	_use.used.connect(_on_use)
	sled.add_child(_use)
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.amount = 60
	_spray.lifetime = 0.7
	_spray.local_coords = false
	_spray.mesh = SphereMesh.new()
	_spray.mesh.radius = 0.02
	_spray.mesh.height = 0.04
	_spray.mesh.radial_segments = 6
	_spray.mesh.rings = 3
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.96, 1.0)
	white.roughness = 1.0
	_spray.mesh.material = white
	_spray.direction = Vector3(0, 0.8, -0.3)
	_spray.spread = 50.0
	_spray.initial_velocity_min = 0.8
	_spray.initial_velocity_max = 2.2
	_spray.scale_amount_min = 0.4
	_spray.scale_amount_max = 1.2
	_spray.position = Vector3(0, 0.05, -0.62)
	sled.add_child(_spray)
	_hud = HudSled.new(self)
	add_child(_hud)


# ---------------------------------------------------------------- the ride

func _label() -> String:
	if riding:
		return ""   # the sled's own HUD shows the keys
	return "E: sit on the sled" if s < LEAD + 1.0 else "E: back to the top"


func _on_use(p: Node3D) -> void:
	if riding:
		return
	if s > LEAD + 1.0:
		again(p)
	else:
		sit(p)


## The sled at the top, empty.
func home() -> void:
	s = LEAD
	x = 0.0
	v = 0.0
	vx = 0.0
	vy = 0.0
	time = -1.0
	done = false
	_splits = []
	_sat = 0.0
	y = top(s, x)
	_place(0.0)
	sled.reset_physics_interpolation()


func again(p: Node3D) -> void:
	home()
	if riding:
		_seat_keeper(true)
		_hud.open()
	else:
		sit(p)


func sit(p: Node3D) -> void:
	if riding or p.seated:
		return
	riding = true
	_sat = 0.0
	_keeper = p
	_seat_keeper(true)
	_sitter = KeeperBody.new(p)
	sled.add_child(_sitter)
	_sitter.transform = Transform3D(Basis(), SEAT + Vector3(0, 0.02 - 0.64, 0))
	LookoutBench.pose_seated(_sitter, 0.24, -0.50)
	p.hands.set_shown(false)
	for i in 2:
		var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3(-0.185 if i == 0 else 0.185, 0.50, -0.12), "dir": Vector3(-0.05 if i == 0 else 0.05, 0.42, 1.0), "along": Vector3(1, 0, 0.15 if i == 0 else -0.15), "scale": 0.8}, i == 0)
		if a:
			sled.add_child(a)
			_arms.append(a)
	Sfx.play("creak_small", sled.global_position, 0.6)
	_hud.open()


func _seat_keeper(level: bool) -> void:
	_keeper.sit(sled.global_transform * Vector3(0, 0, SEAT.z), global_rotation.y + yaw(s), EYE)
	if level:
		_keeper.cam.rotation.x = -0.24


func get_off() -> void:
	if not riding:
		return
	var p := _keeper
	_off()
	if p and p.seated:
		var to := at(s, x + (1.0 if x < 0.0 else -1.0))
		p.stand(to_global(to + Vector3.UP * 0.12))
	Sfx.play("creak_small", sled.global_position, 0.5)


func _off() -> void:
	riding = false
	Sfx.hold("ice", 0.0)
	_spray.emitting = false
	_hud.close()
	if _keeper and _keeper.hands:
		_keeper.hands.set_shown(true)
	_keeper = null
	if _sitter:
		_sitter.queue_free()
		_sitter = null
	for a in _arms:
		a.queue_free()
	_arms.clear()


func _exit_tree() -> void:
	if riding:
		Sfx.hold("ice", 0.0)


func _physics_process(dt: float) -> void:
	if not built:
		return
	if riding and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if not riding:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if s > LEAD + 1.0 and p and p.global_position.distance_to(sled.global_position) > 14.0:
			home()   # left at the bottom: it is back at the top for next time
		return
	_sat += dt
	if _sat > 0.3 and v < 0.6 and not GameState.ui_open and Input.is_action_just_pressed("interact"):
		if done:
			again(_keeper)
		else:
			get_off()
		return
	var want := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back")
	var lean: float = want.x if auto == INF else auto
	if s < LEAD + 1.5 and v < 2.2 and (want.y < -0.2 or auto != INF):   # feet down, pushing off
		if v == 0.0:
			Sfx.play("whoosh", sled.global_position, 0.5, 0.8)
		v += 3.2 * dt
	if s < LEAD + 1.0 and v < 0.01 and want.y > 0.3:
		get_off()
		return
	if done and v < 0.05 and want.length() > 0.3 and auto == INF:
		get_off()   # walking gets you up, as on a bench
		return
	if v > 0.0:
		_slide(dt, lean)
	_place(dt)
	_keeper.global_position = sled.global_transform * Vector3(0, 0, SEAT.z)


func _slide(dt: float, lean: float) -> void:
	var L := length()
	var down := (height(s - 0.4) - height(s + 0.4)) / 0.8
	var turn := wrapf(yaw(s + 0.6) - yaw(s - 0.6), -PI, PI) / 1.2   # left positive
	if air <= 0.0:
		v += (9.8 * down / sqrt(1.0 + down * down) - DRAG * v * v - 0.22) * dt
		vx += (lean * 6.5 + turn * v * v * 0.95 - x * absf(x) * 2.2 - vx * 2.4) * dt   # leaning, thrown wide, and the banks' slope back
		v -= maxf(absf(x) - 0.45, 0.0) * (1.0 + v * 0.28) * dt   # off the blue ice in the middle the snow is slower
	if s > L - RUNOUT + 0.5:   # heels in
		v -= 3.4 * dt
	elif s > LEAD + 2.0:
		v = maxf(v, 1.8)   # never stuck on the way: a foot pushes
	v = clampf(v, 0.0, 11.0)
	x = clampf(x + vx * dt, -HALF * 0.9, HALF * 0.9)
	if absf(x) >= HALF * 0.9 - 0.001:
		vx *= 0.5
	var turn_by := yaw(s)
	s = minf(s + v * dt, L - 1.0)
	if s >= L - 1.001:
		v = 0.0
	_keeper.rotation.y += wrapf(yaw(s) - turn_by, -PI, PI)
	# up and down: over a roller's back faster than the ground falls away, she flies
	var gy := top(s, x)
	vy -= 9.8 * dt
	y += vy * dt
	if y <= gy:
		if air > 0.14:
			hops += 1
			_hud.landed(air)
			Sfx.play("snow_thump", sled.global_position, clampf(0.3 + air, 0.3, 0.9))
		air = 0.0
		y = gy
		vy = (top(s + 0.15, x) - top(s - 0.15, x)) / 0.3 * v
	else:
		air += dt
	if time < 0.0 and s >= LEAD + 2.0:
		time = 0.0
	elif time >= 0.0 and not done:
		time += dt
		if _splits.size() < SPLITS.size() and s >= lerpf(LEAD + 2.0, L - RUNOUT, SPLITS[_splits.size()]):
			var old: Array = GameState.g.get("sledSplits", [])
			if old.size() == SPLITS.size():
				_hud.split(time - float(old[_splits.size()]))
			_splits.append(snappedf(time, 0.01))
		if s >= L - RUNOUT:
			_finish()
	Sfx.hold("ice", (clampf(v / 9.0, 0.0, 1.0) * 0.55 + absf(vx) * 0.05) if air <= 0.0 and v > 0.3 else 0.0, 0.7 + v * 0.05)
	_spray.emitting = air <= 0.0 and (absf(vx) > 0.7 or absf(x) > HALF * 0.62 or done) and v > 2.0


func _finish() -> void:
	done = true
	var g: Dictionary = GameState.g
	var best := float(g.get("sledBest", 0.0))
	g["sledRuns"] = int(g.get("sledRuns", 0)) + 1
	was_best = best
	stars = 1 + PAR.filter(func(t): return time <= t).size()
	if best <= 0.0 or time < best:
		g["sledBest"] = snappedf(time, 0.01)
		g["sledSplits"] = _splits.duplicate()
	GameState.save_game()
	Sfx.play("ding", null, 0.6)
	_hud.finish()
	if g.sledRuns == 1:
		get_tree().call_group("hud", "note", "First time down the sled run: %.1f seconds. The blue ice down the middle is the fastest." % time)


func _place(dt: float) -> void:
	var p := at(s, x)
	p.y = y
	var nose := Vector2(1.1, (top(s + 0.55, x) - top(s - 0.55, x)) if air <= 0.0 else vy / maxf(v, 1.0) * 0.8)
	var pitch := atan2(nose.y, nose.x)
	var roll := atan2(top(s, x + 0.2) - top(s, x - 0.2), 0.4)
	var to := Basis(Vector3.UP, yaw(s) - vx * 0.06) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	sled.basis = to if dt == 0.0 else Basis(sled.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), 1.0 - exp(-dt * 14.0)))
	sled.position = p


# ---------------------------------------------------------------- the check

## `--inn --check`: "" or why. No tree on the run, the hill meets the ground, and a ride with nobody leaning gets down in fair time.
func check(p: Node3D) -> String:
	while not built:
		await get_tree().physics_frame
	for w in get_tree().get_nodes_in_group("woods"):
		for c in w.crowns():
			var f := to_local(c.foot)
			for i in range(0, line().size(), 2):
				if Vector2(f.x - line()[i][0], f.z - line()[i][1]).length() < HALF + 1.4:
					return "a tree stands on the run at %s" % f
	for i in range(1, h.size()):
		if h[i] < g_at[i] - 0.35:
			return "the run is %.2f m under the ground %d m along" % [g_at[i] - h[i], i * STEP - BACK]
	var g: Dictionary = GameState.g
	var keep := [p.global_position, g.get("sledBest", 0.0), g.get("sledRuns", 0), g.get("sledSplits", [])]
	g["sledBest"] = 0.0
	sit(p)
	if not riding or not p.seated:
		return "sitting on the sled did not seat the keeper"
	auto = 0.0
	var t := 0.0
	var top_v := 0.0
	while t < 40.0 and not (done and v < 0.01):
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		top_v = maxf(top_v, v)
	auto = INF
	if not done or time < 6.0 or time > 25.0 or top_v < 6.0 or top_v > 10.9:
		return "a ride took %.1f s to %.0f of %.0f m, %.1f m/s at most, %d hops" % [time, s, length(), top_v, hops]
	if absf(float(g.sledBest) - time) > 0.02 or int(g.sledRuns) != int(keep[2]) + 1:
		return "the ride of %.2f s was kept as %s (run %s)" % [time, g.sledBest, g.sledRuns]
	print("sled run: %.1f s over %.0f m, %.1f m/s at most, %d hops" % [time, length(), top_v, hops])
	if (g.sledSplits as Array).size() != SPLITS.size() or stars < 1 or not _hud.shown():
		return "after the ride: splits %s, %d stars, the result card up: %s" % [g.sledSplits, stars, _hud.shown()]
	again(p)
	if _hud.shown():
		return "the result card stayed up back at the top"
	if absf(s - LEAD) > 0.1 or done:
		return "back to the top left the sled %.0f m along" % s
	get_off()
	for i in 20:
		await get_tree().physics_frame
	if p.seated or not p.is_on_floor() or p.global_position.distance_to(sled.global_position) > 2.0:
		return "getting off left the keeper at %s (on the floor: %s)" % [p.global_position, p.is_on_floor()]
	p.global_position = keep[0]
	g["sledBest"] = keep[1]
	g["sledRuns"] = keep[2]
	g["sledSplits"] = keep[3]
	return ""
