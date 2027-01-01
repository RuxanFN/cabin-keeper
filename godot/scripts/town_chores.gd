class_name TownChores
extends Node3D
## The morning's snow to clear (docs/superpowers/specs/2026-12-23-town-routines-design.md): the early risers shovel the sidewalk
## before their house, the clerks sweep the one before their shop. TownLife adds one. A chore is an entry in someone's day
## (TownFolk: `shovel` or `sweep`) at a `path_*` or `sweep_*` place, which is where the strip starts; they work along it the way
## the place faces, the house on their left, WORK hours from when they get there. Fresh snow lies on it from 5 AM until then.
## With no body near, the clock alone says how much is cleared; a body works at its own pace and the snow follows it, so a chat
## stops the work. After a blizzard (GameState.n.event) the snow lies deeper.

const WORK := 0.72         ## game hours the whole strip takes: 72 s of the day
const LONG := 4.0          ## m
const LANES := 3           ## shovelfuls side by side
const STEP := 0.5          ## m further on each time across
const LOADS := 24          ## LANES * LONG / STEP
const LOAD := 3.0          ## s: one shovelful, or two strokes of the broom
const AHEAD := 0.6         ## m from the body to the snow it's at
const HALF := 0.65         ## m, half the strip's width
const BANK := 0.6          ## m further to the left where the shovelled snow lands
const CELL := 0.07
const DEEP := {"shovel": 0.13, "sweep": 0.07}
const SHOW := 90.0         ## m
const LIFT := 0.3          ## how far into a load the snow comes off the ground,
const TOSS := 0.62         ## and leaves the shovel

const COLS := int((HALF * 2.0 + BANK) / CELL) + 1
const ROWS := int(LONG / CELL) + 7

var life: TownLife
var jobs := {}             ## place -> {key, act, h0, walk (hours to get there), t (s worked), live (s since a body last worked), done, mesh, ...}
var _tick := 0.0
var _snow: ShaderMaterial
var _lumps := FastNoiseLite.new()


func _init(l: TownLife = null) -> void:
	life = l
	name = "Chores"


func _ready() -> void:
	_lumps.frequency = 0.9
	_lumps.fractal_octaves = 2
	_snow = ShaderMaterial.new()
	_snow.shader = load("res://shaders/snow.gdshader")
	_snow.set_shader_parameter("base_color", Color("EEF2F8"))
	_snow.set_shader_parameter("use_vertex_color", false)
	for f in TownFolk.everyone():
		for i in f.day.size():
			var e: Array = f.day[i]
			if e[2] in DEEP:
				jobs[e[1]] = {"key": f.key, "act": e[2], "h0": float(e[0]), "from": f.day[i - 1][1], "t": 0.0, "live": 9.0, "done": -1, "mesh": null, "deep": false}


static func deep() -> bool:
	return GameState.n.get("event", "") == "blizzard"


## Seconds of work done at `place` by hour `h`, by the timetable alone.
func clock(place: String, h: float) -> float:
	var j: Dictionary = jobs[place]
	return clampf((h - j.h0 - life.walk_hours(j.from, place, j.h0)) / WORK, 0.0, 1.0) * LOADS * LOAD


static func along(place: String) -> Vector3:
	var yaw: float = TownPlaces.PLACES[place].yaw
	return Vector3(sin(yaw), 0, cos(yaw))


## Where whoever has the chore stands (town space) after `t` seconds of it: always a step behind the snow.
static func stand(place: String, t: float) -> Vector3:
	return TownPlaces.PLACES[place].pos + along(place) * LONG * clampf(t / (LOADS * LOAD), 0.0, 1.0)


## Where they are now, for TownLife.spot.
func at(place: String) -> Vector3:
	var j: Dictionary = jobs[place]
	return stand(place, j.t if j.live < 1.0 else clock(place, NightClock.sky_hour()))


## Physics frame for a body at its chore: its place, facing and stroke (TownHold draws it from `idle.work`). False once it's all done.
func work(b: Guest, st: Dictionary, dt: float, keeper: Node3D) -> bool:
	var place: String = st.to
	var j: Dictionary = jobs[place]
	var due := clock(place, NightClock.sky_hour())
	if absf(j.t - due) > 40.0:   # the clock jumped
		j.t = due
	j.live = 0.0
	var was: float = j.t
	if j.t < due + LOAD:
		j.t = minf(j.t + dt * (1.25 if j.t < due - 2.0 else 1.0), LOADS * LOAD)
	b.rotation.y += b._ang_diff(st.yaw, b.rotation.y) * minf(1.0, dt * 3.0)
	var to := stand(place, j.t)
	var flat := Vector3(b.position.x, 0, b.position.z).move_toward(Vector3(to.x, 0, to.z), dt * 0.5)
	b.position = Vector3(flat.x, b.position.y, flat.z)
	if j.t >= LOADS * LOAD:
		return false
	var u := fposmod(j.t / LOAD, 1.0)
	st.idle.work = {"u": u, "lane": lane(int(j.t / LOAD)) * (HALF - 0.2)}
	var near := keeper != null and keeper.global_position.distance_to(b.global_position) < 25.0
	var v := fposmod(was / LOAD, 1.0)
	if not near and j.act == "shovel" and v < 0.05 and u >= 0.05 and int(j.t / LOAD) % 3 == 0 and keeper and keeper.global_position.distance_to(b.global_position) < 80.0:
		Sfx.play("shovel_far", b.global_position, 0.8, 1.0, "Ambience", 25.0)   # round the corner, out of sight
	if near and j.act == "shovel":
		if v < 0.05 and u >= 0.05:
			Sfx.play("shovel_scrape", b.global_position + Vector3.UP * 0.3, 0.45, randf_range(0.95, 1.1))
		if v < TOSS and u >= TOSS:
			_puff(j, b.to_global(Vector3(0.75, 0.75, 0.65)), b.global_basis * Vector3(1.0, 0.5, 0.1))
			Sfx.play("snow_thump", b.global_position + b.global_basis.x, 0.22, randf_range(1.2, 1.4))
	elif near:
		for k in [0.1, 0.6]:
			if v < k and u >= k:
				_puff(j, b.to_global(Vector3(0.0, 0.06, 0.65)), b.global_basis * Vector3(-0.7 if k > 0.5 else 0.5, 0.25, 0.5))
				Sfx.play("snow_brush", b.global_position, 0.4, randf_range(0.95, 1.1))
	return true


## -1, 0 or 1: which third of the strip shovelful `i` comes from, back and forth.
static func lane(i: int) -> int:
	var k := i % LANES
	return (k if (i / LANES) % 2 == 0 else LANES - 1 - k) - 1


func _puff(j: Dictionary, p: Vector3, way: Vector3) -> void:
	if not j.has("fx"):
		var shovel: bool = j.act == "shovel"
		var dust := Fx.powder(10 if shovel else 6, 0.9, 0.22 if shovel else 0.16, 0.5 if shovel else 0.35)
		var bits := Fx.crumbs(16 if shovel else 7, 0.7, 0.022 if shovel else 0.012, Fx.snow_crumb())
		add_child(dust)
		add_child(bits)
		j.fx = [dust, bits]
	for q: GPUParticles3D in j.fx:
		q.global_position = p
		var m := q.process_material as ParticleProcessMaterial
		if m:
			m.direction = way.normalized()
			m.spread = 28.0
		q.restart()


func _process(dt: float) -> void:
	for j in jobs.values():
		j.live += dt
	_tick -= dt
	if _tick > 0.0 or not Paced.turn(-_tick):
		return
	_tick = 0.1
	var keeper := life._keeper()
	if keeper == null or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return
	var h := NightClock.sky_hour()
	for place in jobs:
		var j: Dictionary = jobs[place]
		var off := keeper.global_position.distance_to(life.to_world(place))
		if off > SHOW:
			if j.mesh:
				j.mesh.visible = false
			continue
		if j.mesh == null:
			if not _lay(place, j):
				if _tick == 0.0:
					break   # the rest of it, and the others, on the next frames
				continue
			_tick = 0.0   # one a frame
		j.mesh.visible = true
		var t: float = j.t if j.live < 1.0 else clock(place, h)
		var done := LOADS if t >= LOADS * LOAD else int(t / LOAD + 1.0 - LIFT)
		var theirs: bool = life.bodies.has(j.key) and life._st[j.key].to == place and absf(j.t - t) < 40.0
		if j.live >= 1.0 and j.done >= 0 and done > j.done and (theirs or (off < TownLife.HIDE and life._seen(life.to_world(place)))):
			continue   # they're talking, or still on the way; and it never clears itself while the keeper looks on
		if j.has("job"):   # worked out on the side
			if Job.done(j.job):
				_shaped(j)
			_tick = 0.0
			continue
		if done != j.done or deep() != j.deep:
			var k: Dictionary = j.duplicate()   # its own: this one goes on being written here. The whole strip is 7 ms, one shovelful 3
			j.aside = k
			j.job = Job.start(_work_out.bind(k, done, deep()))
			_tick = 0.0
			continue
		if j.live >= 1.0:
			j.t = t


func _shaped(j: Dictionary) -> void:
	Job.finish(j.job)
	j.merge(j.aside.merged({"live": j.live, "t": j.t, "mesh": j.mesh}, true), true)
	j.erase("job")
	j.erase("aside")
	_send(j)


func _exit_tree() -> void:
	for j in jobs.values():
		if j.has("job"):
			_shaped(j)


## The strip's snow, one mesh on the ground it finds, a little of it a frame (1,800 rays). False while there is more to do, or the
## town's colliders are still coming in.
func _lay(place: String, j: Dictionary) -> bool:
	var P: Vector3 = TownPlaces.PLACES[place].pos
	var f := along(place)
	var left := Vector3(f.z, 0, -f.x)
	var space := get_world_3d().direct_space_state
	var ground: PackedFloat32Array = j.get("ground", PackedFloat32Array())
	var flat: PackedVector3Array = j.get("flat", PackedVector3Array())
	var keeper := life._keeper() as CollisionObject3D
	var t0 := Time.get_ticks_usec()
	for r in range(ground.size() / COLS, ROWS):
		if Time.get_ticks_usec() - t0 > (1000 if TownLife.by_tick or LoadingScreen.covering else 300):   # 18 us or so each row
			j.ground = ground
			j.flat = flat
			_tick = 0.0
			return false
		for c in COLS:
			var p := P + f * (AHEAD - 0.25 + r * CELL) + left * (c * CELL - HALF)
			var g := life.to_global(p)
			var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 0.5, g + Vector3.DOWN * 0.6, 0xFFFFFFFF, [keeper.get_rid()] if keeper else [])
			var hit := space.intersect_ray(q)
			if hit.is_empty() and r == 0 and c == 0:
				return false
			var y: float = life.to_local(hit.position).y if hit else P.y
			ground.append(y if absf(y - P.y) < 0.15 else (ground[-1] if ground.size() else P.y))   # onto the ground, never up a post
			flat.append(p)
	j.ground = ground
	j.flat = flat
	j.f = f
	j.left = left
	j.mesh = MeshInstance3D.new()
	j.mesh.name = place
	j.mesh.set_meta("moves", true)
	j.mesh.mesh = ArrayMesh.new()
	j.mesh.material_override = _snow
	j.mesh.layers = Fire.SNOW_LAYER
	add_child(j.mesh)
	return true


## How high the snow lies over the ground in cell (r, c) once `done` shovelfuls are gone.
func _height(j: Dictionary, r: int, c: int, done: int) -> float:
	var s := r * CELL - 0.25                       # m past the strip's start
	var x := c * CELL - HALF                       # m to the left of its middle
	var n := _lumps.get_noise_2d(s + j.h0 * 17.0, x)          # -1 to 1, soft drifts a foot or two across
	var fine := _lumps.get_noise_2d(s * 3.5 + 50.0, x * 3.5 + j.h0 * 9.0)
	var ends := minf(s + 0.2, LONG + 0.15 - s)      # m in from the outline, which wanders
	if x > HALF - 0.01:                             # the bank by the house: what came off the rows done so far
		if j.act == "sweep":
			return -0.05
		var got := clampf(done / float(LANES) - s / STEP + 0.3, 0.0, 1.0)
		var u := clampf((x - HALF) / BANK, 0.0, 1.0)
		return (0.34 if j.deep else 0.2) * got * sin(PI * u) * (0.7 + 0.5 * n + 0.5 * fine) * smoothstep(0.0, 0.4, ends + 0.2 * n) - 0.02
	var side := minf(x + HALF, HALF - x + (0.4 if j.act == "shovel" and s > done * STEP / LANES else 0.0))
	var edge := minf(ends, side) - 0.08 + 0.16 * n + 0.1 * fine
	if j.act == "sweep":
		edge = minf(edge, s - done * LONG / LOADS + 0.1 * n + 0.09 * sin(x * 7.0 + done))
	else:
		var row := clampi(int(s / STEP), 0, int(LONG / STEP) - 1)
		var ln := clampi(int((x + HALF) / (HALF * 2.0 / LANES)), 0, LANES - 1)   # 0 the right
		for k in LANES:
			if lane(row * LANES + k) + 1 == ln and row * LANES + k < done:
				return 0.11 * maxf(0.0, fine - 0.29) - 0.03   # a crumb left here and there
	var h: float = DEEP[j.act] * (2.1 if j.deep else 1.0) * (0.85 + 0.45 * n + 0.3 * fine)
	return h * sqrt(smoothstep(0.0, 0.3, edge)) - 0.03


## The corners with `done` shovelfuls gone, into `j`, off the main thread. From one to the next only the rows round the shovel change.
func _work_out(j: Dictionary, done: int, deeper: bool) -> void:
	var next: bool = j.has("v") and j.deep == deeper and done == j.done + 1
	var at := done * LONG / LOADS + 0.25
	var r0 := clampi(int((at - 0.8) / CELL), 0, ROWS) if next else 0
	var r1 := clampi(int((at + 0.6) / CELL), 0, ROWS) if next else ROWS
	j.done = done
	j.deep = deeper
	if not j.has("v"):
		j.v = PackedVector3Array()
		j.n = PackedVector3Array()
		j.v.resize(ROWS * COLS)
		j.n.resize(ROWS * COLS)
		j.ix = PackedInt32Array()
		for r in ROWS - 1:
			for c in COLS - 1:
				var k := r * COLS + c
				j.ix.append_array([k, k + 1, k + COLS, k + 1, k + COLS + 1, k + COLS])
	var v: PackedVector3Array = j.v
	var n: PackedVector3Array = j.n
	for r in range(r0, r1):
		for c in COLS:
			var k := r * COLS + c
			v[k] = Vector3(j.flat[k].x, j.ground[k] + _height(j, r, c, done), j.flat[k].z)
	for r in range(maxi(r0 - 1, 0), mini(r1 + 1, ROWS)):
		for c in COLS:
			var a := v[mini(r + 1, ROWS - 1) * COLS + c] - v[maxi(r - 1, 0) * COLS + c]
			var b := v[r * COLS + mini(c + 1, COLS - 1)] - v[r * COLS + maxi(c - 1, 0)]
			n[r * COLS + c] = a.cross(b).normalized()
	j.v = v
	j.n = n


func _send(j: Dictionary) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = j.v
	arr[Mesh.ARRAY_NORMAL] = j.n
	arr[Mesh.ARRAY_INDEX] = j.ix
	var m: ArrayMesh = j.mesh.mesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
