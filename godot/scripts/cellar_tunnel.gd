class_name CellarTunnel
extends Node3D
## The tunnel out of the secret cellar (Kevin, 2026-12-31; docs/superpowers/specs/2026-12-31-cellar-tunnel-design.md). A rail runs from the arch in the
## cellar's wall under the woods and out behind a frozen waterfall, and a cart stands on it that you pump by hand. A child of the Cellar, in the inn's space.
## It is one real place: you can walk it, ride it, and go home over the snow. The way is TunnelWay's. `outside()` builds what stands in the woods with the
## yard, on the loading thread, so its colliders are baked. Models: cabin-keeper/blender/build_clay_tunnel.py. Check: check_tunnel.gd.

const START := 3.6            ## m along: where the cart waits in the cellar's end of it
const END := 53.05            ## and where it stops, at the buffer behind the falls
const TOP_SPEED := 6.0
const CRAWL := 0.95           ## it never quite stops while you ride
const STROKE := 0.95          ## m/s a good stroke gives
const PULL := 0.30            ## how much of its weight the slope has: a gentle hill
const SEAT := Vector3(0, 0.415, 0.86)   ## your boots on the deck, from the cart's middle: the end you face away from
const EYE := 1.14
const LOOK := -0.26           ## how far down you look on the cart: the track ahead, and your hands at the bottom of a push
const BAR := Vector3(0, 1.20, 0.36)     ## your end of the lever, level
const LEVER := 1.14                     ## its pivot's height
const SWING := 0.42                     ## rad either way
const WHEEL := 0.155
const ARM_K := 0.92
const BAIL := 0.288           ## how high the lantern's handle is over its foot
const BEAM := 2.10            ## and the underside of the props' beams over the floor
const TRUNK_S := 55.5
const PHOTO_AT := Vector3(3.945, 2.06, 1.95)            ## on the wall beside your bed, over the fig
const LAMPS_AT := [Vector3(1.50, 0.0, 5.75), Vector3(3.30, 0.0, 5.75)]   ## either side of the path, before the porch
const THIN := AABB(Vector3(-50.1, 1.7, 5.0), Vector3(1.8, 3.3, 1.0))      ## the icicles that close the way round the falls

static var rocks: Node3D      ## what stands in the woods (`outside`)
static var ice_looks: Array = []   ## the falls' materials

var s := START
var speed := 0.0              ## m/s, the way you face
var way := 1.0                ## 1 out to the falls, -1 home
var aboard := false
var lever := 0.0              ## -1 your end up .. 1 down
var auto := 0.0               ## checks and shots: strokes a second in place of the keys
var strokes := 0
var cart: Node3D
const EARTH_TOP := -0.2   ## over the roof stones (-0.22), under the yard's snow (-0.06): higher, it lay black on the snow by the outhouses
var run: Node3D               ## the tunnel's own meshes and lamps, drawn only when somebody can see them
var trunk: Node3D
var photo: Node3D
var lamps: Array = []         ## Ada's ice lanterns on the porch
var _pump: Node3D
var _axles: Array = []
var _lid: Node3D
var _gift: Node3D
var _keeper: Node3D
var _sitter: KeeperBody
var _arms: Array = []
var _solid: CollisionShape3D
var _headlight: OmniLight3D
var _ice_light: OmniLight3D
var _lights: Array = []
var _shards: Array = []
var _dust: CPUParticles3D     ## rime sifting down before the falls
var _thin_wall: StaticBody3D
var _air: Environment
var _last := 0.0              ## which way the last stroke went
var _since := 9.0             ## s since it
var _clock := 0.0
var _look_t := 0.0
var _braked := false
var _ice_in := -1.0           ## s until the icicles come down


# ---------------------------------------------------------------- in the woods, with the yard

## The rocks and the ice, and the yard's snow opened where the tunnel comes up through it. Before the yard's colliders are made (mountain_inn.gd).
static func outside(yard: Node3D) -> void:
	_dig(yard)
	rocks = Node3D.new()
	ice_looks = []
	rocks.name = "TunnelRocks"
	var r := Cellar._piece("Falls_rocks", "clay_falls")
	var ice := Cellar._piece("Falls_ice", "clay_icefall")
	rocks.add_child(r)
	rocks.add_child(ice)
	var snow := StandardMaterial3D.new()   # the drifts round its foot are the yard's own snow (snow_look.gd)
	snow.resource_name = "OutSnow"
	(r.find_child("Drifts", true, false) as MeshInstance3D).mesh.surface_set_material(0, snow)
	for m: MeshInstance3D in InnDress.meshes(ice):
		m.material_override = _ice_look(m)
		ice_looks.append(m.material_override)
		if String(m.name).begins_with("Thin") or m.name == &"Fringe":   # nor do you bump your head on the small ones
			m.name = "NoCol" + String(m.name)   # they have a wall of their own, for they come down
	rocks.add_child(Cellar._piece("Falls_spring", "clay_spring"))
	for n in ["Spring", "SpringFringe"]:
		var m := rocks.find_child(n, true, false) as MeshInstance3D
		m.material_override = _ice_look(m)
	_river()
	yard.add_child(rocks)


## The pool, the little river and the tarn it ends in, all frozen (blender/build_tunnel_river.py).
static func _river() -> void:
	var r := (load("res://assets/models/tunnel_river.glb") as PackedScene).instantiate()
	r.name = "TunnelRiver"
	rocks.add_child(r)
	var ice := ShaderMaterial.new()
	ice.resource_name = "CreekIce"
	ice.shader = load("res://shaders/pond_ice.gdshader")
	ice.set_shader_parameter("uOpen", 0.0)
	ice.set_shader_parameter("uPond", Vector4(-53.0, 15.0, 30.0, 30.0))   # no shore in it: the banks lie over its edge
	(r.find_child("RiverIce", true, false) as MeshInstance3D).material_override = ice
	var lib := (load("res://assets/models/clay_pond.glb") as PackedScene).instantiate()
	for t in TunnelWay.river().things:
		var n := lib.find_child(t[0], true, false).duplicate() as Node3D
		n.transform = Transform3D(Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * t[5]), Vector3(t[1], t[2], t[3]))
		rocks.add_child(n)
	lib.free()


## Ice you can look into (shaders/ice_falls.gdshader), with the model's own baked maps.
static func _ice_look(m: MeshInstance3D) -> ShaderMaterial:
	var was := m.mesh.surface_get_material(0) as StandardMaterial3D
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ice_falls.gdshader")
	mat.set_shader_parameter("albedo_tex", was.albedo_texture)
	mat.set_shader_parameter("normal_tex", was.normal_texture)
	return mat


static func _dig(yard: Node3D) -> void:
	var mi := yard.find_child("Yard_terrain", true, false) as MeshInstance3D
	if mi == null:
		return
	var holes: Array[Rect2] = []
	var s_ := TunnelWay.ROCKS - 0.6
	while TunnelWay.at(s_).z < 4.2 or s_ < 50.0:
		var p := TunnelWay.at(s_)
		var h := 1.5 if s_ < 50.0 else 2.35 if p.z < 2.2 else 1.9
		holes.append(Rect2(p.x - h, p.z - h, h * 2.0, minf(h * 2.0, 4.4 - (p.z - h))))
		s_ += 0.9
	for c in TunnelWay.river().cuts:
		holes.append(Rect2(c[0], c[1], c[2], c[3]))
	var all := holes[0]
	for h in holes:
		all = all.merge(h)
	var mesh := ArrayMesh.new()
	for i in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(i)
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var far := PackedInt32Array()
		var close := PackedInt32Array()
		for f in range(0, ix.size(), 3):
			var box := Rect2(vs[ix[f]].x, vs[ix[f]].z, 0, 0).expand(Vector2(vs[ix[f + 1]].x, vs[ix[f + 1]].z)).expand(Vector2(vs[ix[f + 2]].x, vs[ix[f + 2]].z))
			(close if box.intersects(all) else far).append_array([ix[f], ix[f + 1], ix[f + 2]])
		arr[Mesh.ARRAY_INDEX] = close
		for h in holes:
			arr = Cellar._split(arr, h)[0]
		far.append_array(arr[Mesh.ARRAY_INDEX])
		arr[Mesh.ARRAY_INDEX] = far
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(i, mi.mesh.surface_get_material(i))
	mi.mesh = mesh


# ---------------------------------------------------------------- under the ground

func _ready() -> void:
	name = "Tunnel"
	TunnelWay.base = self
	run = Node3D.new()
	run.name = "Run"
	add_child(run)
	var src := (load("res://assets/models/clay_tunnel.glb") as PackedScene).instantiate()
	run.add_child(src)
	_walls()
	_earth()
	for q in [[9.25, 0.8], [17.25, -0.8], [25.25, 0.8], [33.25, -0.8], [41.25, 0.8], [47.25, -0.8]]:   # each on a chain from a prop's beam: they stand every 2 m from 1.25
		var at: Vector3 = TunnelWay.at(q[0]) + TunnelWay.right(q[0]) * q[1]
		_lantern(run, at + Vector3.UP * 1.58, 1.2, 7.5)
		chain(run, at + Vector3.UP * (1.58 + BAIL), at.y + BEAM)
	_lantern(run, TunnelWay.at(54.9) + TunnelWay.right(54.9) * 1.72 - Vector3.UP * 0.008, 0.6, 3.6)   # on the floor by the trunk
	_ice_light = OmniLight3D.new()   # the day, or the moon, through the falls
	_ice_light.light_color = Color(0.56, 0.80, 1.0)
	_ice_light.omni_range = 7.5
	_ice_light.light_specular = 0.3
	_ice_light.shadow_enabled = true
	_ice_light.position = TunnelWay.at(56.9) + Vector3.UP * 2.1
	run.add_child(_ice_light)
	_dust = _ice_dust()
	run.add_child(_dust)
	_build_cart()
	_build_trunk()
	_thin_wall = _box(THIN.get_center(), THIN.size)
	if GameState.g.get("tunnelOpen", false):
		_clear_ice()
	for i in 3:
		_shards.append(_shard_burst("Shard%d" % i, [34, 60, 50][i]))
	_rewards()
	run.visible = false


func _exit_tree() -> void:
	if TunnelWay.base == self:
		TunnelWay.base = null


func _lantern(under: Node3D, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := Hands.clone_item("Item_lantern")
	if l:
		l.position = at
		under.add_child(l)
		for m in InnDress.meshes(l):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # or it shades its own light
	var o := OmniLight3D.new()
	o.light_color = Color("ffbe78")
	o.light_energy = energy
	o.omni_range = reach
	o.position = at + Vector3(0, 0.10, 0)
	Hands.lamp_light(o)
	under.add_child(o)
	_lights.append([o, energy])
	return o


## An iron chain from a hook in the beam at height `top` down to `from`, the lantern's handle: links, every other one turned.
static func chain(under: Node3D, from: Vector3, top: float) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("3a3532")
	iron.metallic = 0.5
	iron.roughness = 0.45
	var link := TorusMesh.new()
	link.inner_radius = 0.0085
	link.outer_radius = 0.0155
	link.rings = 14
	link.ring_segments = 8
	link.material = iron
	var n := maxi(roundi((top - from.y) / 0.030), 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link
	mm.instance_count = n + 1
	var step := (top - from.y) / n
	for i in n + 1:   # each long and upright, the last round the hook in the wood
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI / 2 * (i % 2)) * Basis(Vector3.RIGHT, PI / 2).scaled_local(Vector3(1.0, 1.0, 1.5)), from + Vector3.UP * step * i))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Chain"
	mi.set_meta("top", Vector3(from.x, top, from.z))   # for the check: headless, a MultiMesh forgets
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.026
	disc.bottom_radius = 0.022
	disc.height = 0.010
	disc.radial_segments = 16
	disc.material = iron
	plate.mesh = disc
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.position = Vector3(from.x, top - 0.003, from.z)
	under.add_child(plate)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = size
	c.shape = x
	b.add_child(c)
	b.position = at
	add_child(b)
	return b


## Floor, walls and roof to walk in, swept along the way: smooth, so nobody catches on a prop or a stone. In the rocks only the floor.
func _walls() -> void:
	var tri := PackedVector3Array()
	var ring := [Vector2(-1.28, 0), Vector2(1.28, 0), Vector2(1.28, 1.75), Vector2(0.85, 2.36), Vector2(-0.85, 2.36), Vector2(-1.28, 1.75)]
	var s0 := 0.9
	while s0 < 58.2:   # on past the edge of the hole in the snow (`_dig`)
		var s1 := s0 + 0.7
		var built := s1 < 49.9
		for k in ring.size() if built else 1:
			var a: Vector2 = ring[k]
			var b: Vector2 = ring[(k + 1) % ring.size()]
			if not built:
				a.x = -1.9
				b.x = 1.9
			var p := TunnelWay.at(s0) + TunnelWay.right(s0) * a.x + Vector3.UP * (a.y + 0.03)
			var q := TunnelWay.at(s0) + TunnelWay.right(s0) * b.x + Vector3.UP * (b.y + 0.03)
			var u := TunnelWay.at(s1) + TunnelWay.right(s1) * b.x + Vector3.UP * (b.y + 0.03)
			var v := TunnelWay.at(s1) + TunnelWay.right(s1) * a.x + Vector3.UP * (a.y + 0.03)
			tri.append_array([p, q, u, p, u, v])
		s0 = s1
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tri)
	var c := CollisionShape3D.new()
	c.shape = shape
	var body := StaticBody3D.new()
	body.name = "TunnelWalls"
	body.collision_layer |= Fire.DOOR_BLOCK   # nothing up in the yard is in reach from down here
	body.add_child(c)
	add_child(body)


## Dark earth close behind the walls and over the roof, so no daylight comes in between two stones.
func _earth() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := [Vector2(-1.80, -0.25), Vector2(-1.80, 2.10), Vector2(-1.10, 2.78), Vector2(1.10, 2.78), Vector2(1.80, 2.10), Vector2(1.80, -0.25)]
	var s0 := 1.45
	while s0 < 49.5:
		var s1 := s0 + 0.8
		for k in ring.size() - 1:
			for q in [[s0, k], [s0, k + 1], [s1, k + 1], [s0, k], [s1, k + 1], [s1, k]]:
				var v: Vector3 = TunnelWay.at(q[0]) + TunnelWay.right(q[0]) * ring[q[1]].x + Vector3.UP * ring[q[1]].y
				v.y = minf(v.y, EARTH_TOP)
				st.add_vertex(v)
		s0 = s1
	var mi := MeshInstance3D.new()
	mi.name = "Earth"
	mi.mesh = st.commit()
	mi.material_override = earth()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	run.add_child(mi)


static func earth() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("17100b")
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_cart() -> void:
	cart = Node3D.new()
	cart.name = "PumpCart"
	add_child(cart)
	var m := Cellar._piece("Cart", "clay_cart")
	cart.add_child(m)
	_pump = m.find_child("PumpPivot", true, false)
	_axles = [m.find_child("Axle0", true, false), m.find_child("Axle1", true, false)]
	for i in 2:
		var hook := m.find_child("Lamp%d" % i, true, false) as Node3D
		var l := Hands.clone_item("Item_lantern")
		if l and hook:
			l.scale = Vector3.ONE * 0.8
			l.position = hook.position - Vector3.UP * (BAIL * 0.8 - 0.006)   # its handle over the hook
			m.add_child(l)
			var lit := OmniLight3D.new()   # what the flame lights round it
			Hands.lamp_light(lit)
			lit.light_color = Color("ffbe78")
			lit.light_energy = 0.8
			lit.omni_range = 0.9
			lit.position = l.position + Vector3.UP * 0.085
			m.add_child(lit)
			_lights.append([lit, 0.8])
			for x in InnDress.meshes(l):
				x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in InnDress.meshes(cart):
		x.set_meta("moves", true)
	_headlight = OmniLight3D.new()
	_headlight.light_color = Color("ffbe78")
	_headlight.omni_range = 7.0
	_headlight.shadow_enabled = true
	_headlight.shadow_opacity = 0.7
	_headlight.light_energy = 1.25
	cart.add_child(_headlight)
	_lights.append([_headlight, 1.25])
	var b := StaticBody3D.new()
	_solid = CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.94, 1.0, 2.24)
	_solid.shape = bx
	_solid.position.y = 0.55
	b.add_child(_solid)
	cart.add_child(b)
	var u := Usable.new()
	u.position = Vector3(0, 0.85, 0)
	u.radius = 2.5
	u.pick_radius = 0.9
	u.label = _cart_label
	u.used.connect(func(p): leave() if aboard else board(p))
	cart.add_child(u)
	_place()
	cart.reset_physics_interpolation()


func _build_trunk() -> void:
	trunk = Cellar._piece("Ada_trunk", "clay_cart")
	var at := TunnelWay.at(TRUNK_S) + TunnelWay.right(TRUNK_S) * 1.25
	trunk.position = at - Vector3.UP * 0.012
	trunk.rotation.y = PI - 0.35   # turned to who comes off the cart
	run.add_child(trunk)
	_lid = trunk.find_child("TrunkHinge", true, false)
	_box(at + Vector3.UP * 0.3, Vector3(0.86, 0.6, 0.60)).rotation.y = trunk.rotation.y
	_gift = Node3D.new()
	trunk.add_child(_gift)
	var ph := _photo()
	ph.position = Vector3(-0.14, 0.33, 0.02)
	ph.rotation = Vector3(-1.15, 0.10, 0)
	_gift.add_child(ph)
	var la := Cellar._piece("Ice_lantern", "clay_icefall")
	la.position = Vector3(0.25, 0.215, 0.0)
	_gift.add_child(la)
	_gift.visible = not GameState.g.get("tunnelTrunk", false)
	if not _gift.visible:
		_lid.rotation.x = -1.75
	var u := Usable.new()
	u.position = trunk.position + Vector3.UP * 0.42
	u.radius = 2.0
	u.pick_radius = 0.35
	u.label = func(): return "E: Open" if not GameState.g.get("tunnelTrunk", false) and not aboard and not GameState.ui_open else ""
	u.used.connect(func(_p): open_trunk())
	add_child(u)


## The photograph in its frame: Ada, young, on this cart.
func _photo() -> Node3D:
	var f := Cellar._piece("Ada_photo", "clay_cart")
	var hook := f.find_child("PhotoAt", true, false) as Node3D
	var tex := "res://assets/models/ada_photo.png"
	if hook and ResourceLoader.exists(tex):
		var q := MeshInstance3D.new()
		var pl := QuadMesh.new()
		pl.size = Vector2(0.36, 0.27)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(tex)
		mat.roughness = 0.55
		pl.material = mat
		q.mesh = pl
		q.position = Vector3(0, 0, 0.003)
		hook.add_child(q)
	return f


## What the trunk gave, where it stays for good.
func _rewards() -> void:
	photo = _photo()
	photo.position = PHOTO_AT
	photo.rotation.y = -PI / 2
	add_child(photo)
	for at in LAMPS_AT:
		var l := Cellar._piece("Ice_lantern", "clay_icefall")
		l.position = at
		add_child(l)
		for m: MeshInstance3D in InnDress.meshes(l):
			if String(m.name).contains("IceLamp"):
				m.material_override = _ice_look(m)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.material_override.set_shader_parameter("glow", 0.55)   # the flame, through the wall of ice
				m.material_override.set_shader_parameter("glow_col", Color(1.0, 0.58, 0.24))
				m.material_override.set_shader_parameter("glow_up", Vector2(0.0, 2.2))
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.72, 0.42)
		o.light_energy = 0.55
		o.omni_range = 2.6
		o.position = Vector3(0, 0.20, 0)
		l.add_child(o)
		_lights.append([o, 0.55])
		lamps.append(l)
	_show_rewards()


func _show_rewards() -> void:
	for n in [photo] + lamps:
		n.visible = GameState.g.get("tunnelTrunk", false)


func open_trunk() -> void:
	if GameState.g.get("tunnelTrunk", false):
		return
	GameState.g["tunnelTrunk"] = true
	Sfx.play("trunk_open", trunk.global_position)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_lid, "rotation:x", -1.75, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_callback(func(): _gift.visible = false)
	_show_rewards()
	get_tree().call_group("hud", "note", "Ada on this very cart. Her picture hangs by your bed now, and her ice lanterns stand by the porch.")
	GameState.save_game()


# ---------------------------------------------------------------- the ice

func _shard_burst(kind: String, n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := Cellar._piece("Ice_shard", "clay_icefall")
	var one := m.find_child(kind, true, false) as MeshInstance3D
	p.mesh = one.mesh
	p.material_override = _ice_look(one)
	m.free()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.93
	p.amount = n
	p.lifetime = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.75, 1.2, 0.12)
	p.direction = Vector3(0, 0.1, 1)
	p.spread = 50.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.position = THIN.get_center() + Vector3(0, 0.4, 0)
	add_child(p)
	return p


## Fine rime that the air shakes off the falls: it drifts down before them and glints.
func _ice_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	var soft := GradientTexture2D.new()   # round, with a soft edge
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	m.albedo_texture = soft
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # never a big one before your eye
	m.distance_fade_min_distance = 0.5
	m.distance_fade_max_distance = 1.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = Color(0.55, 0.75, 0.9)
	m.emission_energy_multiplier = 0.35
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 110
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.6, 2.6, 0.7)
	p.direction = Vector3(0.3, -1, 0.4)
	p.spread = 25.0
	p.initial_velocity_min = 0.10
	p.initial_velocity_max = 0.32
	p.gravity = Vector3(0.01, -0.05, 0.02)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.9, 0.97, 1, 0.85), Color(0.9, 0.97, 1, 0.7), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.position = Vector3(-51.6, 5.6, 6.9)
	return p


func _clear_ice() -> void:
	_thin_wall.process_mode = Node.PROCESS_MODE_DISABLED
	(_thin_wall.get_child(0) as CollisionShape3D).disabled = true
	if rocks and is_instance_valid(rocks):
		for m in rocks.find_children("NoColThin*", "MeshInstance3D", true, false):
			m.visible = false


## The thin ones fall, and the way out is open for good.
func burst() -> void:
	if GameState.g.get("tunnelOpen", false):
		return
	GameState.g["tunnelOpen"] = true
	_clear_ice()
	for p in _shards:
		p.restart()
	Sfx.play("ice_burst", to_global(THIN.get_center()), 1.0, 1.0, "SFX", 9.0)
	get_tree().call_group("hud", "note", "A way out into the woods, behind a frozen waterfall.")
	GameState.save_game()


# ---------------------------------------------------------------- the ride

func _cart_label() -> String:
	if GameState.ui_open:
		return ""
	if aboard:
		return "E: Get off"
	var c := Cellar.inst
	return "E: Ride" if c and c.down and c.state == "" else ""


func board(p: Node3D) -> void:
	if aboard or p.seated:
		return
	var busy: Cocoa = get_parent().get_parent().get_node_or_null("Cocoa")
	if not Treats.held().is_empty() or Hands.cat_in_arms() or busy and busy._hands_full():
		get_tree().call_group("hud", "note", "You need both hands for the lever.")
		return
	_keeper = p
	aboard = true
	speed = 0.0
	lever = 0.0
	_last = 0.0
	_since = 9.0
	_clock = 0.0
	strokes = 0
	_braked = false
	var d := global_basis * TunnelWay.dir(s)
	way = 1.0 if s < START + 1.0 else -1.0 if s > END - 1.0 else 1.0 if (-p.cam.global_basis.z).dot(d) > 0.0 else -1.0
	_solid.set_deferred("disabled", true)
	_place()
	p.sit(_seat(), _yaw(), EYE)
	p.cam.rotation.x = LOOK + TunnelWay.dir(s).y * way
	p.hands.set_shown(false, true)
	_sitter = KeeperBody.new(p)
	cart.add_child(_sitter)
	_sitter.transform = Transform3D(Basis(Vector3.UP, 0.0 if way > 0.0 else PI), SEAT * Vector3(1, 1, way) + Vector3(0, 0.285 - 0.64 + 0.02, 0))
	LookoutBench.pose_seated(_sitter, 0.285, -0.40)
	if _arms.is_empty():
		for i in 2:
			var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": 0.019}, i == 0)
			add_child(a)
			a.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			FpArm.make(a)
			_arms.append(a)
	Sfx.play("creak_small", cart.global_position, 0.7)
	if not GameState.g.get("cartTold", false):
		GameState.g["cartTold"] = true
		get_tree().call_group("hud", "note", "Press W, then S, to pump. Keep a steady beat to go faster.")


## Down onto the floor beside it.
func leave() -> void:
	if not aboard:
		return
	var p := _keeper
	_off()
	var side := -0.96 if s > 50.0 else 0.96   # behind the falls: the side the way out is on
	if p and is_instance_valid(p) and p.seated:
		p.stand(to_global(TunnelWay.at(s) + TunnelWay.right(s) * side + Vector3.UP * 0.06))
	Sfx.play("creak_small", cart.global_position, 0.6)


func _off() -> void:
	aboard = false
	speed = 0.0
	if is_instance_valid(_keeper):
		_keeper.hands.set_shown(true, true)
	_keeper = null
	_solid.set_deferred("disabled", false)
	for a in _arms:
		a.visible = false
	if _sitter:
		_sitter.queue_free()
		_sitter = null


## Where you sit. You lean with the cart: straight up over a tilted seat, your eyes were past the bar on the climb and your hands out of sight.
func _seat() -> Vector3:
	return cart.global_transform * (SEAT * Vector3(1, 1, way)) + (cart.global_basis.y.normalized() - Vector3.UP) * EYE


func _yaw() -> float:
	var d := global_basis * TunnelWay.dir(s) * way
	return atan2(-d.x, -d.z)


## The cart on its rails: its -Z toward the falls.
func _place() -> void:
	var d := (TunnelWay.at(s + 0.62) - TunnelWay.at(s - 0.62)).normalized()   # on both its axles
	var x := d.cross(Vector3.UP).normalized()
	cart.transform = Transform3D(Basis(x, x.cross(d), -d), (TunnelWay.at(s + 0.62) + TunnelWay.at(s - 0.62)) * 0.5 + Vector3.UP * 0.142)
	_headlight.position = Vector3(0.37 * way, 1.0, -1.35 * way)


func _physics_process(dt: float) -> void:
	if aboard and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
	if not aboard:
		return
	_stroke(dt)
	var left := (END - s) if way > 0.0 else (s - START)
	var grade := TunnelWay.dir(s).y * way
	speed += (-9.8 * PULL * grade - 0.14 * speed - 0.085 * speed * speed) * dt
	speed = clampf(speed, CRAWL, TOP_SPEED)
	speed = minf(speed, sqrt(2.0 * 1.9 * maxf(left, 0.0)) + 0.12)   # the brake, by itself
	if left < 2.6 and not _braked:
		_braked = true
		Sfx.play("cart_stop", cart.global_position, 1.0, 1.0, "SFX", 6.0)
	var was := _yaw()
	var tilt := TunnelWay.dir(s).y * way
	s += way * minf(speed * dt, maxf(left, 0.0))
	_place()
	for a in _axles:
		a.rotate_object_local(Vector3.RIGHT, -way * speed * dt / WHEEL)
	_keeper.rotation.y += wrapf(_yaw() - was, -PI, PI)
	_keeper.cam.rotation.x = clampf(_keeper.cam.rotation.x + (TunnelWay.dir(s).y * way - tilt), -1.5, 1.5)
	_keeper.global_position = _seat()
	Sfx.bed("cart", cart.global_position, clampf(0.25 + speed / 4.5, 0.0, 1.0), 5.0)
	if left < 0.02:
		_arrive()


## W pushes your end down, S pulls it up. Each full stroke the other way than the last drives the cart, a steady beat the most.
func _stroke(dt: float) -> void:
	_clock += dt
	_since += dt
	var want := 0.0
	if auto > 0.0:
		want = 1.0 if fmod(_clock * auto, 2.0) < 1.0 else -1.0
	elif not GameState.ui_open:
		want = clampf(Input.get_axis("back", "forward") * 1.4, -1.0, 1.0)
	lever = move_toward(lever, want, dt * (6.5 if absf(want) > 0.1 else 1.2))
	_pump.rotation.x = SWING * lever * way
	if absf(lever) < 0.86 or signf(lever) == _last or absf(want) < 0.5:
		return
	_last = signf(lever)
	var good := smoothstep(0.16, 0.34, _since) * (1.0 - 0.45 * smoothstep(0.85, 1.6, _since))
	speed += STROKE * lerpf(0.35, 1.0, good)
	_since = 0.0
	strokes += 1
	Sfx.play("cart_pump", _pump.global_position, 0.9, 0.94 + 0.05 * speed / TOP_SPEED + (0.05 if _last > 0.0 else 0.0))


func _arrive() -> void:
	var out := way > 0.0
	_keeper.dip += 0.03   # the bump
	leave()
	if out and not GameState.g.get("tunnelOpen", false):
		_ice_in = 0.45   # and it shakes the ice loose


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_look_t -= dt
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var q := to_local(p.global_position)
	if _look_t <= 0.0:
		_look_t = 0.2
		var c := Cellar.inst
		run.visible = c != null and c.room.visible or q.distance_to(Vector3(-51, 2, 5)) < 32.0
		cart.visible = run.visible
		if not GameState.g.get("tunnelOpen", false) and _ice_in < 0.0 and not aboard and TunnelWay.inside(q) and THIN.grow(0.75).has_point(q + Vector3.UP):
			_ice_in = 0.0   # walked here: a push and they fall
		_light_in()
	if _ice_in >= 0.0:
		_ice_in -= dt
		if _ice_in < 0.0:
			_ice_in = -1.0
			burst()
	if run.visible or photo.visible:
		var f := 0.93 + 0.07 * sin(Time.get_ticks_msec() * 0.0067) * sin(Time.get_ticks_msec() * 0.0031)
		for l in _lights:
			l[0].light_energy = l[1] * f
	_breathe(p, q)
	if aboard:
		_hold(p.cam)


## How bright the cave behind the ice is: the day outside, or the moon.
func _light_in() -> void:
	var h := fposmod(NightClock.sky_hour(), 24.0)
	var day := smoothstep(6.8, 8.6, h) * (1.0 - smoothstep(15.6, 17.4, h))
	_ice_light.light_energy = lerpf(0.55, 2.4, day)
	for m in ice_looks:
		m.set_shader_parameter("glow", lerpf(0.30, 0.0, day))   # by night the cave's light stands in the ice
	_dust.emitting = run.visible


## The dark down there: the sky gives no light through the ground. It comes and goes with the way in and the way out.
func _breathe(p: Node3D, q: Vector3) -> void:
	var w := 0.0
	if TunnelWay.inside(q):
		var n := TunnelWay.near(q).x
		w = smoothstep(1.0, 6.0, n) * (1.0 - smoothstep(47.0, 55.0, n))
	if w <= 0.001:
		if _air and p.cam.environment == _air:
			p.cam.environment = null
		return
	if p.cam.environment != _air or _air == null:
		var sky := get_tree().root.find_children("*", "NightSky", true, false)
		if sky.is_empty():
			return
		_air = (sky[0].env as Environment).duplicate()
		_air.ambient_light_color = Color(0.46, 0.38, 0.36)
		p.cam.environment = _air
	_air.ambient_light_sky_contribution = 1.0 - w
	_air.ambient_light_energy = lerpf(1.0, 0.75, w)


## Your mittens on the bar, from above, thumbs toward each other.
func _hold(cam: Camera3D) -> void:
	var xf := _pump.get_global_transform_interpolated()   # as it is drawn: at speed a physics step is 9 cm
	var bar := xf * Vector3(0, BAR.y - LEVER, BAR.z * way)
	var now := cart.get_global_transform_interpolated()
	var leant := now.basis * Basis(Vector3.UP, 0.0 if way > 0.0 else PI)   # you lean with the cart (`_seat`), and so do your shoulders: hung straight down, they fell behind on the climb
	var eye := now * (SEAT * Vector3(1, 1, way)) + now.basis.y.normalized() * EYE
	var across := now.basis.x * way
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_arms[i].visible = true
		FpArm.hold(_arms[i], bar + across * 0.17 * side, across * -side, eye + leant * Vector3(0.23 * side, -0.34, 0.0), ARM_K)
