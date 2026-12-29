class_name Planes
extends Node3D
## Little clay planes (Christian, 2026-12-25): on a clear day one putters over wherever the keeper is every minute or two, a yellow Cub, a
## biplane or one on skis, and every other one tows somebody's advertisement on a quilted cloth banner. The keeper is always on the plane's left.
## It crosses in a straight line, clear of the hills under it, and is gone. mountain_inn.gd adds this at the
## world root, so they fly over the road and the town too. By night they fly without a banner, under their lights: red on the left
## wingtip, green on the right, white on the tail and a red beacon blinking under the belly. The plane and its banner: ad_plane.gd. In the opening
## intro_sky.gd flies its own, and none of these come.

const KINDS := AdPlane.KINDS
static var ADS: Array = AdPlane.LOOKS.keys()
const EVERY := Vector2(60.0, 150.0)   ## s from one gone to the next
const SPEED := 26.0                   ## m/s
const REACH := 470.0                  ## m from where it appears to its nearest point, and on to where it goes
const OVER := 42.0                    ## m above the keeper, more where the hills need it
const CLEAR := 24.0                   ## m above the ground under it
const ASIDE := Vector2(36.0, 66.0)    ## m to the side at its nearest

var flying := {}   ## {plane: AdPlane, at (m along), from, dir, text}
var _next := 15.0
var _sewing := -1      ## the job making the banners
var _made := []

func _ready() -> void:
	name = "Planes"
	if DisplayServer.get_name() != "headless":   # its renderer has only the one thread: there each is made as it comes
		_sewing = Job.start(func(): _made = AdPlane.sew_all())


func _exit_tree() -> void:
	if _sewing >= 0:
		Job.finish(_sewing)
		_sewing = -1


static func weather() -> bool:
	return ShootingStars.clear()


## Light enough to read a banner by.
static func day() -> bool:
	return NightSky.sun_direction(NightClock.sky_hour()).y > 0.06


func _process(dt: float) -> void:
	if _sewing >= 0:
		if not Job.done(_sewing):
			return
		Job.finish(_sewing)
		_sewing = -1
		AdPlane.keep(_made)
	if not flying.is_empty():
		_fly(dt)
		return
	_next -= dt
	var cam := get_viewport().get_camera_3d()
	if _next > 0.0 or cam == null or not weather() or GameState.arriving or not GameState.n.get("live", false):
		return   # one that is due waits for the weather
	_next = randf_range(EVERY.x, EVERY.y)
	send(cam.global_position, ADS.pick_random() if day() and randf() < 0.5 else "")


## One plane past `eye`, towing `ad` ("" for none), coming from `heading` (rad, -1 for the way with the lowest hills).
func send(eye: Vector3, ad := "", kind := "", heading := -1.0) -> void:
	var plane := AdPlane.new(kind if kind != "" else KINDS.pick_random(), ad)
	plane.sound.max_distance = REACH
	plane.sound.pitch_scale = randf_range(0.92, 1.1)
	add_child(plane)
	var aside := randf_range(ASIDE.x, ASIDE.y)
	var dir := Vector3.ZERO
	var from := Vector3.ZERO
	var low := INF
	for i in 6 if heading < 0.0 else 1:
		var d := Vector3.BACK.rotated(Vector3.UP, heading if heading >= 0.0 else randf() * TAU)
		var near := eye - Vector3.UP.cross(d) * aside   # its left is up x forward: the eye is there
		var y := maxf(maxf(eye.y + OVER, _hills(near, d) + CLEAR), BalloonField.aloft + 10.0)   # and over any balloon that is up
		if y < low:
			low = y
			dir = d
			from = Vector3(near.x, y, near.z) - d * REACH
	flying = {"plane": plane, "at": 0.0, "from": from, "dir": dir, "text": ad}
	_fly(0.0)


## The highest ground under the way it comes, or -INF where nothing is.
func _hills(near: Vector3, d: Vector3) -> float:
	var top := -INF
	var space := get_world_3d().direct_space_state
	for i in 21:
		var p := near + d * lerpf(-REACH, REACH, i / 20.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, near.y + 400.0, p.z), Vector3(p.x, near.y - 100.0, p.z)))
		if hit:
			top = maxf(top, hit.position.y)
	return top


func _fly(dt: float) -> void:
	var f := flying
	f.at += SPEED * dt
	if f.at > REACH * 2.0 + f.plane.length or not f.plane.is_inside_tree():
		f.plane.queue_free()
		flying = {}
		return
	f.plane.pose(Transform3D(Basis(Vector3.UP, atan2(f.dir.x, f.dir.z)), f.from + f.dir * f.at), dt)


## --inn --check: every ad can be spelled; the banner reads from where the keeper stands; it passes over them, clear of the ground; one that is
## due in fog waits, and by night flies with its lights and no banner; it clears up after itself.
func check() -> String:
	var hour := NightClock.hold
	var event = GameState.n.get("event", "")
	var live = GameState.n.get("live", false)
	var bad := _check()
	NightClock.hold = hour
	GameState.n.event = event
	GameState.n.live = live
	return bad


func _check() -> String:
	if not flying.is_empty():
		flying.at = INF
		_fly(0.0)
	var kids := get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
	GameState.n.live = true
	GameState.n.event = "fog"
	NightClock.hold = 24.0
	_next = 0.0
	_process(0.0)
	if not flying.is_empty() or _next > 0.0:
		return "one that is due does not wait for the fog to lift"
	GameState.n.event = "clear"
	_process(0.0)
	if flying.is_empty() or _next <= 0.0:
		return "none on a clear midnight, with one due"
	_fly(0.0)
	if flying.plane.banner != null or flying.plane.lamps.any(func(l: Node3D) -> bool: return not l.visible):
		return "by night it tows a banner, or its lights are off"
	if flying.plane.lamps[0].global_position.distance_to(get_viewport().get_camera_3d().global_position) > flying.plane.lamps[1].global_position.distance_to(get_viewport().get_camera_3d().global_position):
		return "the red light is not on its left, the keeper's side"
	NightClock.hold = 12.0
	_fly(0.0)
	if flying.plane.lamps[0].visible or not day():
		return "its lights are on at noon"
	var eye := get_viewport().get_camera_3d().global_position
	for i in ADS.size():
		if not flying.is_empty():
			flying.at = INF
			_fly(0.0)
		send(eye, ADS[i], KINDS[i % 3], i * 0.7)
		for c: String in ADS[i].replace(" ", ""):
			if AdPlane.glyph(c) == null:
				return "nobody has cut the letter %s of '%s'" % [c, ADS[i]]
		if flying.plane.banner == null or flying.plane.banner.mesh.get_surface_count() != 3 or flying.plane.words.x >= flying.plane.words.y:
			return "'%s' has no words or no patches on its banner" % ADS[i]
		flying.at = REACH
		_fly(0.0)
		var p: Vector3 = flying.plane.global_position
		if p.y - eye.y < OVER - 4.0 or Vector2(p.x - eye.x, p.z - eye.z).length() > ASIDE.y + 6.0:
			return "it does not pass over the keeper: %s from %s" % [p, eye]
		var first: Vector3 = flying.plane.ends()[0]
		var last: Vector3 = flying.plane.ends()[1]
		var look := first.lerp(last, 0.5) - eye
		if look.cross(Vector3.UP).dot(last - first) <= 0.0:
			return "'%s' reads backwards from the ground" % ADS[i]
	flying.at = INF
	_fly(0.0)
	if not flying.is_empty() or get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size() != kids:
		return "a plane that has gone left something behind"
	return ""
