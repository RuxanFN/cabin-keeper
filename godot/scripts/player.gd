extends CharacterBody3D
## The keeper in first person (1.0 "Player & input"): WASD walk, Shift run, C crouch, mouse look (click to capture; Esc opens
## the pause menu), E on whatever the crosshair is on. Settings (sens, fov, bob) are read live from GameState.settings.
## Sitting and standing ease the view over half a second (1.0 camBlendStart). Held things live in `hands`.

const SPEED := 2.4     ## 1.0 walks at 2.4 m/s (the spike walked at 3.2)
const RUN := 1.5       ## Shift: 3.6 m/s, as 1.0
const LOOK := 0.0021    ## 1.0: .0021 rad per mouse pixel
const STEP := 0.35     ## tallest step walked up without jumping (porch and shop thresholds)
const EYE := 1.62
const CROUCH_DROP := 0.55
const DIP_K := 170.0   ## the spring of the knees in a landing, and its damping: down in 0.07 s, up again in about 0.3
const DIP_C := 21.0
const BLEND := 0.55    ## seconds the view eases when sitting down or getting up

var _target: Node = null
var seated := false
var crouch := 0.0      ## 0 standing .. 1 crouched
var crouching := false ## wants to crouch (C held); the check sets it too
var _stuck_t := 0.0
var _free_t := 0.0
var _last_free := Vector3.INF
var trail: Array[Vector3] = []   ## where you walked, a metre apart, the newest last (unstuck.gd)
var _fall := 0.0     ## fastest downward speed since leaving the floor
var _space_held := false
var dip := 0.0       ## m the knees give, springing off and landing: the body (KeeperBody), the view and the hands sink by it
var _dip_v := 0.0
var _run_steps := 0
var _step_i := 0     ## which footfall the walking phase is on (Sfx.step)
var still := false      ## feet planted: your hands are at work over the pot (Cooking._pot_view)
var bob := 0.0         ## walking phase, read by the hands
var eye_now := EYE     ## where the eye rests, local y, before bob and the blend
var hands: Hands
var body: KeeperBody     ## what you see of yourself looking down
var _step_ease := 0.0  ## eye offset left from the last step up, eased back to 0
var _blend := {}       ## {from: Transform3D, t: float} while the view eases
@onready var cam: Camera3D = $Camera3D
@onready var _shape: CollisionShape3D = $Shape
@onready var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	add_to_group("walkers")
	eye_now = cam.position.y if cam.position.y > 0.0 else EYE
	cam.make_current()   # the keeper sees through their own eyes, not the wagon's chase camera that loaded first
	hands = Hands.new()
	add_child(hands)
	body = KeeperBody.new(self)
	add_child(body)
	add_child(Snowballs.new(self))   # right mouse button, empty hands, on snow
	add_child(Guitar.new(self))   # F, once they own one


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# 1.0: a left click uses what the crosshair is on, like E. Only a click whose press nobody else took (a minigame, the shovel) counts.
		if e.pressed:
			_lmb_down = true
			if _target is Usable and _target.takes_press() and not GameState.n.get("clickUsed", false) and not Hands.cat_in_arms():
				_lmb_down = false   # a job you hold the button for (the pump, the pot) begins now, as with E
				get_viewport().set_input_as_handled()
				_target.interact(self)
			return
		var used: bool = GameState.n.get("clickUsed", false)   # the shovel dug or the axe rose on this press (1.0 shovelPress/chopPress)
		GameState.n["clickUsed"] = false
		if _lmb_down:
			_lmb_down = false
			var cat := Hands.cat_in_arms()
			if cat and not used:
				get_viewport().set_input_as_handled()
				cat.use_arms()
			elif _target and not used:
				get_viewport().set_input_as_handled()
				qa_clicks += 1
				_target.interact(self)
		return
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = LOOK * float(GameState.settings.get("sens", 1.0)) * Scope.sens() * LookoutTower.sens()
		rotate_y(-e.relative.x * k)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * k * (-1.0 if GameState.settings.get("invY", false) else 1.0), -1.3, 1.3)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_C and not seated:
		crouching = not crouching   # shortcut: a toggle, so it works with one hand on the mouse; 1.0 holds C
		Sfx.play("crouch_down" if crouching else "stand_up")
	elif e.is_action_released("interact"):
		e_tool = false
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			GameState.n["clickUsed"] = false   # a tool held by E used no click: the next one counts
	elif e.is_action_pressed("interact"):
		e_tool = _target == null or CarBrush.in_hand()
		if _target:
			get_viewport().set_input_as_handled()   # so a car that takes you in doesn't see this same E and put you out
			_target.interact(self)


func sit(at: Vector3, yaw: float, eye: float) -> void:
	_blend_start()
	seated = true
	global_position = at
	rotation.y = yaw
	velocity = Vector3.ZERO
	_shape.set_deferred("disabled", true)
	eye_now = eye
	cam.position.y = eye


func stand(at: Vector3) -> void:
	_blend_start()
	seated = false
	global_position = at
	_shape.set_deferred("disabled", false)
	eye_now = EYE - crouch * CROUCH_DROP
	cam.position.y = eye_now


func blending() -> bool:
	return not _blend.is_empty()


func _blend_start() -> void:
	_blend = {"from": cam.global_transform, "t": 0.0}
	_hold_view.call_deferred()


## The view stays where it was until the first step of the easing: for one picture it stood in the new seat already. Deferred: whoever sat you down
## sets the pitch you end up with first.
func _hold_view() -> void:
	if not _blend.is_empty():
		_camera(0.0, false)
		reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	if seated:
		velocity = Vector3.ZERO
		body.update(dt, Vector2.ZERO, true)
		_pick_target()
		_camera(dt, false)
		return
	var landed := is_on_floor() and _fall < -2.0
	if not is_on_floor():
		velocity.y -= _gravity * dt
		_fall = minf(_fall, velocity.y)
	elif landed:   # 1.0: a landing harder than 2 m/s thumps
		Sfx.land(global_position, -_fall)
		_dip_v = minf(-_fall, 6.0) * 0.75 * GameState.sway()
		_fall = 0.0
	else:
		_fall = 0.0
	if is_on_floor() and crouch < 0.4 and not GameState.ui_open and not still and Keys.held(KEY_SPACE) and not _space_held:
		velocity.y = Gait.JUMP   # 1.0 Space
		_dip_v = 0.7 * GameState.sway()
		Sfx.jump(global_position)
	_space_held = Keys.held(KEY_SPACE)
	var sdt := minf(dt, 1.0 / 30.0)   # sped-up time takes steps so long that the spring would blow up
	_dip_v += (-DIP_K * dip - DIP_C * _dip_v) * sdt
	dip += _dip_v * sdt
	crouch = lerpf(crouch, 1.0 if crouching else 0.0, 1.0 - pow(0.0004, dt))
	var h := snappedf(1.7 - crouch * 0.5, 0.01)   # shortcut: standing up isn't blocked by a low ceiling
	if not is_equal_approx(_shape.shape.height, h):   # resizing the shape every frame makes the physics server rebuild it
		_shape.shape.height = h
		_shape.position.y = h * 0.5
	HotTub.tick(dt)
	var dir := Vector2.ZERO if GameState.ui_open or still else Input.get_vector("left", "right", "forward", "back")
	var running := Keys.held(KEY_SHIFT) and crouch < 0.4 and not LostTrail.tucked()
	if not running or dir == Vector2.ZERO:
		_run_steps = 0
	var speed := SPEED * (RUN if running else 1.0) * (1.0 - crouch * 0.5) * _wade() * _deep(dt) * (1.0 - 0.28 * Fire.frozen()) * HotTub.pace() * (0.78 if GameState.n.get("crate", false) == true else 1.0)   # 1.0: deep snow and a crate slow you
	rotation.x = 0.0   # the body only ever turns about the vertical: a stray pitch or roll (look_at, a car's tilt) made W walk at an angle
	rotation.z = 0.0
	var v := Basis(Vector3.UP, rotation.y) * Vector3(dir.x, 0, dir.y).limit_length(1.0) * speed
	velocity.x = v.x
	velocity.z = v.z
	_step_up(Vector3(v.x, 0, v.z) * dt)
	var before := global_position
	move_and_slide()
	_unstick(dt, dir != Vector2.ZERO and not GameState.ui_open, before)
	if dir != Vector2.ZERO:
		bob += dt * (2.2 + speed * 3.8)   # Guest.stride's step rate, so the body's boots land with each step
		if int(bob / PI) != _step_i:
			_step_i = int(bob / PI)
			if is_on_floor() and _fall >= -2.0 and not landed:   # the landing already accounts for both boots
				Sfx.step(global_position, crouch > 0.5, running)
				if running:
					_run_steps += 1
					if _run_steps % 12 == 9 and Sfx.outdoors():
						Sfx.play("cold_breath", null, 0.17)
	else:   # settle to the nearest rest phase (2 TAU, where sin(bob) and cos(bob / 2) repeat); decaying to 0 replayed every step of a long walk
		var rest := snappedf(bob, TAU * 2.0)
		bob = rest + (bob - rest) * pow(0.02, dt)
	body.update(dt, dir, false, speed)
	_pick_target()
	_camera(dt, true)


var _lmb_down := false
var e_tool := false   ## E is down for the tool in hand, not for something it was pressed on (Usable.tool_held)
var qa_clicks := 0   ## left-click interactions done, for tools/qa_click.gd
var _snow: Node = null
var sink := 0.0                 ## how deep the legs stand in the yard's deep snow: the eye and the body drop by it (KeeperBody)
var wade := 0.0                 ## how deep that snow is, 0 to 1 (SnowTrails.wade)
var _plough_at := Vector2.INF   ## where the trench was last ploughed to
## 1.0 `sink`: wading through deep snow on the porch and path slows you by up to 42%.
func _wade() -> float:
	if _snow == null or not is_instance_valid(_snow):
		_snow = get_parent().get_node_or_null("Inn/PorchSnow")
		if _snow == null:
			return 1.0
	var at: Vector3 = _snow.to_local(global_position)
	var lv: float = _snow.lvl_at(at.x, at.z)
	return 1.0 - 0.42 * lv if lv > 0.25 else 1.0


## Super deep snow (2.0): on the dunes, drift heaps and banks round the inn, the road's berms and the town's drifts
## (SnowTrails.wade) and all the snow nobody plowed along the driveway the keeper's legs drag a channel between deep post-holes (KeeperPrints at each footfall) and sink
## into them, slowed a little in fresh snow and not at all down a trail already made. Everywhere else: boot prints.
func _deep(dt: float) -> float:
	var tr := SnowTrails.inst
	wade = 0.0
	var under := 0.0   # standing under a drift's top, on the ground or the walk it lies on: the legs are in it already, the eye needs no sinking
	if tr and is_on_floor():
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.3)
		q.exclude = [get_rid()]
		q.collision_mask = ~SnowTrails.DRIFT_BLOCK
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			wade = tr.wade(String(hit.collider.name), hit.position)
			under = tr.over(hit.position)
	var deep := wade > 0.05
	sink = lerpf(sink, (SnowTrails.WADE - 0.03) * wade, 1.0 - pow(0.002, dt))
	if not deep and under < SnowTrails.SUNK:
		_plough_at = Vector2.INF
		return 1.0
	var at := Vector2(global_position.x, global_position.z)
	var fresh := tr.depth_at(at.x, at.y) > -0.04
	if _plough_at == Vector2.INF or at.distance_to(_plough_at) > 0.08:
		var fwd := Vector2(velocity.x, velocity.z).normalized() * 0.1   # a little ahead: the shins push into the snow before the eye gets there
		tr.plough(at if _plough_at == Vector2.INF else _plough_at, at + fwd, maxf(SnowTrails.WADE_DRAG * wade, under * 0.6))   # the drag between the post-holes
		_plough_at = at
	return 1.0 - 0.16 * (wade if deep else 1.0) if fresh else 1.0


## Stuck inside something (a prop spawned on top of you, a crate put down at your feet): pressing a direction for a second
## and going nowhere while overlapping a body moves you to the nearest free spot, or back to the last one you stood on.
func _unstick(dt: float, pushing: bool, before: Vector3) -> void:
	_free_t -= dt
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if pushing and moved < 0.2 * dt:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
		if _free_t <= 0.0:
			_free_t = 0.4
			if not test_move(global_transform, Vector3.ZERO):
				_last_free = global_position
				if is_on_floor():
					_mark_trail()
	if _stuck_t < 1.0 or not _wedged():
		return
	_stuck_t = 0.0
	for r in [0.35, 0.7, 1.1, 1.6, 2.2]:
		for k in 12:
			var a: float = TAU * k / 12.0
			var p: Vector3 = global_position + Vector3(cos(a), 0.05, sin(a)) * r
			if not test_move(Transform3D(global_basis, p), Vector3.ZERO):
				global_position = p
				return
	if _last_free != Vector3.INF:
		global_position = _last_free


## A spot walked over again moves to the end, so pacing about in a hole never pushes out the way into it.
func _mark_trail() -> void:
	for i in range(trail.size() - 1, -1, -1):
		if trail[i].distance_to(global_position) < 1.0:
			trail.append(trail.pop_at(i))
			return
	trail.append(global_position)
	if trail.size() > 60:
		trail.pop_front()


## Sunk into something, or touching on every side (a capsule caught between small hulls reports no overlap but cannot
## move any way): only then is the keeper moved, never for simply walking into a wall.
func _wedged() -> bool:
	if test_move(global_transform, Vector3.ZERO):
		return true
	for v in [Vector3(0.06, 0, 0), Vector3(-0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(0, 0, -0.06)]:
		if not test_move(global_transform, v):
			return false
	return true


## Eye height, head bob, the sit/stand ease, and the field of view from the settings.
func _camera(dt: float, walking: bool) -> void:
	var s: Dictionary = GameState.settings
	cam.fov = LookoutTower.fov(Scope.fov(float(s.get("fov", 68.0))))   # narrower in the telescope (port PR 17) and the tower's binoculars
	var b := GameState.sway() if walking else 0.0
	if walking:
		eye_now = EYE - crouch * CROUCH_DROP
	_step_ease *= pow(0.0005, dt)
	cam.position = Vector3(cos(bob * 0.5) * 0.02 * b, eye_now + _step_ease + sin(bob) * 0.035 * b - dip * b - sink, 0)
	if _blend.is_empty():
		if cam.rotation.y != 0.0 or cam.rotation.z != 0.0:
			cam.rotation = Vector3(cam.rotation.x, 0.0, 0.0)   # the camera only ever pitches on the body; a yaw left on it turned WASD round
		return
	# The blend draws the camera between where it was and where it now belongs. The target is the camera's own pitch-only
	# pose on the body, rebuilt every frame: blending toward cam.global_transform itself fed last frame's in-between yaw back
	# in, so it never left, and after the telescope (sat facing PI) W walked backwards.
	var pitch := cam.rotation.x
	if _blend.has("wrote_x"):
		pitch = float(_blend.pitch) + (cam.rotation.x - float(_blend.wrote_x))   # keep any mouse pitch made since the last frame
	cam.basis = Basis.from_euler(Vector3(pitch, 0.0, 0.0))
	_blend.t += dt
	var k := clampf(_blend.t / BLEND, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var now := cam.global_transform
	var from: Transform3D = _blend.from
	if k >= 1.0:
		_blend = {}
		return
	var rot := Quaternion(from.basis).slerp(Quaternion(now.basis), e)
	cam.global_transform = Transform3D(Basis(rot), from.origin.lerp(now.origin, e) - Vector3.UP * sin(k * PI) * 0.04)   # a little settle in the middle
	_blend.pitch = pitch
	_blend.wrote_x = cam.rotation.x


## CharacterBody3D won't climb steps on its own: if a low edge blocks the way but the path is clear a step higher, hop up.
## Walk up a low ledge: only when something blocks the way, there is head room, the way is clear one step higher, and a
## sweep down from there lands on walkable ground. Rises by the ledge's real height (it used to pop a full STEP on any bump,
## even a wall or a floor seam, then fall back: the walk hopped), and the eye eases over it (_step_ease).
func _step_up(motion: Vector3) -> void:
	if not is_on_floor() or not is_on_wall() or motion.length() < 0.001:
		return   # only after the last slide met something: casts into the cabin shell cost ~1 ms each
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, ahead, hit) or hit.get_normal().y > 0.7:
		return   # nothing ahead, or only a slope the floor code walks up anyway
	var up := global_transform.translated(Vector3.UP * STEP)
	if test_move(global_transform, Vector3.UP * STEP) or test_move(up, ahead):
		return   # no head room, or too tall: a wall
	var land := KinematicCollision3D.new()
	var over := up.translated(ahead)
	if not test_move(over, Vector3.DOWN * STEP, land) or land.get_normal().y < 0.3:   # the capsule lands on a corner: oblique normal
		return
	var owner_ := land.get_collider_shape() as CollisionShape3D
	if owner_ and owner_.shape is ConvexPolygonShape3D:
		return   # furniture and props (static_collision.gd hulls): 1.0 never let you climb them, and a run of steps put you on the bookshelf under the roof
	var rise := STEP - land.get_travel().length()
	if rise < 0.03:
		return   # a seam or a lip the capsule already slides over
	global_position.y += rise
	_step_ease -= rise


## The Usable the crosshair is on (within its pick_radius of the look ray), else the nearest one in range.
## The interactables close enough to matter within the next quarter second: the whole valley's (600 and more) asked twice a tick were 0.7 ms.
const CLOSE_MORE := 6.0   ## m past a Usable's own reach
var _close: Array = []
var _close_t := 0          ## ms, when they were gathered
var _close_n := -1         ## how many there were in all
var _close_at := Vector3.INF

func _close_ones() -> Array:
	var n := get_tree().get_node_count_in_group("interactables")
	if n != _close_n or Time.get_ticks_msec() - _close_t > 250 or _close_at.distance_squared_to(global_position) > 4.0:
		_close_n = n
		_close_t = Time.get_ticks_msec()
		_close_at = global_position
		_close = get_tree().get_nodes_in_group("interactables").filter(func(u): return not u is Usable or u.global_position.distance_to(_close_at) < u.radius * Usable.REACH + CLOSE_MORE)
	return _close


func _pick_target() -> void:
	var prev := _target
	_target = null
	var cat := Hands.cat_in_arms()
	if cat:   # no hand left to use anything
		get_tree().call_group("hud", "show_prompt", cat.arms_prompt())
		return
	if StoryNights.inst and StoryNights.inst._busy:   # a lit match in your hand
		get_tree().call_group("hud", "show_prompt", "")
		return
	if hands.line.looked_at():   # what hangs on your line (line_catch.gd)
		_target = hands.line
		get_tree().call_group("hud", "show_prompt", "" if GameState.ui_open else hands.line.prompt())
		return
	if hands.stow > 0.0:   # both busy over the pot (Cooking._lean_in)
		get_tree().call_group("hud", "show_prompt", "" if GameState.ui_open else hands.job)
		return
	var text := ""
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var aimed := INF
	var near := INF
	var prio := -1
	var part := Usable.under(get_tree(), self, from, fwd, _close_ones())   # the car's hood, doors, trunk...
	if part[0]:
		_target = part[0]
		text = part[1]
		aimed = 0.0 if part[0].priority else 0.2   # only something aimed at closer than this, or with a higher priority, is meant instead; a plate or a sign is small, so on it is on it
		prio = 0
	for n in _close:
		if not is_instance_valid(n) or not n.is_in_group("interactables"):
			continue   # gone since they were gathered
		if n is Usable and n.boxes:
			continue
		var t: String = n.prompt_for(self, Usable.REACH) if n is Usable else n.prompt_for(self)
		if t == "":
			continue
		var off := INF
		if n is Usable:
			var rel: Vector3 = n.pick_point() - from
			var along := rel.dot(fwd)
			if along > 0.0:
				off = (rel - fwd * along).length()
			if along > part[2] + 0.6:
				continue   # behind the car
			if off > n.pick_reach(along):
				continue   # a Usable is only offered while the crosshair is on it (1.0 look ray), never just for standing near
		var dist: float = n.global_position.distance_to(global_position)
		var pr: int = n.priority if n is Usable and off <= n.pick_radius * (1.4 if n == prev else 1.0) else 0   # priority only right on it, so the door under the sign still opens; the one already offered keeps it a little past its edge, so two prompts never flicker on the border
		if pr > prio or (pr == prio and (off < aimed or (aimed == INF and off == INF and dist < near))):
			if n is Usable and not Usable.sees(self, from, n.pick_point(), n.depth):
				continue   # behind a wall, a floor or a shut door
			prio = pr
			aimed = off
			near = dist
			_target = n
			text = t
	if text == "" and cam.rotation.x < -0.35 and LanternDown.spot() != null:   # looking down, the lantern in your hand
		text = "G: set it down"
	get_tree().call_group("hud", "show_prompt", "" if GameState.ui_open else text)
