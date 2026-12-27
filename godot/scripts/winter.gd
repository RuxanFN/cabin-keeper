class_name Winter
extends Node3D
## The winter gets on (2.0): `amount()` goes from 0 on night 1 to 1 on the solstice (night 21) and stays there. The snow lies deeper
## on the roofs, the sills, the fence and the banks (SnowDress), the icicles grow, and every third night the inn puts something
## out for the solstice (STAGES, models: solstice.glb, blender/build_solstice.py). Only the look: no slower walking, no chores.
## The deeper snow and longer ice are grown over the cabin's own surfaces, so its model stays as it is. Added under the Inn.

const SOLSTICE := 21
const MODEL := preload("res://assets/models/solstice.glb")
const ROOF := 0.24        ## m of snow the last night has over the first
const PORCH := 0.16
const RAIL := 0.05
const ICICLE := 0.8       ## and how much longer the icicles are
const STAGES := [         ## [night, note, [[model, at, yaw, scale, stands on the snow]]]
	[3, "Two ice lanterns are lit by the gate. Ada froze hers in a bucket.", [["icelantern", Vector3(1.28, 0, 11.75), 0.4, 1.0, true], ["icelantern", Vector3(3.72, 0, 11.75), 2.1, 1.05, true]]],
	[6, "The oat sheaf is up in the yard. That one is for the birds.", [["sheaf", Vector3(5.0, 0, 6.5), -0.8, 1.0, true]]],
	[9, "The spruce garlands hang along the porch.", [["garland", Vector3(-2.83, 2.3, 5.29), 0.0, 1.0, false], ["garland", Vector3(0.0, 2.3, 5.29), 0.0, 1.0, false], ["garland", Vector3(2.84, 2.3, 5.29), 0.0, 1.0, false]]],
	[12, "Straw stars hang in the windows.", [["strawstar", Vector3(-1.7, 2.02, 2.9), 0.0, 1.0, false], ["strawstar", Vector3(-3.92, 2.02, 0.3), PI / 2, 1.0, false], ["strawstar", Vector3(3.92, 1.92, -1.9), PI / 2, 0.9, false]]],
	[15, "The candle arches are lit on the sills.", [["candlearch", Vector3(-1.7, 1.02, 2.87), PI, 1.0, false], ["candlearch", Vector3(3.88, 1.12, -1.9), -PI / 2, 0.9, false]]],
	[18, "Ice lanterns are lit all the way up the path.", [["icelantern", Vector3(0.75, 0, 9.55), 1.0, 0.95, true], ["icelantern", Vector3(4.0, 0, 9.0), 3.0, 1.0, true], ["icelantern", Vector3(0.75, 0, 7.9), 5.0, 1.0, true], ["icelantern", Vector3(4.0, 0, 6.1), 0.2, 0.95, true]]],
	[21, "The star is up on the roof. It is the longest night.", [["star", Vector3(-2.3, 4.62, 0.0), 0.0, 1.25, false]]],
]

var night := -1
var _inn: Node3D
var _grown: Array[Node3D] = []   ## the grown snow and ice, made again when the night changes
var _sills := {}                 ## window snow -> its own scale
var _out: Array[Node3D] = []     ## one per stage
var _t := 0.0
var _melt := 3.0   ## s to the next time the lanterns' hollows are pressed again, before the snow fills them


static func amount(of := -1) -> float:
	var n: int = of if of > 0 else int(GameState.g.get("night", 1))
	return clampf((n - 1.0) / (SOLSTICE - 1.0), 0.0, 1.0)


func _init(inn: Node3D) -> void:
	_inn = inn
	name = "Winter"
	add_to_group("winter")


func _ready() -> void:
	var lib := MODEL.instantiate()
	for s in STAGES:
		var set_ := Node3D.new()
		set_.name = "Night%d" % s[0]
		add_child(set_)
		_out.append(set_)
		for p in s[2]:
			var n := lib.find_child("Sol_" + p[0], true, false).duplicate() as MeshInstance3D
			n.name = p[0].capitalize()
			n.transform = Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * p[3]), p[1])
			set_.add_child(n)
			n.owner = null
			if p[4]:
				OutsideProps.settle(n, 0.03)
			_light(n, p[0], s[0])
	lib.free()
	for m in _out[0].get_child(0).mesh.get_surface_count():   # the candle shines through its ice, and through the spruce
		var mat := _out[0].get_child(0).mesh.surface_get_material(m) as StandardMaterial3D
		if mat.resource_name == "SolIce":
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.62, 0.28)
			mat.emission_energy_multiplier = 0.2
	for m in _out[2].get_child(0).mesh.get_surface_count():   # under the eave the moon never finds the garlands
		var mat := _out[2].get_child(0).mesh.surface_get_material(m) as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.10 if mat.resource_name == "OutSnow" else 0.22
	refresh()


## Real light only where it falls on snow you walk past: the pair at the gate, and the star.
func _light(n: Node3D, kind: String, stage: int) -> void:
	if not (kind == "star" or kind == "icelantern" and stage == 3):
		return
	var l := OmniLight3D.new()
	l.light_color = Color("FFB765")
	l.omni_range = 6.0 if kind == "star" else 2.6
	l.omni_attenuation = 1.6
	l.light_energy = (2.0 if kind == "star" else 0.7) * NightSky.I2E
	l.position = Vector3(0, 1.1, 0.5) if kind == "star" else Vector3(0, 0.55, 0)   # above its rim, or the snow on it burns out
	if kind == "icelantern":
		l.set_meta("flicker", l.light_energy)
		l.add_to_group("flicker_light")
	n.add_child(l)


## The night may change with the inn standing (Good morning): look now and then.
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0
	_melt -= 1.0
	if _melt <= 0.0:
		_melt = 30.0
		hollows()
	if int(GameState.g.get("night", 1)) != night:
		_melt = 0.0
		var was := night
		refresh()
		for s in STAGES:
			if s[0] == night and was == night - 1:
				get_tree().call_group("hud", "note", s[1])


func refresh() -> void:
	night = int(GameState.g.get("night", 1))
	var k := amount()
	for i in STAGES.size():
		_out[i].visible = night >= STAGES[i][0]
	for n in _grown:
		n.queue_free()
	_grown.clear()
	for w in _inn.find_children("WinSnow*", "Node3D", true, false):
		if not _sills.has(w):
			_sills[w] = w.scale
		w.scale = _sills[w] * Vector3(1.0, 1.0 + 0.7 * k, 1.0 + 0.12 * k)
	if k <= 0.0:
		return
	for part in [["Cabin_shell", ROOF], ["Cabin_porch", PORCH]]:
		for mi in InnDress.meshes(_inn.find_child(part[0], true, false)):
			for s in mi.mesh.get_surface_count():
				match InnDress.mat_name(mi, s):
					"Snow":
						_grow(mi, s, deeper.bind(float(part[1]) * k))
					"Ice":
						_grow(mi, s, longer.bind(ICICLE * k))
	var fence := _inn.get_node_or_null("YardFence")
	if fence:
		for mi in fence.find_children("*", "MeshInstance3D", true, false):
			if mi.material_override and mi.material_override.resource_name == "FenceSnow" or mi.has_meta("fence_snow"):
				mi.set_meta("fence_snow", true)   # SnowLook gives it another material
				_grow(mi, 0, deeper.bind(RAIL * k, -0.6))
	get_tree().call_group("icicle_drips", "again")


## The ice lanterns that are out. They stand 3 cm in the snow.
func _lanterns() -> Array:
	var out := []
	for i in STAGES.size():
		if _out[i].visible:
			for j in STAGES[i][2].size():
				if STAGES[i][2][j][0] == "icelantern":
					out.append(_out[i].get_child(j))
	return out


## Each lit lantern melts a small hollow round its foot.
func hollows() -> void:
	if SnowTrails.inst:
		for n: Node3D in _lanterns():
			SnowTrails.inst._dent(n.global_position.x, n.global_position.z, 0.3, 0.3, 1.0, 0.0, 0.028)


func _grow(mi: MeshInstance3D, surface: int, how: Callable) -> void:
	var arrays := mi.mesh.surface_get_arrays(surface)
	how.call(arrays)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var o := MeshInstance3D.new()
	o.name = "Grown_%s_%d" % [mi.name, surface]
	o.mesh = m
	var own := mi.material_override if mi.material_override else mi.get_surface_override_material(surface)
	m.surface_set_material(0, mi.mesh.surface_get_material(surface))
	if own:
		o.set_surface_override_material(0, own)   # SnowLook has been round already
	o.layers = mi.layers
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # what it grew on casts one
	add_child(o)
	o.global_transform = mi.global_transform
	_grown.append(o)


## Vertices that share a place, as one id each: the model splits them where its shading breaks, and moved apart they tear.
static func _weld(vs: PackedVector3Array) -> PackedInt32Array:
	var at := {}
	var ids := PackedInt32Array()
	ids.resize(vs.size())
	for i in vs.size():
		ids[i] = at.get_or_add(Vector3i((vs[i] * 2000.0).round()), at.size())
	return ids


## Snow `h` deeper: what faces up rises, the edges round out a little. `from`: how far down the sides rise with it (a post's cap
## is a few big faces, and rises whole).
static func deeper(arrays: Array, h: float, from := 0.0) -> void:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var ids := _weld(vs)
	var sum := {}
	for i in vs.size():
		sum[ids[i]] = sum.get(ids[i], Vector3.ZERO) + ns[i]
	for i in vs.size():
		var n: Vector3 = (sum[ids[i]] as Vector3).normalized()
		var lump := 0.8 + 0.4 * Drifts.g_noise(vs[i].x * 1.3 + 9.0, vs[i].z * 1.3)
		vs[i] += Vector3(n.x * 0.3, smoothstep(from, from + 0.6, n.y), n.z * 0.3) * h * lump
	arrays[Mesh.ARRAY_VERTEX] = vs


## Icicles longer by the share `k`, and stouter: each hangs from its own top.
static func longer(arrays: Array, k: float) -> void:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids := _weld(vs)
	var up := {}   # id -> the id it hangs with (union-find over the triangles)
	var find := func(a: int) -> int:
		while up.get(a, a) != a:
			a = up[a]
		return a
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var a: int = find.call(ids[ix[t]])
		for q in [1, 2]:
			var b: int = find.call(ids[ix[t + q]])
			if a != b:
				up[b] = a
	var box := {}
	for i in vs.size():
		var r: int = find.call(ids[i])
		box[r] = (box[r] as AABB).expand(vs[i]) if box.has(r) else AABB(vs[i], Vector3.ZERO)
	for i in vs.size():
		var b: AABB = box[find.call(ids[i])]
		var c := b.get_center()
		var wide := 1.0 + 0.3 * k if maxf(b.size.x, b.size.z) < 0.2 else 1.0   # a row joined at the root only grows down
		vs[i] = Vector3(c.x + (vs[i].x - c.x) * wide, b.end.y - (b.end.y - vs[i].y) * (1.0 + k), c.z + (vs[i].z - c.z) * wide)
	arrays[Mesh.ARRAY_VERTEX] = vs


## For IcicleDrips: the grown icicles, whose tips it should drip from.
func ice() -> Array:
	return _grown.filter(func(o): return InnDress.mat_name(o, 0) == "Ice")


## `--inn --check`: "" or why. Every stage by its night, and the snow and ice of the solstice against the first night's.
func check() -> String:
	var keep: int = GameState.g.night
	var why := ""
	for n in [1, 2, 3, 20, 21, 40]:
		GameState.g.night = n
		refresh()
		var shown := _out.filter(func(o): return o.visible).size()
		var want := STAGES.filter(func(s): return n >= s[0]).size()
		if shown != want:
			why = "night %d shows %d of the solstice things, not %d" % [n, shown, want]
		if (n == 1) != _grown.is_empty():
			why = "night %d has %d pieces of grown snow" % [n, _grown.size()]
	if why == "" and ice().size() < 2:
		why = "%d of the cabin's two rows of icicles grew" % ice().size()
	if why == "":
		for o in _grown:
			var from := AABB()
			var nm := String(o.name)
			for mi in InnDress.meshes(_inn.find_child(nm.get_slice("Grown_", 1).rsplit("_", true, 1)[0], true, false)) if nm.contains("Cabin") else []:
				from = AABB()
				for v in mi.mesh.surface_get_arrays(int(nm.rsplit("_", true, 1)[1]))[Mesh.ARRAY_VERTEX]:
					from = from.expand(v) if from.size != Vector3.ZERO or from.position != Vector3.ZERO else AABB(v, Vector3(0.0001, 0, 0))
				var now: AABB = o.mesh.get_aabb()
				if now.end.y < from.end.y + 0.08 and now.position.y > from.position.y - 0.08:
					why = "%s is no deeper than on the first night" % nm
	GameState.g.night = 21
	refresh()
	hollows()
	for n: Node3D in _lanterns():
		var d := SnowTrails.inst.depth_at(n.global_position.x, n.global_position.z)
		if d > -0.02 or d < -0.03:
			why = "the lantern at %s stands in a hollow %.3f deep" % [_inn.to_local(n.global_position), d]
	for i in _out.size():
		for m in _out[i].get_children():
			var p: Vector3 = _inn.to_local(m.global_position)
			if STAGES[i][2].any(func(q): return q[4] and q[1].x == p.x and q[1].z == p.z) and absf(p.y) > 0.6:
				why = "%s of night %d stands at %s" % [m.name, STAGES[i][0], p]
	GameState.g.night = keep
	refresh()
	return why
