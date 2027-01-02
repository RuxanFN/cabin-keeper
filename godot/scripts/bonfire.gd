class_name Bonfire
extends Node3D
## 1.0's bonfire (Prop_firepit at PIT_AT, `N.pit`): a stone ring behind the cabin on a floor of flagstones, armchairs and a bench round it (OutsideProps), there from the cabin's sixth name on (Rank). E with a
## piece of firewood lights it; it throws warm light, flames and embers, and keeps the keeper warm within 3.2 m (`near()`).
## Add under the Inn node. Warming is read by the fire PR's body temperature through `near()`.

const AT := Vector3(5.9, 0, -5.9)
const LIB := preload("res://assets/models/clay_stones.glb")

var light: OmniLight3D
var flames: GPUParticles3D
var embers: GPUParticles3D
var pops: GPUParticles3D   ## a log crackling: a small burst now and then
var smoke: ChimneySmoke
var melt := 0.0   ## how far the snow round it has gone down (snow_core.gdshaderinc `melt_at`), 0..1
var wet := 0.0    ## and how wet its floor is
var _night := -1
var _pop := 2.0
var _t := 0.0


func _ready() -> void:
	name = "Bonfire"
	position = AT
	var src := LIB.instantiate()
	var m := src.get_node("Prop_firepit")
	src.remove_child(m)
	src.free()
	m.transform = Transform3D.IDENTITY
	add_child(m)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var ring := CylinderShape3D.new()   # round as the pit: a box stood out past it at the corners
	ring.radius = 0.78
	ring.height = 1.0
	cs.shape = ring
	body.add_child(cs)
	body.position.y = 0.5
	add_child(body)
	light = OmniLight3D.new()
	light.light_color = Color("FF9A4A")
	light.omni_range = 10.0
	light.omni_attenuation = 1.6
	light.position.y = 0.75
	light.light_energy = 0.0
	add_child(light)
	flames = Fx.flames(42, Vector2(0.26, 0.26), 1.0)
	flames.position.y = 0.12
	flames.emitting = false
	add_child(flames)
	embers = Fx.sparks(36, 2.2, Vector2(0.15, 0.15), 1.25)
	embers.position.y = 0.36
	embers.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
	add_child(embers)
	pops = Fx.sparks(14, 1.2, Vector2(0.1, 0.1), 2.6, true)
	pops.position.y = 0.4
	(pops.process_material as ParticleProcessMaterial).collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT   # a spark dies in the snow
	var ground := GPUParticlesCollisionBox3D.new()
	ground.size = Vector3(8, 1, 8)
	ground.position.y = -0.48
	add_child(ground)
	add_child(pops)
	smoke = ChimneySmoke.make_puffs(4.5, 5.0, 0.7, 0.55, 0.3)
	smoke.position.y = 1.05
	smoke.layers = Hands.LAMP_LAYER   # the string lights' glow hangs in the smoke and burnt it white (OutsideProps.GLOWS)
	smoke.windy = true
	smoke.emitting = false
	add_child(smoke)
	var u := Usable.new()
	u.position = Vector3(0, 0.3, 0)
	u.radius = 2.3
	u.pick_radius = 0.9
	u.label = _label
	u.used.connect(func(p):
		if not GameState.n.get("pit", false):
			LogToss.throw(p.hands, func(): return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), light_it))
	add_child(u)
	Rank.own(self, 6)
	OutsideProps.settle(self)   # onto the yard terrain, not hovering over it


func _label() -> String:
	if not visible:
		return ""
	if GameState.n.get("pit", false):
		return ""
	return "E: light" if int(GameState.n.get("wood", 0)) > 0 else "Needs firewood"


## 1.0 lightPit().
func light_it() -> bool:
	if GameState.n.get("pit", false) or int(GameState.n.get("wood", 0)) <= 0:
		return false
	GameState.n["wood"] = int(GameState.n.wood) - 1
	GameState.n["pit"] = true
	pops.restart()
	Sfx.play("fire_light", global_position)
	return true


## 1.0 nearPit(): lit and within 3.2 m.
func near(p: Vector3) -> bool:
	return GameState.n.get("pit", false) and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 3.2


func _process(dt: float) -> void:
	_t += dt
	var lit: bool = GameState.n.get("pit", false)
	light.light_energy = (2.7 + sin(_t * 9.0) * 0.34 + sin(_t * 23.0) * 0.25) * NightSky.I2E if lit else 0.0
	flames.emitting = lit
	embers.emitting = lit
	smoke.emitting = lit
	_melt(dt, lit)
	if lit:
		Sfx.bed("bonfire", global_position + Vector3.UP * 0.4, 0.55, 3.0)
		_pop -= dt
		if _pop <= 0.0:
			_pop = randf_range(1.5, 6.0)
			pops.restart()
			Sfx.play("fire_snow" if randf() < 0.12 else "fire_pop", global_position, randf_range(0.6, 1.0))


## The snow gives way round a burning fire and drifts in again without one. A new night's snow lies whole.
func _melt(dt: float, lit: bool) -> void:
	if int(GameState.g.get("night", 1)) != _night:
		_night = int(GameState.g.get("night", 1))
		melt = 0.0
		wet = 0.0
	melt = move_toward(melt, 1.0 if lit else 0.0, dt / (60.0 if lit else 150.0))
	wet = move_toward(wet, 1.0 if lit else 0.0, dt / (30.0 if lit else 60.0))
	RenderingServer.global_shader_parameter_set("snow_fire", Vector4(global_position.x, global_position.z, melt, wet))


## `--inn --check`: "" or why.
func check() -> String:
	var pit = GameState.n.get("pit", false)
	var night = GameState.g.get("night", 1)
	var why := ""
	_night = -1
	_melt(100.0, false)
	if melt > 0.0 or wet > 0.0:
		why = "the snow melts round an unlit bonfire"
	_melt(1.0, true)
	if melt <= 0.0 or melt > 0.05:
		why = "after a second of fire the snow is %.2f melted" % melt
	_melt(60.0, true)
	if melt < 1.0 or wet < 1.0:
		why = "a minute of fire left the snow at %.2f" % melt
	GameState.g["night"] = int(night) + 1
	_melt(0.0, false)
	if melt > 0.0:
		why = "a new night still has last night's bowl"
	GameState.g["night"] = night
	GameState.n["pit"] = pit
	_night = -1
	_melt(0.0, pit)
	return why
