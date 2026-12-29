class_name PondIce
extends Node3D
## The lid on Ada's pond (Christian, 2026-12-28): it stays frozen over until Old Halvard lends you his ice pick, on night 2 (story.gd `halvard`).
## Three hits off the end of the dock: the cracks run further each time (pond_ice.gdshader `uCrack`), and the third breaks it open, for good.
## A child of Pond. `g.ice` 0..3 hits, `g.icePick` "" / "lent" / "back".

const HITS := 3
const REACH := 2.6            ## m from the middle of the hole
const RUN := [0.0, 0.42, 0.80, 1.18]   ## how far the cracks have run after each hit, in hole radii
const F := preload("res://scripts/felling.gd")
const RAISE := 0.40           ## s up over the shoulder
const FALL := 0.15            ## s down
const STUCK := 0.16           ## s the point stays in the ice

static var _look: BaseMaterial3D
var pond: Pond
var use: Usable
var broke := false            ## it went in this visit, for the check
var _swing := -1.0            ## s into a blow, -1: none
var _hit := false
var _run := 0.0               ## how far the cracks are drawn
var _chips: GPUParticles3D
var _puff: GPUParticles3D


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
	_chips = Fx.crumbs(46, 0.9, 0.022, Fx.snow_crumb())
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
	return "E: break the ice"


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
		p._dip_v = (0.3 + 0.12 * k) * float(GameState.settings.get("bob", 1.0))
	create_tween().tween_method(func(x: float):
		_run = x
		pond.ice_mat.set_shader_parameter("uCrack", x), _run, RUN[k], 0.16 if k < HITS else 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if k >= HITS:
		get_tree().create_timer(0.13).timeout.connect(_break)
	GameState.save_game()


## The clay's own look with a little cold light in it: under the yellow lantern the blue ice went olive.
static func _shard_look(m: MeshInstance3D) -> Material:
	if _look == null:
		_look = m.get_active_material(0).duplicate() as BaseMaterial3D
		_look.emission_enabled = true
		_look.emission_texture = _look.albedo_texture
		_look.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_look.emission = Color(0.16, 0.24, 0.40)
		_look.albedo_color = Color(1.0, 1.0, 1.25)
	return _look


## It gives way: the hole is there at once, under plates of ice that tip, bob and go down.
func _break() -> void:
	broke = true
	show_ice()
	Sfx.play("fell_crack", global_position, 1.0, 0.8)
	Sfx.play("fish_splash", global_position, 1.0, 0.75)
	pond.fishing.splash_at(Vector3(Pond.HOLE.x, 0.0, Pond.HOLE.y))
	for i in 3:
		pond.ring(Pond.HOLE.x + randf_range(-0.3, 0.3), Pond.HOLE.y + randf_range(-0.3, 0.3), 1.3)
	for i in 13:
		var s := Hands.clone_item("Ice_shard%d" % (1 + i % 3))
		if s == null:
			continue
		var a := i * 2.4
		var r := 0.24 * sqrt(float(i))
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			m.material_override = _shard_look(m)
		add_child(s)
		s.position = Vector3(cos(a) * r, -0.045, sin(a) * r)
		s.rotation.y = a * 1.7
		var flat := s.quaternion
		var tip := Quaternion(Vector3(sin(a), 0, -cos(a)), randf_range(0.25, 0.6)) * flat
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(0.03, 0.12)
		var tw := s.create_tween()
		tw.tween_property(s, "quaternion", tip, 0.22).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "position", s.position + out + Vector3(0, 0.07, 0), 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "quaternion", flat, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "position", s.position + out * 1.4 + Vector3(0, -0.005, 0), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(0.3, 1.8))
		tw.tween_property(s, "position:y", -0.22, randf_range(1.0, 1.8)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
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
