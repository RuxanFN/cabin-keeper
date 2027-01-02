class_name CatAway
extends Node3D
## Night 7's scene (Christian, 2027-01-02): everybody has eaten and Biscuit is asleep by the fire. A very small mew outside; she hears it, paws the door open, and is off
## round the cabin and through the back fence, looking back once. LostCat starts it, and goes on once it is `over`. Her brain is off: she is moved and animated from here.

signal over

const FADE := 0.6
const CUTS := [0.0, 4.4, 8.2, 11.6, 16.2]   ## when each picture begins, and the end
const MEW_FROM := Vector3(2.6, 0.4, 7.0)
const TO_DOOR := [Vector3(1.0, 0, 0.55), Vector3(1.75, 0, 1.45), Vector3(2.38, 0, 2.30)]
const OUT := [Vector3(2.38, 0, 2.15), Vector3(2.30, 0, 2.68), Vector3(2.16, 0, 3.12), Vector3(2.05, 0, 3.9), Vector3(2.1, 0, 4.9)]   ## round the door's free edge, and out
const AJAR := 1.0     ## rad she gets the door open
const DOOR_T := 6.5    ## when it gives

var lc: LostCat
var c: Cat
var t := 0.0
var _cam: Camera3D
var _fill: OmniLight3D
var _door: DoorSwing
var _door_was := 0.0
var _opening := false
var _way: Curve3D
var _d := 0.0              ## m along `_way`
var _shot := -1
var _said := 0
var _steps: Array = []     ## the trail's prints, pressed as she makes them
var _pressed := 0
var _y := NAN
var _back := 0.0


func _init(l: LostCat = null) -> void:
	lc = l


func _ready() -> void:
	c = lc.cat()
	GameState.ui_open = true
	Film.sharp = true
	lc.flow._fade_to = 1.0


func _exit_tree() -> void:
	_give_back()


func _process(dt: float) -> void:
	t += dt
	var s := t - FADE
	if s < 0.0:
		return
	if _cam == null:
		_begin()
	var cuts := _cuts()
	var shot := 0
	while shot < cuts.size() - 2 and s >= cuts[shot + 1]:
		shot += 1
	if shot != _shot:
		_cut(shot)
	_pictures()[shot].call(s - float(cuts[shot]), dt)
	_fill.global_position = c.global_position.lerp(_cam.global_position, 0.3) + Vector3(0, 0.9, 0)
	_light()
	if _opening:
		var was := _door.hinge.rotation.y
		_door.hinge.rotation.y = move_toward(was, AJAR, dt * 2.5)
		DoorSwing.sound(_door.hinge, was, _door.hinge.rotation.y, _door.kind)
	c._clock += dt
	c.mouth_t -= dt
	c.act_t += dt
	c.rig.animate(c, dt, c._clock, c.speed > 0.04, -1.0, 0.0, true)
	c._shadow.visible = true
	c._shadow.global_position = c.global_position + Vector3(0, 0.012, 0)
	if s > float(cuts[-1]) - FADE:
		lc.flow._fade_to = 1.0
	if s > float(cuts[-1]):
		set_process(false)
		_give_back()
		over.emit()
		queue_free()


func _cuts() -> Array:
	return CUTS


func _pictures() -> Array:
	return [_by_fire, _to_door, _down_steps, _away]


func _light() -> void:
	_fill.light_color = Color("ffc890") if _shot < 2 else Color("b4c8ff")
	_fill.light_energy = [0.15, 0.6, 0.35, 1.4][_shot] * NightSky.I2E


func _begin() -> void:
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.make_current()
	_fill = OmniLight3D.new()   # she is a small dark thing in a dark place: a little light on her, from where you look
	_fill.omni_range = 3.0
	_fill.shadow_enabled = false
	add_child(_fill)
	get_tree().call_group("frost", "reset")
	lc.flow._hands_visible(false)
	get_tree().call_group("hud", "set_visible", false)
	lc.mgr.player().body.visible = false   # wherever you stand, you are not in the picture
	for x in lc.inn.get_children():
		if x is DoorSwing:
			_door = x
	_door_was = _door.hinge.rotation.y
	_door.set_physics_process(false)   # it is hers for the scene, whoever stands by it; left open, it is shut before the first picture
	_door.hinge.rotation.y = 0.0
	CarCat._hide_inn_cat(c)   # its brain off
	c.set_meta("lost", true)
	c.visible = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.path = []
	c.hop = {}
	c.dyn = {}
	c.act = ""
	c.following = false
	c.pet_t = 0.0
	c.mood = "calm"
	c.spot = "rug"
	c.rig.root.scale = Vector3.ONE
	lc.flow._fade_to = 0.0


func _give_back() -> void:
	if _cam == null:
		return
	_cam.queue_free()
	_fill.queue_free()
	_cam = null
	Film.sharp = false
	GameState.ui_open = false
	if is_instance_valid(_door):
		_door.hinge.rotation.y = _door_was
		_door.set_physics_process(true)
	if is_instance_valid(lc.flow):
		lc.flow._fade_to = 0.0
		lc.flow._hands_visible(true)
	if is_inside_tree():
		get_tree().call_group("hud", "set_visible", true)
		var p := get_tree().get_first_node_in_group("player")
		if p:
			p.cam.make_current()
			p.body.visible = true


func _cut(k: int) -> void:
	_shot = k
	_d = 0.0
	_y = NAN
	match k:
		0:
			c.pose = "sleep"
			c.rig.p = CatRig.POSES.sleep.duplicate()
			_place(c.spots().rug.p, -0.45)
		1: _way = _curve(TO_DOOR)
		2:
			_steps = lc.steps()
			_way = _curve([OUT[-2], OUT[-1]] + LostCat.TRAIL.slice(0, 5))
		3:
			_way = _curve(LostCat.TRAIL.slice(5))
			c.act = ""
	if k > 0:
		c.pose = "stand"
		_walk(0.0, c.speed)


static func _curve(pts: Array) -> Curve3D:
	var w := Curve3D.new()
	for i in pts.size():
		var lean: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) * 0.17
		w.add_point(pts[i], -lean, lean)
	return w


func _place(p: Vector3, face: float) -> void:
	c.position = p
	c.face = face
	c.rotation = Vector3(0, face, 0)


## On along `_way` at `sp` m/s, on whatever is underfoot: boards, steps, snow.
func _walk(dt: float, sp: float) -> void:
	c.speed = lerpf(c.speed, sp, 1.0 - exp(-dt * 7.0))
	_d = minf(_d + c.speed * dt, _way.get_baked_length() - 0.16)
	var p := _way.sample_baked(_d)
	var q := _way.sample_baked(_d + 0.15)
	var y := _floor(p)
	_y = y if is_nan(_y) else lerpf(_y, y, 1.0 - exp(-dt * 14.0))
	_place(Vector3(p.x, _y, p.z), atan2(-(q.z - p.z), q.x - p.x))


func _floor(p: Vector3) -> float:
	if p.z < -3.3:   # round the back: the snow, and a step over the broken rails
		return StoryNights.inst._ground(p) + 0.14 * exp(-pow((p.z - LostCat.FENCE_GAP.y) / 0.4, 2.0))
	var from := lc.inn.to_global(p + Vector3(0, 0.75, 0))
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 2.2, 0))
	var pl := lc.mgr.player() as CollisionObject3D
	q.exclude = [pl.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var y := lc.inn.to_local(hit.position).y if not hit.is_empty() else 0.0
	return maxf(y, StoryNights.inst._ground(p)) if p.z > 4.9 or p.z < -3.3 or absf(p.x) > 4.3 else y


func _look(from: Vector3, at: Vector3, fov: float) -> void:
	_cam.position = from
	_cam.fov = fov
	_cam.look_at(lc.inn.to_global(at))


## Once, at `when` of this picture.
func _at(n: int, now: float, when: float) -> bool:
	if _said == n and now >= when:
		_said += 1
		return true
	return false


# ---------------------------------------------------------------- the four pictures

func _by_fire(s: float, _dt: float) -> void:
	if _at(0, s, 1.0):
		Sfx.play("kitten_mew", lc.inn.to_global(MEW_FROM), 0.5)
	if _at(1, s, 1.35):
		c.rig.twitch(0, true)
	if _at(2, s, 1.75):
		c.pose = "loaf"
		c.look_to = Vector3(1.9, 0.5, 3.0)
	if _at(3, s, 2.5):
		Sfx.play("kitten_mew", lc.inn.to_global(MEW_FROM), 0.6)
		c.rig.twitch(1, true)
	if _at(4, s, 2.9):
		c.meow("mrrp")
	if _at(5, s, 3.4):
		c.pose = "stand"
	c.speed = 0.0
	var e := smoothstep(0.0, 4.4, s)
	_look(Vector3(0.28, 0.46, 0.15).lerp(Vector3(0.22, 0.38, -0.05), e), Vector3(-0.12, 0.2, -1.25), lerpf(46.0, 40.0, e))


func _to_door(s: float, dt: float) -> void:
	c.look_to = null
	if s < DOOR_T - 4.4 + 0.45:
		_walk(dt, minf(1.25, (_way.get_baked_length() - 0.16 - _d) * 4.0))
	if _at(6, s, 1.55):
		c.act = "bat"
		c.act_t = 0.0
		c.act_d = 1.0
	if _at(7, s, DOOR_T - 4.4):
		_opening = true
	if _at(8, s, DOOR_T - 4.4 + 0.5):
		c.act = ""
		_way = _curve(OUT)
		_d = 0.0
	if _said > 8:
		_walk(dt, 1.1)
	_look(Vector3(2.38, 0.66, 0.62).lerp(Vector3(2.35, 0.54, 0.85), smoothstep(0.0, 3.8, s)), Vector3(2.12, 0.40, 2.75), 50.0)


func _down_steps(s: float, dt: float) -> void:
	_walk(dt, 1.0 if s < 0.9 else 2.7)
	_press()
	if _at(9, s, 0.3):
		c.meow("meow")
	var at := c.position + Vector3(0, 0.3, 0)
	_look(Vector3(0.9, 0.75, 7.9), Vector3(2.1, 0.55, 4.4).lerp(at, smoothstep(0.3, 1.5, s)), 46.0)


## Round the back: through the gap in the fence, a look over her shoulder, and into the trees.
func _away(s: float, dt: float) -> void:
	var stop := s > 1.7 and s < 3.5
	_walk(dt, 0.0 if stop or _back > 0.4 else 2.7)
	_back = move_toward(_back, 1.0 if stop else 0.0, dt * 2.6)   # round on her own feet, and back again
	var way := c.face
	c.face = way + angle_difference(way, _toward(_cam.position) + 0.55) * smoothstep(0.0, 1.0, _back)
	c.rotation.y = c.face
	_press()
	c.look_to = lc.inn.to_local(_cam.global_position) if stop else null
	if _at(10, s, 2.5):
		c.meow("meow")
	_look(Vector3(6.1, 1.35, -5.6), Vector3(4.3, 0.55, -12.5), lerpf(40.0, 20.0, smoothstep(0.3, 2.2, s)))


## The way she faces to look at `p`.
func _toward(p: Vector3) -> float:
	return atan2(c.position.z - p.z, p.x - c.position.x)


## The prints up to where she is.
func _press() -> void:
	while _pressed < _steps.size():
		var x: Array = _steps[_pressed]
		var at := lc.inn.to_local(Vector3(x[0], 0, x[1]))
		if Vector2(at.x - c.position.x, at.z - c.position.z).length() > 0.5 and not _past(at):
			return
		lc.press(x)
		_pressed += 1


func _past(at: Vector3) -> bool:
	return _way.get_closest_offset(Vector3(at.x, 0, at.z)) < _d - 0.3
