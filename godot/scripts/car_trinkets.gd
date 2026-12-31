class_name CarTrinkets
extends Node3D
## A trinket on the keeper's car's dash (Kevin's pick, 2026-12-13), bought and chosen at the garage (garage.gd), "Dash"
## category (decor.gd PAINT_CATS "cardash"): a carved moose bobblehead whose head nods and wobbles on its spring with every
## bump, turn and stop, a snow globe whose flakes stir when the car jolts, or a carved owl. They stand on the dash top
## (car_cabin.py `TrinketSpot`); models: car_trinkets.glb (build_car_trinkets.py). decor.gd calls `show_id` (also for a preview).

const MODELS := preload("res://assets/models/car_trinkets.glb")
const NODES := {"moose": "Trinket_moose", "globe": "Trinket_globe", "owl": "Trinket_owl"}
const SPOT := Vector3(0.16, 1.244, -0.36)   ## car-local fallback for TrinketSpot
const BOB_K := 150.0                        ## the bobblehead's spring (about 2 Hz) and damping
const BOB_C := 3.2
const BOB_MAX := 0.5                        ## rad

var car: VehicleBody3D
var shown := ""
var _items := {}           ## id -> Node3D
var _src: Node             ## what they hang under
var _bob: Node3D
var _bob_rest: Basis
var _bob_a := Vector2.ZERO  ## pitch, roll (rad)
var _bob_v := Vector2.ZERO
var _last_v := Vector3.ZERO
var _flakes: Array = []     ## [node, rest position]
var _stir := 0.0


func _ready() -> void:
	car = get_parent()
	add_to_group("car_trinkets")
	var m: Node3D = car.get_node("Model").find_child("TrinketSpot")
	position = car.global_transform.affine_inverse() * m.global_position if m else SPOT
	rotation.y = 0.35   # turned a little toward the driver
	var src := MODELS.instantiate()
	_src = src
	add_child(src)
	for id in NODES:
		var o: Node3D = src.get_node(NODES[id])
		o.position = Vector3.ZERO
		o.visible = false
		_items[id] = o
	_bob = _items.moose.find_child("Bob", true, false)
	if _bob:
		_bob_rest = _bob.basis
	for mi in _items.globe.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Glass"):
			var g := StandardMaterial3D.new()
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(0.86, 0.92, 0.95, 0.14)
			g.roughness = 0.04
			g.metallic_specular = 0.9
			g.cull_mode = BaseMaterial3D.CULL_BACK
			mi.material_override = g
		elif mi.name.begins_with("Flake"):
			_flakes.append([mi, mi.position])
	show_id(selected())


static func selected() -> String:
	var d = GameState.g.get("decor", {})
	return String(d.get("sel", {}).get("cardash", "ada")) if d is Dictionary else "ada"


## decor.gd: the chosen trinket, "ada" (bare dash) or a preview.
func show_id(id: String) -> void:
	shown = id
	for k in _items:
		_items[k].visible = k == id
		if _items[k].visible and _items[k].get_parent() == null:
			_src.add_child(_items[k])
		elif not _items[k].visible and _items[k].get_parent():   # out of the car: their 150 pieces rode along unseen, moved on every frame
			_src.remove_child(_items[k])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for o in _items.values():
			if is_instance_valid(o) and o.get_parent() == null:
				o.free()


var _clink := 0.0   ## s until it may clink again


func _physics_process(dt: float) -> void:
	if dt <= 0.0:
		return
	var v := car.linear_velocity
	var a := car.global_basis.inverse() * ((v - _last_v) / dt)   # car-local acceleration
	_last_v = v
	_clink -= dt
	if shown != "" and car.driving and absf(a.y) > 6.0 and _clink <= 0.0:   # a bump knocks it about
		_clink = randf_range(1.2, 3.0)
		Sfx.play("trinket", null, clampf(absf(a.y) / 16.0, 0.4, 1.0))
	if shown == "moose" and _bob:
		# the head is a weight on a spring: it swings against the pull (back as she pulls away, forward under the brakes,
		# out of a bend) and nods on the bumps
		var push := Vector2(-a.z * 0.06 - a.y * 0.02, a.x * 0.06)
		_bob_v += (-_bob_a * BOB_K - _bob_v * BOB_C + push * 9.0) * dt
		_bob_a = (_bob_a + _bob_v * dt).limit_length(BOB_MAX)
		_bob.basis = _bob_rest * Basis(Vector3.RIGHT, _bob_a.x) * Basis(Vector3.BACK, _bob_a.y)
	elif shown == "globe":
		_stir = minf(1.0, _stir + clampf((absf(a.y) - 4.0) / 20.0, 0.0, 0.4))   # a jolt stirs the snow
		_stir = maxf(0.0, _stir - dt * 0.12)


func _process(_dt: float) -> void:
	if shown != "globe" or _flakes.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	for i in _flakes.size():
		var f: Array = _flakes[i]
		var p: Vector3 = f[1]
		var sway := Vector3(sin(t * 1.3 + i), 0.0, cos(t * 1.1 + i * 1.7)) * 0.004 * _stir
		var fall := fposmod(t * 0.006 + i * 0.37, 1.0)   # slowly down through the water, while stirred
		f[0].position = p + sway + Vector3(0, -0.01 * fall * _stir, 0)
