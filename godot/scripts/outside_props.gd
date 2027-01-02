class_name OutsideProps
extends Node3D
## 1.0's "The outside of the cabin" (OUT, placeProp): free scenery in clay: clay_porch.glb and clay_stones.glb
## (build_clay_outside.py). The porch rocker, boot mat,
## porch icicles and wind chimes, planters by the door, the arch over the gate, the bench, armchairs and light poles round the fire, the swing, the little pine and the lanterns down the path; past the
## fence boulders, shrubs, dry grass tufts and fallen branches. Spots are the 1.0 ones; `half` is the collider half size (0: out past the fence, nothing to bump).
## What the cabin's name has earned (Rank) is registered with `_own`, by the rank in `_rank` while it is put out; the rest is always there.
## Add under the Inn node. The chimes swing in `Snowfall.wind` (Swing) and ring.

const LIBS := [preload("res://assets/models/clay_porch.glb"), preload("res://assets/models/clay_stones.glb"), preload("res://assets/models/clay_garden.glb"), preload("res://assets/models/clay_nook.glb")]
## the string lights round the fire hang from these three and the cabin's back corner (InnDress._string_lights)
const POLES := [Vector3(7.75, 0, -4.0), Vector3(7.75, 0, -7.9), Vector3(3.95, 0, -7.3)]
const FIR := Vector3(5.45, 0, 5.3)   ## the little pine right of the porch
const FIR_S := 0.5
const SWING := Vector3(-2.35, 0, 9.55)   ## the roofed swing, looking at the cabin
const SWING_HIP := Vector3(0, -1.39, 0.0)   ## where you sit on it, from the beam its seat hangs from
const LANTERNS := [Vector2(1.2, 10.0), Vector2(3.72, 10.0), Vector2(1.2, 8.2), Vector2(3.72, 8.55), Vector2(1.2, 5.6), Vector2(3.72, 5.6)]   ## down both sides of the path
## where you can sit out: [feet, the way you look, eye height]
const SEATS := [[Vector3(-2.35, 0, 9.5), Vector3(0.45, 0, -1), 1.22], [Vector3(4.72, 0, -4.42), Vector3(1.18, 0, -1.48), 1.08],
	[Vector3(4.72, 0, -7.38), Vector3(1.18, 0, 1.48), 1.08], [Vector3(7.5, 0, -5.7), Vector3(-1, 0, -0.1), 1.17]]
## the warm light the strings throw on the snow, on the mains like them: [where, reach, strength]
const GLOWS := [[Vector3(6.0, 2.0, -5.9), 7.0, 3.6], [Vector3(2.46, 2.3, 8.2), 6.0, 2.2], [Vector3(-4.6, 1.2, 10.4), 4.5, 1.3], [Vector3(6.2, 1.2, 10.4), 4.5, 1.3]]
const GLOW_RANKS := [6, 1, 5, 5]
const SEAT_RANKS := [4, 6, 6, 6]
## [prop, x, z, turn, scale, collider half-size]
const SPOTS := [
	# inside the fence, few things and each with a reason (Kevin, 2026-12-29: "more cozy and cute ... less cluttered"); no filler
	["Prop_shrub", 5.0, -3.2, 4.1, .8, .4], ["Prop_shrub", -5.0, -3.2, 2.6, .8, .4],   # one at each back corner of the cabin
	["Prop_bench", 7.55, -5.9, -PI / 2, 1, 0], ["Prop_lightpole", 7.75, -4.0, 0, 1, .08], ["Prop_lightpole", 7.75, -7.9, .5, 1, .08], ["Prop_lightpole", 3.95, -7.3, 1.1, 1, .08],
	["Prop_patio", 5.9, -5.9, 0, 1, 0], ["Prop_firechair", 4.72, -4.42, 2.47, 1, .36], ["Prop_firechair", 4.72, -7.38, .67, 1, .36], ["Prop_sidetable", 6.75, -4.25, .5, 1, .27],
	# out past it
	["Prop_boulder1", -11.5, 3.5, 2.2, 1.4, 0], ["Prop_boulder3", 11.8, -2.5, .4, 1.3, 0],
	["Prop_boulder1", 10.2, 9.5, 5, 1.1, 0], ["Prop_boulder2", -10.5, -6.5, 1, 1.5, 0], ["Prop_boulder1", 9.8, -9, 3, 1.5, 0],
	["Prop_shrub", -9.5, 6, 2.5, 1.2, 0], ["Prop_shrub", 9.4, 4.5, 4, 1.2, 0]]
## [prop, x, z, turn]: scaled .9 + a per-spot jitter, as 1.0 does
const TUFTS := [
	["Prop_grassA", -10.8, 3.0, 1], ["Prop_grassB", 11.2, -1.8, 2], ["Prop_grassA", 9.6, 8.8, .5], ["Prop_grassB", -9.9, -5.8, 2.9], ["Prop_grassA", 10.4, -8.4, 1.4],
	["Prop_branch", -9.6, 6.8, .4], ["Prop_branch", 9.9, 3.2, 2.1]]

var rocker: Node3D
var chimes: Node3D
var glows: Array[OmniLight3D] = []
var _stand_at := Vector3.ZERO   ## where the keeper stood before sitting
var _swing: Node3D              ## the swing's seat
var _rider: Node3D              ## the keeper, while they sit on it
var _sitter: KeeperBody         ## and their own body there
var _knee := 0.0                ## how far its knees are bent, at rest
var _eye := Vector3.ZERO        ## where their eyes are, in the seat's space
var _ring := 8.0   ## s of a 1 m/s wind till the chimes sound again
var _rank := 0     ## what is put out now is earned at this rank (Rank.own); 0: always there
var placed := {}   ## every prop by name for the check


func _ready() -> void:
	name = "OutsideProps"
	_rank = 2
	rocker = put("Prop_rocker", -.85, 4.15, .1, 1.0, .07)
	_box(-1.2, -.5, 3.85, 4.5)   # the rocker is a seat the porch seats use (port PR for sitting); for now it blocks
	_rank = 0
	add_child(IcicleDrips.new())   # slow drips off the icicles by the chimney and over the lit windows
	put("Prop_bootmat", 2.0, 3.55, 0.0, 1.0, .07)
	_rank = 2
	chimes = put("Prop_chimes", 3.5, 4.55, 0.0, 1.0, 2.507)
	Swing.hang(chimes, {"length": 0.3, "damp": 0.7, "air": 0.22, "most": 0.35, "free": 0.4})
	for i in 5:   # and every tube on its own cord, so they knock about
		Swing.hang(chimes.get_node("Chime%d" % i), {"length": 0.16 + i * 0.012, "damp": 0.5, "air": 0.3, "most": 0.3})
	_rank = 6
	put("Prop_doghouse", 6.3, 0.6, -0.35)   # 2.0 only: a doghouse by the east wall, its door turned toward the front yard
	_box(5.8, 6.8, 0.1, 1.1)
	_rank = 0
	put("Prop_pathstones", 2.35, 8.225)   # there from the first night, so you shovel something real: the flagstones under the path snow, tops under 3.5 cm so the snow covers them
	_rank = 5
	_arch()
	_rank = 2
	for x in [1.1, 3.6]:   # a planter each side of the door, on the porch
		put("Prop_planter", x, 3.48, x, 0.92, .07)
		_box(x - .22, x + .22, 3.26, 3.7)
	_rank = 6
	_box(7.27, 7.95, -6.6, -5.2)   # the bench
	for g in GLOWS:
		var o := OmniLight3D.new()
		o.light_color = Color("FFB866")
		o.omni_range = g[1]
		o.omni_attenuation = 1.3
		o.position = g[0]
		Hands.lamp_light(o)
		add_child(o)
		Rank.own(o, GLOW_RANKS[glows.size()])
		glows.append(o)
	_rank = 4
	_swing_seat()
	_rank = 0
	_fir()
	_rank = 1
	for p: Vector2 in LANTERNS:
		var post := put("Prop_pathlantern", p.x, p.y, 0.0 if p.x < 2.46 else PI)   # the crook reaches over the path's edge
		_lantern(post.find_child("PathLantern", true, false), 0.8, 4.2, 1.3)
	for s in SEATS:
		var u := Usable.new()
		u.position = s[0] + Vector3(0, 0.45, 0)
		u.radius = 1.7
		u.pick_radius = 0.55
		u.label = func(): return "" if not u.visible else "E: get up" if _sitting() else "E: sit down"
		u.used.connect(_sit.bind(s))
		add_child(u)
		Rank.own(u, SEAT_RANKS[SEATS.find(s)])
	for s in SPOTS:
		if Vector2(s[1] - 7.5, s[2] - 10.0).length() < 3.6:
			continue   # 2.0 only: the wagon's bay at the front
		_rank = 6 if s[0] in ["Prop_bench", "Prop_lightpole", "Prop_patio", "Prop_firechair", "Prop_sidetable"] else 0
		put(s[0], s[1], s[2], s[3], s[4])
		if s[5] > 0:
			_box(s[1] - s[5], s[1] + s[5], s[2] - s[5], s[2] + s[5])
	_rank = 0
	for s in TUFTS:
		put(s[0], s[1], s[2], s[3], .9 + fposmod(fposmod(s[1] * 7 + s[2] * 3, 1.0) + 1.0, 1.0) * .3)


## The roofed arch over the gate, and a lit lantern under its gable. No collider.
func _arch() -> void:
	var arch := put("Prop_gatearch", 2.46, YardFence.FZ1)
	_lantern(arch.find_child("ArchLantern", true, false), 1.1, 6.0, 1.8)


## A lit lantern hung from `hook`: its glass at `glow`, the light it throws `reach` m far.
func _lantern(hook: Node3D, glow: float, reach: float, energy: float) -> void:
	var l := Hands.clone_item("Item_lantern")
	l.position.y = -0.29
	hook.add_child(l)
	Hands.glow_lantern(l, glow)
	var light := OmniLight3D.new()
	light.light_color = Color("FFB15A")
	light.omni_range = reach
	light.omni_attenuation = 1.2   # at 2 the post it hangs on, a hand away, burnt white; as bright as that a third of the way out
	light.light_energy = energy * NightSky.I2E * pow(reach / 3.0, -0.8)
	light.position.y = -0.18
	Hands.lamp_light(light)
	light.set_meta("flicker", light.light_energy)
	light.add_to_group("flicker_light")
	hook.add_child(light)
	Swing.hang(hook, {"length": 0.24, "damp": 0.5, "air": 0.22, "free": 0.3})


## The seat swings to and fro in the wind, on its beam; the frame is what you bump into.
func _swing_seat() -> void:
	var s := put("Prop_swing", SWING.x, SWING.z, PI)
	_swing = s.find_child("SwingSeat", true, false)
	Swing.hang(_swing, {"length": 1.5, "damp": 0.35, "air": 0.05, "most": 0.09, "axis": Vector3.RIGHT})
	_lantern(s.find_child("SwingLantern", true, false), 0.9, 4.5, 1.5)
	_box(SWING.x - 1.05, SWING.x + 1.05, SWING.z - .3, SWING.z + .55)


## Where the crown of a yard pine goes to be a small pine of its own at FIR: the cut end of its trunk just under the snow.
static func fir_at() -> Transform3D:
	var mesh := Felling._part("Tree_yard2Crown") as Mesh
	var low := mesh.get_aabb().position.y
	var mid := Vector3.ZERO
	var n := 0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y < low + 0.05:
			mid += v
			n += 1
	return Transform3D(Basis.from_scale(Vector3.ONE * FIR_S), FIR - (mid / n + Vector3.UP * 0.1) * FIR_S)


## One of the yard's own pines, small, for the lights.
func _fir() -> void:
	var g := MeshInstance3D.new()
	g.name = "SmallPine"
	g.mesh = Felling._part("Tree_yard2Crown")
	g.transform = fir_at()
	g.position.y -= 0.06   # the yard's snow lies there
	add_child(g)
	placed["SmallPine"] = g
	_box(FIR.x - .3, FIR.x + .3, FIR.z - .3, FIR.z + .3)


func _sitting() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and p.seated


func _sit(p: Node3D, s: Array) -> void:
	if p.seated:
		p.stand(_stand_at)
		return
	_stand_at = p.global_position
	var dir: Vector3 = global_basis * s[1]
	p.sit(to_global(s[0]), atan2(-dir.x, -dir.z), s[2])
	Sfx.play("creak_small", p.global_position, 0.5)
	if s == SEATS[0]:
		_ride(p, s[2])


## On the swing your own lap and legs hang from the seat, and your eyes go to and fro with it.
func _ride(p: Node3D, eye: float) -> void:
	_rider = p
	_eye = _swing.global_transform.affine_inverse() * (p.global_position + Vector3.UP * eye)
	_sitter = KeeperBody.new(p)
	_swing.add_child(_sitter)
	_sitter.bare()
	_sitter.transform = Transform3D(Basis(Vector3.UP, PI), SWING_HIP - Vector3(0, 0.64, 0))
	LookoutBench.pose_seated(_sitter, 0.34, -0.36)
	_knee = _sitter.knees[0].rotation.x
	var h := Vector3(0, 0.64, 0)
	_sitter.torso.transform = Transform3D(Basis(Vector3.RIGHT, -0.22).scaled(Vector3.ONE * 0.62), h) * Transform3D(Basis(), -h)   # as in bed: under your eyes, not in them
	for a: Node3D in _sitter.arms:
		a.scale = CarCockpit.GONE
	(_swing.get_node(^"Swing") as Swing).push(_swing.global_basis.z * 0.5)   # it gives as you sit down


func _physics_process(_dt: float) -> void:
	if _rider == null:
		return
	if not is_instance_valid(_rider) or not _rider.seated:
		_rider = null
		_sitter.queue_free()
		_sitter = null
		return
	_rider.global_position = _swing.global_transform * _eye - Vector3.UP * _rider.eye_now
	for i in 2:   # the shins hang: they lag behind the seat
		_sitter.knees[i].rotation.x = _knee - _swing.rotation.x * (1.4 if i == 0 else 1.7)


var _src: Array[Node] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for s in _src:
			s.free()


func put(prop: String, x: float, z: float, ry := 0.0, sc := 1.0, y := 0.0) -> Node3D:
	if _src.is_empty():
		for l in LIBS:
			_src.append(l.instantiate())   # once: the whole library for every prop was ~100 ms of a frame
	var n: Node3D = Hands.clone_item(prop) if Hands.clay_file(prop) != "" else null
	for s in _src:
		if s.has_node(prop):
			n = s.get_node(prop).duplicate()
	if n == null:
		push_error("OutsideProps: no model " + prop)
		return null
	n.transform = Transform3D(Basis(Vector3.UP, ry).scaled(Vector3.ONE * sc), Vector3(x, y, z))
	add_child(n)
	Rank.own(n, _rank)
	placed[prop + "@%.2f,%.2f" % [x, z]] = n
	if y == 0.0:
		settle(n)
	return n


func _box(x0: float, x1: float, z0: float, z1: float) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(x1 - x0, 1.2, z1 - z0)
	c.shape = s
	b.add_child(c)
	b.position = Vector3((x0 + x1) / 2, 0.6, (z0 + z1) / 2)
	add_child(b)
	Rank.own(b, _rank)


## The yard is Blender terrain (inn_yard.glb) a few cm under y 0, where 1.0's snow blanket rose a few cm over it, so a prop
## set at 0 hovered over the snow. Sink a ground prop onto the terrain under it, `sink` deep, as 1.0's sat in its blanket.
static func settle(n: Node3D, sink := 0.02) -> void:
	await n.get_tree().physics_frame
	if not n.is_inside_tree():
		return
	var p := n.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 3.0)
	var space := n.get_world_3d().direct_space_state
	for i in 8:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return
		if String(hit.collider.name).begins_with("Yard_terrain"):
			n.global_position.y = hit.position.y - sink
			return
		q.exclude = q.exclude + [hit.rid]


func _process(dt: float) -> void:
	var on := NightSky.I2E * (WakeState.power() if NightEvents.power_on() else 0.0)
	for i in glows.size():
		glows[i].light_energy = GLOWS[i][2] * on
	if chimes and chimes.visible:
		var w := Snowfall.wind.length()
		_ring -= dt * w   # the harder it blows, the sooner they ring again
		if _ring <= 0.0:
			_ring = randf_range(9.0, 22.0)
			if GameState.n.get("live", false):
				Sfx.play("chime_gust" if w > 2.2 else "chime_soft", chimes.global_position, clampf(0.4 + w * 0.2, 0.4, 1.0))
