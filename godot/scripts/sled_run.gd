class_name SledRun
extends Node3D
## The sled run (2.0): from a hut high on the High Pass mountain, under the pass road's first pull-out, through banked bends, a covered bridge, past the snow people, an ice
## tunnel and a hollow log, down to the finish arch by the main road. E on the sled sits you down, W pushes off, A and D lean; the banks hold
## you in and a rub on one only costs time. The clock runs from START to FINISH (`g.sledBest`, `g.sledRuns`). E at the bottom takes you
## and the sled back up, or you walk. The land, its line and all that stands on it are sculpted in Blender: sledcourse.glb and .json
## (cabin-keeper/blender/build_sledcourse.py); the sled, bells and sign are sledrun.glb. It stands on the road's ground but is
## added under the Inn (the same space), so it is in before the loading screen lifts; RoadScatter keeps `on_run` clear of trees.

const COURSE := "res://assets/models/sledcourse.json"
const STEP := 0.25          ## m between the run's samples
const LEAD := 4.0           ## m along: where the sled waits
const RUNOUT := 17.0        ## m of flat past FINISH
const HALF := 2.6           ## the packed lane's half width, to the banks' crests
const BACK := 9.0           ## the samples start this far behind the line's first point
const BELLS := 10           ## sleigh bells hung over the ice, for the one star the clock does not give
const REACH := 0.75         ## m off a bell still rings it
const EYE := 0.94           ## over the snow
const SEAT := Vector3(0, 0.31, 0.30)
const DRAG_ICE := 0.0072      ## on the blue ice she runs away with you...
const DRAG := 0.021          ## ...and in the snow beside it she does not
const SPLITS := [0.25, 0.5, 0.75]   ## shares of the timed way where the HUD says how you do against your best
const PAR := 17.0           ## s: the clock's star. Getting down is one, every bell the third
const LIGHTS := {"warm": Color(1.0, 0.70, 0.40), "ice": Color(0.45, 0.75, 1.0), "amber": Color(1.0, 0.60, 0.28), "fire": Color(1.0, 0.50, 0.20)}
const ROOFS := [[53.8, 0.8], [101.0, 1.5], [131.0, 0.65]]   ## m along where you plunge in under something: [where, the rush's pitch]
const NOT_SOLID := ["Set_festoon", "Set_poles", "Set_owl"]   ## nothing there to walk into

static var _d := {}
static var _line := []      ## [x, z, heading's unit x, z] every STEP from BACK before the start

var h := PackedFloat32Array()   ## the run's height at each sample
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
var rung := {}              ## bells rung this ride
var _bells: Array = []
var _brass: Array[StandardMaterial3D] = []
var _folk: Array = []        ## the snow people, who hop as you come by
var _owl: Node3D
var _paper: Array[CPUParticles3D] = []   ## coloured paper off the finish arch
var _fire: OmniLight3D
var _lamps: Array[OmniLight3D] = []
var _t := 0.0
var _ripple := 1.0         ## the near snow's wind ripples: gone while she rides, the run is packed
var _roll := 0.0            ## the lie of the bank under her, in the eye
var _dip := 0.0             ## the jolt of a landing, in the eye
var _puff: CPUParticles3D   ## one burst of snow: a landing, the finish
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

## What Blender wrote down about the run.
static func data() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(COURSE))
	return _d


static func line() -> Array:
	if _line.is_empty():
		var d := data()
		var l := []   # filled before it is shared: the road's worker thread reads it too (RoadScatter)
		for i in d.x.size():
			l.append([d.x[i], d.z[i], d.dx[i], d.dz[i]])
		_line = l
	return _line


static func length() -> float:
	return (line().size() - 1) * STEP - BACK


## Is inn (px, pz) on the run or its hill's sides, `r` m to spare? The roadside trees, rocks and animals keep off it.
static func on_run(px: float, pz: float, r := 0.0) -> bool:
	if px > 20.0 or px < -135.0 or pz < 315.0 or pz > 485.0:
		return false
	if Vector2(px - data().sign[0], pz - data().sign[2]).length() < 2.0 + r:   # its sign by the road
		return true
	var L := line()
	for i in range(0, L.size(), 6):
		var reach := float(data().reach[i]) + r
		if Vector2(px - L[i][0], pz - L[i][1]).length_squared() < reach * reach:
			return true
	return false


## Where the blue ice lies, m right of the middle: it swings from bank to bank and rides high through the bends.
static func ice(l: float) -> float:
	return _read(data().ice, l)


static func bell_at(i: int) -> float:
	return data().bells[i][0]


static func _read(a: Array, l: float) -> float:
	var f := clampf((l + BACK) / STEP, 0.0, a.size() - 1.001)
	return lerpf(a[int(f)], a[int(f) + 1], f - int(f))


## A sample's index and share for `l` m along the run.
func _i(l: float) -> Array:
	var f := clampf((l + BACK) / STEP, 0.0, h.size() - 1.001)
	return [int(f), f - int(f)]


func height(l: float) -> float:
	var i := _i(l)
	return lerpf(h[i[0]], h[i[0] + 1], i[1])


## The snow's top `off` m right of the middle.
func top(l: float, off: float) -> float:
	return height(l) + _bank(l, off) * pow(minf(absf(off) / HALF, 1.0), 2.6)


func _bank(l: float, off: float) -> float:
	return _read(data().bl if off < 0.0 else data().br, l)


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
	process_physics_priority = 10   # after the player has set the camera, which leans and widens here
	add_to_group("sled_run")
	for v_ in data().h:
		h.append(v_)
	await _course()
	await LoadingScreen.step(0.98)   # a frame each under the loading screen; everyone else waits for `built`
	_ice()
	await LoadingScreen.step(0.98)
	_furniture()
	_sign()
	built = true
	home()


func _ground(px: float, pz: float) -> float:
	var from := to_global(Vector3(px, 60.0, pz))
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


const SOLID := preload("res://scripts/static_collision.gd")
static var _made: Node = null   ## the course, made ahead by prepare()


## Run by the loading screen on a worker thread (mountain_inn.gd prepare): the course's colliders held a frame for half a second.
static func prepare() -> void:
	_made = _make()


static func _make() -> Node:
	var lib: Node = (load("res://assets/models/sledcourse.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "SledRunSnow" or String(mi.name).begins_with("Set_") and not String(mi.name) in NOT_SOLID:
			SOLID._body(mi, SOLID._shape(mi.mesh, "tri"))   # baked, like every other: reading the mesh back held the load up
	SOLID.slice(lib)
	return lib


## Everything Blender made: the hillside, a surface of the ground like the yard's, and the places along the run.
func _course() -> void:
	var lib := _made if _made else _make()
	_made = null
	var slices: Array = []
	for cs in lib.find_children("*", "CollisionShape3D", true, false):
		if cs.get_parent().has_meta("slices"):
			slices.append([cs.get_parent(), cs])
			cs.get_parent().remove_child(cs)
	add_child(lib)
	for q in slices:
		await LoadingScreen.step(0.98)
		q[0].add_child(q[1])
	for mi: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "SledRunSnow":
			var m := SnowLook.make(SnowLook.SNOW, false, 1)
			m.set_shader_parameter("ripple", 0.15)
			m.resource_name = "DressSnow"
			mi.material_override = m
			Fire.put_on(mi, Fire.SNOW_LAYER)
			mi.lod_bias = 12.0   # its slopes stay smooth from afar
			for c in mi.get_children():
				c.name = "SledRunSnow_col"
			if SnowTrails.inst:
				SnowTrails.inst.add_ground(mi, 0, SnowLook.SNOW, false)
			continue
		mi.visibility_range_end = 240.0
		mi.visibility_range_end_margin = 50.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.add_to_group("fades")
		if String(mi.name).begins_with("Set_snow"):
			_folk.append(mi)
	_owl = lib.find_child("Set_owl", true, false)
	for q: Array in data().lights:
		var light := _light(LIGHTS[q[3]], q[4], q[5])
		light.position = Vector3(q[0], q[1], q[2])
		add_child(light)
		if q[3] == "fire":
			_fire = light
		else:
			light.set_meta("full", light.light_energy)
			_lamps.append(light)
	var paper := MeshInstance3D.new()   # the HUD's paper map, tacked up in the hut's frame
	paper.name = "WallMap"
	paper.mesh = QuadMesh.new()
	paper.mesh.size = Vector2(1.21, 1.07)
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = load("res://assets/ui/pixel/map_run.png")
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.roughness = 1.0
	paper.material_override = ink
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hung: Array = data().wallmap
	paper.transform = Transform3D(Basis(Vector3.UP, hung[3]), Vector3(hung[0], hung[1], hung[2]))
	add_child(paper)
	var spots := {}
	for t: Array in data().trees:
		var kind := 1 + int(absf(t[0]) * 7.0) % 4
		spots.get_or_add(kind, []).append(Transform3D(Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * t[3]), Vector3(t[0], t[1], t[2])))
	Pines.plant(self, spots, func(_xf): return true)


func _light(color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = PerfTune.FAR
	light.distance_fade_length = PerfTune.FAR
	return light


## The blue ice, worn smooth by runners: the fast line. Its own strip, since near you the trail ring covers the hill's skin.
func _ice() -> void:
	const COLS := [-0.62, -0.45, -0.22, 0.0, 0.22, 0.45, 0.62]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := LEAD + 0.5
	var to := length() - RUNOUT + 7.0
	var rows := int((to - from) / STEP)
	for i in rows + 1:
		var l := from + i * STEP
		var ends := smoothstep(from, from + 2.5, l) * (1.0 - smoothstep(to - 4.0, to, l))
		for c: float in COLS:
			var wander := 0.07 * sin(l * 0.9 + signf(c) * 1.7) * signf(c)   # its edge is not ruled
			st.set_color(Color(1, 1, 1, ends * (1.0 - smoothstep(0.42, 0.6, absf(c)))))
			st.set_uv(Vector2(c, l))
			st.add_vertex(at(l, ice(l) + c + wander) + Vector3.UP * 0.045)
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
	m.roughness = 0.42   # smoother, and the moon lay on it as a hard white slab
	m.emission_enabled = true   # lit from within a little, or at night it reads as a shadow
	m.emission = Color(0.16, 0.42, 0.72)
	m.emission_energy_multiplier = 0.22
	m.metallic_specular = 0.4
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
	for i in BELLS:   # each on a wand bent in from the nearer bank
		var l := bell_at(i)
		var way := 1.0 if ice(l) >= 0.0 else -1.0
		var foot := at(l, ice(l) + way * 1.7)
		_bells.append(put.call("Run_bell", Transform3D(Basis(Vector3.UP, yaw(l) + (0.0 if way > 0.0 else PI)), Vector3(foot.x, at(l, ice(l)).y, foot.z))))
	for b: MeshInstance3D in _bells.map(func(o): return o if o is MeshInstance3D else o.find_children("*", "MeshInstance3D", true, false)[0]):
		for q in b.mesh.get_surface_count():
			var brass := b.mesh.surface_get_material(q) as StandardMaterial3D
			if brass and brass.resource_name == "RunBrass":   # lit up, to be seen coming in the dark; a rung one flares and goes quiet
				brass = brass.duplicate()
				brass.emission_enabled = true
				brass.emission = Color(1.0, 0.62, 0.2)
				b.set_surface_override_material(q, brass)
				_brass.append(brass)
	sled = put.call("Run_sled", Transform3D.IDENTITY)
	sled.name = "Sled"
	lib.free()
	for q: Array in data().lamps:   # lanterns along the banks to steer by
		var p := at(q[0], q[1])
		p.y = q[2]
		_lantern(p, yaw(q[0]) + (PI if q[1] < 0.0 else 0.0))
	_use = Usable.new()
	_use.position = Vector3(0, 0.3, 0)
	_use.radius = 1.9
	_use.pick_radius = 0.6
	_use.label = _label
	_use.used.connect(_on_use)
	sled.add_child(_use)
	_spray = snow_spray()
	sled.add_child(_spray)
	_puff = snow_puff(_spray)
	sled.add_child(_puff)
	var arch := length() - RUNOUT
	for side in [-1.0, 1.0]:   # paper thrown up ahead of you, where the run ends
		var c := _puff.duplicate() as CPUParticles3D
		c.amount = 130
		c.lifetime = 3.2
		c.mesh = BoxMesh.new()
		c.mesh.size = Vector3(0.09, 0.065, 0.006)
		var bright := StandardMaterial3D.new()
		bright.vertex_color_use_as_albedo = true
		bright.vertex_color_is_srgb = true
		bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # or the night takes its colours
		c.mesh.material = bright
		c.color_initial_ramp = Gradient.new()
		c.color_initial_ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		c.color_initial_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
		c.color_initial_ramp.colors = PackedColorArray([Color("E0564A"), Color("F2C14E"), Color("6FB36B"), Color("6FA8DC")])
		c.direction = Vector3(-side * 0.7, 1.0, 0.0)
		c.spread = 28.0
		c.initial_velocity_min = 3.5
		c.initial_velocity_max = 7.0
		c.gravity = Vector3(0, -2.6, 0)
		c.damping_min = 0.8
		c.damping_max = 1.6
		c.angle_max = 360.0
		c.angular_velocity_min = -300.0
		c.angular_velocity_max = 300.0
		c.scale_amount_min = 0.7
		c.scale_amount_max = 1.4
		c.transform = Transform3D(Basis(Vector3.UP, yaw(arch)), at(arch + 15.5, side * 2.6) + Vector3.UP * 0.3)
		add_child(c)
		_paper.append(c)
	_hud = HudSled.new(self)
	add_child(_hud)


func _lantern(foot: Vector3, turn: float) -> void:
	var lamps: Node = Driveway.LIB.instantiate()
	var o := lamps.find_child("Drive_lantern", true, false).duplicate() as Node3D
	lamps.free()
	o.transform = Transform3D(Basis(Vector3.UP, turn), foot + Vector3.DOWN * 0.12)
	add_child(o)
	var light := _light(Driveway.LAMP_COL, 1.6, 9.0)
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


## By the main road: E takes you up, the walk is long.
func _sign() -> void:
	var lib: Node = (load("res://assets/models/sledrun.glb") as PackedScene).instantiate()
	var o := lib.find_child("Run_sign", true, false).duplicate() as Node3D
	lib.free()
	var by: Array = data().sign
	o.transform = Transform3D(Basis(Vector3.UP, by[3]), Vector3(by[0], by[1], by[2]))
	add_child(o)
	_lantern(o.transform * Vector3(1.3, 0.0, 0.5), by[3])
	var up := Usable.new()
	up.position = Vector3(0, 1.2, 0)
	up.radius = 2.2
	up.pick_radius = 0.6
	up.label = func(): return "" if riding else "E: ride the sled run"
	up.used.connect(func(p: Node3D): _hud.blink(again.bind(p)))
	o.add_child(up)


## The snow people hop and the owl turns its head as you come by; the camp fire flickers.
func _liven(dt: float) -> void:
	_t += dt
	var ripple := 0.1 if riding else 1.0
	if _ripple != ripple and SnowTrails.inst and SnowTrails.inst.ring:
		_ripple = move_toward(_ripple, ripple, dt * 1.5)
		for tile: MeshInstance3D in SnowTrails.inst.ring.get_children():
			(tile.material_override as ShaderMaterial).set_shader_parameter("ripple", _ripple)
	var dark := NightSky.lamp_dark()
	for l in _lamps:
		l.light_energy = float(l.get_meta("full")) * dark
		l.visible = dark > 0.01
	_fire.light_energy = 3.2 + 0.5 * sin(_t * 9.0) + 0.4 * sin(_t * 23.0)
	var from := sled.position
	for i in _folk.size():
		var f: Node3D = _folk[i]
		if not f.has_meta("y"):
			f.set_meta("y", f.position.y)
		var near := 1.0 - smoothstep(9.0, 15.0, f.position.distance_to(from)) if riding and v > 1.0 else 0.0
		f.position.y = float(f.get_meta("y")) + absf(sin(_t * 7.0 + i * 1.3)) * 0.22 * near
	var to := from - _owl.position
	var home_ := yaw(135.0) + PI   # modelled looking up the run
	var turn := clampf(wrapf(atan2(-to.x, -to.z) - home_, -PI, PI), -2.4, 2.4) if to.length() < 40.0 else 0.0
	_owl.rotation.y = lerp_angle(_owl.rotation.y, turn, 1.0 - exp(-dt * 5.0))


# ---------------------------------------------------------------- the ride

func _label() -> String:
	if riding:
		return ""   # the sled's own HUD shows the keys
	return "E: sit on the sled" if s < LEAD + 1.0 else "E: back to the top"


func _on_use(p: Node3D) -> void:
	if riding:
		return
	if s > LEAD + 1.0:
		_hud.blink(again.bind(p))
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
	rung.clear()
	hops = 0
	air = 0.0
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
	p.set("_blend", {})   # a cut, not a flight up the hill
	p.reset_physics_interpolation()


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
		var a: Node3D = p.hands._make_arm({"pose": "grip", "r": 0.0085, "at": Vector3(-0.185 if i == 0 else 0.185, 0.50, -0.12), "dir": Vector3.BACK, "along": Vector3(1, 0, 0.15 if i == 0 else -0.15), "scale": 0.8}, i == 0)
		if a:
			sled.add_child(a)
			var sh := sled.global_transform * (Vector3(0, EYE, SEAT.z) + Hands.SHOULDER * Vector3(-1 if i == 0 else 1, 1, 1))
			Hands.point(a, sh)
			FpArm.make(a).reach((a.global_transform * Vector3(0, 0, FpArm.WRIST) + sh) * 0.5, sh, true)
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


var _down := false   ## E or the left button was down last frame
func _physics_process(dt: float) -> void:
	if not built:
		return
	_liven(dt)
	if riding and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if not riding:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if s > LEAD + 1.0 and p and p.global_position.distance_to(sled.global_position) > 14.0:
			home()   # left at the bottom: it is back at the top for next time
		return
	_sat += dt
	var down := Usable.held()
	var tapped := down and not _down
	_down = down
	if _sat > 0.3 and v < 0.6 and not GameState.ui_open and tapped:
		if done:
			_hud.blink(again.bind(_keeper))
		else:
			get_off()
		return
	var want := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back")
	var lean: float = want.x if auto == INF else auto
	if s < LEAD + 1.5 and v < 2.2 and (want.y < -0.2 or auto != INF):   # feet down, pushing off
		if v == 0.0:
			Sfx.play("sled_push", sled.global_position)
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
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-dt * 9.0))
	if not _keeper.blending():
		var bob := float(GameState.settings.get("bob", 1.0))
		_keeper.cam.fov += smoothstep(4.0, 12.0, v) * 12.0 * bob
		_keeper.cam.position.y -= _dip * bob
		_keeper.cam.rotation.z = (-vx * 0.03 + _roll * 0.35) * bob
	for i in _bells.size():
		_bells[i].rotation.z = lerpf(_bells[i].rotation.z, 0.0, 1.0 - exp(-dt * 3.0)) if not i in rung else sin(rung[i] * 14.0) * 0.16 * exp(-rung[i] * 1.6)
		_brass[i].emission_energy_multiplier = 1.3 if not i in rung else 0.15 + 4.0 * exp(-rung[i] * 4.0)
		if i in rung:
			rung[i] += dt


func _slide(dt: float, lean: float) -> void:
	var L := length()
	var down := (height(s - 0.4) - height(s + 0.4)) / 0.8
	var turn := wrapf(yaw(s + 0.6) - yaw(s - 0.6), -PI, PI) / 1.2   # left positive
	if air <= 0.0:
		var on_ice := 1.0 - smoothstep(0.45, 0.85, absf(x - ice(s)))
		v += (9.8 * down / sqrt(1.0 + down * down) - lerpf(DRAG, DRAG_ICE, on_ice) * v * v - lerpf(0.3, 0.05, on_ice)) * dt
		vx += (lean * 9.0 + turn * v * v * 0.5 - x * absf(x) * 1.0 - vx * 2.6) * dt   # leaning, thrown wide, and the banks' slope back
	else:
		vx += lean * 3.0 * dt   # a little say in where she lands
	if s > L - RUNOUT + 0.5:   # heels in
		v -= 5.0 * dt
	elif s > LEAD + 2.0:
		v = maxf(v, 1.8)   # never stuck on the way: a foot pushes
	v = clampf(v, 0.0, 14.0)
	x = clampf(x + vx * dt, -HALF * 0.9, HALF * 0.9)
	if absf(x) >= HALF * 0.9 - 0.001:
		vx *= 0.5
	var turn_by := yaw(s)
	s = minf(s + v * dt, L - 1.0)
	if s >= L - 1.001:
		v = 0.0
	_keeper.rotation.y += wrapf(yaw(s) - turn_by, -PI, PI)
	# up and down: off a jump's lip the snow falls away faster than she does, and she flies
	var gy := top(s, x)
	vy -= 9.8 * dt
	y += vy * dt
	if y <= gy:
		if air > 0.14:
			hops += 1
			_dip = clampf(air * 0.28, 0.05, 0.2)
			_burst(1.0)
			_hud.landed(air)
			Sfx.play("sled_land", sled.global_position, clampf(0.3 + air, 0.3, 0.9))
		air = 0.0
		y = gy
		vy = (gy - top(s - 0.3, x)) / 0.3 * v
	else:
		if air <= 0.14 and air + dt > 0.14:
			Sfx.play("sled_air", sled.global_position)
		air += dt
	for q: Array in ROOFS:
		if s >= q[0] and s - v * dt < q[0]:
			Sfx.play("whoosh", sled.global_position, 0.5, q[1])
	for i in BELLS:
		if not i in rung and absf(s - bell_at(i)) < 0.5 and absf(x - ice(bell_at(i))) < REACH:
			rung[i] = 0.0
			v += 0.35
			_hud.rang()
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
	if air <= 0.0 and v > 0.3:   # the runners hiss on the snow, and sing on the blue ice
		var glide := clampf(v / 11.0, 0.0, 1.0) * 0.55 + absf(vx) * 0.05
		var blue := 1.0 - smoothstep(0.45, 0.85, absf(x - ice(s)))
		Sfx.hold("sled", glide * lerpf(1.0, 0.45, blue), 0.8 + v * 0.03)
		Sfx.hold("ice", glide * blue, 0.7 + v * 0.05)
	_spray.emitting = air <= 0.0 and (absf(vx) > 0.7 or absf(x - ice(s)) > 0.7 or done) and v > 2.0


## Snow thrown up behind a runner or a ski; and all at once, as you land.
static func snow_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 60
	p.lifetime = 0.7
	p.local_coords = false
	p.mesh = SphereMesh.new()
	p.mesh.radius = 0.02
	p.mesh.height = 0.04
	p.mesh.radial_segments = 6
	p.mesh.rings = 3
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.96, 1.0)
	white.roughness = 1.0
	p.mesh.material = white
	p.direction = Vector3(0, 0.8, -0.3)
	p.spread = 50.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.position = Vector3(0, 0.05, -0.62)
	return p


static func snow_puff(spray: CPUParticles3D) -> CPUParticles3D:
	var p := spray.duplicate() as CPUParticles3D
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, -0.4)
	p.spread = 70.0
	p.scale_amount_max = 2.0
	p.position = Vector3(0, 0.05, -0.9)
	return p


## Snow thrown up round the runners, `k` times a landing's worth.
func _burst(k: float) -> void:
	_puff.amount = int(50 * k)
	_puff.initial_velocity_max = 2.4 + k
	_puff.restart()


## The lean that keeps her on the ice: for the check and the pictures.
func steer() -> float:
	return clampf((ice(s + v * 0.32) - x) * 4.0 - vx * 0.9, -1.0, 1.0)


func _finish() -> void:
	done = true
	var g: Dictionary = GameState.g
	var best := float(g.get("sledBest", 0.0))
	g["sledRuns"] = int(g.get("sledRuns", 0)) + 1
	was_best = best
	stars = 1 + int(time <= PAR) + int(rung.size() == BELLS)
	_burst(2.5)
	for c in _paper:
		c.restart()
	Sfx.play("sled_stop")
	if best <= 0.0 or time < best:
		g["sledBest"] = snappedf(time, 0.01)
		g["sledSplits"] = _splits.duplicate()
	GameState.save_game()
	_hud.finish()
	if g.sledRuns == 1:
		get_tree().call_group("hud", "note", "First time down the sled run: %.1f seconds. Ride the blue ice and ring the bells over it." % time)


func _place(dt: float) -> void:
	var p := at(s, x)
	p.y = y
	var nose := Vector2(1.1, (top(s + 0.55, x) - top(s - 0.55, x)) if air <= 0.0 else vy / maxf(v, 1.0) * 0.8)
	var pitch := atan2(nose.y, nose.x)
	var roll := atan2(top(s, x + 0.2) - top(s, x - 0.2), 0.4)
	_roll = lerpf(_roll, roll if air <= 0.0 else 0.0, 1.0 - exp(-dt * 6.0))
	var to := Basis(Vector3.UP, yaw(s) - vx * 0.06) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	sled.basis = to if dt == 0.0 else Basis(sled.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), 1.0 - exp(-dt * 14.0)))
	sled.position = p


# ---------------------------------------------------------------- the check

## `--inn --check`: "" or why. No tree on the run, the hill covers the ground, and a ride with nobody leaning gets down in fair time.
func check(p: Node3D, road: Node3D) -> String:
	while not built:
		await get_tree().physics_frame
	for cell in road.scatter._taken.values():   # every roadside tree and piece of clutter: x, z, radius
		for q: Vector3 in cell:
			if on_run(q.x, q.y):
				return "a tree or clutter stands on the run at %s" % q
	for i in range(0, road.path.size(), 2):
		if on_run(road.path[i].x, road.path[i].z):
			return "the run's hill reaches the main road at %s" % road.path[i]
	for i in range(0, h.size(), 8):
		var under := _ground(line()[i][0], line()[i][1]) - h[i]
		if under > 0.15:
			return "the run is %.2f m under the ground %d m along" % [under, i * STEP - BACK]
	var g: Dictionary = GameState.g
	var keep := [p.global_position, g.get("sledBest", 0.0), g.get("sledRuns", 0), g.get("sledSplits", [])]
	g["sledBest"] = 0.0
	sit(p)
	if not riding or not p.seated:
		return "sitting on the sled did not seat the keeper"
	var t := 0.0
	var top_v := 0.0
	while t < 60.0 and not (done and v < 0.01):
		auto = steer()
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		top_v = maxf(top_v, v)
	auto = INF
	if not done or time < 8.0 or time > PAR or hops < data().kicks.size() or rung.size() != BELLS or stars != 3:
		return "a ride kept on the ice took %.1f s to %.0f of %.0f m, %.1f m/s at most, %d hops, %d bells, %d stars" % [time, s, length(), top_v, hops, rung.size(), stars]
	if absf(float(g.sledBest) - time) > 0.02 or int(g.sledRuns) != int(keep[2]) + 1:
		return "the ride of %.2f s was kept as %s (run %s)" % [time, g.sledBest, g.sledRuns]
	print("sled run: %.1f s over %.0f m, %.1f m/s at most, %d hops, %d bells" % [time, length(), top_v, hops, rung.size()])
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
