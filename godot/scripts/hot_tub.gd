class_name HotTub
extends Node3D
## The wood-fired hot tub behind the cabin (Kevin, 2027-01-02; docs/superpowers/specs/2027-01-02-hot-tub-design.md). Upgrade `hottub`
## (Prop_hottub, blender/build_clay_outside.py, placed by inn_dress.gd). Three logs in its stove heat it (`n.tubLogs`, `n.tubHeat`), and it stays
## hot for the night. Ten seconds in the water and you walk and run faster for a while after (`n.tubGlow`, player.gd): steam on your mittens
## for as long as it lasts. `n` keeps it all, so a new night starts cold. Guests have a soak before bed: tub_guests.gd.

const LOGS := 3
const HEAT := 45.0      ## s from the third log to hot
const SOAK := 10.0      ## s in the water that earn the buff
const GLOW := 90.0      ## s it lasts, on your feet
const GLOW_TWO := 120.0 ## ... with a guest in there with you (tub_guests.gd)
const FASTER := 1.2
const R := 0.95         ## m, the water's radius
const EYE := 0.38       ## m, your eye over the water
const TILT := 0.22      ## rad it looks up as you settle
const WARM := 6.0       ## a second, what hot water gives your warmth

static var inst: HotTub

var node: Node3D
var _door: Node3D
var _door_want := 0.0
var _fire: Array[StandardMaterial3D] = []
var _glow: OmniLight3D
var _lamp: Node3D
var _light: OmniLight3D
var _smoke: GPUParticles3D
var _steam: GPUParticles3D
var _water: ShaderMaterial
var soaking := false    ## the keeper is in the water. Never in `n`: a save made in here is not one of somebody soaking
var soaked := 0.0       ## s
var _player: Node3D
var _let_go := false    ## the walking keys have been up since you got in
var _was := {}          ## what you held and whether the HUD was hidden
var _step: Usable
var _arms: GPUParticles3D   ## the steam off your mittens


static func hot() -> bool:
	return GameState.has_up("hottub") and float(GameState.n.get("tubHeat", 0.0)) >= HEAT


## How much faster you go (player.gd).
static func pace() -> float:
	return FASTER if float(GameState.n.get("tubGlow", 0.0)) > 0.0 else 1.0


## Called while you are on your feet (player.gd), so a chair, the car or a menu costs none of it.
static func tick(dt: float) -> void:
	var left := float(GameState.n.get("tubGlow", 0.0))
	if left > 0.0 and not GameState.ui_open:
		GameState.n["tubGlow"] = maxf(0.0, left - dt)


func _ready() -> void:
	inst = self
	name = "HotTub"
	node = get_parent().get_node("Model").get_node_or_null("Prop_hottub")
	if node == null:
		return
	_dress()
	add_child(TubGuests.new(self))
	var u := Usable.new()
	u.position = _at("TubStove") * Vector3(1, 0, 1)
	u.radius = 1.7
	u.pick_height = 0.47
	u.pick_radius = 0.45
	u.label = stove_prompt
	u.used.connect(_feed)
	add_child(u)
	_step = Usable.new()
	_step.position = _way_in()
	_step.radius = 1.9
	_step.pick_height = 0.8
	_step.pick_radius = 0.7
	_step.label = step_prompt
	_step.used.connect(func(p): get_out() if soaking else get_in(p))
	add_child(_step)


## Where "Get in" is: the tub's near rim, so it does not show when you stand on the steps and look away.
func _way_in() -> Vector3:
	return _at("TubStep").lerp(_at("TubWater"), 0.55) * Vector3(1, 0, 1)


## One of the model's empties, in the cabin's coordinates.
func _at(part: String) -> Vector3:
	return node.transform * (node.find_child(part, true, false) as Node3D).position


func _dress() -> void:
	_door = node.find_child("TubDoor", true, false)
	_door.set_meta("moves", true)   # StaticBatch
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name.begins_with("TubFire"):
				var w := mat.duplicate() as StandardMaterial3D
				w.emission_enabled = true
				w.emission = Color("FF8A34")
				m.set_surface_override_material(i, w)
				_fire.append(w)
	var disc := CylinderMesh.new()
	disc.top_radius = R
	disc.bottom_radius = R
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shaders/tub_water.gdshader")
	_water.set_shader_parameter("radius", R)
	var top := MeshInstance3D.new()
	top.name = "Water"
	top.mesh = disc
	top.material_override = _water
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.find_child("TubWater", true, false).add_child(top)
	_steam = Fx.steam(34, 3.2, 0.55, 0.30, 0.30)
	var pm := _steam.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.6, 0.02, 0.6)
	_steam.position.y = 0.05
	node.find_child("TubWater", true, false).add_child(_steam)
	_smoke = ChimneySmoke.make_puffs(5.0, 5.0, 0.6, 0.45, 0.5)
	(_smoke as ChimneySmoke).windy = true
	node.find_child("TubSmoke", true, false).add_child(_smoke)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("FF9A4A")
	_glow.omni_range = 2.6
	_glow.position = Vector3(0, 0, -0.35)   # out before the door, which faces -Z
	_glow.light_energy = 0.0
	_door.get_parent().find_child("TubStove", true, false).add_child(_glow)
	var hook := node.find_child("TubLamp", true, false) as Node3D
	_lamp = Hands.clone_item("Item_lantern")
	if _lamp:
		_lamp.position.y = -0.3
		hook.add_child(_lamp)
		Hands.glow_lantern(_lamp, 1.2)
	_light = OmniLight3D.new()
	_light.light_color = Color("FFB15A")
	_light.omni_range = 5.0
	_light.omni_attenuation = 1.2
	_light.position.y = -0.2
	_light.light_energy = 0.0
	Hands.lamp_light(_light)
	hook.add_child(_light)
	Swing.hang(hook, {"length": 0.18, "damp": 0.5, "air": 0.25, "free": 0.3})
	_show(0.0)


func _process(dt: float) -> void:
	if node == null:
		return
	var n: Dictionary = GameState.n
	if int(n.get("tubLogs", 0)) >= LOGS and not GameState.ui_open:
		n["tubHeat"] = minf(HEAT, float(n.get("tubHeat", 0.0)) + dt)
	_show(dt)
	if soaking:
		_soak(dt)
	_mittens()


## The fire, the smoke and the steam as the stove has them now.
func _show(dt: float) -> void:
	var own := GameState.has_up("hottub")
	var logs := int(GameState.n.get("tubLogs", 0)) if own else 0
	var k := clampf(float(GameState.n.get("tubHeat", 0.0)) / HEAT, 0.0, 1.0) if own else 0.0
	var burn := float(logs) / LOGS
	for w in _fire:
		w.albedo_color = Color.WHITE.lerp(Color(0.10, 0.08, 0.08), 1.0 - minf(1.0, burn * 3.0))
		w.emission_energy_multiplier = 1.6 * burn
	_glow.light_energy = 0.7 * burn * NightSky.I2E
	_light.light_energy = 0.9 * NightSky.I2E if logs > 0 else 0.0
	if _lamp:
		_lamp.visible = logs > 0
	_smoke.emitting = logs > 0
	_steam.emitting = k > 0.05
	_steam.amount_ratio = clampf(0.25 + 0.45 * k + 0.30 * clampf(soaked / SOAK, 0.0, 1.0), 0.0, 1.0)
	_water.set_shader_parameter("heat", k)
	var was := _door.rotation.y
	_door.rotation.y = move_toward(was, _door_want, dt * 5.0)


# ---------------------------------------------------------------- the stove

func stove_prompt() -> String:
	var logs := int(GameState.n.get("tubLogs", 0))
	if not GameState.has_up("hottub") or logs >= LOGS:
		return ""
	return "E: add a log (%d of %d)" % [logs + 1, LOGS]


func _feed(p: Node3D) -> void:
	if HandMove.running > 0:
		return   # LogToss would throw nothing
	if int(GameState.n.get("wood", 0)) <= 0 or stove_prompt() == "":
		add_log()   # says why not
		return
	_door_want = -2.0
	LogToss.throw(p.hands, func(): return node.find_child("TubStove", true, false).global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, -0.06, 0.12)), func():
		add_log()
		_door_want = 0.0)


## A piece of firewood into the stove. False if it is full or you have none.
func add_log() -> bool:
	var n: Dictionary = GameState.n
	var logs := int(n.get("tubLogs", 0))
	if not GameState.has_up("hottub") or logs >= LOGS:
		return false
	if int(n.get("wood", 0)) <= 0:
		get_tree().call_group("hud", "note", "You need firewood for the hot tub.")
		return false
	Chopping.use_one()
	n["tubLogs"] = logs + 1
	Sfx.play("fire_light", _at_global("TubStove"), 0.8)
	if logs + 1 == LOGS:
		get_tree().call_group("hud", "note", "The water is warming up.")
	return true


func _at_global(part: String) -> Vector3:
	return (node.find_child(part, true, false) as Node3D).global_position


# ---------------------------------------------------------------- in the water

func step_prompt() -> String:
	if soaking:
		return "" if _at_guest() else "E: get out"
	if node == null or not GameState.has_up("hottub") or int(GameState.n.get("tubLogs", 0)) < LOGS or Hands.cat_in_arms():
		return ""
	return "E: get in" if hot() else "Still warming up"


## You look at somebody in the water with you: E talks to them.
func _at_guest() -> bool:
	var cam: Camera3D = _player.cam
	return TubGuests.inst.out_there().any(func(g): return TubGuests.soaking(g) and (-cam.global_basis.z).angle_to(g.head.global_position + Vector3.UP * 0.16 - cam.global_position) < 0.30)


func get_in(p: Node3D) -> void:
	if soaking or p.seated or not hot() or Hands.cat_in_arms():
		return
	_player = p
	soaking = true
	soaked = 0.0
	_let_go = false
	var n: Dictionary = GameState.n
	var hud := get_tree().get_first_node_in_group("hud")
	_was = {"sel": n.get("sel"), "free": n.get("handsFree", false), "hud": hud.ui_off if hud else false}
	n["sel"] = null
	n["handsFree"] = true
	var seat := to_global(_at("TubSeat"))
	var water := _at_global("TubWater")
	var to := (water - seat) * Vector3(1, 0, 1)   # over the middle, to the pond
	p.sit(seat, atan2(-to.x, -to.z), water.y + EYE - seat.y)
	p.cam.rotation.x = TILT
	p.body.visible = false   # the water is milky
	get_tree().call_group("hud", "toggle_ui", true)
	Sfx.play("swim_in", water, 0.5)
	TubGuests.inst.greet()


func get_out() -> void:
	if not soaking:
		return
	soaking = false
	var p := _player
	p.body.visible = true
	if p.seated:   # not if something else stood you up: the night's end, a cutscene, "I'm stuck"
		p.stand(to_global(_at("TubStep")) + Vector3.UP * 0.05)
		Sfx.play("swim_out", _at_global("TubWater"), 0.5)
	var n: Dictionary = GameState.n
	n["sel"] = _was.get("sel")
	n["handsFree"] = _was.get("free", n.get("sel") == null)
	get_tree().call_group("hud", "toggle_ui", _was.get("hud", false))
	_step.position = _way_in()
	if n.get("over", false):
		n["tubGlow"] = 0.0
	elif soaked >= SOAK:
		get_tree().call_group("hud", "note", "Light on your feet for a while.")
	soaked = 0.0


func _soak(dt: float) -> void:
	if not _player.seated:
		get_out()
		return
	var cam: Camera3D = _player.cam
	_step.global_position = cam.global_position - cam.global_basis.z * 0.8 - Vector3.UP * _step.pick_height   # the prompt goes where you look (lookout_bench.gd)
	if not GameState.ui_open:
		var walk := Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO
		if walk and _let_go:
			get_out()
			return
		_let_go = _let_go or not walk
		if soaked < SOAK and soaked + dt >= SOAK:
			Sfx.play("tub_ready", null, 0.9)
		soaked += dt
		if soaked >= SOAK:   # now, not as you get out: a save made in the water keeps it
			GameState.n["tubGlow"] = maxf(GLOW_TWO if TubGuests.inst.company() else GLOW, float(GameState.n.get("tubGlow", 0.0)))
		GameState.n["body"] = minf(100.0, float(GameState.n.body) + WARM * dt)
	Sfx.bed("tub", _at_global("TubWater"), 0.8)


## Faint steam off your mittens while the buff lasts, thinner as it goes.
func _mittens() -> void:
	var left := 0.0 if soaking else float(GameState.n.get("tubGlow", 0.0)) / GLOW
	if left > 0.0 and _arms == null:
		var p := get_tree().get_first_node_in_group("player")
		if p == null:
			return
		_arms = Fx.steam(10, 1.7, 0.20, 0.14, 0.24)
		_arms.local_coords = true   # it goes with you
		Fx.vapor_mat(_arms).set_shader_parameter("lumps", 0.0)
		var pm := _arms.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.13, 0.02, 0.04)
		_arms.position = Vector3(0.27, -0.30, -0.62)   # low on the right, over the mitten you carry things in
		p.cam.add_child(_arms)
	if _arms:
		_arms.emitting = left > 0.0
		_arms.amount_ratio = clampf(left, 0.1, 1.0)


func _exit_tree() -> void:
	if is_instance_valid(_arms):
		_arms.queue_free()
	if inst == self:
		inst = null
