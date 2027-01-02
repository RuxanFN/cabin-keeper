class_name FenceMend
extends Node3D
## The morning after Biscuit got out (Christian, 2027-01-01): the stretch of the back fence she went through is broken, and you nail two new rails up with Ada's hammer.
## The hammer swings back by itself, and its head shines at the top: strike then (E or click) and the nail goes in deepest. Any blow drives it some, so it always gets done.
## `GameState.g.fenceMended`. From night 9 on the fence is whole either way, so nobody's later nights have a hole in them. A child of YardFence, in the cabin's coordinates;
## the models are blender/build_clay_mend.py's.

const NIGHT := LostTrail.NIGHT + 1
const LIB := preload("res://assets/models/clay_mend.glb")
const HALF := 0.82                          ## of the stretch: a post at each end
const FACE := 0.094                         ## m a post's front stands before the fence's line
const RAILS := [0.74, 0.38]                 ## m above the ground (yard_fence.gd)
const OUT := 0.085                          ## m a nail stands out before the first blow
const DRIVE := {"perfect": 0.5, "good": 0.34, "weak": 0.15}
const SWING := [1.5, 1.15]                  ## s for a swing back and forth, at the first nail and at the last
const PERFECT := 0.9                        ## how high the hammer is ...
const GOOD := 0.55                          ## ... as you strike
const FALL := 0.085
const STAY := 0.09
const TURN := 0.5                          ## rad the hammer leans, so that your hand does not hide the nail
const HEAD := Vector3(0, 0.205, -0.0715)    ## the middle of its face, from the grip
const SIZE := 0.92                          ## of an arm drawn in the world
const EYE := Vector3(-0.09, 0.17, 0.62)     ## you, from the nail
const LOOK := Vector3(0, 0.05, 0)           ## and you look a little over it: less of your sleeve
const SHOULDER := Vector3(0.24, -0.30, -0.04)

static var inst: FenceMend

var busy := false
var rails := false          ## the two new ones are up (LostTrail.fence)
var at := 0                 ## the nail you are on
var log_ := {"perfect": 0, "good": 0, "weak": 0}
var use: Usable
var arm: Node3D
var _nails: Array = []      ## [node, where its head ends up, how far in 0..1]
var _hammer: Node3D
var _shine: ShaderMaterial
var _cam: Camera3D
var _fill: OmniLight3D
var _sparks: GPUParticles3D
var _dust: GPUParticles3D
var _say: CanvasLayer
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _t := 0.0
var _phase := 0.0           ## s into this swing
var _blow := {}             ## {t, from, grade, was}
var _end := -1.0            ## s since the last nail went home
var _run := 0


static func mended() -> bool:
	return GameState.g.get("fenceMended", false)


## Her gap is there to be mended.
static func wanted() -> bool:
	return int(GameState.g.get("night", 1)) == NIGHT and not mended() and not GameState.n.get("over", false)


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if busy:
		_give_back()
	if inst == self:
		inst = null


func _ready() -> void:
	name = "FenceMend"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # hammer, hand and camera are moved every frame
	var f := get_parent() as YardFence
	for x: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(1, 0)]:   # down one post and up the other
		var px := LostTrail.FENCE_GAP.x + x.x * HALF
		var home := Vector3(px, f._ground(px, f.FZ0) + RAILS[int(x.y)], f.FZ0 + FACE)
		var n := _piece("Mend_nail")
		n.rotation = Vector3(0.05 * x.x, 0.06 * x.x, x.x * 2.0)
		add_child(n)
		_nails.append([n, home, 1.0])
	_set_nails()
	use = Usable.new()
	use.position = Vector3(LostTrail.FENCE_GAP.x, f._ground(LostTrail.FENCE_GAP.x, f.FZ0) + 0.5, f.FZ0)
	use.radius = 2.6
	use.pick_radius = 0.9
	use.label = func(): return "E: mend the fence" if wanted() and not busy and not Hands.arms_full() and HandMove.running == 0 else ""
	use.used.connect(func(_p): begin())
	add_child(use)


static func _piece(key: String) -> Node3D:
	var lib := LIB.instantiate()
	var p := lib.get_node(key) as Node3D
	p.owner = null
	lib.remove_child(p)
	lib.free()
	for c in p.find_children("*", "", true, false):
		c.owner = null
	return p


func _set_nails() -> void:
	for n in _nails:
		n[0].position = n[1] + n[0].basis.z * OUT * (1.0 - n[2])
		n[0].visible = busy or mended() and (get_parent() as YardFence).stretch == "whole"


func _flow() -> NightFlow:
	return get_tree().get_first_node_in_group("night_flow") as NightFlow


func begin() -> void:
	if busy or not wanted():
		return
	busy = true
	GameState.ui_open = true
	_t = 0.0
	_phase = 0.0
	_end = -1.0
	_run = 0
	_blow = {}
	log_ = {"perfect": 0, "good": 0, "weak": 0}
	var fl := _flow()
	if fl:
		fl._fade_to = 1.0
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	at = 0
	for n in _nails:
		n[2] = 0.0
	rails = true
	(get_parent() as YardFence)._show_stretch()   # the two new rails are up, each on its nails
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.near = 0.03
	add_child(_cam)
	_eye = _nails[0][1] + EYE
	_look = _nails[0][1] + LOOK
	_cam.position = _eye
	_cam.look_at(to_global(_look))
	_cam.make_current()
	_fill = OmniLight3D.new()   # mended by lantern light, if you leave it till the evening
	_fill.omni_range = 2.2
	_fill.light_color = Color("ffcf96")
	_fill.light_energy = 0.0 if not GameState.n.get("open", false) else 0.5 * NightSky.I2E
	add_child(_fill)
	_hammer = _piece("Mend_hammer")
	_hammer.scale = Vector3.ONE * SIZE
	_shine = ShaderMaterial.new()
	_shine.shader = preload("res://shaders/hammer_shine.gdshader")
	for m: MeshInstance3D in _hammer.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = _shine
	add_child(_hammer)
	var pl := get_tree().get_first_node_in_group("player")
	arm = pl.hands._make_arm({"pose": "grip", "r": 0.019 * SIZE, "at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "scale": SIZE}, false)
	add_child(arm)
	FpArm.make(arm)
	_sparks = Fx.sparks(16, 0.6, Vector2(0.01, 0.01), 1.1, true)
	_sparks.one_shot = true
	_sparks.emitting = false
	_dust = Fx.crumbs(12, 0.6, 0.008, Fx.snow_crumb())
	_dust.one_shot = true
	_dust.emitting = false
	add_child(_sparks)
	add_child(_dust)
	pl.global_position = to_global(Vector3(LostTrail.FENCE_GAP.x, (get_parent() as YardFence)._ground(LostTrail.FENCE_GAP.x, -11.7) + 0.05, -11.7))   # not in the gap as it closes
	pl.velocity = Vector3.ZERO
	pl.rotation.y = 0.0
	pl.reset_physics_interpolation()
	get_tree().call_group("hud", "set_visible", false)
	if fl:
		fl._hands_visible(false)
		fl._fade_to = 0.0
	if HowTo.wanted("fence"):
		_tell()
	_set_nails()
	_pose(0.0)


## The one line of how it is done, words on the picture.
func _tell() -> void:
	_say = CanvasLayer.new()
	_say.layer = 40
	add_child(_say)
	var board := Control.new()
	_say.add_child(board)
	PixelHud.fill(board)
	var p := PixelUi.px()
	var row := PixelHud.row(4)
	row.add_child(PixelHud.key("LMB"))
	row.add_child(PixelHud.text("Strike when the hammer shines"))
	board.add_child(row)
	row.reset_size()
	row.position = Vector2(roundf((board.size.x - row.size.x) / 2.0 / p), roundf(board.size.y * 0.91 / p)) * p


func lift() -> float:
	var k := float(at) / (_nails.size() - 1)
	return 0.5 - 0.5 * cos(TAU * _phase / lerpf(SWING[0], SWING[1], k))


## Down it comes from wherever it is.
func strike() -> void:
	if not busy or _cam == null or _end >= 0.0 or not _blow.is_empty() or _eye.distance_to(_nails[at][1] + EYE) > 0.06 or _t < 0.5:
		return
	var k := lift()
	_blow = {"t": 0.0, "from": k, "grade": "perfect" if k > PERFECT else "good" if k > GOOD else "weak", "was": _nails[at][2], "hit": false}


func _input(e: InputEvent) -> void:
	if busy and _cam and (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed or e.is_action_pressed("interact") and not e.is_echo()):
		strike()
		get_viewport().set_input_as_handled()


func _hit() -> void:
	var grade: String = _blow.grade
	log_[grade] += 1
	var p := to_global(_nails[at][0].position)
	_run = _run + 1 if grade == "perfect" else 0
	Sfx.play("land_ice", p, {"perfect": 0.9, "good": 0.7, "weak": 0.35}[grade], 1.45 + 0.12 * float(_blow.was))   # iron on iron, higher as it goes home, ...
	Sfx.play("thock", p, {"perfect": 1.0, "good": 0.8, "weak": 0.5}[grade], 0.95)   # ... and the post behind it
	if grade == "perfect":
		Sfx.play("perfect_run" if _run % 3 == 0 else "perfect_hit")
		_sparks.position = _nails[at][0].position
		_sparks.restart()
	if grade != "weak":
		_dust.position = _nails[at][1] + Vector3(0, 0.1, 0)
		_dust.restart()


func _process(dt: float) -> void:
	if not busy:
		if mended() != _nails[0][0].visible:
			_set_nails()
		return
	if _cam == null:
		return
	_t += dt
	var aim: Vector3 = _nails[at][1]
	var k := 0.0
	if _end >= 0.0:
		_end += dt
	elif _blow.is_empty():
		if _t > 0.5:
			_phase += dt
		k = lift()
	else:
		_blow.t += dt
		k = float(_blow.from) * (1.0 - pow(minf(1.0, _blow.t / FALL), 2.0))
		if _blow.t >= FALL:
			if not _blow.hit:
				_blow.hit = true
				_hit()
			_nails[at][2] = minf(1.0, lerpf(_blow.was, _blow.was + DRIVE[_blow.grade], minf(1.0, (_blow.t - FALL) / 0.04)))
			if _nails[at][2] > 0.93:
				_nails[at][2] = 1.0
		if _blow.t >= FALL + STAY:
			_blow = {}
			_phase = 0.0
			if _nails[at][2] >= 1.0:
				if at == _nails.size() - 1:
					_done()
				else:
					at += 1
					aim = _nails[at][1]
	_set_nails()
	var e := 1.0 - exp(-dt * 5.0)
	var far := smoothstep(0.55, 1.5, _end)   # a step back, to look at it
	_eye = _eye.lerp(aim + EYE, e)
	_look = _look.lerp(aim + LOOK, e)
	var mid := Vector3(LostTrail.FENCE_GAP.x, _nails[0][1].y - 0.2, _nails[0][1].z)
	_cam.position = _eye.lerp(mid + Vector3(-0.35, 0.75, 2.5), far)
	_cam.look_at(to_global(_look.lerp(mid, far)))
	_fill.position = _cam.position + Vector3(-0.3, 0.3, 0)
	_pose(k)
	_shine.set_shader_parameter("shine", smoothstep(PERFECT - 0.08, PERFECT + 0.03, k) if _blow.is_empty() and _end < 0.0 else 0.0)
	if _end > 2.9 and _flow():
		_flow()._fade_to = 1.0
	if _end > 3.5:
		_give_back()


## The hammer `k` of the way back, 0 on the nail's head, and your hand round it. Once the fence is done it sinks away.
func _pose(k: float) -> void:
	var n: Array = _nails[at]
	var head: Vector3 = n[0].position
	head = head.lerp(_eye - EYE + n[0].basis.z * OUT * (1.0 - n[2]), 1.0 if _blow.is_empty() else 0.0)   # with you, from one nail to the next
	if _blow.is_empty():
		head.z += 0.012   # a hair off it between two blows
	var b := Basis(Vector3.BACK, TURN)
	var grip := head - b * HEAD * SIZE + Vector3(0.03, 0.08, 0.10) * k
	var away := smoothstep(0.08, 0.5, _end)
	var drop := Vector3(0.05, -0.65, 0.10) * away   # hand, arm and shoulder together
	grip += drop
	b = b * Basis(Vector3.RIGHT, 0.85 * k)
	_hammer.transform = Transform3D(b * Basis.from_scale(Vector3.ONE * SIZE), grip)
	_hammer.visible = away < 1.0
	arm.visible = away < 1.0
	FpArm.hold(arm, to_global(grip), global_basis * b.y, to_global(_eye + SHOULDER + drop), SIZE, true)


func _done() -> void:
	_end = 0.0
	GameState.g["fenceMended"] = true
	HowTo.played("fence", log_.weak <= log_.perfect + log_.good)
	GameState.save_game()
	if _say:
		_say.queue_free()
		_say = null


func _give_back() -> void:
	busy = false
	rails = false
	GameState.ui_open = false
	for x in [_cam, _fill, _hammer, arm, _sparks, _dust, _say]:
		if is_instance_valid(x):
			x.queue_free()
	_cam = null
	_say = null
	if not is_inside_tree():
		return
	var fl := _flow()
	if fl:
		fl._fade_to = 0.0
		fl._hands_visible(true)
	get_tree().call_group("hud", "set_visible", true)
	var pl := get_tree().get_first_node_in_group("player")
	if pl:
		pl.cam.make_current()
	_set_nails()
	if mended():
		get_tree().call_group("hud", "note", "The back fence is whole again. Nobody slips out that way now.")


## The day's list (tutorial.gd): one thing to do.
func rows(T) -> Array:
	if GameState.tut_active() or GameState.n.get("open", false) or int(GameState.g.get("night", 1)) != NIGHT or GameState.n.get("over", false):
		return []
	return [TutorialSteps._row("fence", "it_crate", "Mend the back fence", "She got out through there", "Behind the cabin", func(): return use.position + Vector3(0, 0.7, 0), func(): return mended() and not busy)]
