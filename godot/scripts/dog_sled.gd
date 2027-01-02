class_name DogSled
extends Node3D
## The kennel's sled and its run (kennel.gd): you stand on the runners behind the basket, three dogs ahead, one leading a pair. It follows its trail
## (sled_trails.gd); W calls the dogs on, S is the brake, A and D lean it across. On the packed snow they fly; in the deep snow beside it they wade.
## At the cabin it stops by the parcel box: E leaves the parcel and you are paid, more if you kept to the trail. Then the loop runs home.

const LIB := preload("res://assets/models/clay_dogsled.glb")
const START := 3.0
const AHEAD := [3.05, 3.05, 4.75]            ## m from the sled's middle to each dog's: Willow leads
const SIDE := [-0.36, 0.36, 0.0]
const FOOT := Vector3(0, 0.085, 1.26)        ## on the runners' tails
const EYE := 1.50
const GRIP := Vector3(0, 1.00, 0.62)         ## build_clay_kennel.py
const CRUISE := 7.0
const FAST := 10.5
const DEEP := 1.25                           ## m off the middle where the packed snow ends
const NEAT := 0.88                           ## of the way on packed snow for the extra coins
const ARM_K := 0.92

static var here: DogSled

var ken: Kennel
var model: Node3D
var riding := false
var k := 0
var l := START
var x := 0.0
var v := 0.0
var vx := 0.0
var given := false
var auto := Vector2.INF      ## the check's and the pictures' keys (x: steered for you)
var load_at := Transform3D()
var hud: FairHud
var paid := 0
var _xs := [0.0, 0.0, 0.0]
var _keeper: Node3D
var _sitter: KeeperBody
var _arms: Array = []
var _spray: CPUParticles3D
var _lines: Array = []
var _lamp: OmniLight3D
var _down := false
var _sat := 0.0
var _busy := false           ## the parcel is on its way into the box
var _ran := 0.0
var _neat := 0.0
var _keys := ""
var _say_t := 0.0
var _yip := 6.0
var _roll := 0.0


func _init(kennel: Kennel) -> void:
	ken = kennel
	name = "DogSled"


func _ready() -> void:
	here = self
	process_physics_priority = 10   # after the player has set the camera
	var lib := LIB.instantiate()
	model = lib.find_child("Ken_sled", true, false).duplicate()
	lib.free()
	model.transform = Transform3D.IDENTITY
	add_child(model)
	load_at = (model.find_child("LoadAt", true, false) as Node3D).transform
	_spray = SledRun.snow_spray()
	_spray.position = Vector3(0, 0.05, 0.9)
	_spray.direction = Vector3(0, 0.8, 0.3)
	add_child(_spray)
	var lantern := Hands.clone_item("Item_lantern")   # from the pole on the basket's nose
	lantern.position = (model.find_child("LanternAt", true, false) as Node3D).position - Vector3(0, CellarTunnel.BAIL, 0)
	add_child(lantern)
	for m: MeshInstance3D in lantern.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # or it shades its own light
	_lamp = Fair.lamp(self, lantern.position + Vector3(0, 0.12, -0.12), 1.9, 12.0)
	hud = FairHud.new()
	add_child(hud)
	var u := Usable.new()
	u.position = Vector3(0, 0.75, 0.9)
	u.radius = 2.6
	u.pick_radius = 0.6
	u.label = _says
	u.used.connect(func(p): if ken.hitched() and not riding: sit(p))
	add_child(u)
	home(0)


func _says() -> String:
	if riding or GameState.ui_open:
		return ""
	if ken.loaded < 0:
		return "The dogs are done for today. More parcels tomorrow" if range(3).all(func(i): return Kennel.sent(i) or not Kennel.is_open(i)) else "Load a parcel from the rack first"
	return "E: drive the dogs" if ken.hitched() else "The dogs are coming"


## The ganglines; the kennel is still taking in its children while this one gets ready.
func rig() -> void:
	for i in Kennel.TEAM.size() + 1:
		_lines.append(ken._rope(Color(0.20, 0.17, 0.16) if i else Color(0.72, 0.60, 0.40)))


## Where dog `i` stands in front of it, by world x, z.
func place_of(i: int) -> Vector2:
	return SledTrails.at(k, l + AHEAD[i], _xs[i] + SIDE[i])


## At the start of trail `to`.
func home(to: int) -> void:
	k = to
	l = START
	x = 0.0
	v = 0.0
	vx = 0.0
	given = false
	_xs = [0.0, 0.0, 0.0]
	_place(0.0)
	if is_inside_tree():
		reset_physics_interpolation()


func sit(p: Node3D) -> void:
	riding = true
	_keeper = p
	_sat = 0.0
	_ran = 0.0
	_neat = 0.0
	paid = 0
	for m in ken.minds:
		m.do = "run"
	p.sit(global_transform * FOOT, rotation.y, EYE)
	p.cam.rotation.x = -0.22
	_sitter = KeeperBody.new(p)
	add_child(_sitter)
	_sitter.transform = Transform3D(Basis(), FOOT + Vector3(0, 0, 0.05))
	p.hands.set_shown(false)
	for i in 2:
		var a: Node3D = p.hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": ARM_K, "r": 0.0215}, i == 0)
		add_child(a)
		FpArm.make(a)
		_arms.append(a)
	_grip()
	Sfx.play("husky_bark", global_position, 1.0)
	_tell(SledTrails.NAMES[k])


func _grip() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var g := global_transform
		FpArm.hold(_arms[i], g * (GRIP + Vector3(0.118 * side, 0, 0)), g.basis.x * -side, g * (FOOT + Vector3(0.23 * side, EYE - 0.34, -0.14)), ARM_K)


func _show_keys(what: String, keys: Array) -> void:
	if what != _keys:
		_keys = what
		var was: String = hud._line
		hud.open(keys)
		hud.line(was)


func _tell(t: String) -> void:
	_say_t = 4.5
	hud.line(t)


## Off, and the sled, the dogs and you are back in the yard.
func finish() -> void:
	hud.blink(func():
		var p := _keeper
		_off()
		if not given:
			ken.parcels[k].transform = ken._places[k]
		l = START
		_xs = [0.0, 0.0, 0.0]
		x = 0.0
		v = 0.0
		vx = 0.0
		_place(0.0)
		reset_physics_interpolation()
		if is_instance_valid(p) and p.seated:
			p.stand(ken.on(Vector2(187.6, 427.0), 0.1))
			p.rotation.y = 0.9
			p.set("_blend", {})
			p.reset_physics_interpolation()
		ken.back()
		given = false)


func _off() -> void:
	riding = false
	_busy = false
	_keys = ""
	_spray.emitting = false
	Sfx.hold("bed_paws", 0.0)
	hud.close()
	if is_instance_valid(_keeper) and _keeper.hands:
		_keeper.hands.set_shown(true)
	_keeper = null
	if _sitter:
		_sitter.queue_free()
		_sitter = null
	for a in _arms:
		a.queue_free()
	_arms.clear()


func _exit_tree() -> void:
	if riding:
		Sfx.hold("bed_paws", 0.0)
	if here == self:
		here = null


func _physics_process(dt: float) -> void:
	var dusk := Fair.dusk(NightClock.sky_hour())
	_lamp.light_energy = float(_lamp.get_meta("full")) * dusk * float(riding)
	_lamp.visible = dusk > 0.01 and riding
	if riding and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood you up
		_off()
		home(k)
		ken.back()
	if not riding:
		for r in _lines:
			r.visible = ken.hitched()
		if ken.hitched():
			_ropes()
		return
	_sat += dt
	_say_t -= dt
	if _say_t < 0.0 and hud._line != "":
		hud.line("")
	var down := Usable.held()
	var tapped := down and not _down and _sat > 0.4 and not GameState.ui_open
	_down = down
	var keys := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back") if auto == Vector2.INF else Vector2(steer(), auto.y)
	var there := not given and l > SledTrails.stop(k) - 0.15
	if _busy or hud._black:
		v = 0.0
	elif there:
		v = 0.0
		_show_keys("give", [["E", "leave the parcel"]])
		if tapped:
			give()
	elif v < 0.3 and keys.y > 0.2 and _sat > 1.5:
		_show_keys("stopped", [["W", "go on"], ["E", "back to the kennel"]])
		if tapped:
			finish()
	elif _sat > 0.8:
		_show_keys("go", [["W", "faster"], ["S", "slow down"], ["A D", "steer"]])
	if _sat > 0.8 and not _busy and not there and hud._black == null:
		_run(dt, keys)
	_place(dt)
	_ropes()
	_grip()
	_keeper.global_position = global_transform * FOOT
	if not _keeper.blending():
		var bob := GameState.sway()
		_keeper.cam.fov += smoothstep(5.0, 11.0, v) * 9.0 * bob
		_keeper.cam.position.y += (sin(l * 2.1) * 0.012 + sin(l * 0.9) * 0.014) * smoothstep(1.0, 7.0, v) * bob
		_keeper.cam.rotation.z = (-vx * 0.022 + _roll * 0.3) * bob
	_spray.emitting = v > 2.5 and (absf(vx) > 0.8 or absf(x) > DEEP or keys.y > 0.2)
	Sfx.bed("paws", global_position, clampf(v / 8.0, 0.0, 1.0), 6.0)
	Sfx.hold("bed_paws", clampf(v / 8.0, 0.0, 1.0), 0.72 + v * 0.036)
	_yip -= dt
	if _yip < 0.0:
		_yip = randf_range(9.0, 18.0)
		Sfx.play("husky_bark", ken.dogs.pick_random().global_position, 0.5)


func _run(dt: float, keys: Vector2) -> void:
	var goal := (FAST if keys.y < -0.2 else CRUISE) - 9.0 * _slope()
	var deep := smoothstep(DEEP - 0.15, DEEP + 0.35, absf(x))
	goal *= lerpf(1.0, 0.55, deep)
	if keys.y > 0.2:
		v = maxf(0.0, v - 6.5 * dt)
	else:
		v = move_toward(v, maxf(goal, 2.5), (2.6 if v < goal else 3.2) * dt)
	var end := SledTrails.stop(k) if not given else SledTrails.length(k) - 6.0
	v = minf(v, sqrt(2.0 * 2.8 * maxf(end - l, 0.0)) + 0.12)
	var turn := wrapf(SledTrails.yaw(k, l + 1.0) - SledTrails.yaw(k, l - 1.0), -PI, PI) / 2.0   # left positive
	vx += (keys.x * 7.5 + turn * v * v * 0.55 - vx * 2.4) * dt   # leaning, and thrown wide in a bend
	var wide := SledTrails.wide(k, l)
	x = clampf(x + vx * dt * minf(1.0, v / 2.0), -wide, wide)
	if absf(x) >= wide - 0.001:
		vx *= 0.5
	var was := SledTrails.yaw(k, l)
	l += v * dt
	_ran += v * dt
	if absf(x) < DEEP:
		_neat += v * dt
	_keeper.rotation.y += wrapf(SledTrails.yaw(k, l) - was, -PI, PI)
	if given and l > SledTrails.length(k) - 6.3:
		finish()


func _slope() -> float:
	return (ken.top(SledTrails.at(k, l + 1.5, x)) - ken.top(SledTrails.at(k, l - 1.5, x))) / 3.0


## The lean that keeps it on the packed snow: the check's and the pictures'.
func steer() -> float:
	return clampf(-x * 1.6 - vx * 0.9, -1.0, 1.0)


## The box opens, the parcel goes in, and there is your pay.
func give() -> void:
	_busy = true
	var box: Node3D = ken.boxes[k]
	var lid := box.find_child("LidPivot", true, false) as Node3D
	var n: Node3D = ken.parcels[k]
	var from := n.transform
	var to := box.transform * (box.find_child("InAt", true, false) as Node3D).transform
	var tw := create_tween()
	tw.tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float): n.transform = from.interpolate_with(to, t).translated(Vector3.UP * sin(t * PI) * 0.9), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): Sfx.play("thud", box.global_position, 0.5))
	tw.tween_property(lid, "rotation:x", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_pay)


func _pay() -> void:
	_busy = false
	given = true
	var neat := _neat >= _ran * NEAT
	paid = SledTrails.PAY[k] + (SledTrails.PAY[k] / 4 if neat else 0)
	GameState.g.coins += paid
	var h := Kennel.book()
	h.done.append(k)
	h.parcels = int(h.parcels) + 1
	Sfx.play("coins")
	var opened := ""
	for i in 3:
		if SledTrails.AFTER[i] == int(h.parcels):
			opened = SledTrails.NAMES[i]
	_tell("+%d coins%s" % [paid, ", a smooth run!" if neat else ""])
	_say_t = 6.0
	if opened != "":
		get_tree().create_timer(6.2).timeout.connect(func(): if riding: _tell("The trail to %s is open" % opened))
	GameState.save_game()


## The sled on the snow, its parcel in it and the dogs ahead of it.
func _place(dt: float) -> void:
	var q := SledTrails.at(k, l, x)
	var w := SledTrails.way(k, l)
	var r := Vector2(-w.y, w.x)
	var f := ken.top(q + w * 1.0)
	var b := ken.top(q - w * 1.0)
	var pitch := atan2(f - b, 2.0)
	_roll = lerpf(_roll, atan2(ken.top(q + r * 0.3) - ken.top(q - r * 0.3), 0.6), 1.0 - exp(-dt * 6.0) if dt > 0.0 else 1.0)
	var to := Basis(Vector3.UP, SledTrails.yaw(k, l) - vx * 0.07) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, _roll)
	basis = to if dt == 0.0 else Basis(basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), 1.0 - exp(-dt * 12.0)))
	position = Vector3(q.x, maxf((f + b) * 0.5, ken.top(q)) + 0.08 - 0.05 * smoothstep(DEEP, DEEP + 0.5, absf(x)), q.y)
	if not riding:
		return
	if not given and not _busy:
		ken.parcels[k].transform = transform * load_at
	for i in _xs.size():
		_xs[i] = lerpf(_xs[i], clampf(x + vx * 0.28 * AHEAD[i] / 4.0, -SledTrails.wide(k, l + AHEAD[i]), SledTrails.wide(k, l + AHEAD[i])), 1.0 - exp(-dt * 5.0))
		var at := place_of(i)
		var d := ken.dogs[i]
		ken.stand(d, at, SledTrails.yaw(k, l + AHEAD[i]) + PI - vx * 0.10, dt)
		d.harness.visible = true
		if v > 0.25:
			d.go(v, dt)
		else:
			d.rest("pull" if given or l < START + 1.0 else "stand", dt, _keeper.global_position + Vector3.UP * 1.5 if not given and i % 2 else Vector3.INF, 0.9)


func _ropes() -> void:
	var tug := global_transform * Vector3(0, 0.345, -1.50)
	var mid := func(i: int, j: int, back: float) -> Vector3:
		var a := ken.dogs[i].global_transform * Vector3(0, 0.36, -0.38 - back)
		return a.lerp(ken.dogs[j].global_transform * Vector3(0, 0.36, -0.38 - back), 0.5)
	var far: Vector3 = mid.call(2, 2, 0.45)
	var near: Vector3 = mid.call(0, 1, 0.45)
	ken._stretch(_lines[0], tug, far)
	for i in ken.dogs.size():
		ken._stretch(_lines[i + 1], far if i == 2 else Geometry3D.get_closest_point_to_segment(near, tug, far), ken.dogs[i].global_transform * (Husky.TUG + Vector3(0, ken.dogs[i].body.position.y, 0)))
	for r in _lines:
		r.visible = true
