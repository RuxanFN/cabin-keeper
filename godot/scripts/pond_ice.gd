class_name PondIce
extends Node3D
## The lid on Ada's pond (Christian, 2026-12-28): it stays frozen over until Old Halvard lends you his ice pick, on night 2 (story.gd `halvard`).
## Three hits off the end of the dock: the cracks run further each time and open up (pond_ice.gdshaderinc `uCrack`), splinters lie round the pit, and
## the third breaks it open, for good, along those very cracks: they are the seams between its `plates`.
## A child of Pond. `g.ice` 0..3 hits, `g.icePick` "" / "lent" / "back".

const HITS := 3
const REACH := 2.6            ## m from the middle of the hole
const RUN := [0.0, 0.42, 0.80, 1.18]   ## how far the cracks have run after each hit, in hole radii
const F := preload("res://scripts/felling.gd")
const SHARD := preload("res://shaders/pond_shard.gdshader")
const RAISE := 0.40           ## s up over the shoulder
const FALL := 0.15            ## s down
const STUCK := 0.16           ## s the point stays in the ice

var pond: Pond
var use: Usable
var broke := false            ## it went in this visit, for the check
var _swing := -1.0            ## s into a blow, -1: none
var _hit := false
var _run := 0.0               ## how far the cracks are drawn
var _chips: GPUParticles3D
var _puff: GPUParticles3D
var _bits: Array = []         ## splinters on the ice
var _splinter: StandardMaterial3D


static func hits() -> int:
	return int(GameState.g.get("ice", 0))


static func open() -> bool:
	return hits() >= HITS


static func lent() -> bool:
	return GameState.g.get("icePick", "") == "lent"


func _init(p: Pond) -> void:
	pond = p
	name = "PondIce"


func _ready() -> void:
	position = Vector3(Pond.HOLE.x, 0.02, Pond.HOLE.y)
	use = Usable.new()
	use.radius = REACH
	use.pick_radius = 1.1
	use.pick_height = 0.1
	use.label = _label
	use.used.connect(func(_p): swing())
	add_child(use)
	var ice := Fx.snow_crumb()   # splinters of the sheet, in its own pale blue
	ice.albedo_color = Color(0.60, 0.74, 0.83)
	ice.roughness = 0.2
	ice.metallic_specular = 0.5
	ice.emission = Color(0.05, 0.09, 0.14)
	_splinter = ice
	_chips = Fx.crumbs(46, 0.9, 0.022, ice)
	var pm := _chips.process_material as ParticleProcessMaterial
	pm.spread = 62.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.8
	add_child(_chips)
	_puff = Fx.powder(12, 0.9, 0.22)
	pm = _puff.process_material as ParticleProcessMaterial
	pm.spread = 80.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.8
	add_child(_puff)
	_run = RUN[mini(hits(), HITS)]
	show_ice()
	_litter()


## The sheet as it stands: whole, cracked or open.
func show_ice() -> void:
	pond.ice_mat.set_shader_parameter("uOpen", 1.0 if open() else 0.0)
	pond.ice_mat.set_shader_parameter("uCrack", _run)
	for n in pond.wet:
		n.visible = open()


func _label() -> String:
	if open() or _swing >= 0.0:
		return ""
	if not lent():
		return "Frozen solid"
	return "E: break ice"


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func swing() -> void:
	if _swing >= 0.0 or open() or not lent():
		return
	var h := _hands()
	if h:
		h.select_slot("icepick")
	_swing = 0.0
	_hit = false
	Sfx.play("axe_swing", null, 0.8, 0.9)


func strike() -> void:
	var g := GameState.g
	g["ice"] = mini(HITS, hits() + 1)
	var k := hits()
	var at := global_position
	_chips.amount_ratio = [0.0, 0.45, 0.7, 1.0][k]
	_chips.restart()
	_puff.restart()
	# a hard knock, the crack running off through the sheet (lower and longer each time), and splinters
	Sfx.play("land_ice", at, 1.0, 1.0 - 0.1 * k)
	Sfx.play("fell_crack", at, 0.6 + 0.2 * k, 1.75 - 0.25 * k)
	Sfx.play("crash_glass", at, 0.12 + 0.14 * k, 1.5 - 0.2 * k)
	var p := get_tree().get_first_node_in_group("player")
	if p and "_dip_v" in p:
		p._dip_v = (0.3 + 0.12 * k) * GameState.sway()
	create_tween().tween_method(func(x: float):
		_run = x
		pond.ice_mat.set_shader_parameter("uCrack", x), _run, RUN[k], 0.16 if k < HITS else 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_litter()
	if k >= HITS:
		get_tree().create_timer(0.13).timeout.connect(_break)
	GameState.save_game()


## Splinters knocked out of it, lying where they slid: more after each hit, none once it is open.
func _litter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var cuts := plates()
	var want := 0 if open() else hits() * 11
	while _bits.size() > want:
		_bits.pop_back().queue_free()
	for i in want:
		var a := rng.randf() * TAU
		var r := 0.10 + 0.55 * pow(rng.randf(), 1.6)
		var k := lerpf(0.10, 0.035, r / 0.65) * rng.randf_range(0.5, 1.3)
		var turn := Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		if i < _bits.size():
			continue
		var s := MeshInstance3D.new()
		s.mesh = _plate(PackedVector2Array(Array(cuts[i % cuts.size()][1]).map(func(v): return v * k)), 0.35 * k)
		s.material_override = _splinter
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		_bits.append(s)
		s.rotation = turn
		var to := Vector3(cos(a) * r, 0.22 * k, sin(a) * r)
		s.position = to
		if is_inside_tree() and _hit:   # out of the pit, and skidding to a stop
			s.position = to * Vector3(0.1, 1.0, 0.1)
			s.create_tween().tween_property(s, "position", to, rng.randf_range(0.25, 0.6)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)


const PLATES := 15
const THICK := 0.05           ## m
const DEEP := 1.9             ## m they sink: gone in the dark by then

## The middles of the plates, in hole radii: small where the pick goes in, bigger to the rim, no two alike.
static func seeds() -> PackedVector2Array:
	var at := PackedVector2Array()
	for i in PLATES:
		var a := i * 2.4 + sin(i * 7.3) * 0.28
		at.append(Vector2(cos(a), sin(a)) * 0.90 * pow(float(i) / (PLATES - 1), 0.72) * (1.0 + sin(i * 4.1) * 0.06) + Vector2(0.04, 0.02))
	return at


## How crooked their seams are, in hole radii (pond_ice.gdshaderinc `warp` is the same sum); none at the rim, which is the hole's own edge.
static func warp(q: Vector2) -> Vector2:
	return Vector2(sin(q.y * 11.0 + 1.3) * 0.015 + sin(q.y * 37.0 + q.x * 9.0) * 0.011, sin(q.x * 12.0 + 4.1) * 0.015 + sin(q.x * 33.0 - q.y * 8.0 + 2.0) * 0.011) * (1.0 - smoothstep(0.8, 1.0, q.length()))


## The lid over the hole cut into plates, each its corners round its own middle: [middle, corners].
static func plates() -> Array:
	var rim := PackedVector2Array()
	for i in 60:
		var a := i * TAU / 60.0
		rim.append(Vector2(cos(a), sin(a)) * Pond.HOLE_R * (1.0 + sin(a * 5.0) * 0.06))   # pond_ice.gdshader's hole
	var at := PackedVector2Array(Array(seeds()).map(func(v): return v * Pond.HOLE_R))
	var out := []
	for i in PLATES:
		var cell := rim
		for j in PLATES:
			if j != i:   # no nearer to that one than to this
				var n := (at[j] - at[i]).normalized()
				var m := (at[i] + at[j]) * 0.5
				var t := n.orthogonal() * 4.0
				var kept := Geometry2D.intersect_polygons(cell, PackedVector2Array([m + t, m - t, m - t - n * 4.0, m + t - n * 4.0]))
				cell = kept[0] if not kept.is_empty() else PackedVector2Array()
		var crooked := PackedVector2Array()
		for j in cell.size():   # its straight sides, broken as crooked as the cracks
			var a := cell[j]
			var b := cell[(j + 1) % cell.size()]
			var n := maxi(1, ceili(a.distance_to(b) / 0.04))
			for k in n:
				var v := a.lerp(b, float(k) / n) / Pond.HOLE_R
				crooked.append((v + warp(v)) * Pond.HOLE_R)
		var slim := Geometry2D.offset_polygon(crooked, -0.008)
		if slim.is_empty():
			continue
		var c := Vector2.ZERO
		for v in slim[0]:
			c += v / slim[0].size()
		out.append([c, PackedVector2Array(Array(slim[0]).map(func(v): return v - c))])
	return out


## The ice of the sheet itself at `from`, for a piece of it; `top` is the world height of the water it may sink under.
static func look(p: Pond, from: Vector3, top: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHARD
	for u in ["uPond", "uHole", "uSeed"]:
		mat.set_shader_parameter(u, p.ice_mat.get_shader_parameter(u))
	mat.set_shader_parameter("uOpen", 0.0)
	mat.set_shader_parameter("uFrom", from)
	mat.set_shader_parameter("uTop", top)
	mat.render_priority = 1   # after the water
	return mat


## One of them: the sheet's own top, its broken sides and its underside.
static func _plate(corners: PackedVector2Array, thick := THICK) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(corners)
	for y in [0.0, -thick]:
		st.set_normal(Vector3.UP if y == 0.0 else Vector3.DOWN)
		for i in idx:
			st.add_vertex(Vector3(corners[i].x, y, corners[i].y))
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var o := (a + b).normalized()
		st.set_normal(Vector3(o.x, 0, o.y))
		for v in [[a, 0.0], [a, -thick], [b, -thick], [a, 0.0], [b, -thick], [b, 0.0]]:
			st.add_vertex(Vector3(v[0].x, v[1], v[0].y))
	return st.commit()


## It gives way: the hole is there at once, under the sheet's own plates, which tip, bob and sink away into the dark.
func _break() -> void:
	broke = true
	show_ice()
	Sfx.play("fell_crack", global_position, 1.0, 0.8)
	Sfx.play("fish_splash", global_position, 1.0, 0.75)
	pond.fishing.splash_at(Vector3(Pond.HOLE.x, 0.0, Pond.HOLE.y))
	for i in 3:
		pond.ring(Pond.HOLE.x + randf_range(-0.3, 0.3), Pond.HOLE.y + randf_range(-0.3, 0.3), 1.3)
	for P: Array in plates():
		var c := Vector3(P[0].x, 0.0, P[0].y)
		var s := MeshInstance3D.new()
		s.mesh = _plate(P[1])
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := look(pond, position + c, global_position.y - 0.031)   # a hair over the water (pond.gd)
		mat.set_shader_parameter("uCrack", RUN[HITS])
		s.material_override = mat
		add_child(s)
		s.position = c
		var out := c.normalized() if c.length() > 0.05 else Vector3.RIGHT
		var axis := Vector3(out.z, 0, -out.x)
		var tip := randf_range(0.10, 0.24)
		var tw := s.create_tween()
		tw.tween_property(s, "quaternion", Quaternion(axis, -tip), 0.20).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "position", c + Vector3(0, 0.035, 0), 0.20).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "quaternion", Quaternion(axis, tip * 0.35), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "position", c + Vector3(0, -0.012, 0), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(0.1, 1.6))
		var down := randf_range(3.2, 4.6)   # one end first, slowly and then faster, turning as it goes, and in under the middle so the rim does not cut it off
		tw.tween_property(s, "position", c * 0.55 + Vector3(0, -DEEP, 0), down).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(s, "quaternion", Quaternion(Vector3.UP, randf_range(-0.6, 0.6)) * Quaternion(axis, randf_range(0.6, 1.1)), down).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(s.queue_free)
	get_tree().call_group("hud", "note", "The ice gives way. Open water, and something moving in it.")


# ---------------------------------------------------------------- the blow (felling.gd's swing from above)

func _show(P: Dictionary) -> void:
	var h := _hands()
	if h:
		h.axe_pose = {"x": P.at.x, "y": P.at.y, "z": P.at.z, "rx": 0.35, "rz": 0.0, "w": 0.5, "q": P.q, "left": P.left, "turn": P.turn, "over": true, "glint": 0.0}


func _process(dt: float) -> void:
	if _swing < 0.0:
		return
	var h := _hands()
	if h == null or not lent() or GameState.n.get("sel") != "icepick" or GameState.n.get("handsFree", false):
		_swing = -1.0
		if h:
			h.axe_pose = {}
		return
	_swing += dt
	var t := _swing
	var rest := F._pose("rest")
	var over := F._pose("over")
	var down := F._pose("down")
	var land := RAISE + FALL
	if t < RAISE:
		_show(F._blend(rest, over, smoothstep(0.0, 1.0, t / RAISE)))
	elif t < land:
		var k := (t - RAISE) / FALL
		_show(F._arc(over, F._pose("drop"), down, k * k * 0.65 + k * 0.35))
	elif t < land + STUCK:
		_show(down)
	else:
		_show(F._blend(down, rest, smoothstep(0.0, 1.0, (t - land - STUCK) / 0.34)))
	if t >= land and not _hit:
		_hit = true
		strike()
	if t >= land + STUCK + 0.34:
		_swing = -1.0
		h.axe_pose = {}


## The left button hits too, as with the axe.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and not GameState.ui_open \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and lent() and not open() and GameState.n.get("sel") == "icepick" and not GameState.n.get("handsFree", false):
		var p := get_tree().get_first_node_in_group("player")
		if p and p.get("_target") == use:
			swing()
			GameState.n["clickUsed"] = true
