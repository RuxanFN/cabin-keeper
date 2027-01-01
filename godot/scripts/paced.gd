extends Node
## Scripts of things far from the eye run 20 times a second, not every frame: the inn's frost and chimney smoke, the ski lift and the road's people
## each took a little of every frame on Main Street, together some 2 ms. This node calls their `_process` and `_physics_process` itself then, a few at a
## time, with the time that has gone by, and on frames without a physics tick where it can: at 120 fps those are the ones with time to spare.
## Autoload `Paced`. FAR says which scripts, and how far is far. Only for a script that never calls set_process itself, that can bear a step of 0.05 s,
## as on a slow PC, and that moves nothing you could see jump from there.

## script -> metres from the camera. One that is not where its node stands says itself how far off it is: `far_from(eye)`
const FAR := {
	"chimney_smoke": 60.0, "frost": 40.0, "porch_snow": 60.0, "npc_prints": 80.0, "curtain_stir": 40.0, "cooking": 60.0, "cocoa": 60.0,
	"potties": 60.0, "pond": 150.0, "birds": 100.0, "fire": 60.0, "swing": 40.0,
	"car_lamps": 25.0, "car_radio": 25.0, "car_trunk": 25.0, "car_thermos": 25.0, "car_brush": 25.0, "car_cat": 25.0, "car_trinkets": 25.0,
	"car_trip": 25.0, "car_shine": 40.0, "arcade": 40.0, "town_birds": 150.0, "balloon_field": 250.0, "fair_ride": 150.0, "fair_water": 120.0,
	"ski_lift": 200.0, "ski_hill": 200.0, "fishing_village": 250.0, "peak_life": 400.0, "road_life": 0.0, "road_people": 0.0, "road_wildlife": 0.0,
	"fair_people": 90.0, "ski_people": 90.0,
}
## And these are shown on the screen or heard, but follow nothing you see move: at most every other frame, wherever you are.
const HALF := ["hud_bars", "hud_top", "hud_purse", "hud_hotbar", "sky", "static_batch", "snow_trails", "audio"]
const EVERY := 0.05
const DOZE := ["frost", "porch_snow", "curtain_stir", "cooking", "cocoa", "potties", "npc_prints", "pond", "birds"]   ## far off there is nothing of these to see: 10 times a second
const LOOK := 0.25   ## s between two looks at how far each of them is

var _all: Array = []    ## [node, metres, has its own far_from, has _process, has _physics_process]
var _half: Array = []   ## [node, when it last ran]
var _slow: Array = []   ## the same
var _ticks: Array = []  ## [node, the tick it last ran]
var _clock := 0.0
var _look := 0.0
var _debt := 0.0        ## how many of `_slow` are due
var _at := 0
var _next := 0
var _seen := 0
var _skipped := false
var _ticked := false    ## this frame has a physics tick
var _headless := DisplayServer.get_name() == "headless"
var _turned := -1       ## the frame someone last had a turn in
const MOST := 400       ## us of `_slow` a frame, if it can wait
var spare := true   ## this frame has time for work that need not be done on every one (always so under 90 fps)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # each is asked whether it may run
	get_tree().node_added.connect(_on_added)
	for n in get_tree().root.get_children():   # the autoloads before this one: Sfx
		_on_added(n)


func _on_added(n: Node) -> void:
	var s: Script = n.get_script()
	if s == null:
		return
	var kind := s.resource_path.get_file().get_basename()
	var metres = FAR.get(kind)
	if kind in HALF and not n.has_meta("paced"):
		n.set_meta("paced", true)
		if not n.is_node_ready():
			await n.ready
		if not n.is_processing():   # it switched itself off: Sfx in the curtain's process, where running it was an error on every other frame of the splash
			return
		n.set_process(false)
		_half.append([n, _clock])
	if metres != null and not n.has_meta("paced"):   # once, though it leaves the tree and comes back
		n.set_meta("paced", true)
		_all.append([n, metres, n.has_method("far_from"), n.has_method("_process"), n.has_method("_physics_process")])


func _look_at_some(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	_look -= dt
	if _look <= 0.0:   # drop the freed
		_look = 1.0
		_all = _all.filter(func(e): return is_instance_valid(e[0]))
		_half = _half.filter(func(e): return is_instance_valid(e[0]))
		_slow = _slow.filter(func(e): return is_instance_valid(e[0]))
		_ticks = _ticks.filter(func(e): return is_instance_valid(e[0]))
	for i in mini(ceili(_all.size() * dt / LOOK), _all.size()):   # all of them in LOOK
		_next = (_next + 1) % _all.size()
		var e: Array = _all[_next]
		if not is_instance_valid(e[0]) or not e[0].is_inside_tree():
			continue
		var n: Node = e[0]
		var far := false
		if e[2]:
			far = n.far_from(eye) > e[1]
		else:
			var p := n if n is Node3D else n.get_parent()
			far = p is Node3D and (p as Node3D).global_position.distance_to(eye) > e[1]
		if e[3] and far == n.is_processing():
			n.set_process(not far)
			if far:
				_slow.append([n, _clock, 0.09 if (n.get_script() as Script).resource_path.get_file().get_basename() in DOZE else 0.0])
			else:
				_slow = _slow.filter(func(s): return not is_same(s[0], n))
		if e[4] and far == n.is_physics_processing():
			n.set_physics_process(not far)
			if far:
				_ticks.append([n, Engine.get_physics_frames() - randi() % 3])
			else:
				_ticks = _ticks.filter(func(s): return not is_same(s[0], n))


func _process(dt: float) -> void:
	_clock += dt
	_look_at_some(dt)
	var ticked := Engine.get_physics_frames() != _seen
	_seen = Engine.get_physics_frames()
	_ticked = ticked and dt < 0.011
	_skipped = ticked and not _skipped and dt < 0.011   # under 90 fps every frame counts
	spare = not _skipped
	if spare:
		for e in _half:
			_run(e)
	if _slow.is_empty():
		return
	_debt = minf(_debt + _slow.size() * dt / EVERY, _slow.size())
	if ticked and _debt < _slow.size() * 0.4:
		return   # the next frame has more room
	var t0 := Time.get_ticks_usec()
	while _debt >= 1.0 and (Time.get_ticks_usec() - t0 < MOST or _debt >= _slow.size() - 1):
		_debt -= 1.0
		_at = (_at + 1) % _slow.size()
		if _clock - _slow[_at][1] >= _slow[_at][2]:
			_run(_slow[_at])


## For work done a few times a second that takes a millisecond (who comes out next, who is at home): may it be now? One of them a frame, and not on
## a physics tick unless it has `waited` 0.1 s: four on the same frame were the slowest ones in town.
func turn(waited: float) -> bool:
	if _headless:   # no picture, nothing to hold up
		return true
	var f := Engine.get_process_frames()
	if f == _turned or _ticked and waited < 0.1:
		return false
	_turned = f
	return true


func headless() -> bool:
	return _headless


func _run(e: Array) -> void:
	var gone: float = _clock - e[1]
	e[1] = _clock
	if is_instance_valid(e[0]) and e[0].is_inside_tree() and e[0].can_process() and gone > 0.0:
		e[0]._process(minf(gone, 0.1))


func _physics_process(dt: float) -> void:
	var now := Engine.get_physics_frames()
	for e in _ticks:
		if now - e[1] < 3:
			continue
		var gone: float = (now - e[1]) * dt
		e[1] = now
		if is_instance_valid(e[0]) and e[0].can_process():
			e[0]._physics_process(minf(gone, 0.1))
