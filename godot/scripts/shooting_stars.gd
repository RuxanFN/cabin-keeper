class_name ShootingStars
extends Node
## Shooting stars (2.0, Kevin 2026-12-23; docs/superpowers/specs/2026-12-23-shooting-stars-design.md). On a clear night one falls
## every minute or two wherever the keeper is, now and then two close together. With Linnea's star chart (`g.gifts.chart`), out in
## the yard past the porch roof and looking up, a brighter one falls where you look and grants a wish (1.0's updateStars): three a
## night (`n.stars`, which guests.gd's ratings and the morning ledger read), warmth and coziness, and a note for the 15th of the
## winter (`g.starsSeen`). shaders/sky.gdshader draws them among the stars, so ridges, roofs and clouds pass in front.
## mountain_inn.gd adds this at the world root: it goes on along the road and in town.

const EVERY := Vector2(60.0, 120.0)   ## s between two of the ones that just fall
const PAIR := 0.15                    ## how often a second one follows close behind
const DARK := -0.2                    ## the sun's height (NightSky.sun_direction(h).y) the sky must be under
const WISHES := 3                     ## a night
const LOOK_UP := 0.45                 ## rad above level that counts as looking up
const RECORD := 15                    ## one more than Ada's fourteen
const WISH := ["for the pass to stay open", "for everyone on the road tonight", "for Biscuit, obviously", "for Ada, wherever she is", "for a quiet, warm night"]

var falls: Array = []    ## in the air, two at most: {a, b (unit directions, start and end), t 0..1 (under 0: still to come), dur, k (brightness)}
var hold := -1.0         ## tools/star_shots.gd: keeps every one at this point of its fall
var _next := 20.0
var _gaze := 0.0         ## s spent looking up
var _drawn := false


func _ready() -> void:
	name = "ShootingStars"


static func clear() -> bool:
	return Fire.storm() < 0.62 and not GameState.n.get("event", "") in ["fog", "blizzard"]


static func dark() -> bool:
	return NightSky.sun_direction(NightClock.sky_hour()).y < DARK


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and hold < 0.0:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(EVERY.x, EVERY.y)
			if clear() and dark():
				_fall_by_itself(-cam.global_basis.z)
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var inn := get_parent().get_node_or_null("Inn") as Node3D
		if player != null and inn != null and Scope._k == 0.0:   # not through the telescope: it would fill the eyepiece
			if gaze(dt, inn.to_local(player.global_position), asin(clampf(-cam.global_basis.z.y, -1.0, 1.0))):
				_wish(cam.global_basis)
	for f in falls:
		f.t = f.t + dt / f.dur if hold < 0.0 else hold
	falls = falls.filter(func(f): return f.t < 1.0)
	_draw()


## One somewhere ahead of the way the keeper faces, high up, falling to either side.
func _fall_by_itself(fwd: Vector3) -> void:
	var az := atan2(fwd.x, fwd.z) + randf_range(-1.2, 1.2)
	var up := randf_range(0.4, 0.9)
	for i in 2 if randf() < PAIR else 1:
		var side := -1.0 if randf() < 0.5 else 1.0
		var a := _dir(az + i * 0.25, up)
		var b := _dir(az + i * 0.25 + side * randf_range(0.15, 0.4), up - randf_range(0.1, 0.25))
		fall(a, b, randf_range(0.5, 0.8), randf_range(0.7, 1.2), i * 1.1)


static func _dir(az: float, up: float) -> Vector3:
	return Vector3(sin(az) * cos(up), sin(up), cos(az) * cos(up))


func fall(a: Vector3, b: Vector3, dur: float, k: float, wait := 0.0) -> void:
	if falls.size() < 2:
		falls.append({"a": a.normalized(), "b": b.normalized(), "t": -wait / dur, "dur": dur, "k": k})


## `dt` s more at `at` (inn coordinates) with the eyes `pitch` rad up: true when a wish star falls.
func gaze(dt: float, at: Vector3, pitch: float) -> bool:
	var n: Dictionary = GameState.n
	var up := at.z > 5.6 and at.z < 11.0 and absf(at.x) < 7.0 and pitch > LOOK_UP
	if not GameState.g.get("gifts", {}).get("chart", false) or not up or not dark() or int(n.get("stars", 0)) >= WISHES:
		_gaze = maxf(0.0, _gaze - dt)
		return false
	if not clear():
		_gaze = 0.0
		if not n.get("cloudHint", false):
			n.cloudHint = true
			_note("Too much snow or fog in the sky to see any stars tonight.")
		return false
	if not n.get("gazeHint", false):
		n.gazeHint = true
		_note("You look up. The sky is full of stars. Keep watching...")
	_gaze += dt
	if _gaze <= 4.0 + int(n.get("stars", 0)) * 2.5:
		return false
	_gaze = 0.0
	return true


## 1.0 shootingStar(): across the middle of the view, a chime and a wish.
func _wish(eye: Basis) -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	falls.clear()
	fall(-eye.z * 60.0 - eye.x * 16.0 * side + eye.y * 9.0, -eye.z * 60.0 + eye.x * 14.0 * side - eye.y * 4.0, 1.1, 2.6)
	var text := grant()
	for i in 3:
		get_tree().create_timer(0.25 + i * 0.14).timeout.connect(func(): Sfx.play("ding", null, 0.3, [1.0, 1.335, 1.587][i], "Ambience"))
	get_tree().create_timer(0.7).timeout.connect(func(): _note(text))
	if int(GameState.g.starsSeen) == RECORD:
		get_tree().create_timer(2.4).timeout.connect(func():
			Sfx.play("gift")
			_note("Ada's record! Fifteen shooting stars from the porch."))


## What a wish does. Returns its note.
static func grant() -> String:
	var n: Dictionary = GameState.n
	var g: Dictionary = GameState.g
	n.stars = int(n.get("stars", 0)) + 1
	g.starsSeen = int(g.get("starsSeen", 0)) + 1
	n.body = 100.0
	n.cozy = maxf(float(n.get("cozy", 0.0)), 45.0)
	return "A shooting star! You make a wish %s. (%d tonight, %d this winter)" % [WISH[(g.starsSeen - 1) % WISH.size()], n.stars, g.starsSeen]


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _draw() -> void:
	if falls.is_empty() and not _drawn:
		return
	_drawn = not falls.is_empty()
	var from := [Vector4.ZERO, Vector4.ZERO]   # xyz where it starts, w how far along it is
	var to := [Vector4.ZERO, Vector4.ZERO]     # xyz where it ends, w its brightness (0: none)
	for i in falls.size():
		var f: Dictionary = falls[i]
		from[i] = Vector4(f.a.x, f.a.y, f.a.z, f.t)
		to[i] = Vector4(f.b.x, f.b.y, f.b.z, f.k if f.t > 0.0 else 0.0)
	for sky in get_tree().get_nodes_in_group("night_sky"):
		sky._mat.set_shader_parameter("uFallA", from)
		sky._mat.set_shader_parameter("uFallB", to)


## --inn --check: the wish comes after a few seconds of looking up in the yard, only with the chart, three a night, none in fog
## or by day. Runs in one frame and puts everything back.
func check() -> String:
	var g_was: Dictionary = GameState.g.duplicate(true)
	var n_was: Dictionary = GameState.n.duplicate(true)
	var hour_was: float = NightClock.hold
	var bad := _check()
	GameState.g.gifts = g_was.gifts
	GameState.g.starsSeen = g_was.starsSeen
	for k in ["event", "stars", "body", "cozy", "gazeHint", "cloudHint"]:
		if n_was.has(k):
			GameState.n[k] = n_was[k]
		else:
			GameState.n.erase(k)
	NightClock.hold = hour_was
	_gaze = 0.0
	falls.clear()
	return bad


func _check() -> String:
	var yard := Vector3(0, 0, 8)
	var look := func(at: Vector3, pitch: float) -> bool:   # 12 s of it
		_gaze = 0.0
		for i in 120:
			if gaze(0.1, at, pitch):
				return true
		return false
	NightClock.hold = 24.0
	GameState.n.event = "clear"
	GameState.n.stars = 0
	GameState.g.starsSeen = 0
	GameState.g.gifts = {}
	if look.call(yard, 0.8):
		return "a wish without Linnea's chart"
	GameState.g.gifts = {"chart": true}
	if look.call(yard, 0.1) or look.call(Vector3(0, 0, 0), 0.8):
		return "a wish while looking level, or indoors"
	GameState.n.event = "fog"
	if look.call(yard, 0.8):
		return "a wish through the fog"
	GameState.n.event = "clear"
	NightClock.hold = 12.0
	if look.call(yard, 0.8):
		return "a wish at noon"
	NightClock.hold = 24.0
	GameState.n.body = 40.0
	for i in WISHES:
		if not look.call(yard, 0.8):
			return "looking up on a clear night brought no star %d" % (i + 1)
		grant()
	if int(GameState.n.stars) != WISHES or int(GameState.g.starsSeen) != WISHES or float(GameState.n.body) != 100.0:
		return "the wishes did not count (%s tonight, %s this winter, body %s)" % [GameState.n.stars, GameState.g.starsSeen, GameState.n.body]
	if look.call(yard, 0.8):
		return "a fourth wish in one night"
	falls.clear()
	_fall_by_itself(Vector3.FORWARD)
	if falls.is_empty() or falls.any(func(f): return f.a.y < 0.3 or f.b.y >= f.a.y):
		return "a star of the sky's own does not fall from high up: %s" % [falls]
	return ""
