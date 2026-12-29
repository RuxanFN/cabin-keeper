class_name VinylDeck
extends Node3D
## The gramophone, played by hand (Kevin, 2026-12-25). E at it leans in. Then hold the left button and drag (Kevin, 2026-12-28): the
## record out of its cover, and, once a click has set it on the platter, the needle over to the record; let go there and it is lowered. The song starts when
## the needle is in the groove, and not before. Let go too early and it goes back to where you took it. Taking a record off is the
## same drag the other way, into the cover. E does each step without the mouse (held for the needle).
## Esc leans back out: a record that is not on yet goes back in its cover, one that is on stays on.
## Everything that moves is a function of one number, `t`, so every move also runs backward (taking a record off is putting it on
## from the end): 0 the sleeve is out of sight, 1 it is in front of you, 2 the record is out of it, 3 on the platter, 4 the needle is
## down, 5 your hand is away again. Child of Vinyl, in the gramophone's own space.

const PIVOT := Vector3(0.098, 0.786, -0.052)    ## the tonearm's (upgrades.py gramophone)
const AXLE := Vector3(-0.815, 0, -0.579)        ## it tips up about this: square to the arm in the model's pose
const PARKED := 1.15                            ## rad the arm turns from the model's pose: on its rest, on the disc's rim, by its label
const OUTER := 0.29
const INNER := -0.10
const RAISED := 0.17                            ## rad it is tipped up on its way
const RESTING := 0.055
const SEAT := Vector3(-0.02, 0.763, 0.02)       ## the disc on the platter
const SPIN := 3.49                              ## rad/s: 33 1/3 turns a minute
const SECS := [0.55, 1.5, 1.55, 1.5, 0.95]      ## how long each step of `t` takes
const BACK := 1.35                              ## and how much faster backward
const EYE := Vector3(-0.03, 1.22, 0.84)          ## far enough back that what you hold is in front of the horn
const LOOK := Vector3(0.0, 0.83, 0.10)
const EYE_NEAR := Vector3(-0.14, 1.08, 0.52)    ## a little closer for the needle
const LOOK_NEAR := Vector3(0.03, 0.775, 0.05)
const LAMP_AT := Vector3(-0.60, 1.95, 1.35)     ## the light you see by, over your left shoulder
const LAMP_NEAR := Vector3(-0.62, 1.62, 0.62)   ## and once the record is on its way down, over the black deck
const HEAD := Vector3(-0.0925, -0.0035, 0.130)  ## the middle of the sound box, from the pivot
const LIFT := Vector3(-0.0768, 0.0145, 0.1649)  ## where the tab on its side is held (build_vinyl_shelf.py finger_lift)
const REACH := 0.7                              ## how fast your hand takes hold of a thing before it can be dragged, `t`/s
const MITT := 1.12                              ## the mittens' scale
const SLEEVE := 0.262
const DRAWS := [Vector2(1.36, 2.0), Vector2(2.0, 2.62), Vector2(3.39, 3.74)]   ## the `t` you drag through: cover, platter (only off it), needle; the rest moves by itself
const OUT := 1.72           ## let go past here and the step finishes: the disc is clear of the cover,
const OVER := 2.45          ## over the platter,
const ON_GROOVE := 3.70     ## or the needle is over the record

var open := false
var t := 0.0
var goal := 0.0
var holding := false        ## E is down since it was pressed at the needle
var title := ""             ## the record being handled
var next := ""              ## the one to go on after it
var aside := ""             ## the one that just came off for it: into your hands once the new one lies there
var _off := false           ## the record is coming off: the steps go backward
var _grab := false          ## the left button is down
var _pull := 0.0            ## the `t` your hand has dragged it to
var _carry := 0.0           ## px dragged that have not moved it yet
var _queued := false        ## E pressed while something still moved: the next step follows at once
var _spin := 0.0            ## rad/s now
var _tracking := false      ## needle in the groove on the previous frame
var _turned := 0.0
var _groove := OUTER        ## where on the record the needle goes down, or came up
var _breath := 0.0          ## what you hold is never quite still
var _swing := 0.0           ## the arm between its rest (0) and the groove (1)
var _disc: Node3D
var _label_mat: StandardMaterial3D
var _arm: Node3D
var _cover: Node3D          ## the sleeve in your left hand
var _right: Node3D
var _fingers: Node3D        ## the right mitten again, pinching: for the needle
var _lead := 0.0            ## rad your hand leans into the way it moves the arm
var _yaw := PARKED
var _left: Node3D
var _view: Transform3D      ## your eyes while you hold the sleeve
var _shelf: Vinyl


func _init(shelf: Vinyl) -> void:
	_shelf = shelf
	name = "Deck"


## Takes hold of the model's disc and hangs its tonearm on a pivot, so both can move.
func build(gram: Node3D, lift: Node3D) -> void:
	Sfx.record_finished.connect(_runout)
	transform = _shelf.global_transform.affine_inverse() * gram.global_transform
	_view = Transform3D(Basis.looking_at(LOOK - EYE), EYE)
	_disc = gram.find_child("Record", true, false)
	var label := _disc.find_child("GramDiscLabel*", true, false) as MeshInstance3D
	_label_mat = label.mesh.surface_get_material(0).duplicate()   # its own plain one: ClayLook has put the shared clay on it
	label.set_surface_override_material(0, _label_mat)
	_arm = Node3D.new()
	_arm.name = "ToneArm"
	_arm.position = PIVOT
	gram.add_child(_arm)
	for part in ["GramTonearm", "GramSoundbox"]:
		var m := gram.find_child(part, true, false) as Node3D
		var keep := m.transform
		m.owner = null
		m.get_parent().remove_child(m)
		_arm.add_child(m)
		m.transform = Transform3D(Basis(), -PIVOT) * keep
	lift.position = -PIVOT
	_arm.add_child(lift)
	place()


# ---------------------------------------------------------------- E, and what it does next

## Leans in over the player with what there is to do: a record from your hands goes on, one that plays comes off, one that lies there
## silent only needs the needle.
func start() -> void:
	var on := Vinyl.platter()
	var held := Vinyl.in_hand()
	if on == "" and held == "":
		return
	open = true
	holding = false
	_queued = false
	_grab = false
	_off = false
	next = ""
	aside = ""
	if on != "" and (held != "" or Sfx.record_on()):   # that one comes off first
		title = on
		next = held
		t = 5.0 if Sfx.record_on() else 3.0
		goal = 3.0
		_off = true
	elif held != "":
		title = held
		t = 0.0
		goal = 1.0
	else:
		title = on
		t = 3.0
		goal = 3.0
	_groove = lerpf(OUTER, INNER, Sfx.record_part()) if Sfx.record_on() else OUTER
	_dress()


func press() -> void:
	if not open or _grab or goal < t and not _off:
		return
	if t >= 3.0 and not _off:
		holding = t < 4.0
	elif t == goal:
		_go_on()
	else:
		_queued = true


func release() -> void:
	holding = false


func _go_on() -> void:
	_queued = false
	if _off:
		goal = 2.0 if goal == 3.0 else 0.0
	elif goal < 3.0:
		goal += 1.0


# ---------------------------------------------------------------- the left button

func grab() -> void:
	if goal == 2.0 and not _off:   # out of its cover: a click sets it on the platter
		press()
		return
	_grab = open
	_pull = t
	_carry = 0.0
	_queued = false
	holding = false


## Is there something for your hand to hold now? If not, the button waits until there is.
func _in_reach() -> bool:
	return open and t >= 1.0 and (t <= 3.0 if _off else t <= 2.0 or t >= 3.0 and t < 4.0)


## The stretch of `t` being dragged through. A stretch that is done stays done until you let go.
func _draw() -> Vector2:
	if t >= 3.0 and not _off:
		return DRAWS[2]
	return DRAWS[1] if _off and _pull > 2.0 else DRAWS[0]


## The mouse moved `by` px: what you hold follows it along its own path, as far on the screen as the mouse went.
func drag(by: Vector2) -> void:
	if not _grab or not _in_reach():
		return
	var span := _draw()
	var way := (_seen(span.y) - _seen(span.x)).normalized()
	_pull = clampf(_pull, span.x, span.y)
	_carry += by.dot(way)
	if span == DRAWS[1]:   # its path runs sideways on the screen, but lifting is also up
		_carry += minf(by.y, 0.0)
	while _carry != 0.0:
		var to := clampf(_pull + 0.005 * signf(_carry), span.x, span.y)
		if to == _pull:   # at the end of it
			_carry = 0.0
			break
		var px := absf((_seen(to) - _seen(_pull)).dot(way))
		if px > absf(_carry):
			break
		_carry -= px * signf(_carry)
		_pull = to


## Where on the screen what you drag is at `at`.
func _seen(at: float) -> Vector2:
	var now := t
	t = at
	var spot := PIVOT + _arm_basis((at - 3.24) / 0.76) * HEAD if at >= 3.0 else _disc_at().origin
	t = now
	return get_viewport().get_camera_3d().unproject_position(global_transform * spot)


## Lets go: far enough and the step finishes, or it goes back to where you took it.
func drop() -> void:
	if not _grab:
		return
	_grab = false
	if not _in_reach():
		return
	var span := _draw()
	if span == DRAWS[2]:
		holding = _pull >= ON_GROOVE
	elif span == DRAWS[1]:
		goal = 3.0 if _pull >= OVER else 2.0
	elif _off:
		goal = 0.0 if _pull <= OUT else 2.0
	else:
		goal = 2.0 if _pull >= OUT else 1.0


## Leans back out. What is under way finishes on its own while the view goes: into the cover, or onto its rest.
func close() -> void:
	open = false
	holding = false
	_grab = false
	goal = 5.0 if t >= 4.0 else 3.0 if t >= 3.0 else 0.0
	next = ""
	aside = ""   # back on the shelf


## Back at your own eyes: everything where it belongs.
func settled() -> void:
	t = 0.0
	goal = 0.0
	title = ""
	aside = ""
	for n in [_cover, _right, _left, _fingers]:
		if n:
			n.queue_free()
	_cover = null
	_right = null
	_left = null
	_fingers = null
	place()


func in_use() -> bool:
	return title != ""


## What the hint says: [the song, the keys].
func hint() -> Array:
	var keys := []
	var at := _pull if _grab else goal
	if _off:
		if t <= 3.0 and at > 0.0:
			keys = [["DRAG", "lift it off the player"]] if at > 2.0 else [["LET GO", "it slides in"]] if _grab and at <= OUT else [["DRAG", "put it in the cover"]]
	elif t < 4.0:
		if at < 2.0 or _grab and at == 2.0:
			keys = [["DRAG", "pull it out of the cover"]]
		elif at < 3.0:
			keys = [["CLICK", "put it on the player"]]
		elif not holding:
			keys = [["LET GO", "lower the needle"]] if _grab and at >= ON_GROOVE else [["DRAG", "bring the needle to the record"]]
	return [title, keys + [["ESC", "back"]]]


func _process(dt: float) -> void:
	if _disc == null:
		return
	if in_use():
		_breath += dt
		Sfx.rest_music()
		_advance(dt)
	_turn(dt)
	place()
	var yaw := _arm.basis.get_euler().y
	_lead = lerpf(_lead, clampf((yaw - _yaw) / maxf(dt, 0.001) * 0.12, -0.35, 0.35), 1.0 - exp(-8.0 * dt))
	_yaw = yaw


func _advance(dt: float) -> void:
	var was := t
	if _grab and _in_reach():
		var span := _draw()
		_pull = clampf(_pull, span.x, span.y)
		var taking := t > span.y if _off else t < span.x
		t = move_toward(t, _pull, dt * (REACH if taking else maxf(1.0, absf(_pull - t) * 14.0)))
		_cues(was)
		return
	if open and not _off and t >= 3.0 and t < 4.0 and goal >= 3.0:
		goal = 4.0 if holding else 3.0
	if goal > t:
		var slow := 1.8 if t >= DRAWS[2].y and t < 4.0 else 1.0   # the needle goes down gently
		t = minf(goal, t + dt / SECS[mini(int(t), 4)] / slow)
		t = minf(t, floorf(was) + 1.0)   # one step at a time, so none is skipped in a slow frame
	elif goal < t:
		t = maxf(goal, t - dt * BACK * (1.0 if open else 1.6) / SECS[clampi(ceili(t) - 1, 0, 4)])
		t = maxf(t, ceilf(was) - 1.0)
	_cues(was)
	if t != goal:
		return
	if t == 4.0:
		_needle_down()
	elif t == 5.0 and open:
		_shelf.lean_back()
	elif t == 0.0 and open:
		if next != "":
			title = next
			next = ""
			_off = false
			goal = 1.0
			_dress()
		else:
			_shelf.lean_back()
	elif _queued and open:
		_go_on()


## The sounds, and what changes hands, as `t` passes them.
func _cues(was: float) -> void:
	var up := func(at: float) -> bool: return was < at and t >= at
	var down := func(at: float) -> bool: return was > at and t <= at
	var here := global_transform * SEAT
	# Sleeve and disc move independently. Use the actual contact frames from _disc_at.
	if up.call(0.15) or down.call(0.72):
		Sfx.play("lp_cover", here, 0.28)
	if up.call(1.08):
		Sfx.play("sleeve", here, 0.45)
	if down.call(1.74):
		Sfx.play("lp_insert", here, 0.4, 1.0 if open else 1.42)
	if up.call(2.05) or down.call(2.35):
		Sfx.play("lp_cover", here, 0.18)
	if up.call(2.74):
		Sfx.play("lp_spindle", here, 0.24)
	if up.call(2.93):
		Sfx.play("lp_seat", here, 0.41)
	if down.call(2.93):
		Sfx.play("lp_takeoff", here, 0.34)
	if up.call(3.24):
		Sfx.play("lp_unlock", here, 0.29)
	if up.call(3.76):
		Sfx.play("lp_lever", here, 0.2)
	if down.call(4.0):
		Sfx.stop_music()
	if up.call(3.0):
		GameState.g["platter"] = title
		GameState.n["vinyl"] = next if _off else aside
		if _off:   # lifted off and set down again
			aside = ""
	if was >= 3.0 and t < 3.0:
		GameState.g["platter"] = ""
		if next == "":
			GameState.n["vinyl"] = title
		else:
			aside = title


## The needle is in the groove: the song, "Now playing", and every seated guest who wanted music has it (1.0 case 'record').
func _needle_down() -> void:
	goal = 5.0
	holding = false
	Sfx.play("needle", global_transform * SEAT, 0.42)
	Sfx.play_record(title)
	get_tree().call_group("hud", "note", "Now playing: " + title)
	for g in get_tree().get_nodes_in_group("guests"):
		if g is Guest and (g.state == "sitting" or g.state == "fed"):
			g.need_done("music")


func _runout() -> void:
	if _tracking:
		Sfx.play("lp_end", global_transform * SEAT, 0.23)



## The disc turns while the arm is off its rest; the arm creeps in with the song and goes home by itself when it is over.
func _turn(dt: float) -> void:
	var on := Sfx.record_on()
	var here := global_transform * SEAT
	var moving := _swing > 0.0
	if _tracking and not on:
		Sfx.play("lp_lift", here, 0.28)
	_tracking = on
	if on:
		_groove = lerpf(OUTER, INNER, Sfx.record_part())
	if in_use() and t >= 3.0 and t < 4.0:
		_swing = clampf((t - 3.24) / 0.76, 0.0, 1.0)
	elif in_use() and t < 3.0:
		_swing = 0.0
	else:
		_swing = move_toward(_swing, 1.0 if on else 0.0, dt / 1.4)
	_spin = move_toward(_spin, SPIN if _swing > 0.0 else 0.0, dt * SPIN / 0.7)
	_turned = fposmod(_turned - _spin * dt, TAU)
	if not moving and _swing > 0.0:
		Sfx.play("lp_power", here, 0.16)
	elif moving and _swing == 0.0:
		Sfx.play("lp_park", here, 0.3)
		Sfx.play("lp_brake", here, 0.11)
	# Both beds fade out on their own when playback stops or the deck leaves the tree.
	if _spin > 0.0:
		Sfx.bed("lp_motor", here, 0.055 * _spin / SPIN, 0.6)
	if on:
		Sfx.bed("lp_groove", here, 0.085, 0.8)


# ---------------------------------------------------------------- where everything is, from `t`

static func _ease(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


static func _mix(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), a.origin.lerp(b.origin, k))


## The sleeve, by the middle of its foot: up from below, tipped so the record slides, set aside out of view.
func _cover_at() -> Transform3D:
	var low := _held(Vector3(-0.24, -0.60, -0.40), Vector3(-0.5, 0.3, 0.35))
	var ready := _held(Vector3(-0.070, -0.125, -0.47), Vector3(-0.06, 0.10, 0.03))
	var tipped := _held(Vector3(-0.100, -0.110, -0.47), Vector3(-0.06, 0.12, -0.26))
	var drawn := _held(Vector3(-0.160, -0.125, -0.47), Vector3(-0.06, 0.16, 0.0))
	var aside := _held(Vector3(-0.225, -0.185, -0.47), Vector3(-0.10, 0.25, 0.10))
	var x := _mix(low, ready, 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0))
	x = _mix(x, tipped, _ease(1.0, 1.3, t))
	x = _mix(x, drawn, _ease(1.36, 1.75, t))
	x = _mix(x, aside, _ease(1.72, 2.0, t))
	return _mix(x, low, _ease(2.0, 2.4, t))


## A place and a turn as you see them: x right, y up, -z away.
func _held(at: Vector3, turn: Vector3) -> Transform3D:
	return _view * Transform3D(Basis.from_euler(turn + Vector3(0, 0, 0.006 * sin(_breath * 0.8))), at + Vector3(0, 0.0022 * sin(_breath * 1.7), 0))


## The disc: in the sleeve, sliding out of its open side, in front of you, then laid flat over the spindle and let go.
func _disc_at() -> Transform3D:
	var stand := Basis(Vector3.RIGHT, PI / 2)   # its label to the front
	var slid := 0.052 * _ease(1.08, 1.32, t) + 0.205 * _ease(1.40, 1.74, t)
	var inside := _cover_at() * Transform3D(stand, Vector3(0.0145 + slid, SLEEVE / 2, -0.0015))
	if t <= 1.70:
		return inside
	var shown := _held(Vector3(0.105, 0.0, -0.45), Vector3(-0.12, -0.12, 0.0)) * Transform3D(stand, Vector3.ZERO)
	var x := _mix(inside, shown, _ease(1.70, 2.0, t))
	if t <= 2.0:
		return x
	var over := Transform3D(Basis(), SEAT + Vector3(0, 0.060, 0))
	var k := _ease(2.0, 2.62, t)
	x = _mix(shown, over, k)
	x.origin += Vector3(0, -0.05, 0.05) * sin(k * PI)
	x.origin.y -= 0.036 * _ease(2.58, 2.82, t)
	var fall := clampf((t - 2.86) / 0.07, 0.0, 1.0)
	x.origin.y -= 0.024 * fall * fall
	return x


## Your eyes over the player, a little closer once the record is on.
func eyes() -> Transform3D:
	var k := _ease(2.45, 3.0, t)
	var at := EYE.lerp(EYE_NEAR, k)
	return Transform3D(Basis.looking_at(LOOK.lerp(LOOK_NEAR, k) - at), at)


func lamp() -> Vector3:
	return LAMP_AT.lerp(LAMP_NEAR, _ease(2.1, 2.7, t))


func _arm_basis(k: float) -> Basis:
	var yaw := lerpf(PARKED, _groove, _ease(0.18, 0.66, k))
	var up := lerpf(lerpf(RESTING, RAISED, _ease(0.0, 0.2, k)), 0.0, _ease(0.68, 1.0, k))
	return Basis(Vector3.UP, yaw) * Basis(AXLE.normalized(), up)


func place() -> void:
	if _disc == null:
		return
	var handled := in_use()
	var disc := _disc_at() if handled and t < 3.0 else Transform3D(Basis(), SEAT)
	_disc.visible = Vinyl.platter() != "" or handled and t > 0.0
	_disc.global_transform = global_transform * disc * Transform3D(Basis(Vector3.UP, _turned), Vector3.ZERO)
	_arm.basis = _arm_basis(_swing)
	if handled and t > 3.0:   # held in the air by a hand
		_arm.basis *= Basis(AXLE.normalized(), 0.007 * sin(_breath * 1.9) * _ease(3.3, 3.42, t) * (1.0 - _ease(3.74, 3.86, t)))
	if not handled:
		_colour(Vinyl.platter())
	if _cover:
		_cover.transform = _cover_at()
		_cover.visible = t < 2.4
	_hands(disc)


func _colour(of: String) -> void:
	if of != "":
		_label_mat.albedo_color = Color.from_hsv(fmod(Sfx.RECORDS.keys().find(of) * 0.381 + 0.01, 1.0), 0.62, 0.72)


# ---------------------------------------------------------------- the mittens and the sleeve

func _dress() -> void:
	_colour(title)
	if _cover:
		_cover.queue_free()
	_cover = _shelf.sleeve_of(title)
	add_child(_cover)
	if _right == null:
		_right = _mitten(false)
		_left = _mitten(true)
		_fingers = _mitten(false, "pinch")
	place()


func _mitten(left: bool, pose := "book") -> Node3D:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not "hands" in p:
		return null
	var a: Node3D = p.hands._make_arm({"pose": pose, "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": MITT}, left)
	if a:
		a.set_meta("joints", FpArm.make(a))
		add_child(a)
	return a


## A mitten holding an edge: `out` points away from what it holds, `up` is toward its front, `dir` back along the forearm.
static func _pinch(at: Vector3, out: Vector3, front: Vector3, dir: Vector3, left: bool) -> Transform3D:
	var z := dir.normalized()
	var y := (out + front * -0.35)
	y = (y - z * y.dot(z)).normalized()   # the back of the hand
	return Transform3D(Basis(y.cross(z), y, z) * Basis.from_scale(Vector3(-MITT if left else MITT, MITT, MITT)), at + y * 0.012 * MITT)


## The right mitten on the arm's lift, the tab between fingertip and thumb and the forearm off to the right. `there` 0 is out of sight
## below, 1 has hold of it: it comes over the top and settles down on the tab, and leaves the same way.
func _on_lift(there: float) -> Transform3D:
	var yaw := _arm.basis.get_euler().y
	var out := lerpf(0.85, 1.1, inverse_lerp(OUTER, PARKED, yaw)) + _lead * 0.5   # it turns only part of the way the arm does
	var z := Vector3(sin(out), 0.0, cos(out)).normalized()
	var x := Vector3.UP.cross(z).normalized().rotated(z, _lead * 0.6)
	var hold := Transform3D(Basis(x, z.cross(x), z), Vector3.ZERO)
	hold.origin = _arm.transform * LIFT - hold.basis * MatchStrike.PINCH * MITT
	var away := _held(Vector3(0.34, -0.46, -0.36), Vector3(0.5, 0.2, 0.0))
	var over := hold.origin + Vector3(0, 0.075, 0) + z * 0.05
	var m := _mix(away, hold, smoothstep(0.0, 0.8, there))
	m.origin = away.origin.lerp(over, there).lerp(over.lerp(hold.origin, there), there)
	return m


func _hands(disc: Transform3D) -> void:
	if _right == null or _left == null:
		return
	_left.visible = t < 2.4
	if _left.visible:
		_set_hand(_left, _cover.transform * _pinch(Vector3(-SLEEVE / 2 - 0.004, 0.085, 0.004), Vector3.LEFT, Vector3.BACK, Vector3(-0.30, -1.0, 0.25), true), true)
	# the right one takes the disc's edge and lets go over the spindle; then, pinching, takes the arm by its lift
	var away := _held(Vector3(0.34, -0.46, -0.36), Vector3(0.5, 0.2, 0.0)) * Transform3D(Basis.from_scale(Vector3.ONE * MITT), Vector3.ZERO)
	var on_disc := disc * _pinch(Vector3(0.112, 0.003, 0.052), Vector3(0.9, 0, 0.42), Vector3.UP, Vector3(0.35, -0.1, 1.0), false)   # clear of the arm on its rest
	if _fingers:
		var on := _ease(3.0, 3.25, t) * (1.0 - _ease(4.06, 4.8, t))
		_fingers.visible = t > 3.0 and on > 0.0
		if _fingers.visible:
			var f := _on_lift(on)
			_fingers.transform = Transform3D(f.basis * Basis.from_scale(Vector3.ONE * MITT), f.origin)
			(_fingers.get_meta("joints") as FpArm).stretch(0.6)   # hand, wrist and forearm in one line, its end out of the picture
	var there := _ease(1.08, 1.36, t) * (1.0 - _ease(2.86, 3.0, t))
	_right.visible = there > 0.0
	if there > 0.0:
		var m := _mix(away, on_disc, there)
		_set_hand(_right, Transform3D(m.basis * Basis.from_scale(Vector3.ONE * MITT), m.origin), false)


## The hand there, its forearm to an elbow and on to a shoulder below your eyes.
func _set_hand(arm: Node3D, at: Transform3D, left: bool) -> void:
	arm.transform = at
	var m := Vector3(-1.0 if left else 1.0, 1.0, 1.0)
	var eyes := global_transform * _view
	var sh := eyes * (Vector3(0.24, -0.42, 0.10) * m)
	var pole := eyes.basis * (Vector3(0.5, -0.9, 0.1) * m)
	var wrist := arm.global_transform * Vector3(0, 0, FpArm.WRIST)
	(arm.get_meta("joints") as FpArm).reach(FpArm.elbow_at(wrist, sh, pole, MITT), sh)
