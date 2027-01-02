class_name Pond
extends Node3D
## The pond behind the cabin (port PR 16; 1.0 "The pond behind the cabin": `POND`, `iceMaterial`, `WATER_MAT`, `pondRing`,
## the dock, the brazier, the rod rack, the fish pail). A child of the inn, so every position is in the 1.0 cabin coordinates:
## the ice sheet with its hole (shaders/pond_ice.gdshader), the open water (shaders/pond_water.gdshader), stones, reeds,
## the dock with its lantern, Ada's rod rack, a brazier you light with a log, and the pail by the pantry. Fishing itself
## (cast, bite, reel, the pad) is fishing.gd, which this node adds.
## State: `g.fishBag` (the pail, saved), `g.fish` ({total, caught, golden, sold, finds}), `g.hasRod`, `n.brazier`.
## shortcuts: no shore snow drifts or the pines round the garden (the snow and yard PR owns those), no steam puffs or
## sounds (particles and audio PRs).

const C := Vector2(-0.3, -9.6)          ## ice centre
const RX := 3.8
const RZ := 2.45
const HOLE := Vector2(-1.05, -8.85)
const HOLE_R := 1.0
const DOCK_X := -1.05
const DOCK0 := -6.4
const DOCK1 := -8.05
const BRAZIER_AT := Vector2(-2.25, -6.7)
const BUCKET_AT := Vector3(-1.60, 0.0, -2.12)

var water: MeshInstance3D
var water_mat: ShaderMaterial
var ice_mat: ShaderMaterial
var lamp: OmniLight3D
var brazier_light: OmniLight3D
var flames: Node3D
var hole_stop: CollisionShape3D   ## keeps the keeper out of the open hole
var sparks: GPUParticles3D
var rack_rod: Array[Node3D] = []
var bucket: Node3D
var bucket_in: Node3D
var fishing: Node
var ice: PondIce
var wet: Array[Node3D] = []   ## the water and what is in it: only there once the ice is broken (pond_ice.gd)
var sky: NightSky
var _t := 0.0
var _bob_amp := 0.0
var _rings := 0
var _ring_data: PackedVector4Array
var _fish_ang: Array[float] = []
var _libs := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	add_to_group("pond")
	_ring_data = PackedVector4Array([Vector4(0, -50, -99, 0), Vector4(0, -50, -99, 0), Vector4(0, -50, -99, 0), Vector4(0, -50, -99, 0), Vector4(0, -50, -99, 0), Vector4(0, -50, -99, 0)])
	_build_ice()
	var dry := get_children()
	_build_water()
	for c in get_children():
		if c not in dry and c is MeshInstance3D and c.material_override:   # not the two stones: those stand frozen in
			wet.append(c)
	_build_shore()
	_build_dock()
	_build_rack()
	_build_brazier()
	_build_bucket()
	_colliders()
	fishing = load("res://scripts/fishing.gd").new(self)
	add_child(fishing)
	ice = PondIce.new(self)
	add_child(ice)
	sync_pail()


func _exit_tree() -> void:
	for l in _libs.values():
		if is_instance_valid(l):
			l.free()


## A named node from a synced 1.0 model file (1.0 pondClone / extraClone), its own transform cleared.
func clone(file: String, name: String) -> Node3D:
	if Hands.clay_file(name) != "":
		return Hands.clone_item(name)
	if not _libs.has(file):
		_libs[file] = (load("res://assets/models/%s.gltf" % file) as PackedScene).instantiate()
	var src: Node3D = _libs[file].find_child(name, true, false)
	if src == null:
		return null
	var o := src.duplicate() as Node3D
	o.transform = Transform3D.IDENTITY
	return o


## The pond's edge at angle `a` (a ragged ellipse), scaled by `k`.
static func edge(a: float, k := 1.0) -> Vector2:
	return Vector2(C.x + cos(a) * RX * k * (1.0 + sin(a * 3.0 + 0.7) * 0.07 + sin(a * 7.0) * 0.03), C.y + sin(a) * RZ * k * (1.0 + cos(a * 4.0) * 0.06))


func _mesh(m: Mesh, mat: Material, at: Vector3, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A flat disc facing up at the node's own y, radius r.
static func disc(r: float, seg := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * r)
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * r)
	return st.commit()


func _build_ice() -> void:
	var outline := PackedVector2Array()
	for i in 48:
		outline.append(edge(float(i) / 48.0 * TAU))
	var idx := Geometry2D.triangulate_polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in idx:
		st.add_vertex(Vector3(outline[i].x, 0.02, outline[i].y))
	for i in 48:   # the sheet's edge, down to the water
		var a := outline[i]
		var b := outline[(i + 1) % 48]
		var o := Vector3(a.x - C.x, 0, a.y - C.y).normalized()
		st.set_normal(o)
		for v in [Vector3(a.x, 0.02, a.y), Vector3(a.x, -0.04, a.y), Vector3(b.x, -0.04, b.y), Vector3(a.x, 0.02, a.y), Vector3(b.x, -0.04, b.y), Vector3(b.x, 0.02, b.y)]:
			st.add_vertex(v)
	ice_mat = ShaderMaterial.new()
	ice_mat.shader = load("res://shaders/pond_ice.gdshader")
	ice_mat.set_shader_parameter("uPond", Vector4(C.x, C.y, RX, RZ))
	ice_mat.set_shader_parameter("uHole", Vector3(HOLE.x, HOLE.y, HOLE_R))
	ice_mat.set_shader_parameter("uSeed", PondIce.seeds())
	var m := _mesh(st.commit(), ice_mat, Vector3.ZERO)
	m.name = "Ice"
	m.layers = Fire.SNOW_LAYER   # not lit by the hearth through the wall
	_build_bank()


## The snow bank round the shore: it rolls over the edge of the ice, uneven as the wind left it, and runs out under the yard's snow.
## Trodden down where the dock crosses it, thin by the brazier.
func _build_bank() -> void:
	const N := 128
	const ACROSS := [[0.0, 0.0], [0.03, 0.42], [0.09, 0.74], [0.18, 0.94], [0.28, 1.0], [0.38, 0.86], [0.50, 0.58], [0.63, 0.30], [0.80, 0.10], [1.0, 0.0]]   # how far over, how high
	var rows := []
	for i in N:
		var a := float(i) / N * TAU
		var e := edge(a)
		var o := (e - C).normalized()
		var in_ := 0.10 + 0.34 * Drifts.g_noise(cos(a) * 3.4 + 7.0, sin(a) * 3.4) + 0.05 * sin(a * 23.0)
		var out := 0.95 + 0.50 * Drifts.g_noise(cos(a) * 1.6 + 2.0, sin(a) * 1.6 + 5.0)
		var high := 0.09 + 0.17 * Drifts.g_noise(cos(a) * 2.3 + 11.0, sin(a) * 2.3 + 3.0)
		var trod := smoothstep(0.55, 1.15, absf(e.x - DOCK_X)) if e.y > C.y else 1.0
		trod *= lerpf(0.35, 1.0, smoothstep(0.6, 1.3, e.distance_to(BRAZIER_AT)))
		var row: Array[Vector3] = []
		for k in ACROSS:
			var q := e + o * lerpf(-in_, out, k[0])
			var lump := 1.0 + (Drifts.g_noise(q.x * 3.1, q.y * 3.1) - 0.5) * 0.35
			row.append(Vector3(q.x, lerpf(0.012, -0.085, smoothstep(0.2, 0.85, k[0])) + (high * trod + 0.025) * k[1] * lump, q.y))
		rows.append(row)
	_snow(rows, "Bank")


## A closed ring of snow from its cross-sections, in the yard's own snow.
func _snow(rows: Array, called: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: int = rows[0].size()
	for r in rows:
		for p: Vector3 in r:
			st.set_uv(Vector2(p.x, p.z) / 1.6)
			st.add_vertex(p)
	for i in rows.size():
		for k in w - 1:
			var a := i * w + k
			var b := (i + 1) % rows.size() * w + k
			for q in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(q)
	st.generate_normals()
	var mat := SnowLook.make()
	mat.resource_name = "PondSnow"
	var mi := _mesh(st.commit(), mat, Vector3.ZERO)
	mi.name = called
	mi.layers = Fire.SNOW_LAYER   # as the yard: the hearth's light came through the wall and drew its edge
	return mi


static func _gnoise(x: float, y: float) -> float:   # a cheap smooth value noise in -1..1 (1.0 gNoise)
	return sin(x * 1.7 + sin(y * 2.3)) * 0.5 + sin(y * 1.3 - x * 0.7) * 0.5


func _build_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/pond_water.gdshader")
	water_mat.set_shader_parameter("uHole", Vector3(HOLE.x, HOLE.y, HOLE_R))
	water_mat.set_shader_parameter("uPosts", Vector4(DOCK_X - 0.5, DOCK0 - 1.75, DOCK_X + 0.5, DOCK0 - 1.75))
	water_mat.set_shader_parameter("uRings", _ring_data)
	# the vertices carry the cabin coordinates the shader reads, so the disc is shifted into place in its mesh
	water = _mesh(_shifted(disc(HOLE_R * 1.09, 48), Vector3(HOLE.x, -0.015, HOLE.y)), water_mat, Vector3.ZERO)
	water.name = "Water"
	for i in 3:
		_fish_ang.append(_rng.randf() * 6.0)
	# the hole's cut edge, from the sheet's top down into the water
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 90:
		var q := []
		for j in 2:
			var a := (i + j) * TAU / 90.0
			var r := HOLE_R * (1.0 + sin(a * 5.0) * 0.06)
			q.append([Vector3(HOLE.x + cos(a) * r, 0.0, HOLE.y + sin(a) * r), Vector3(-cos(a), 0.25, -sin(a)).normalized()])
		for v in [[0, 0.02], [1, 0.02], [1, -0.02], [0, 0.02], [1, -0.02], [0, -0.02]]:
			st0.set_normal(q[v[0]][1])
			st0.add_vertex(q[v[0]][0] + Vector3(0, v[1], 0))
	var cut := StandardMaterial3D.new()
	cut.albedo_color = Color(0.62, 0.78, 0.88)
	cut.roughness = 0.35
	cut.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st0.commit(), cut, Vector3.ZERO)
	# the snow and slush piled up round it, a soft lip; low where the dock crosses
	var rows := []
	for i in 72:
		var a := i * TAU / 72.0
		var o := Vector2(cos(a), sin(a))
		var r := HOLE_R * (1.0 + sin(a * 5.0) * 0.06)
		var wide := 0.15 + 0.17 * Drifts.g_noise(o.x * 2.6 + 4.0, o.y * 2.6)
		var high := 0.045 + 0.075 * Drifts.g_noise(o.x * 3.7 + 1.0, o.y * 3.7 + 9.0)
		if o.y > 0.0:
			high = lerpf(0.022, high, smoothstep(0.45, 0.8, absf(o.x)))
		var row: Array[Vector3] = []
		for k in [[-0.02, 0.0], [-0.03, 0.55], [0.10, 0.92], [0.28, 1.0], [0.55, 0.62], [0.8, 0.2], [1.0, -0.1]]:
			var q: Vector2 = HOLE + o * (r + 0.012 + wide * k[0])
			row.append(Vector3(q.x, 0.016 + high * k[1], q.y))
		rows.append(row)
	_snow(rows, "Lip")
	# the two stones breaking the water on the far side of the hole, half sunk
	var rocks := [Vector4(0, -50, 0, -50), Vector2(0.1, 0.1)]
	for i in 2:
		var spec: Array = [[2.05, 0.8, 2, 0.85], [1.4, 0.86, 3, 0.7]][i]
		var st := clone("pond", "Pond_stone%d" % spec[2])
		if st == null:
			continue
		var x: float = HOLE.x + cos(spec[0]) * HOLE_R * spec[1]
		var z: float = HOLE.y - sin(spec[0]) * HOLE_R * spec[1]
		st.position = Vector3(x, -0.06, z)
		st.rotation.y = i * 2.3 + 0.4
		st.scale = Vector3.ONE * spec[3]
		add_child(st)
		var bb := _aabb(st)
		var rr := minf(bb.size.x, bb.size.z) * 0.42
		if i == 0:
			rocks[0].x = x
			rocks[0].y = z
			rocks[1].x = rr
		else:
			rocks[0].z = x
			rocks[0].w = z
			rocks[1].y = rr
	water_mat.set_shader_parameter("uRocks", rocks[0])
	water_mat.set_shader_parameter("uRockR", rocks[1])
	var bits := PondIce.plates()
	for i in 9:   # broken ice floating round the hole: small pieces of the sheet
		var a := (i + _rng.randf() * 0.7) * TAU / 9.0
		var r := HOLE_R * (0.80 + _rng.randf() * 0.10)
		var bit: PackedVector2Array = bits[i][1]
		var k := 0.22 + _rng.randf() * 0.24
		var at := Vector3(HOLE.x + cos(a) * r, -0.012, HOLE.y + sin(a) * r)
		var ch := _mesh(PondIce._plate(PackedVector2Array(Array(bit).map(func(v): return v * k))), PondIce.look(self, at, -1000.0), at)
		ch.rotation = Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf() * TAU, _rng.randf_range(-0.05, 0.05))
		ch.set_meta("float", _rng.randf() * 6.0)


func _shifted(m: ArrayMesh, by: Vector3) -> ArrayMesh:
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(m, 0)
	for i in mdt.get_vertex_count():
		mdt.set_vertex(i, mdt.get_vertex(i) + by)
	var out := ArrayMesh.new()
	mdt.commit_to_surface(out)
	return out


static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


func _build_shore() -> void:   # in a few full groups, open ice and snow between them (clay_shore.glb and clay_pond.glb)
	for spec in [   # [what, angle round the shore, how far out, its turn, size, collider half-size]
		["Pond_rocks1", 5.62, 1.13, 2.6, 1.0, 0.36], ["Pond_rocks2", 3.32, 1.10, 1.2, 1.0, 0.28],
		["Pond_log", 3.98, 1.17, 0.62, 1.0, 0.0],
		["Pond_reedsC", 2.86, 1.02, 0.4, 1.05, 0.0], ["Pond_reedsC", 3.02, 1.10, 2.9, 0.78, 0.0], ["Pond_reedsA", 2.66, 0.98, 1.0, 0.9, 0.0], ["Pond_reedsB", 2.74, 1.10, 4.0, 1.1, 0.0],
		["Pond_reedsC", 0.22, 1.03, 5.1, 1.0, 0.0], ["Pond_reedsA", 0.42, 1.03, 2.0, 0.95, 0.0], ["Pond_reedsB", 0.10, 1.12, 3.0, 1.1, 0.0],
		["Pond_reedsC", 5.12, 1.05, 1.7, 0.9, 0.0], ["Pond_reedsA", 5.30, 1.02, 0.3, 0.8, 0.0], ["Pond_reedsB", 5.02, 1.12, 5.0, 1.0, 0.0],
	]:
		var p := edge(spec[1], spec[2])
		_place(spec[0], Vector3(p.x, 0.09 if spec[0] in ["Pond_log", "Pond_rocks1", "Pond_rocks2"] else 0.05, p.y), spec[3], spec[4])   # on the bank
		if spec[5] > 0.0:
			_box(p.x - spec[5], p.x + spec[5], p.y - spec[5], p.y + spec[5])
	_place("Pond_seat", Vector3(BRAZIER_AT.x - 0.75, -0.05, BRAZIER_AT.y + 0.35), 2.0)   # to sit by the brazier, the creel in reach
	_place("Pond_creel", Vector3(BRAZIER_AT.x - 1.32, -0.05, BRAZIER_AT.y + 0.62), 0.5)


func _place(what: String, at: Vector3, turn: float, size := 1.0) -> void:
	var n := clone("pond", what)
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	add_child(n)


## Make glass and flame materials glow (1.0 glowLantern).
static func glow(n: Node, energy: float) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and (mat.resource_name.contains("LanternGlass") or mat.resource_name.contains("LanternFlame")) and mat is BaseMaterial3D:
				var c := mat.duplicate() as BaseMaterial3D
				c.emission_enabled = true
				c.emission = Color("FFB566")
				c.emission_energy_multiplier = energy
				mi.set_surface_override_material(s, c)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_dock() -> void:
	var d := clone("pond", "Pond_dock2")
	if d == null:
		return
	d.position = Vector3(DOCK_X, 0, DOCK0)
	d.name = "Dock"
	add_child(d)
	var own := Hands.clone_item("Item_lantern")   # the same storm lantern you carry, on the pole's hook
	own.position = Vector3(0.33, 1.10, -1.795)
	own.scale = Vector3.ONE * 0.82
	d.add_child(own)
	Hands.glow_lantern(own, 1.8)
	var sw := Swing.hook(own, own.position + Vector3(0, Hands.BAIL * 0.82, 0), {"length": 0.16, "damp": 0.5, "air": 0.25, "free": 0.3})
	var l := d.find_child("DockLamp", true, false) as Node3D
	if l:
		l.reparent(sw.get_parent())   # its light swings with it
		lamp = OmniLight3D.new()
		lamp.light_color = Color("FFB566")
		lamp.light_energy = 3.2 * NightSky.I2E
		lamp.omni_range = 7.0
		lamp.omni_attenuation = 1.5
		lamp.shadow_enabled = false
		Hands.lamp_light(lamp)
		l.add_child(lamp)


func _build_rack() -> void:   # Ada's rod rack at the head of the dock
	var rk := clone("extras", "Pond_rack")
	if rk == null:
		return
	var stand := rk.find_child("RackRod", true, false) as Node3D
	stand.quaternion = Quaternion(-0.1318, -0.6298, -0.1095, 0.7576).normalized()   # leaning between the pegs, its reel to the front
	stand.add_child(Hands.clone_item("Item_rod"))
	rack_rod.append(stand)
	rk.position = Vector3(DOCK_X + 0.95, -0.07, DOCK0 + 0.35)   # the snow lies 6 cm below the yard's zero here
	rk.rotation.y = -PI / 2.0 + 0.2
	add_child(rk)
	rk.add_child(PutBack.new(stand, _rod_done, func(): return false))   # its shape glows there while you hold it, as the shovel's does
	var u := _usable(rk.position + Vector3(0, 0.7, 0), 2.0, 0.6)
	u.label = func() -> String:
		if GameState.g.get("hasRod"):
			return "E: put rod back" if _rod_done() else ""
		return "" if CarTrunk.away("rod") else "E: take rod"
	u.used.connect(func(_p):
		if u.label.call() == "":
			return
		if GameState.g.get("hasRod"):
			GameState.g["hasRod"] = false
			GameState.g["rodLoan"] = false
			GameState.n["sel"] = null
			GameState.n["handsFree"] = true
			Sfx.play("thud")
			GameState.save_game()
			_note("The rod is back on its rack.")
			return
		GameState.g["hasRod"] = true
		GameState.n["sel"] = "rod"
		GameState.n["handsFree"] = false
		GameState.save_game()
		_note("Ada's rod. Cast from the dock." if is_open() else "Ada's rod. The pond is frozen."))


## The rod is in your hand, the line in and nothing on it.
func _rod_done() -> bool:
	return PutBack.in_hand("rod") and LineCatch.key() == "" and not fishing.busy()


func _usable(at: Vector3, radius: float, pick_r: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_r
	add_child(u)
	return u


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _build_brazier() -> void:   # an iron bowl on legs at the head of the dock: light it with a log and it keeps you warm
	var b := clone("extras", "Pond_brazier")
	if b == null:
		return
	b.position = Vector3(BRAZIER_AT.x, 0, BRAZIER_AT.y)
	add_child(b)
	flames = b.find_child("BrazierFlames", true, false)
	if flames:   # the model's cones only mark the spot
		var at := flames.position
		flames.free()
		flames = Fx.flames(30, Vector2(0.11, 0.11), 0.34)
		flames.position = at + Vector3.DOWN * 0.10   # out of the coals and up round the logs, not off the top of them
		flames.visible = false
		b.add_child(flames)
		sparks = Fx.sparks(10, 1.2, Vector2(0.07, 0.07), 0.7)
		sparks.position = at + Vector3.UP * 0.08
		b.add_child(sparks)
	brazier_light = OmniLight3D.new()
	brazier_light.light_color = Color("FF9A4A")
	brazier_light.omni_range = 7.0
	brazier_light.omni_attenuation = 1.6
	brazier_light.light_energy = 0.0
	brazier_light.position = Vector3(0, 1.0, 0)
	b.add_child(brazier_light)
	var u := _usable(b.position + Vector3(0, 0.5, 0), 1.4, 0.6)
	u.label = func():
		if GameState.n.get("brazier"):
			return ""
		return "E: light"
	u.used.connect(func(p):
		if not GameState.n.get("brazier") and int(GameState.n.get("wood", 0)) > 0:
			LogToss.throw(p.hands, func(): return b.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0)), light_brazier)
		else:
			light_brazier())


func light_brazier() -> bool:
	var n := GameState.n
	if n.get("brazier"):
		return false
	if int(n.get("wood", 0)) <= 0:
		_note("You need firewood for the brazier.")
		return false
	n["wood"] = int(n.wood) - 1
	n["brazier"] = true
	_note("Brazier lit. Warm up here.")
	return true


func near_brazier() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and GameState.n.get("brazier", false) and Vector2(to_local(p.global_position).x, to_local(p.global_position).z).distance_to(BRAZIER_AT) < 3.4


func _build_bucket() -> void:   # tonight's catch waits here for the pot
	bucket = Node3D.new()
	bucket.position = BUCKET_AT
	add_child(bucket)
	var m := clone("extras", "Item_fishbucket")
	if m:
		bucket.add_child(m)
	bucket_in = FishPail.new()
	bucket.add_child(bucket_in)
	var u := _usable(BUCKET_AT + Vector3(0, 0.25, 0), 1.6, 0.45)
	u.label = func():   # taking a fish for the pot is the cooking script's basket rules (1.0 'ing_fish')
		var c := get_parent().get_node_or_null("Cooking")
		return "" if (c == null or not bucket.visible) else c._fmt(c.ing_prompt("fish"))
	u.used.connect(func(_p):
		var c := get_parent().get_node_or_null("Cooking")
		if c:
			c._use_ing("fish"))


## Rebuild what shows in the pail from `g.fishBag` (1.0 syncFish / updateFishBucket).
func sync_pail() -> void:
	var list: Array = GameState.g.get("fishBag", [])
	GameState.n["fishStock"] = list.size()
	for c in bucket_in.get_children():
		if c != bucket_in._water:
			c.queue_free()
	var fish := []
	var last := list.slice(maxi(0, list.size() - 3))
	for i in last.size():
		var f := make_fish(last[i])
		if f == null:
			continue
		f.scale = Vector3.ONE * 0.8 * minf(1.0, 0.32 / float(FishData.TYPES[last[i]].len))   # the long ones go in smaller, tails up
		f.position = Vector3((i - 1) * 0.04, 0.2 + i * 0.02, (i % 2) * 0.04 - 0.02)
		f.rotation = Vector3(0, i * 1.9, PI / 2.0 - 0.35)
		bucket_in.add_child(f)
		fish.append(f)
	bucket_in.hold(fish)
	bucket.visible = not list.is_empty()


func make_fish(kind: String) -> Node3D:
	var f := Hands.clone_item("Fish_" + kind)
	return f if f else Hands.clone_item("Fish_trout")


# ---------------------------------------------------------------- the pail (1.0 fishBag, fishTake, sellFish)

## 0..1: how much likelier the rare ones are here (lake_pond.gd: the lake's deep arm).
func luck() -> float:
	return 0.0


func no_rod() -> String:
	return "Get Ada's rod from the dock rack."


static func bag() -> Array:
	if not GameState.g.has("fishBag"):
		GameState.g["fishBag"] = []
	return GameState.g.fishBag


## The cheapest fish leaves the pail for the pot or the bear, never your prize catch; null when it is empty.
func take_fish() -> Variant:
	var b := bag()
	if b.is_empty():
		return null
	var bi := 0
	for i in b.size():
		if FishData.TYPES[b[i]].value < FishData.TYPES[b[bi]].value:
			bi = i
	var k: String = b[bi]
	b.remove_at(bi)
	sync_pail()
	return k


static func pail_value(in_person: bool) -> int:
	var s := 0
	for k in bag():
		s += FishData.price(k, in_person)
	return s


func _sold(n: int, c: int) -> void:
	var f: Dictionary = GameState.g.fish
	f["sold"] = int(f.get("sold", 0)) + n
	f["soldCoins"] = int(f.get("soldCoins", 0)) + c
	GameState.g["coins"] = int(GameState.g.coins) + c
	sync_pail()
	GameState.save_game()


func sell_fish(k: String, in_person: bool) -> int:
	var i := bag().find(k)
	if i < 0 or not FishData.TYPES.has(k):
		return 0
	var c := FishData.price(k, in_person)
	bag().remove_at(i)
	_sold(1, c)
	return c


## The whole pail at once; says what it came to. Selling never touches the collection: a fish caught stays caught.
func sell_all(in_person: bool) -> int:
	var n := bag().size()
	if n == 0:
		return 0
	var c := pail_value(in_person)
	var bonus := c - pail_value(false) if in_person else 0
	bag().clear()
	_sold(n, c)
	_note("Sold %d fish for %d coins%s" % [n, c, (" (%d bonus)" % bonus) if bonus else ""])
	return c


## TODO(PR 12 conversations): 1.0 halvardSell(g). When Old Halvard sits and has said hello with fish in the pail, offer
## `convoStart(g, ["(neutral) Anything in that pail? In person I pay a quarter more.", {ask: [["Not tonight", ...],
## ["Sell all", [{do: sell_all(true)}]], ["Sell one <kind>", [{do: sell_fish(k, true)}]]]}])`: keeping comes first so
## clicking through never sells. The sell functions above are what it calls.


func _colliders() -> void:
	_ice_floor()
	_box(DOCK_X - 0.5, DOCK_X + 0.5, DOCK0 - 1.8, DOCK0, 0.19)   # the dock's planks: a step up from the snow or the ice
	_box(DOCK_X + 0.8, DOCK_X + 1.1, DOCK0 + 0.05, DOCK0 + 0.65)   # the rack
	_box(BRAZIER_AT.x - 0.3, BRAZIER_AT.x + 0.3, BRAZIER_AT.y - 0.3, BRAZIER_AT.y + 0.3)
	_box(BRAZIER_AT.x - 1.15, BRAZIER_AT.x - 0.35, BRAZIER_AT.y - 0.05, BRAZIER_AT.y + 0.75)   # the seat
	_box(BRAZIER_AT.x - 1.55, BRAZIER_AT.x - 1.0, BRAZIER_AT.y + 0.35, BRAZIER_AT.y + 0.85)   # the creel


## The ice carries the keeper at its real height; only the open hole stops them, at its cut edge.
func _ice_floor() -> void:
	var sheet := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in 24:
		var a := float(i) / 24.0 * TAU
		var e := edge(a)
		sheet.append_array([Vector3(e.x, 0.02, e.y), Vector3(e.x, -0.3, e.y)])
		var x := HOLE.x + cos(a) * HOLE_R * 1.06
		var z := minf(HOLE.y + sin(a) * HOLE_R * 1.06, DOCK1 - 0.15)   # the hole runs in under the dock: leave its planks free
		rim.append_array([Vector3(x, -0.3, z), Vector3(x, 2.0, z)])
	_hull(sheet).name = "PondIce"
	hole_stop = _hull(rim).get_child(0)
	hole_stop.disabled = true


func _hull(points: PackedVector3Array) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := ConvexPolygonShape3D.new()
	s.points = points
	cs.shape = s
	b.add_child(cs)
	add_child(b)
	return b


## Shut until the ice is broken, and never closed on a keeper who is standing there.
func _mind_hole() -> void:
	if not is_open():
		hole_stop.disabled = true
	elif hole_stop.disabled:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		var at := to_local(p.global_position) if p else Vector3.INF
		hole_stop.disabled = p != null and Vector2(at.x, at.z).distance_to(HOLE) < HOLE_R + 0.5 and at.z < DOCK1


func _box(x0: float, x1: float, z0: float, z1: float, tall := 2.0) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(x1 - x0, tall, z1 - z0)
	cs.shape = s
	b.add_child(cs)
	b.position = Vector3((x0 + x1) / 2.0, tall / 2.0, (z0 + z1) / 2.0)
	add_child(b)


# ---------------------------------------------------------------- the water and the brazier, every frame

## Broken open yet? The valley's lake always is (lake_pond.gd).
func is_open() -> bool:
	return PondIce.open()


## A ring on the water (a fish rising, a bite, a bubble): the oldest of the six slots is reused (1.0 pondRing).
func ring(x: float, z: float, amp := 1.0) -> void:
	_ring_data[_rings % 6] = Vector4(x, z, _t, amp)
	_rings += 1
	if water_mat:
		water_mat.set_shader_parameter("uRings", _ring_data)


func _process(dt: float) -> void:
	_t += dt
	_mind_hole()
	var n := GameState.n
	var lit: bool = n.get("brazier", false)
	for r in rack_rod:
		r.visible = not GameState.g.get("hasRod") and not CarTrunk.away("rod")
	var fi := fishing
	var bobbing: bool = fi != null and fi.on and fi.phase != "cast"
	var amp := _bob_amp
	var goal := 0.0
	if bobbing:
		goal = 0.9 if fi.phase == "reel" else (1.0 if fi.phase == "bite" else 0.35)
	water_mat.set_shader_parameter("uTime", _t)
	_bob_amp = lerpf(amp, goal, minf(1.0, dt * 3.0))
	water_mat.set_shader_parameter("uBobAmp", _bob_amp)
	if bobbing:
		water_mat.set_shader_parameter("uBob", fi.at)
	if lamp:
		lamp.light_energy = (3.2 + sin(_t * 5.3) * 0.1 + sin(_t * 13.1) * 0.06) * NightSky.I2E   # a lantern flame, barely flickering
	_sky_uniforms()
	var wet_now := is_open()
	if wet_now and randf() < dt * 0.25:   # a bubble rising now and then
		var a := randf() * 6.0
		var r := sqrt(randf()) * 0.75
		ring(HOLE.x + cos(a) * r, HOLE.y + sin(a) * r, 0.18 + randf() * 0.12)
	if wet_now and not (fi and fi.on) and randf() < dt * 0.07:   # now and then a fish breaks the surface
		var a := randf() * 6.0
		var r := randf() * 0.7
		ring(HOLE.x + cos(a) * r, HOLE.y + sin(a) * r, 1.0)
	var fish := PackedVector4Array()   # they circle down there (pond_water.gdshader draws them); one is on the line while you reel
	for i in _fish_ang.size():
		var reeled: bool = fi != null and fi.phase == "reel" and i == 0
		_fish_ang[i] += dt * (0.18 + i * 0.11 + 0.10 * sin(_t * 0.4 + i * 2.0)) * (4.0 if reeled else 1.0)
		var a := _fish_ang[i]
		var rr := 0.28 + i * 0.2
		fish.append(Vector4(HOLE.x + cos(a) * rr, HOLE.y + sin(a) * rr, a + PI / 2.0, 0.0 if fi != null and fi.phase == "reel" or not wet_now else 1.0))   # the others keep clear of a fight
	water_mat.set_shader_parameter("uFish", fish)
	for c in get_children():
		if c.has_meta("float"):
			c.position.y = sin(_t * 1.4 + float(c.get_meta("float"))) * 0.006 - 0.0
	if flames:
		flames.visible = lit
		sparks.emitting = lit
	if brazier_light:
		brazier_light.light_energy = (1.7 + sin(_t * 9.0) * 0.2 + sin(_t * 23.0) * 0.14) * NightSky.I2E if lit else 0.0
	if near_brazier():   # the brazier more than cancels the cold (1.0 simulate)
		n["body"] = minf(100.0, float(n.body) + (78.0 - float(n.body)) * 0.07 * dt + (0.55 + Fire.storm() * 0.9) * dt * 0.9)


func _sky_uniforms() -> void:
	if sky == null or not is_instance_valid(sky):
		for c in get_tree().current_scene.get_children():
			if c is NightSky:
				sky = c
	if sky:
		water_mat.set_shader_parameter("uMoon", sky.moon_dir)
		if sky.env:
			water_mat.set_shader_parameter("uSky", sky.env.fog_light_color.srgb_to_linear())
