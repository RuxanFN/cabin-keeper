class_name CrystalMine
extends Node3D
## Glimmer Hollow, the crystal mine above Birch Hill, and the yeti's den beside it (Christian, 2026-12-26). The lot is data/map_sites.json's
## "mine"; the models are blender/build_mine.py's. mountain_road.gd calls `build` in prepare_zone (a worker thread) and `open` in finish_zone.
## Up top: the headframe with its lift, the gem trader's shop, three cabins, the workbench, lanterns. The cavern hangs under the tower, SHAFT m
## down, one place with the rest of the world: E in the cage rides down the boarded shaft and out through the cavern's roof. It is drawn only
## while someone is on the way or down there, and then the keeper's camera has the cave's own dim air (`_air`) instead of the sky's.
## Here: placing it all, the lift, light and air, the shop and the bench. The veins are mining.gd, the bench's games gem_pad.gd, the people and
## the yeti mine_people.gd, the gems data/gem_data.gd.

const MODELS := {
	"tower": preload("res://assets/models/mine_tower.glb"), "cage": preload("res://assets/models/mine_cage.glb"),
	"shop": preload("res://assets/models/mine_shop.glb"), "caba": preload("res://assets/models/mine_caba.glb"),
	"cabb": preload("res://assets/models/mine_cabb.glb"), "works": preload("res://assets/models/mine_works.glb"),
	"cave": preload("res://assets/models/mine_cave.glb"), "den": preload("res://assets/models/mine_den.glb"),
}
const YARD := preload("res://assets/models/mine_yard.glb")
const YARD_GLOW := preload("res://assets/models/mine_yardglow.glb")   ## its lamp flame and brazier fire
const GEMS := preload("res://assets/models/mine_gems.glb")
const SOLID := preload("res://scripts/static_collision.gd")
const CLAY := preload("res://shaders/clay_vista.gdshader")
const GLOW := preload("res://shaders/village_glow.gdshader")
const CRYSTAL := preload("res://shaders/crystal.gdshader")
const WATER := preload("res://shaders/cave_water.gdshader")
const HOLE := preload("res://shaders/shaft_hole.gdshader")
const PRIORITY := -2         ## like the fishing village's (mountain_road.gd VISTA_PRIORITY)
const GROUND := 29.94        ## the levelled lot (build_road.py)
const DECK := 0.46           ## the tower's boards over it
const SHAFT := 27.3          ## m the lift goes down: the cavern's floor under the deck
const SKI_GEAR := Transform3D(Basis(Vector3.UP, 2.588), Vector3(-13.22, 1.15, 9.82))   ## in the cavern's wall, facing out of it (found by rays from the cage)
const CAGE := Vector2(-9.0, 4.0)   ## where the cage lands in the cavern's own space (build_mine.py CAGE, y turned)
const RIDE := 8.5            ## s down or up
const GATE := 0.9            ## s for the gate
const GATE_UP := 1.72
const REACH := 75.0          ## m from the lot's middle: past it a lent pick is back on its rack
const LAMP_LEVEL := 2.6

## What stands where, from the lot's middle: [key, x east, z south, turned (deg, 0 faces south)].
const PLACES := [["tower", -2.0, 14.0, 180.0], ["shop", 10.0, -16.0, 0.0], ["caba", -10.0, -22.0, 8.0], ["cabb", 21.0, 17.0, 205.0], ["caba", -23.5, -16.0, 38.0], ["den", -32.0, 7.0, 90.0]]
const GEAR := [["cartfull", 11.0, 7.0, 90.0], ["cart", 5.4, 7.0, 90.0], ["buffer", 18.2, 7.0, 270.0], ["heap", 14.0, 11.6, 20.0], ["timbers", -10.5, 17.5, 100.0], ["rack", -5.6, 8.4, 180.0],
	["bench", 17.0, -14.5, -12.0], ["barrow", 7.5, 3.6, 40.0], ["sign", 33.5, -5.4, 80.0], ["fire", -6.0, -5.5, 0.0], ["seat", -6.0, -3.3, 180.0], ["seat", -8.3, -5.9, 85.0], ["lunch", -3.7, -6.4, -60.0],
	["lamp", 32.0, 3.4, 270.0], ["lamp", 21.0, -8.0, 20.0], ["lamp", 2.6, -11.5, 20.0], ["lamp", 3.2, 10.6, 180.0], ["lamp", -13.5, 6.0, 120.0], ["lamp", -17.0, -10.0, 45.0], ["lamp", 14.0, 14.6, 200.0], ["lamp", -26.0, 1.5, 100.0]]
const TRACK := [0.6, 17.4, 7.0]   ## from x, to x, at z
const THIN := ["track", "lunch", "lamp", "sign"]   ## no box of their own (the posts get a slim one)

static var inst: CrystalMine

var props_at := {}
var tower: Node3D
var cage: Node3D
var cave := Node3D.new()     ## the cavern, its works, veins and people
var den: Node3D
var hatch := Transform3D()   ## where you stand at the trader's counter, facing it
var clerk := Transform3D()   ## where the trader stands
var mining: Mining
var ski_gear: SkiGear            ## the ski lift's gear, frozen into the wall
var people: MinePeople
var pads: GemBench
var _clay := {}
var _rooms: Array = []
var _lamps: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _embers: Array = []
var _hour := -1.0
var _t := 0.0
var _down := false           ## the cage is at the bottom
var _ride := {}              ## {t, down, off: the keeper in the cage}
var _gate: Node3D
var _wheel: Node3D
var _hole: MeshInstance3D
var _air: Environment
var _sun_mask := -1
var _far := 0.0


func _init() -> void:
	name = "CrystalMine"


static func crystal(col: Color, glow := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CRYSTAL
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("glow", glow * (1.0 - 0.6 * col.get_luminance()))   # the pale ones blew out to white
	return m


## One of GemData.DECOR, standing on its own foot at the origin, lit from inside.
static func trinket(key: String) -> Node3D:
	var root := Node3D.new()
	var src := GEMS.instantiate()
	var put := func(k: String, at: Transform3D, m: Material) -> void:
		var g := src.get_node(k).duplicate() as MeshInstance3D
		g.transform = at
		if m:
			g.material_override = m
		root.add_child(g)
	var l := OmniLight3D.new()
	l.omni_range = 3.2
	l.light_energy = 0.4
	l.light_specular = 0.2
	l.position.y = 0.4
	match key:
		"Crystal_lamp":
			put.call("NightLampClay", Transform3D(), null)
			put.call("LampHeart", Transform3D(), crystal(Color("eab23c"), 0.45))
			l.light_color = Color(1.0, 0.76, 0.42)
		"Crystal_geode":
			var up := Transform3D(Basis(Vector3.RIGHT, -0.95).scaled(Vector3.ONE * 1.6), Vector3(0, 0.075, 0))   # leaning back on its round side, its hollow to the room
			put.call("HalfClay", up, null)
			put.call("GeodeHeart", up, crystal(Color("9a62d8"), 0.3))
			l.light_color = Color(0.78, 0.60, 1.0)
			l.light_energy = 0.2
		"Crystal_cluster":
			for j in 4:
				put.call("Vein1_%d" % j, Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Vector3.ZERO), crystal(Color("3f86d0"), 0.22))
			l.light_color = Color(0.60, 0.82, 1.0)
	src.free()
	root.add_child(l)
	return root


## Is a world point down in the mine, or in the yeti's den? (The wind, the snowfall and the footsteps ask.)
static func deep(at: Vector3) -> bool:
	if inst == null or not is_instance_valid(inst) or not inst.is_inside_tree():
		return false
	var p := inst.to_local(at)
	return p.y < -6.0 and p.length() < 80.0 or (p - inst.den.position).length() < 5.4


# ---------------------------------------------------------------- building it (off the tree); this node sits at the lot's middle, on its ground

func build(at: Dictionary) -> void:
	props_at = at
	var c := MapSites.at("mine")
	position = Vector3(c.x, GROUND, c.y)
	var n := 0
	for P in PLACES:
		var m := _put(P[0], _xf(P), self, n, P[0] == "den")
		n += 1
		match P[0]:
			"tower": tower = m
			"den":
				den = m
				m.position.y = 0.07   # its trodden floor over the snow of the lot
				_col(m, "DenCol")
			"shop":
				hatch = m.transform * (m.find_child("Counter_0", true, false) as Node3D).transform
				clerk = m.transform * (m.find_child("Clerk_0", true, false) as Node3D).transform
	_yard()
	cage = _put("cage", Transform3D(tower.basis, tower.transform * Vector3(0, DECK, 0)), self, 9, true)
	_gate = cage.find_child("NoColGate", true, false)
	_gate.set_meta("shut", _gate.position)
	_wheel = tower.find_child("NoColWheel", true, false)
	_hole = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.orientation = PlaneMesh.FACE_Y
	disc.size = Vector2(2.7, 2.7)
	_hole.mesh = disc
	var hm := ShaderMaterial.new()
	hm.shader = HOLE
	hm.render_priority = PRIORITY - 1
	_hole.material_override = hm
	_hole.position = tower.transform * Vector3(0, 0.12, 0)
	_hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hole)
	# the cavern, its cage landing right under the tower's
	cave.name = "Cave"
	cave.transform = Transform3D(tower.basis, cage.position + Vector3.DOWN * SHAFT - tower.basis * Vector3(CAGE.x, 0, CAGE.y))
	add_child(cave)
	var rock := _put("cave", Transform3D(), cave, 0)
	_col(rock, "RockCol")
	var water := rock.find_child("NoColWater", true, false) as MeshInstance3D
	var wm := ShaderMaterial.new()
	wm.shader = WATER
	water.material_override = wm
	var works := _put("works", Transform3D(), cave, 0, true)
	var gems := GEMS.instantiate()
	var marks := func(k: String) -> Array: return works.find_children(k + "_*", "Node3D", true, false).map(func(e): return (e as Node3D).transform)
	var big: Array = marks.call("Great")
	var hues := [Color("9a62d8"), Color("5aa8e0"), Color("d870b8"), Color("6cc6d8"), Color("eab23c"), Color("7a6ae0")]
	for i in big.size():
		var g := gems.get_node("Great%d" % [0, 0, 1, 2, 1, 2][i % 6]).duplicate() as MeshInstance3D
		g.transform = (big[i] as Transform3D).scaled_local(Vector3.ONE * [1.0, 0.8, 1.0, 1.3, 0.75, 1.3][i % 6])
		g.material_override = crystal(hues[i % 6], 0.7)
		cave.add_child(g)
		_hull(g)
		var l := _light(g, Vector3(0, 1.8, 0.6), 2.6, 15.0, true)
		l.light_color = (hues[i % 6] as Color).lerp(Color.WHITE, 0.2)
	mining = Mining.new(self)
	cave.add_child(mining)
	mining.setup(marks.call("Vein"), gems)
	ski_gear = SkiGear.new(self)
	ski_gear.transform = SKI_GEAR
	cave.add_child(ski_gear)
	_dress(ski_gear, 0)
	gems.free()
	people = MinePeople.new(self, marks.call("Digger")[0], marks.call("Rest")[0])
	add_child(people)
	cave.visible = false


static func _xf(P: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(P[3])), Vector3(P[1], 0, P[2]))


func _put(key: String, xf: Transform3D, on: Node3D, n: int, always := false) -> Node3D:
	var m := (MODELS[key] as PackedScene).instantiate() as Node3D
	m.transform = xf
	on.add_child(m)
	_dress(m, n)
	for e in m.find_children("Lamp_*", "Node3D", true, false):
		_light(e, Vector3.ZERO, 2.8 if always else 1.5, 11.0 if always else 8.0, always)
	return m


func _yard() -> void:
	var gear := YARD.instantiate()
	var shine := YARD_GLOW.instantiate()
	var set_down := func(key: String, xf: Transform3D) -> void:
		var g := gear.find_child("NoColGear_" + key, true, false).duplicate() as MeshInstance3D
		g.transform = xf
		add_child(g)
		_dress(g, 0)
		if key in ["lamp", "fire"]:
			var lit := shine.get_node("NoColGlow_" + key).duplicate() as MeshInstance3D
			g.add_child(lit)
			_dress(lit, 0)
		if key not in THIN:
			SOLID._box(g)
		elif key in ["lamp", "sign"]:
			_post(xf.origin)
		if key == "lamp":
			_light(self, xf * Vector3(0, 2.25, 0.42), 1.5, 7.5)
		elif key == "bench":   # under its green shade
			_light(self, xf * Vector3(-0.70, 1.36, 0.05), 1.0, 3.5)
		elif key == "fire":
			_embers.back()[1] = _light(self, xf * Vector3(0, 1.0, 0), 0.0, 9.0)
	for P in GEAR:
		set_down.call(P[0], _xf(P))
	var x: float = TRACK[0]
	while x <= TRACK[1]:
		set_down.call("track", _xf(["track", x, TRACK[2], 90.0]))
		x += 2.0
	gear.free()
	shine.free()


func _post(at: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.10
	s.height = 2.4
	cs.shape = s
	b.position = at + Vector3.UP * 1.2
	b.add_child(cs)
	add_child(b)


## A rock's own plain collider mesh: walked on, never drawn.
func _col(m: Node3D, key: String) -> void:
	var mi := m.find_child(key, true, false) as MeshInstance3D
	SOLID._body(mi, SOLID._shape(mi.mesh, "tri"))
	mi.visible = false


func _hull(mi: MeshInstance3D) -> void:
	SOLID._body(mi, SOLID._shape(mi.mesh, "simple"))


## Our materials in place of the models': fishing_village.gd's way.
func _dress(root: Node, n: int) -> void:
	var mis: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		mis.append(root)
	var room: ShaderMaterial
	for mi: MeshInstance3D in mis:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var m: ShaderMaterial
			if src.resource_name == "VillageRoom":
				if room == null:
					room = _glow_mat(Color.WHITE)
					_rooms.append([room, [23.0, 21.5, 24.0, 22.5, 25.0][n % 5]])
				m = room
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif src.resource_name in ["VillageLamp", "VillageEmber"]:
				m = _glow_mat(src.emission)
				if src.resource_name == "VillageLamp":
					_lamps.append(m)
				else:
					_embers.append([m, null])
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				m = _clay.get(src)
				if m == null:
					m = ShaderMaterial.new()
					m.shader = CLAY
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
					m.set_shader_parameter("normal_tex", src.normal_texture)
					m.set_shader_parameter("rough", src.roughness)
					m.render_priority = PRIORITY
					_clay[src] = m
			mi.set_surface_override_material(i, m)


func _glow_mat(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("level", LAMP_LEVEL)
	m.render_priority = PRIORITY
	return m


## `always`: down the mine, lit day and night.
func _light(on: Node3D, at: Vector3, energy: float, reach: float, always := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.70, 0.40)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.6
	l.light_energy = energy
	l.distance_fade_enabled = true
	l.distance_fade_begin = PerfTune.FAR
	l.distance_fade_length = PerfTune.FAR
	l.set_meta("full", energy)
	on.add_child(l)
	if energy > 0.0 and not always:
		_lights.append(l)
	return l


# ---------------------------------------------------------------- once it is in the tree

func open() -> void:
	inst = self
	var use := func(on: Node3D, at: Vector3, r: float, pick: float, label: Callable, act: Callable) -> Usable:
		var u := Usable.new()
		u.position = at
		u.radius = r
		u.pick_radius = pick
		u.label = label
		u.used.connect(act)
		on.add_child(u)
		return u
	var spot := func(key: String) -> Transform3D: return _xf(GEAR.filter(func(P): return P[0] == key)[0])
	use.call(self, hatch.origin + Vector3.UP * 1.1 - hatch.basis.z.normalized() * 0.75, 2.4, 0.9, func(): return "E: Gems & Geodes", func(_p): open_shop())
	use.call(self, spot.call("rack") * Vector3(0, 0.9, 0.1), 2.3, 0.8, func(): return "E: put the pick back" if GameState.g.get("hasPick") else "E: borrow a pick", func(_p): _rack())
	use.call(self, spot.call("bench") * Vector3(0, 1.0, 0.1), 2.3, 0.9, func(): return "" if pads.active() else _bench_label(), func(_p): _bench())
	var lift: Usable = use.call(cage, Vector3(0, 1.25, 0), 1.35, 3.0, _lift_label, func(p): ride(p))
	lift.priority = 1
	pads = GemBench.new()
	pads.where = to_global(spot.call("bench").origin)
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(pads)
	add_child(layer)
	for P in GEAR:
		if P[0] == "fire":
			var puffs := ChimneySmoke.make_puffs(4.0, 3.0, 0.4, 0.5)
			puffs.position = _xf(P) * Vector3(0, 1.0, 0)
			add_child(puffs)
	people.open()
	_gate.position = _gate.get_meta("shut") + Vector3.UP * GATE_UP


func _exit_tree() -> void:
	_breathe(null, 0.0)
	if inst == self:
		inst = null


func is_down() -> bool:
	return _down and _ride.is_empty()


func _keeper() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _process(dt: float) -> void:
	_t += dt
	var h := NightClock.sky_hour()
	if absf(h - _hour) > 0.02:
		_hour = h
		_by_hour(h)
	for e in _embers:
		var f := 1.0 + 0.16 * sin(_t * 7.3) + 0.1 * sin(_t * 17.1)
		e[0].set_shader_parameter("level", 2.2 * f)
		if e[1]:
			e[1].light_energy = 1.9 * f
	var p := _keeper()
	if p == null:
		return
	var at := to_local(p.global_position)
	if GameState.g.get("hasPick", false) and at.length() > REACH:
		_return_pick(true)
	if _down and _ride.is_empty() and not _below(at):   # carried off some other way (a new morning, Unstuck): the cage comes back up by itself
		_down = false
		_set_cage(0.0)
		_gate.position = _gate.get_meta("shut") + Vector3.UP * GATE_UP
	cave.visible = _down or not _ride.is_empty()
	_breathe(p, -at.y if cave.visible else 0.0)   # the inn and the town lie lower than the lot too


## Is `at` (from the lot's middle) under the lot, and not just somewhere lower down the mountain?
static func _below(at: Vector3) -> bool:
	return at.y < -4.0 and at.length() < 80.0


func _physics_process(dt: float) -> void:
	if not _ride.is_empty():
		_tick_ride(dt)


# ---------------------------------------------------------------- the lift

func _lift_label() -> String:
	var p := _keeper()
	if not _ride.is_empty() or p == null or p.seated:
		return ""
	return "E: ride up and out" if _down else "E: ride the lift down"


func _set_cage(k: float) -> void:
	cage.position = tower.transform * Vector3(0, DECK - SHAFT * k, 0)


func ride(p: Node3D) -> void:
	if not _ride.is_empty() or p.seated:
		return
	var off := cage.global_transform.affine_inverse() * p.global_position
	off = Vector3(clampf(off.x, -0.45, 0.45), 0.06, clampf(off.z, -0.45, 0.45))
	_ride = {"t": 0.0, "down": not _down, "off": off, "p": p, "thud": false}
	cave.visible = true
	p.sit(cage.global_transform * off, p.rotation.y, p.eye_now)
	Sfx.play("rattle", null, 0.6, 0.8)
	Sfx.play("creak", null, 0.6, 0.8)


func _tick_ride(dt: float) -> void:
	_ride.t += dt
	var t: float = _ride.t
	var p: Node3D = _ride.p
	var shut := smoothstep(0.0, GATE, t) - smoothstep(GATE + RIDE, GATE * 2.0 + RIDE, t)
	_gate.position = _gate.get_meta("shut") + Vector3.UP * GATE_UP * (1.0 - shut)
	var k := smoothstep(0.0, 1.0, clampf((t - GATE) / RIDE, 0.0, 1.0))
	var was := cage.position.y
	_set_cage(k if _ride.down else 1.0 - k)
	var v := (cage.position.y - was) / maxf(dt, 0.001)
	_wheel.rotate_x(v * dt / 0.85)
	if absf(v) > 0.05:
		Sfx.hold("roll", 0.25 + 0.10 * absf(v), 0.55 + absf(v) * 0.05)
	if not is_instance_valid(p) or not p.seated or cage.global_position.distance_to(p.global_position) > 4.0:   # got up some other way
		_land(p, false)
		return
	var shake := 0.004 * absf(v)
	p.global_position = cage.global_transform * (_ride.off as Vector3) + Vector3(sin(t * 31.0), 0, sin(t * 27.0)) * shake
	if k >= 1.0 and not _ride.thud:
		_ride.thud = true
		Sfx.play("thud", null, 0.8, 0.7)
		Sfx.play("rattle", null, 0.5, 0.9)
	if t >= GATE * 2.0 + RIDE:
		_land(p, true)


func _land(p: Node3D, ok: bool) -> void:
	_down = _ride.down if ok else is_instance_valid(p) and _below(to_local(p.global_position))
	_set_cage(1.0 if _down else 0.0)
	_gate.position = _gate.get_meta("shut") + Vector3.UP * GATE_UP
	var off: Vector3 = _ride.off
	_ride = {}
	if ok:
		p.stand(cage.global_transform * off)
		p.trail.clear()   # Unstuck must not walk back up through the rock
	if _down and not GameState.g.get("mineTold"):
		GameState.g["mineTold"] = true
		get_tree().call_group("hud", "note", "Glimmer Hollow. Every crystal's colour tells you its gem. Aim your pick at the glint and let go on the tick." if GameState.g.get("hasPick") else "Glimmer Hollow. The crystals want a pick, and the rack is up by the tower.")


# ---------------------------------------------------------------- light and air

## The keeper's camera `down` m under the lot: past the first boards the sky's light goes out and the cave's own dim air takes over.
func _breathe(p: Node3D, down: float) -> void:
	var cam: Camera3D = p.cam if p else null
	var sky := get_tree().get_first_node_in_group("night_sky") if is_inside_tree() else null
	if down < 2.0 or cam == null:
		if _sun_mask >= 0:
			if sky and sky.sun:
				sky.sun.light_cull_mask = _sun_mask
			_sun_mask = -1
			if cam:
				cam.environment = null
				cam.far = _far
		return
	if _sun_mask < 0:
		if sky and sky.sun:
			_sun_mask = sky.sun.light_cull_mask
			sky.sun.light_cull_mask = 0
		else:
			_sun_mask = 0
		_far = cam.far
		cam.far = 95.0
		if _air == null:
			_air = (sky.env if sky else Environment.new()).duplicate()
			_air.background_mode = Environment.BG_COLOR
			_air.background_color = Color(0.004, 0.004, 0.010)
			_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_air.ambient_light_color = Color(0.42, 0.44, 0.72)
			_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			_air.volumetric_fog_enabled = false
			_air.fog_enabled = false
		cam.environment = _air
	_air.ambient_light_energy = lerpf(0.9, 0.6, smoothstep(2.0, 9.0, down))


## Lamps from dusk to morning; the rooms warm by evening and dark once their people are in bed. (Down below they never go out.)
func _by_hour(h: float) -> void:
	var dusk := smoothstep(15.0, 18.0, h) * (1.0 - smoothstep(30.0, 31.5, h)) + 1.0 - smoothstep(6.5, 8.0, h)
	for m in _lamps:
		m.set_shader_parameter("level", lerpf(1.3, LAMP_LEVEL, dusk))
	for l in _lights:
		l.light_energy = float(l.get_meta("full")) * dusk
		l.visible = dusk > 0.01
	for r in _rooms:
		var up := 1.0 - smoothstep(r[1], r[1] + 0.4, h)
		r[0].set_shader_parameter("level", lerpf(0.4, 1.25, dusk) * lerpf(0.10, 1.0, up))


# ---------------------------------------------------------------- the rack, the shop, the bench

func _rack() -> void:
	if GameState.g.get("hasPick", false):
		_return_pick(false)
		return
	GameState.g["hasPick"] = true
	GameState.n["sel"] = "pick"
	GameState.n["handsFree"] = false
	Sfx.play("pickup")
	get_tree().call_group("hud", "note", "A pick off the rack, yours while you're here. The lift is just behind it.")


func _return_pick(left: bool) -> void:
	GameState.g["hasPick"] = false
	if GameState.n.get("sel") == "pick":
		GameState.n["sel"] = null
	Sfx.play("thock")
	if left:
		get_tree().call_group("hud", "note", "You leave the borrowed pick on its rack on your way out.")


func open_shop() -> void:
	var bag := GemData.bag()
	var items: Array = []
	if bag.size() > 0:
		items.append({"id": "sell", "name": "Sell your %d stone%s for %d coins" % [bag.size(), "" if bag.size() == 1 else "s", GemData.worth()], "price": 0, "does": sell})
	items.append({"id": "geode", "name": "A geode to crack yourself", "price": 7, "does": func():
		GameState.g["geodes"] = int(GameState.g.get("geodes", 0)) + 1
		GameState.save_game()
		Sfx.play("pickup")
		get_tree().call_group("hud", "note", "A geode, whole and heavy. The bench outside has a vise.")})
	for k in GemData.DECOR:
		if not GameState.g.get("crystalDecor", {}).get(k, false):
			var D: Dictionary = GemData.DECOR[k]
			var takes: Array = []
			if D.stones:
				takes.append("%d cut gems" % D.stones)
			if D.geodes:
				takes.append("a geode")
			items.append({"id": k, "name": "%s (%s)" % [D.name, " and ".join(takes)], "price": D.price, "does": _set_stones.bind(k)})
	get_tree().call_group("hud", "open_shop", "Gems & Geodes", items)


## The shop has taken the coins by now (hud.gd _buy); they come back if you're short of stones.
func _set_stones(key: String) -> void:
	var no := GemData.short_of(key)
	if no != "":
		GameState.g.coins += int(GemData.DECOR[key].price)
		get_tree().call_group("hud", "note", no)
		return
	GemData.make(key)
	GameState.save_game()
	Sfx.play("gift")
	get_tree().call_group("decor", "show_crystals")
	get_tree().call_group("hud", "note", "Beryl sends %s down to the inn. Pick it up and put it where you like." % GemData.DECOR[key].word)


func sell() -> void:
	var n := GemData.bag().size()
	var c := GemData.worth()
	GemData.bag().clear()
	GameState.g.coins += c
	GameState.g["earned"] = int(GameState.g.get("earned", 0)) + c
	GemData.book().sold = int(GemData.book().sold) + n
	GameState.save_game()
	Sfx.play("coins")
	get_tree().call_group("hud", "note", "Sold %d stone%s for %d coins." % [n, "" if n == 1 else "s", c])


func _bench_label() -> String:
	if int(GameState.g.get("geodes", 0)) > 0:
		return "E: crack a geode (%d)" % int(GameState.g.geodes)
	var i := GemData.next_rough()
	return "E: cut your %s" % String(GemData.TYPES[GemData.bag()[i].k].name).to_lower() if i >= 0 else "The workbench: bring a rough stone or a geode"


func _bench() -> void:
	if int(GameState.g.get("geodes", 0)) > 0:
		var k := GemData.roll(mining._rng, 1.0)
		pads.open(GemPad.new("crack", GemData.TYPES[k].col), Vector3.ZERO, _cracked.bind(k))
		return
	var i := GemData.next_rough()
	if i >= 0:
		var k: String = GemData.bag()[i].k
		pads.open(GemPad.new("cut", GemData.TYPES[k].col), Vector3.ZERO, _cut.bind(k))


func _cracked(pad: GemPad, k: String) -> void:
	GameState.g["geodes"] = int(GameState.g.get("geodes", 0)) - 1
	var q: String = pad.result().q
	if q == "plain":   # half of it went to dust
		k = "quartz"
	var first := GemData.find(k)
	if q == "perfect":
		GemData.find(k)
	GameState.save_game()
	var T: Dictionary = GemData.TYPES[k]
	get_tree().call_group("hud", "note", ("It opens clean: two rough stones, %s!" % T.name.to_lower() if q == "perfect" else "Inside: %s, rough." % T.word) + (" New in your collection." if first else ""))


func _cut(pad: GemPad, k: String) -> void:
	var i := GemData.bag().find_custom(func(s): return s.k == k and s.q == "")
	if i < 0:
		return
	GemData.cut(i, pad.result().q)
	GameState.save_game()
	var s: Dictionary = GemData.bag()[i]
	get_tree().call_group("hud", "note", "%s, %s. Worth %d coins." % [GemData.TYPES[k].name, GemData.CUT_WORD[s.q], GemData.value(s)])
