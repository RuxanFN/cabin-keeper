class_name Cellar
extends Node3D
## The secret cellar (Kevin, 2026-12-31; docs/superpowers/specs/2026-12-31-secret-cellar-design.md). One book in the case on the front wall tips out,
## and the floor before it opens: stairs down to Ada's cellar, where cider ages in three casks. A child of the inn, in its coordinates.
## The trapdoor is the floor's own boards, cut out of the shell when the inn is built (`cut`), so shut it cannot be seen, in any finish Decorate lays.
## The floor stays solid for everyone: it is only open while the keeper goes through, and that is a move through their own eyes, on one clock
## (`_t`, like car_climb.gd). `down`: the keeper is in the cellar, or in the tunnel that runs out of it (cellar_tunnel.gd). Models: cabin-keeper/blender/build_clay_cellar.py. Check: check_cellar.gd.

const HOLE := Rect2(-1.30, 1.28, 1.40, 0.8533)   ## x, z: four of the floor's boards (build_clay_cellar.py X0, X1, Z0, Z1)
const CASE_AT := Vector3(-0.50, 0, 2.785)
const FLOOR := -2.75
const FOOT := Vector3(-2.15, FLOOR, 1.70)        ## where you stand at the foot of the stairs
const TOP := Vector3(0.78, 0, 1.45)              ## and at their head, turned round to watch it shut
const EYE := 1.62
const OPEN := 1.72                               ## rad the trapdoor swings up: just past upright, against the case
const SHUT := 4.6                                ## s into the way up that the trapdoor starts to fall
const FALL := 1.05                               ## s it takes, as long as the recording to its thud
const DROP := 0.022                              ## m it sinks as its catch lets go
const GEARS := 2.7                               ## s the works in the case run, the first time
const GEARS_LATER := 1.15
const CASKS := [-3.19, -2.40, -1.61]             ## x of each, on the rack
const CASK_Z := -1.10
const JUICE := 8                                 ## coins to fill one
const MUGS := 6                                  ## in a cask, handed out two at a time
const YOUNG := 2                                 ## nights before it can be drawn, before it is good, and before it is Ada's best
const RIPE := 4
const BEST := 6
const SAVINGS := 30                              ## coins in Ada's tin
const LETTER := ["So you found the book. I never told a soul about this room.", "Fill a cask and leave it be. The longer it waits, the better it gets.", "What's in the tin is for you. Ada"]
const ARM_K := 0.92

static var inst: Cellar

var down := false
var state := ""                ## "", "down" or "up" while you are on the way
var hinge: Node3D              ## the trapdoor's
var room: Node3D
var casks: Array = []          ## {tap, slate, use} each
var _case: Node3D
var _book: Node3D
var _books: Node3D
var _tin_lid: Node3D
var _tin_coins: Node3D
var _cam: Camera3D
var _arm: Node3D
var _glow: OmniLight3D
var _lamps: Array = []
var _dust: Array = []
var _p: Node3D
var _t := 0.0
var _was := 0.0
var _at := []
var _look := []
var _td := 0.0                 ## when the catch lets go
var _tw := 0.0                 ## and when you start down
var _end := 0.0
var _gears := 0.0
var _steps := 0
var _tap := -1                 ## the cask whose tap is open, and for how long
var _tap_t := 0.0
var _line := 0                 ## of Ada's letter
var _spill: MeshInstance3D
var tunnel: CellarTunnel


func _init() -> void:
	name = "Cellar"


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


# ---------------------------------------------------------------- the trapdoor, cut from the floor

## Takes the boards over the hole out of the shell and hangs them on a hinge of their own. After the colliders are made (inn.gd prepare): those stay whole.
static func cut(model: Node3D) -> void:
	var shell := model.get_node("Cabin_shell") as MeshInstance3D
	var rest := shell.mesh.duplicate() as ArrayMesh   # the others keep their far-off versions
	var around := ArrayMesh.new()
	var leaf := ArrayMesh.new()
	for i in range(rest.get_surface_count() - 1, -1, -1):
		var mat := rest.surface_get_material(i)
		if mat == null or not String(mat.resource_name).begins_with("Floor"):
			continue
		var parts := _split(rest.surface_get_arrays(i))
		rest.surface_remove(i)
		around.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts[0])
		around.surface_set_material(around.get_surface_count() - 1, mat)
		if mat.resource_name != "FloorDark" and (parts[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size():   # what lies under the boards does not come up with them
			leaf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts[1])
			leaf.surface_set_material(leaf.get_surface_count() - 1, mat)
	shell.mesh = rest
	var ground := MeshInstance3D.new()
	ground.name = "Cabin_floor"
	ground.mesh = around
	shell.add_child(ground)
	var h := Node3D.new()
	h.name = "HatchHinge"
	h.position = Vector3(HOLE.get_center().x, 0, HOLE.end.y)
	shell.add_child(h)
	var boards := MeshInstance3D.new()
	boards.name = "HatchBoards"
	boards.mesh = leaf
	boards.position = -h.position
	h.add_child(boards)
	var under := _piece("Cellar_leaf", "clay_bookcase")
	h.add_child(under)
	for m in InnDress.meshes(h):
		m.set_meta("moves", true)


## The snow the cabin stands on lies a hand under its floor: the same hole in that. The first time down, when the yard is sure to be there.
func _dig() -> void:
	var yard := get_tree().root.find_child("Yard_terrain", true, false) as MeshInstance3D
	if yard == null or yard.has_meta("dug"):
		return
	yard.set_meta("dug", true)
	var by := to_local(yard.global_position)   # it is only moved, not turned
	var mesh := ArrayMesh.new()
	for i in yard.mesh.get_surface_count():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _split(yard.mesh.surface_get_arrays(i), Rect2(HOLE.position - Vector2(by.x, by.z), HOLE.size))[0])
		mesh.surface_set_material(i, yard.mesh.surface_get_material(i))
	yard.mesh = mesh


## A surface cut along the hole's edges: [what is outside it, what is inside].
static func _split(arr: Array, hole := HOLE) -> Array:
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var out := PackedInt32Array()
	var into := PackedInt32Array()
	for f in range(0, ix.size(), 3):
		var poly := [ix[f], ix[f + 1], ix[f + 2]]
		var a := vs[ix[f]]
		var b := vs[ix[f + 1]]
		var c := vs[ix[f + 2]]
		if maxf(a.x, maxf(b.x, c.x)) <= hole.position.x or minf(a.x, minf(b.x, c.x)) >= hole.end.x \
				or maxf(a.z, maxf(b.z, c.z)) <= hole.position.y or minf(a.z, minf(b.z, c.z)) >= hole.end.y:
			out.append_array(poly)
			continue
		for side in [[0, hole.position.x, 1.0], [0, hole.end.x, -1.0], [2, hole.position.y, 1.0], [2, hole.end.y, -1.0]]:
			var keep := []
			var off := []
			for k in poly.size():
				var p: int = poly[k]
				var q: int = poly[(k + 1) % poly.size()]
				var dp: float = ((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[p][side[0]] - side[1]) * side[2]
				var dq: float = ((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[q][side[0]] - side[1]) * side[2]
				(keep if dp >= 0.0 else off).append(p)
				if dp * dq < 0.0:
					var m := _between(arr, p, q, dp / (dp - dq))
					keep.append(m)
					off.append(m)
			_fan(out, off)
			poly = keep
			if poly.size() < 3:
				break
		_fan(into, poly)
	var got := []
	for ids in [out, into]:
		var one := arr.duplicate()
		one[Mesh.ARRAY_INDEX] = ids
		got.append(one)
	return got


static func _fan(to: PackedInt32Array, poly: Array) -> void:
	for k in range(1, poly.size() - 1):
		to.append_array([poly[0], poly[k], poly[k + 1]])


## A corner `t` of the way from corner `a` to `b`, added to every list the surface has.
static func _between(arr: Array, a: int, b: int, t: float) -> int:
	var n: int = arr[Mesh.ARRAY_VERTEX].size()
	for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var l = arr[kind]
		if l == null:
			continue
		if kind == Mesh.ARRAY_TANGENT:
			for k in 3:
				l.append(lerpf(l[a * 4 + k], l[b * 4 + k], t))
			l.append(l[a * 4 + 3])
		else:
			l.append(l[a].lerp(l[b], t))
		arr[kind] = l
	return n


static func _piece(piece: String, lib: String) -> Node3D:
	var src := (load("res://assets/models/%s.glb" % lib) as PackedScene).instantiate()
	var n := src.find_child(piece, true, false) as Node3D
	n.owner = null
	n.get_parent().remove_child(n)
	src.free()
	n.transform = Transform3D.IDENTITY
	return n


# ---------------------------------------------------------------- what stands where

func _ready() -> void:
	hinge = get_parent().get_node("Model/Cabin_shell/HatchHinge")
	_case = _piece("Cellar_case", "clay_bookcase")
	_case.position = CASE_AT
	_case.rotation.y = PI
	add_child(_case)
	_book = _case.find_child("BookHinge", true, false)
	_books = _case.find_child("Books", true, false)
	_box("BookcaseBody", CASE_AT + Vector3(0, 1.05, 0), Vector3(0.90, 2.10, 0.34))
	_use(Vector3(-0.62, 1.45, 2.63), 2.4, 0.12, _book_label, func(p): go_down(p), 2)
	_build_room()
	for x in [HOLE.position.x, HOLE.get_center().x, HOLE.end.x]:   # out of the cracks as the works let go
		for z in [HOLE.position.y, HOLE.end.y]:
			var d := Fx.powder(5, 1.5, 0.20, 0.34)
			Fx.vapor_mat(d).set_shader_parameter("tint", Color(0.62, 0.50, 0.38, 0.34))
			Fx.vapor_mat(d).set_shader_parameter("fill", Color(0.20, 0.14, 0.10))
			var pm := d.process_material as ParticleProcessMaterial
			pm.initial_velocity_min = 0.10
			pm.initial_velocity_max = 0.42
			pm.spread = 38.0
			d.position = Vector3(x, 0.02, z)
			add_child(d)
			_dust.append(d)
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	tunnel = CellarTunnel.new()
	add_child(tunnel)
	_show_room(false)


func _build_room() -> void:
	room = Node3D.new()
	room.name = "Room"
	add_child(room)
	room.add_child(_piece("Cellar_room", "clay_cellar"))
	var tin := _piece("Cellar_tin", "clay_cellar")
	tin.position = Vector3(0.10, FLOOR + 0.770, -0.80)
	tin.rotation.y = -PI / 2 + 0.25
	room.add_child(tin)
	_tin_lid = tin.find_child("TinHinge", true, false)
	_tin_coins = tin.find_child("TinCoins", true, false)
	for i in CASKS.size():
		var c := _piece("Cellar_cask", "clay_cellar")
		c.position = Vector3(CASKS[i], FLOOR + 0.27, CASK_Z)
		room.add_child(c)
		var l := Label3D.new()   # chalk on its slate
		l.font = PixelUi.pixel_font()
		l.font_size = 16
		l.pixel_size = 0.0024
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		l.outline_size = 0
		l.modulate = Color(0.90, 0.88, 0.80)
		l.shaded = true
		l.position = Vector3(0, 0.370, 0.374)
		c.add_child(l)
		var u := _use(Vector3(CASKS[i], FLOOR + 0.55, CASK_Z + 0.36), 1.9, 0.30, _cask_label.bind(i), func(_p): use_cask(i))
		casks.append({"tap": c.find_child("TapPivot", true, false), "slate": l, "use": u})
	for r: Rect2 in [Rect2(-4.1, -1.9, HOLE.position.x + 4.1 - 0.03, 4.5), Rect2(HOLE.end.x + 0.03, -1.9, 0.75 - HOLE.end.x, 4.5),   # earth over the ceiling's boards, or the day shows between them
			Rect2(HOLE.position.x - 0.03, -1.9, HOLE.size.x + 0.06, HOLE.position.y + 1.9 - 0.03), Rect2(HOLE.position.x - 0.03, HOLE.end.y + 0.03, HOLE.size.x + 0.06, 2.6 - HOLE.end.y)]:
		var q := QuadMesh.new()
		q.size = r.size
		q.orientation = PlaneMesh.FACE_Y
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = CellarTunnel.earth()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(r.get_center().x, -0.235, r.get_center().y)
		room.add_child(mi)
	# the lanterns: two on chains from the beams, one on Ada's desk
	for d in [[Vector3(-1.42, FLOOR + 1.80, 0.10), 1.15, 5.2, true], [Vector3(0.02, FLOOR + 0.770, -0.12), 0.6, 2.4, false], [Vector3(-3.30, FLOOR + 1.80, -0.15), 0.5, 3.0, false]]:
		var lamp := Hands.clone_item("Item_lantern")
		if lamp:
			lamp.position = d[0]
			room.add_child(lamp)
			if d[0].y > FLOOR + 1.5:
				CellarTunnel.chain(room, d[0] + Vector3.UP * CellarTunnel.BAIL, -0.465)
			for m in InnDress.meshes(lamp):
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # or it shades its own light
		var o := OmniLight3D.new()
		o.light_color = Color("ffbe78")
		o.light_energy = d[1]
		o.omni_range = d[2]
		o.shadow_enabled = d[3]
		Hands.lamp_light(o)
		o.position = d[0] + Vector3(0, 0.10, 0)
		room.add_child(o)
		_lamps.append([o, d[1]])
	_glow = OmniLight3D.new()   # what comes up through the opening
	_glow.light_color = Color("ffb45a")
	_glow.omni_range = 3.4
	_glow.shadow_enabled = true
	_glow.light_energy = 0.0
	_glow.position = Vector3(-0.75, -0.95, 1.70)
	add_child(_glow)
	_spill = MeshInstance3D.new()   # the cider, running from a tap
	var cy := CylinderMesh.new()
	cy.top_radius = 0.006
	cy.bottom_radius = 0.004
	cy.height = 0.20
	cy.radial_segments = 8
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(0.85, 0.47, 0.12, 0.85)
	amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber.roughness = 0.1
	cy.material = amber
	_spill.mesh = cy
	_spill.visible = false
	room.add_child(_spill)
	var mid := Vector3(-1.725, 0, 0.375)
	_box("CellarFloor", Vector3(mid.x, FLOOR - 0.1, mid.z), Vector3(4.6, 0.2, 4.2))
	_box("CellarCeiling", Vector3(mid.x, -0.20, mid.z), Vector3(4.6, 0.16, 4.2)).collision_layer |= Fire.DOOR_BLOCK   # nothing upstairs is in reach from here; the name keeps the snow out (npc_prints.gd under_ceiling)
	for w in [[Vector3(-4.0, -1.5, -0.725), Vector3(0.24, 2.6, 1.95)], [Vector3(-4.0, -1.5, 2.30), Vector3(0.24, 2.6, 0.30)], [Vector3(-4.0, -0.42, 1.20), Vector3(0.24, 0.54, 1.9)], [Vector3(0.55, -1.5, 0.375), Vector3(0.24, 2.6, 4.2)], [Vector3(mid.x, -1.5, -1.70), Vector3(4.6, 2.6, 0.24)], [Vector3(mid.x, -1.5, 2.45), Vector3(4.6, 2.6, 0.24)],
			[Vector3(-0.72, -1.5, 1.72), Vector3(2.02, 2.6, 1.02)], [Vector3(-2.40, FLOOR + 0.45, -1.10), Vector3(2.60, 0.9, 0.80)], [Vector3(-0.32, FLOOR + 0.9, -1.43), Vector3(1.46, 1.8, 0.32)],
			[Vector3(0.09, FLOOR + 0.40, -0.45), Vector3(0.58, 0.8, 1.14)], [Vector3(-1.42, -1.6, 1.18), Vector3(0.15, 2.4, 0.15)], [Vector3(-0.43, FLOOR + 0.23, -0.45), Vector3(0.32, 0.46, 0.32)]]:   # walls (the arch in the first), stairs, casks, larder, desk, post, stool
		_box("CellarWall", w[0], w[1])
	_use(Vector3(-1.62, FLOOR + 1.0, 1.70), 1.9, 0.6, func(): return "" if not _here() else "E: Climb up" if why_not() == "" else why_not(), func(p): go_up(p))
	_use(Vector3(0.02, FLOOR + 0.80, -0.47), 1.7, 0.15, func(): return "E: Read" if _here() else "", func(_p): read_letter(), 1)
	_use(tin.position + Vector3(0, 0.05, 0), 1.7, 0.15, func(): return "E: Open" if _here() and not GameState.g.get("cellarTin", false) else "", func(_p): open_tin(), 1)
	if GameState.g.get("cellarTin", false):
		_tin_lid.rotation.x = -1.9
		_tin_coins.visible = false


func _use(at: Vector3, r: float, pick: float, label: Callable, act: Callable, priority := 0) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = r
	u.pick_radius = pick
	u.priority = priority
	u.label = label
	u.used.connect(act)
	add_child(u)
	return u


func _box(called: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = called
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	add_child(b)
	return b


func _show_room(on: bool) -> void:
	room.visible = on
	if on:
		_write()


# ---------------------------------------------------------------- the book

func _here() -> bool:
	return down and state == "" and not GameState.ui_open


## Why the floor cannot open now, "" when it can.
func why_not() -> String:
	if not down and LostTrail.case_shut():
		return "A book with no title (stuck fast)"
	if not down:   # up again you may carry the cider
		if LostTrail.tucked() or Hands.cat_in_arms():
			return "Set %s down first" % GameState.g.get("catName", "Biscuit")
		var cocoa: Cocoa = get_parent().get_node_or_null("Cocoa")
		if cocoa and cocoa._hands_full():
			return "Your hands are full"
	var on := HOLE.grow(0.35)
	for g in get_tree().get_nodes_in_group("guests"):
		if g is Node3D and g.is_visible_in_tree() and _over(on, g):
			return "%s is standing in the way" % (g.data.name if g.get("data") is Dictionary else "Someone")
	return "%s is lying in the way" % GameState.g.get("catName", "Biscuit") if not down and _cat_on(on) else ""


func _cat_on(r: Rect2) -> bool:
	var cat = GameState.n.get("cat_pos")
	return cat is Vector3 and r.has_point(Vector2(to_local(cat).x, to_local(cat).z))


func _over(r: Rect2, who: Node3D) -> bool:
	var q := to_local(who.global_position)
	return r.has_point(Vector2(q.x, q.z))


func _book_label() -> String:
	if down or state != "" or GameState.ui_open or WakeState.on():
		return ""
	var bad := why_not()
	return bad if bad != "" else "E: Pull the book" if GameState.g.get("cellarFound", false) else "E: A book with no title"


func go_down(p: Node3D) -> void:
	if state != "" or down or WakeState.on() or why_not() != "":
		return
	_gears = GEARS_LATER if GameState.g.get("cellarFound", false) else GEARS
	_td = 1.5 + _gears
	_tw = _td + 1.95
	_end = _tw + 3.2
	var eye := _begin(p, "down")
	_at = [[0.0, eye.origin], [0.55, Vector3(-0.60, 1.60, 1.95)], [1.45, Vector3(-0.60, 1.60, 1.93)], [2.60, Vector3(0.64, EYE, 1.60)], [_tw, Vector3(0.62, EYE, 1.66)],
		[_tw + 0.55, Vector3(0.12, 1.50, 1.70)], [_tw + 1.6, Vector3(-0.92, -0.10, 1.71)], [_tw + 2.5, Vector3(-1.80, -1.13, 1.71)], [_end, FOOT + Vector3(0, EYE, 0)]]
	_look = [[0.0, Keyed.angles(eye.basis, 180.0)], [0.55, Vector3(-9, 178, 0)], [1.45, Vector3(-8, 178, 0)], [2.60, Vector3(-16, 122, 0)], [_td - 0.15, Vector3(-24, 112, 0)], [_td + 0.35, Vector3(-40, 104, 0)],
		[_tw - 0.3, Vector3(-34, 98, 0)], [_tw + 0.7, Vector3(-38, 91, 0)], [_tw + 1.6, Vector3(-24, 88, 0)], [_tw + 2.5, Vector3(-7, 58, 0)], [_end, Vector3(-6, 22, 0)]]


func go_up(p: Node3D) -> void:
	if state != "" or not down or why_not() != "":
		return
	var cat := get_parent().get_node_or_null("Cat") as Node3D
	if cat and _cat_on(HOLE.grow(0.35)):   # she waited on the trapdoor for you: unseen from here, she makes room
		cat.position = Vector3(-0.9, 0, 0.7)
		cat.set("path", [])
	_td = 0.1
	_tw = 0.9
	_end = SHUT + FALL + 1.0
	var eye := _begin(p, "up")
	_at = [[0.0, eye.origin], [0.8, FOOT + Vector3(0.05, EYE, 0)], [1.35, Vector3(-1.72, -1.10, 1.71)], [2.25, Vector3(-0.90, -0.05, 1.71)], [3.1, Vector3(0.10, 1.48, 1.70)], [3.6, Vector3(0.62, EYE, 1.60)], [4.4, TOP + Vector3(0, EYE, 0)], [_end, TOP + Vector3(0, EYE, 0)]]
	_look = [[0.0, Keyed.angles(eye.basis, -90.0)], [0.8, Vector3(18, -90, 0)], [2.25, Vector3(8, -90, 0)], [3.1, Vector3(-6, -84, 0)], [3.7, Vector3(-12, 0, 0)], [4.4, Vector3(-37, 102, 0)], [SHUT + FALL, Vector3(-40, 102, 0)], [SHUT + FALL + 0.4, Vector3(-38, 101, 0)], [_end, Vector3(-16, 96, 0)]]


func _begin(p: Node3D, way: String) -> Transform3D:
	_p = p
	state = way
	_t = 0.0
	_was = 0.0
	_steps = 0
	GameState.ui_open = true   # the night waits
	_dig()
	_show_room(true)
	var eye: Transform3D = global_transform.affine_inverse() * p.cam.global_transform
	_cam.fov = p.cam.fov
	_cam.global_transform = p.cam.global_transform
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.hands.set_shown(false, true)
	p.body.visible = false
	_cam.make_current()
	if _arm == null:
		_arm = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": 0.02}, false)
		add_child(_arm)
		_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		FpArm.make(_arm)
		for m in InnDress.meshes(_arm):   # the lantern over the chest hangs so near it burnt the cuff white
			Fire.put_on(m, Hands.LAMP_LAYER)
	_arm.visible = false
	get_tree().call_group("hud", "show_prompt", "")
	return Transform3D(eye.basis.orthonormalized(), eye.origin)


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if room.visible:
		var f := 0.93 + 0.07 * sin(Time.get_ticks_msec() * 0.0071) * sin(Time.get_ticks_msec() * 0.0033)
		for l in _lamps:
			l[0].light_energy = l[1] * f
	if _tap >= 0:
		_tap_t += dt
		casks[_tap].tap.rotation.y = 1.5 * smoothstep(0.0, 0.25, _tap_t) * (1.0 - smoothstep(2.5, 2.75, _tap_t))
		_spill.visible = _tap_t > 0.3 and _tap_t < 2.55
		if _spill.visible:
			Sfx.bed("cocoa", _spill.global_position, 0.6)
		if _tap_t > 2.9:
			_tap = -1
	if state == "":
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p:
			var q := to_local(p.global_position)
			var under := q.y < -1.0 and q.y > FLOOR - 1.0 and q.x > -4.2 and q.x < 0.6 and q.z > -1.8 and q.z < 2.5 or TunnelWay.inside(q)
			if under != down:   # out by the tunnel or in by it; or dawn, or Unstuck, put you somewhere else
				down = under
				_p = p
				_show_room(down)
				if down and not GameState.g.get("cellarFound", false):
					GameState.g["cellarFound"] = true
		return
	_was = _t
	_t += minf(dt, 0.05)   # a slow frame does not skip the show
	pose(_t)
	_beats()
	if _t >= _end:
		_finish()


func _passed(at: float) -> bool:
	return _was < at and _t >= at


## Everything as it is `t` seconds in.
func pose(t: float) -> void:
	var walk := 0.0
	var a := 0.0
	var sink := 0.0
	if state == "down":
		var tip := smoothstep(0.62, 1.22, t) * (1.0 - smoothstep(1.55, 1.95, t))
		_book.rotation.x = 0.62 * tip
		var run := smoothstep(1.5, 1.6, t) * (1.0 - smoothstep(_td - 0.1, _td, t))
		_books.position = Vector3(sin(t * 71.0), absf(sin(t * 53.0)), 0) * 0.0016 * run
		sink = smoothstep(_td, _td + 0.09, t)
		a = smoothstep(_td + 0.45, _td + 1.95, t) * (1.0 - _fall(_tw + 1.95, t))
		walk = smoothstep(_tw, _tw + 0.3, t) * (1.0 - smoothstep(_end - 0.4, _end, t))
		_hand(t)
	else:
		sink = 1.0 - smoothstep(SHUT + FALL + 0.3, SHUT + FALL + 0.42, t)   # the catch lifts it flush again
		a = smoothstep(_td, _td + 1.4, t) * (1.0 - _fall(SHUT, t))
		walk = smoothstep(_tw, _tw + 0.3, t) * (1.0 - smoothstep(3.3, 3.6, t))
	room.visible = t >= _td if state == "down" else t < SHUT + FALL   # its lamps would shine up through the floor
	hinge.rotation.x = OPEN * a
	hinge.position.y = -DROP * sink * (1.0 - smoothstep(0.0, 0.25, a)) if t < _end - 0.02 else 0.0
	_glow.light_energy = (2.4 if state == "down" else 0.9) * smoothstep(0.02, 0.6, a)
	var at: Vector3 = Keyed.at(_at, t) + Vector3(0, 0.014 * sin(t * 13.0) * walk, 0)
	_cam.global_transform = (global_transform * Keyed.pose(at, Keyed.at(_look, t))).orthonormalized()


## The trapdoor coming down of its own weight.
func _fall(from: float, t: float) -> float:
	var k := clampf((t - from) / FALL, 0.0, 1.0)
	return k * k * (1.6 - 0.6 * k)


## Your right mitten, on the book's head as it tips.
func _hand(t: float) -> void:
	var k := smoothstep(0.25, 0.60, t) * (1.0 - smoothstep(1.35, 1.75, t))
	_arm.visible = k > 0.001
	if not _arm.visible:
		return
	var eye := global_transform.affine_inverse() * _cam.global_transform
	var flat := Basis(Vector3.UP, eye.basis.get_euler().y)
	var to := to_local(_book.global_transform * Vector3(0, 0.235, 0.050))
	var rest := eye.origin + eye.basis * Vector3(0.34, -0.62, -0.28)
	var sh := eye.origin + flat * Vector3(0.36, -0.95, -0.12)   # up from below, so the mitten shows over its cuff
	FpArm.hold(_arm, global_transform * rest.lerp(to, k), global_basis * (flat * Vector3.LEFT), global_transform * sh, ARM_K)


func _beats() -> void:
	var over := to_global(Vector3(HOLE.get_center().x, 0.1, HOLE.get_center().y))
	if state == "down":
		if _passed(0.62):
			Sfx.play("book_tip", _case.global_position + Vector3.UP * 1.4)
		for k in 3:   # the works: three turns, each with a jolt and a breath of dust
			if (_gears > 2.0 or k == 0) and _passed(1.5 + k * 0.9):
				Sfx.play("secret_gears", _case.global_position + Vector3.UP * 0.8)
				_puff(k * 2, 2)
		if _passed(_td):
			Sfx.play("hatch_drop", over)
			_puff(0, 6)
		if _passed(_td + 0.42):
			Sfx.play("hatch_open", over)
		if _passed(_tw + 1.95):
			Sfx.play("hatch_shut", over)
		_tread(_tw + 0.25, _tw + 2.75, 8)
	else:
		if _passed(_td):
			Sfx.play("hatch_open", over)
		if _passed(SHUT):
			Sfx.play("hatch_shut", over)
		if _passed(SHUT + FALL):
			_puff(0, 6)
		if _passed(SHUT + FALL + 0.3):
			Sfx.play("book_tip", over, 0.6)
		_tread(_tw + 0.2, 3.45, 8)


func _tread(from: float, to: float, n: int) -> void:
	var k := int(clampf((_t - from) / (to - from), 0.0, 1.0) * n)
	if k > _steps:
		_steps = k
		Sfx.play("step_boards", _cam.global_position - Vector3.UP * 1.5, 0.8)


func _puff(from: int, n: int) -> void:
	for i in range(from, from + n):
		_dust[i].restart()


func _finish() -> void:
	var was := state
	pose(_end)
	state = ""
	down = was == "down"
	hinge.rotation.x = 0.0
	hinge.position.y = 0.0
	_book.rotation.x = 0.0
	_books.position = Vector3.ZERO
	_glow.light_energy = 0.0
	_arm.visible = false
	_show_room(down)
	if not is_instance_valid(_p):
		GameState.ui_open = false
		return
	var look: Vector3 = _look[-1][1]
	_p.global_position = to_global((FOOT if down else TOP) + Vector3(0, 0.02, 0))
	_p.rotation = Vector3(0, global_rotation.y + deg_to_rad(look.y), 0)
	_p.cam.rotation = Vector3(deg_to_rad(look.x), 0, 0)
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	PhysicsServer3D.body_set_state(_p.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _p.global_transform)
	_p.trail.clear()   # nobody is put back up through the floor (unstuck.gd)
	_p.cam.make_current()
	_p.body.visible = true
	_p.hands.set_shown(true, true)
	_p.set_physics_process(true)
	GameState.ui_open = false
	if down and not GameState.g.get("cellarFound", false):
		GameState.g["cellarFound"] = true
		get_tree().call_group("hud", "note", "You found Ada's secret cellar.")


# ---------------------------------------------------------------- the cider

## g.cellar: for each cask null, or [the night it was filled, mugs left].
static func casks_of() -> Array:
	var c = GameState.g.get("cellar")
	if not c is Array or c.size() != 3:
		c = [null, null, null]
		GameState.g["cellar"] = c
	return c


static func age(i: int) -> int:
	var c = casks_of()[i]
	return int(GameState.g.night) - int(c[0]) if c else -1


## How good it is: "" (not yet), then as the treats have it.
static func quality(nights: int) -> String:
	return "perfect" if nights >= BEST else "good" if nights >= RIPE else "plain" if nights >= YOUNG else ""


static func _nights(n: int) -> String:
	return "tomorrow" if n == 1 else "in %d nights" % n


func _cask_label(i: int) -> String:
	if not _here() or _tap >= 0:
		return ""
	var a := age(i)
	if a < 0:
		return "E: Fill with apple juice (%d coins)" % JUICE if int(GameState.g.coins) >= JUICE else "Apple juice costs %d coins" % JUICE
	if a < YOUNG:
		return "Cider, ready " + _nights(YOUNG - a)
	var cocoa: Cocoa = get_parent().get_node_or_null("Cocoa")
	if not Treats.held().is_empty() or cocoa and cocoa._hands_full():
		return "Your hands are full"
	return "E: Pour two mugs of " + {"plain": "young cider (better %s)" % _nights(RIPE - a), "good": "good cider (best %s)" % _nights(BEST - a), "perfect": "Ada's best cider"}[quality(a)]


func use_cask(i: int) -> void:
	if not _cask_label(i).begins_with("E:"):
		return
	var all := casks_of()
	var at: Vector3 = casks[i].use.global_position
	if all[i] == null:
		GameState.g.coins = int(GameState.g.coins) - JUICE
		all[i] = [int(GameState.g.night), MUGS]
		Sfx.play("cask_fill", at)
	else:
		_tap = i
		_tap_t = 0.0
		_spill.position = Vector3(CASKS[i], FLOOR + 0.27 + 0.02, CASK_Z + 0.448)
		Sfx.play("cask_tap", at)
		GameState.n["treat"] = {"k": "cider", "left": 2, "q": quality(age(i))}
		all[i][1] = int(all[i][1]) - 2
		if all[i][1] <= 0:
			all[i] = null
	_write()
	GameState.save_game()


## What each slate says.
func _write() -> void:
	for i in casks.size():
		var a := age(i)
		casks[i].slate.text = "Empty" if a < 0 else "New" if a == 0 else "1 night" if a == 1 else "%d nights" % a


func read_letter() -> void:
	Sfx.play("paper")
	get_tree().call_group("hud", "note", LETTER[_line])
	_line = (_line + 1) % LETTER.size()


func open_tin() -> void:
	if GameState.g.get("cellarTin", false):
		return
	GameState.g["cellarTin"] = true
	GameState.g.coins = int(GameState.g.coins) + SAVINGS   # hud_top.gd plays the coins
	GameState.g.earned = int(GameState.g.get("earned", 0)) + SAVINGS
	var tw := create_tween()
	tw.tween_property(_tin_lid, "rotation:x", -1.9, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_callback(func(): _tin_coins.visible = false)
	get_tree().call_group("hud", "note", "Ada's savings: %d coins." % SAVINGS)
	GameState.save_game()
