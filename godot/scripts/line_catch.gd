class_name LineCatch
extends Node3D
## What you caught, hanging from the rod's tip till you take it (Christian, 2026-12-25): walk about with it, look at it, E or a click
## puts it in the pail. A child of the hands' own world (Hands.view_root), so it never pokes into a wall; it swings in the real one.
## `g.lineCatch` says what hangs there ("" nothing, "perch", "find:boot"), saved, so it is still there with another tool out, in another
## scene or the next day. fishing.gd hauls it up out of the water; Hands carries the rod by `pose` and keeps it still while you look round at it.

const LINE := 0.13        ## m from the tip to its mouth
const HAUL := 0.55        ## s from the water to your rod
const LOOK_AT := 0.09     ## m off its middle line you can look and still mean it
const DRAG := 1.1
const LAYER := 1 << 17    ## its own light shines on this, not on the mittens

var model: Node3D
var _key := ""
var _half := 0.2          ## half as long as it is drawn
var _k := 1.0             ## how much bigger than life
var _mouth := Vector3.ZERO
var _upright := false     ## it hangs by its top (a bottle's neck, the watch's crown), not by its +X end like a fish or the boot
var _p := Vector3.ZERO    ## its middle, in the world, and its speed
var _v := Vector3.ZERO
var _tip := Vector3.ZERO  ## last frame's, in the world
var _from := 0.0          ## m of line out as the haul began
var _age := 99.0          ## s since then
var _next := 4.0          ## when it flops again
var _flop := 0.0
var _flap := 0.0          ## where its tail is in the beat
var _twist := 0.0
var _seen := false
var _body: MeshInstance3D
var _im := ImmediateMesh.new()
var _line := MeshInstance3D.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame, like the rod
	_line.mesh = _im
	_line.material_override = load("res://scripts/fishing.gd").line_look()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.extra_cull_margin = 10.0
	add_child(_line)
	var lamp := OmniLight3D.new()   # the snow's light back on the side you see: against the sky it was a black shape
	lamp.position = Vector3(0.1, 0.2, 0.1)
	lamp.omni_range = 3.0
	lamp.omni_attenuation = 0.5
	lamp.light_color = Color("fff1e0")
	lamp.light_energy = 0.32
	lamp.light_cull_mask = LAYER
	add_child(lamp)


static func key() -> String:
	return GameState.g.get("lineCatch", "")


## Up it comes from `at` (in the world), nose first.
func haul(what: String, at: Vector3) -> void:
	GameState.g["lineCatch"] = what
	_build()
	_p = at
	_v = Vector3.ZERO
	_from = -1.0
	_age = 0.0
	_next = 3.5


func _build() -> void:
	if model:
		model.queue_free()
	model = null
	_body = null
	_key = key()
	_age = 99.0
	_p = Vector3.INF
	if _key == "":
		return
	var find := _key.begins_with("find:")
	model = Hands.clone_item(FishData.FINDS[_key.get_slice(":", 1)].model if find else "Fish_" + _key, find)
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 | LAYER
	var box := CarTrunk._box(model)
	_upright = _key in ["find:bottle", "find:watch"]
	var long := box.size.y if _upright else box.size.x
	_k = clampf(2.3 - long * 1.6, 1.15, 2.0)   # held up a little bigger, so you can admire it; the long ones are big enough
	_mouth = Vector3(box.get_center().x, box.end.y, box.get_center().z) if _upright else Vector3(box.end.x, box.get_center().y, box.get_center().z)
	if not find:
		_mouth = (model.find_child("*Mouth", true, false) as Node3D).position
		_body = model.find_child("*Body", true, false) as MeshInstance3D
	_half = long * _k * 0.5
	model.scale = Vector3.ONE * _k


## `cam`: the eye in the world. `tip`: the rod's, in view space. `shown`: the rod is in your hands.
func step(dt: float, cam: Transform3D, tip: Vector3, shown: bool) -> void:
	if _key != key():
		_build()
	visible = shown and model != null
	if not visible:
		_seen = false
		_p = Vector3.INF
		return
	var to := cam * tip
	var rest := LINE + _half
	if not _p.is_finite() or _p.distance_to(to) > 6.0:   # the rod just came out, or you were put somewhere else
		_p = to + Vector3.DOWN * rest
		_v = Vector3.ZERO
		_tip = to
	if _from < 0.0:
		_from = _p.distance_to(to)
		_tip = to
	_age += dt
	var out := lerpf(rest, _from, pow(1.0 - minf(_age / HAUL, 1.0), 2.0)) if _age < HAUL else rest
	var n := clampi(ceili(dt / 0.008), 1, 16)
	var h := minf(dt, 0.128) / n
	for i in n:   # a weight on a string, in small steps
		var at := _tip.lerp(to, float(i + 1) / n)
		var was := _p
		_v += Vector3.DOWN * 9.8 * h
		_v *= exp(-DRAG * h)
		_p += _v * h
		_p = at + (_p - at).normalized() * out
		if h > 0.0:
			_v = ((_p - was) / h).limit_length(3.5)   # a hard turn must not throw it over the rod
	_tip = to
	_place(dt, cam.affine_inverse() * _p, tip)


func _place(dt: float, mid: Vector3, tip: Vector3) -> void:
	var nose := (tip - mid).normalized()
	_next -= dt
	if _next < 0.0:   # it isn't done yet
		_next = randf_range(4.0, 9.0)
		_flop = randf_range(0.35, 0.6)
		_v += Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))
	_flop = lerpf(_flop, 0.0, 1.0 - exp(-dt * 2.2))
	var fight := maxf(_flop, 0.8 * exp(-_age * 1.3))   # thrashing as it bursts out
	_flap = wrapf(_flap + dt * (3.0 + 26.0 * minf(fight * 2.0, 1.0)), 0.0, TAU)
	if _body:
		_body.set_blend_shape_value(_body.find_blend_shape_by_name("Flop"), sin(_flap) * (0.1 + fight))
	_twist = 0.45 * sin(Time.get_ticks_msec() * 0.0007) + fight * 0.9 * sin(_flap * 0.5)
	var side := (-mid - nose * (-mid).dot(nose)).normalized().rotated(nose, _twist)   # its flank to you, turning a little
	model.basis = (Basis(nose.cross(side), nose, side) if _upright else Basis(nose, side.cross(nose), side)) * Basis.from_scale(Vector3.ONE * _k * smoothstep(-0.05, 0.12, _age))
	var mouth := mid + nose * _half
	model.position = mouth - model.basis * _mouth
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_LINES)
	_im.surface_add_vertex(tip)
	_im.surface_add_vertex(mouth)
	_im.surface_end()
	var off := INF
	for i in 5:
		var q := mouth - nose * _half * 0.5 * i
		off = minf(off, Vector2(q.x, q.y).length() if q.z < 0.0 else INF)
	_seen = _age > HAUL and off < LOOK_AT * (1.4 if _seen else 1.0)   # a little past its edge once you have it, so the prompt never flickers


## You are looking at it, near enough to take.
func looked_at() -> bool:
	return visible and _seen


func prompt() -> String:
	var name_: String = "it" if _key.begins_with("find:") else "Old Whiskers" if _key == "sturgeon" else "the " + String(FishData.TYPES[_key].name).to_lower()
	return "E: take %s off the line" % name_


func interact(_player: Node3D) -> void:
	take()


## Off the line: a fish goes in the pail, a find you have already.
func take() -> void:
	var k := key()
	if k == "":
		return
	GameState.g["lineCatch"] = ""
	if not k.begins_with("find:"):
		Pond.bag().append(k)
		GameState.n["fishStock"] = Pond.bag().size()
		get_tree().call_group("pond", "sync_pail")
		get_tree().call_group("hud", "note", "Into the pail. %d fish in it now." % Pond.bag().size())
	Sfx.play("fish_land")
	GameState.save_game()


## How the rod is carried with it on: lifted and leant out to the left, so it hangs clear of where you look, its tip dipping to the weight (rod_anim.gd).
func pose() -> Dictionary:
	return {"rx": 0.06, "ry": 0.5, "rz": 0.22, "load": 0.12 + _half * 0.9 + 0.12 * _flop * sin(_flap), "rate": 7.0}
