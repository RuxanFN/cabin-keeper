class_name Bonfire
extends Node3D
## 1.0's bonfire (Prop_firepit at PIT_AT, `N.pit`): a stone ring with three log seats behind the cabin, always there. E with a
## piece of firewood lights it; it throws warm light, flames and embers, and keeps the keeper warm within 3.2 m (`near()`).
## Add under the Inn node. Warming is read by the fire PR's body temperature through `near()`.

const AT := Vector3(5.9, 0, -5.9)
const LIB := preload("res://assets/models/clay_stones.glb")
const CAP := preload("res://assets/models/seat_snow.glb")   ## the night's snow on a seat (blender/build_seat_snow.py)
const SEAT_TOP := 0.422
const DUSTING := 0.16   ## of the cap's depth, as the night starts

var light: OmniLight3D
var flames: GPUParticles3D
var embers: GPUParticles3D
var pops: GPUParticles3D   ## a log crackling: a small burst now and then
var smoke: ChimneySmoke
var melt := 0.0   ## how far the snow round it has gone down (snow_core.gdshaderinc `melt_at`), 0..1
var wet := 0.0    ## and how wet its floor is
var _caps: Array[Node3D] = []   ## one on each log seat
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
	for i in 3:
		var cap := CAP.instantiate() as Node3D
		cap.name = "SeatCap%d" % i
		var a := deg_to_rad(120.0 + i * 120.0)   # build_clay_outside.py's PitSeat0..2
		cap.position = Vector3(cos(a) * 1.5, SEAT_TOP, -sin(a) * 1.5)
		cap.rotation.y = i * 2.3
		add_child(cap)
		_caps.append(cap)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.0, 1.5)
	cs.shape = box
	body.add_child(cs)
	body.position.y = 0.5
	add_child(body)
	light = OmniLight3D.new()
	light.light_color = Color("FF9A4A")
	light.omni_range = 11.0
	light.omni_attenuation = 1.6
	light.position.y = 0.75
	light.light_energy = 0.0
	add_child(light)
	flames = Fx.flames(34, Vector2(0.2, 0.2), 0.85)
	flames.position.y = 0.12
	flames.emitting = false
	add_child(flames)
	embers = Fx.sparks(46, 2.6, Vector2(0.18, 0.18), 1.5)
	embers.position.y = 0.45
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
	smoke = ChimneySmoke.make_puffs(4.5, 5.0, 0.85, 0.55, 0.3)
	smoke.position.y = 0.95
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
	OutsideProps.settle(self)   # onto the yard terrain, not hovering over it


func _label() -> String:
	if GameState.n.get("pit", false):
		return ""
	return "E: light the fire pit" if int(GameState.n.get("wood", 0)) > 0 else "The fire pit needs firewood"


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
	light.light_energy = (3.2 + sin(_t * 9.0) * 0.4 + sin(_t * 23.0) * 0.3) * NightSky.I2E if lit else 0.0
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
	_snow_seats()


## The seats are dusted as the night starts and under a soft cap by its end, unless the fire has melted it.
func _snow_seats() -> void:
	var h := lerpf(DUSTING, 1.0, Winter.heap()) * (1.0 - melt)
	for i in _caps.size():
		_caps[i].visible = h > 0.02
		var wide := lerpf(0.84, 1.0, smoothstep(0.0, 0.6, h))
		_caps[i].scale = Vector3(wide, maxf(h, 0.02) * (1.0 - 0.12 * i), wide)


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
	if _caps.any(func(c): return c.visible):
		why = "the seats by the fire keep their snow"
	GameState.g["night"] = int(night) + 1
	_melt(0.0, false)
	if melt > 0.0:
		why = "a new night still has last night's bowl"
	var was := [GameState.n.get("time", 0.0), GameState.n.get("event", "")]
	GameState.n["time"] = 0.0
	GameState.n["event"] = "blizzard"
	_snow_seats()
	var dust := _caps[0].scale.y
	GameState.n["time"] = GameState.NIGHT_LEN * 0.7
	_snow_seats()
	if not _caps[0].visible or dust > 0.2 or _caps[0].scale.y < 0.99:
		why = "a blizzard took the seats' snow from %.2f to %.2f" % [dust, _caps[0].scale.y]
	GameState.n["time"] = was[0]
	GameState.n["event"] = was[1]
	GameState.g["night"] = night
	GameState.n["pit"] = pit
	_night = -1
	_melt(0.0, pit)
	return why
