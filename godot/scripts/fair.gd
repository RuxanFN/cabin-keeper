class_name Fair
## What the carnival (carnival.gd) and the balloon field (balloon_field.gd) share: their clay's materials, their lamps by the hour, and
## the pieces of a glb set down one by one.

const CLAY := preload("res://shaders/clay_vista.gdshader")
const BULB := preload("res://shaders/fair_bulb.gdshader")
const PRIORITY := -2          ## after the night fog's quad, like the fishing village: seen from afar
const NIGHT := 1.9            ## the bulbs' level after dark
const DAY := 0.75
const OPEN := 9.0             ## sky hours the staff and the visitors are about: 9 AM...
const CLOSE := 24.0           ## ...to midnight

static var _clay := {}        ## a glb's own material -> ours
static var bulbs: ShaderMaterial
static var _shade: StandardMaterial3D


## Every surface under `root` in the valley's clay, its bulbs lit.
static func dress(root: Node) -> void:
	if bulbs == null:
		bulbs = ShaderMaterial.new()
		bulbs.shader = BULB
		bulbs.render_priority = PRIORITY
	var mis := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		mis.append(root)
	for mi: MeshInstance3D in mis:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			if src.resource_name == "FairBulb":
				mi.set_surface_override_material(i, bulbs)
				continue
			if not _clay.has(src):
				var m := ShaderMaterial.new()
				m.shader = CLAY
				m.set_shader_parameter("albedo_tex", src.albedo_texture)
				m.set_shader_parameter("normal_tex", src.normal_texture)
				m.set_shader_parameter("rough", src.roughness)
				m.render_priority = PRIORITY
				_clay[src] = m
			mi.set_surface_override_material(i, _clay[src])


## A copy of one node of a dressed glb, at its own origin.
static func piece(lib: Node, name: String) -> Node3D:
	var n := lib.get_node(name).duplicate() as Node3D
	n.transform = Transform3D.IDENTITY
	return n


## A shadow for everything under `n`: our clay draws with the see-through things (PRIORITY), and Godot gives those none, so each mesh gets a
## twin that is only its shadow.
static func cast(n: Node3D) -> void:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mis := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		mis.append(n)
	for mi: MeshInstance3D in mis:
		var twin := MeshInstance3D.new()
		twin.name = "Shade"
		twin.mesh = mi.mesh
		for i in mi.mesh.get_surface_count():
			twin.set_surface_override_material(i, _shade)
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_child(twin)


static func lamp(on: Node3D, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.72, 0.42)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.5
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = PerfTune.FAR
	l.distance_fade_length = PerfTune.FAR
	l.set_meta("full", energy)
	on.add_child(l)
	return l


## 0 by day, 1 after dark.
static func dusk(h: float) -> float:
	return smoothstep(15.0, 17.5, h) * (1.0 - smoothstep(30.0, 31.5, h)) + 1.0 - smoothstep(6.5, 8.0, h)


static func light(lamps: Array, h: float) -> void:
	var d := dusk(h)
	if bulbs:
		bulbs.set_shader_parameter("level", lerpf(DAY, NIGHT, d))
	for l: OmniLight3D in lamps:
		l.light_energy = float(l.get_meta("full")) * d
		l.visible = d > 0.01


## A solid box: `at` the middle of its bottom, turned `yaw`.
static func block(body: StaticBody3D, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at + Vector3.UP * size.y / 2.0
	c.rotation.y = yaw
	body.add_child(c)


static func hours() -> bool:
	var h := NightClock.sky_hour()
	return h >= OPEN and h < CLOSE


## Someone stands at `n` steps from the keeper: "" near, for prompts.
static func player(n: Node) -> CharacterBody3D:
	return n.get_tree().get_first_node_in_group("player") as CharacterBody3D


## High on the wheel or in a balloon the town is in view, wherever the car is parked: World keeps it shown meanwhile.
static func see_town(n: Node, on: bool) -> void:
	for w in n.get_tree().root.find_children("*", "World", true, false):
		if on and not w.keep_town:
			w.keep_town = true
			w.set_meta("fair", true)
		elif not on and w.has_meta("fair"):
			w.keep_town = false
			w.remove_meta("fair")


## Both places on their lots, off the tree (mountain_road.gd prepare_zone, on its worker thread, once the scenery's ground probe is read).
static func prepare(road: Node3D) -> void:
	for n: Node3D in [Carnival.new(), BalloonField.new()]:
		n.build(road.scatter.probe.height)
		road._draw_distances(n)
		road.add_child(n)


static func open(road: Node3D) -> void:
	road.get_node("Carnival").open()
	road.get_node("BalloonField").open()
	var args := OS.get_cmdline_user_args()
	if "--fair-shots" in args:
		var qa: Node = load("res://tools/qa_fair.gd").new()
		qa.dir = args[args.find("--fair-shots") + 1]
		road.add_child(qa)
