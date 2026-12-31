class_name TownClerk
extends Node
## A shop's clerk (town life PR 2; TownFolk.CLERKS). shop.gd, gas_station.gd and garage.gd each add one. While their
## timetable has them at work (TownFolk.where) and the keeper comes within SPAWN m, a Guest body stands at `<kind>_clerk`
## (data/town_places.gd), swaying a little and turning to the keeper within LOOK m; past FREE m (and out of view) it goes.
## Back from a meal or in the morning, TownLife walks them to the door and this node walks them in (`hand_in`).
## Off to a meal or home, the clerk walks out to `<kind>_door_out` (an "island" clerk, the post office's, can't: they go
## once out of view) and hands the body to TownLife (`adopt`), which walks them on. They pause while the keeper stands in
## their way. While this node has the body, TownLife leaves that clerk alone (`held`).
const SPAWN := 30.0
const FREE := 40.0
const LOOK := 4.0

var kind := ""
var body: Guest = null
var job: Node = null     ## has the body for now (ring_up.gd): no swaying, no going home
var closing := false    ## walking out (or waiting to go): a meal break, or home
var _entering := false   ## walking in from the door
var _t := 0.0


func _init(k := "") -> void:
	kind = k
	name = "Clerk"


func _life() -> TownLife:
	return get_parent().get_parent().get_node_or_null("Life") as TownLife


func _exit_tree() -> void:
	if is_instance_valid(body):
		body.queue_free()
	body = null
	var life := _life()
	if life:
		life.held.erase(TownFolk.CLERKS[kind].key)


var _look := randf() * 0.25   ## s until the next look at the clock while there is no body

func _ready() -> void:
	TownLife.drive(self)


func _physics_process(dt: float) -> void:
	_people(dt)


func _process(dt: float) -> void:
	if not TownLife.by_tick:
		_people(minf(dt, 0.1))


func _people(dt: float) -> void:
	if body == null:
		_look -= dt
		if _look > 0.0:
			return
		_look = 0.25
	var life := _life()
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	if life == null or keeper == null:
		return
	var spot := life.to_world(kind + "_clerk")
	var key: String = TownFolk.CLERKS[kind].key
	var w := TownFolk.where(life._folk[key], NightClock.sky_hour(), life.walk_hours)
	var due: bool = not w.walking and w.place == kind + "_clerk"
	if body == null:
		if due and keeper.global_position.distance_to(spot) < SPAWN:
			if life.bodies.has(key):   # TownLife's, still on the way: it goes if unseen, else walks in from the door
				if life._hidden(life.bodies[key].global_position, keeper):
					life._free(key, "took over")
				elif not TownPlaces.PLACES[kind + "_clerk"].get("island", false):
					_enter(life, key)
					return
				else:
					return
			if Guest.ready(TownFolk.CLERKS[kind].look):
				_spawn(life)
		return
	var d := keeper.global_position.distance_to(body.global_position)
	if d > FREE and not _seen():
		_free()
		return
	if is_instance_valid(job):
		return
	if not due and not closing:
		closing = true
		_entering = false
		if not TownPlaces.PLACES[kind + "_clerk"].get("island", false):
			body.path = Array(life.path(body.global_position, life.to_world(kind + "_door_out"))).map(func(p): return life.to_local(p))
			body.walk = null
			body.add_to_group("walkers")   # the locked door opens for them from inside (DoorSwing)
	if closing:
		_leave(dt, keeper)
	elif _entering:
		if _walk(dt, keeper):
			_entering = false
			body.remove_from_group("walkers")
			body.stand_still()
	else:
		_idle(dt, keeper)


func _spawn(life: TownLife) -> void:
	var C: Dictionary = TownFolk.CLERKS[kind]
	var P: Dictionary = TownPlaces.PLACES[kind + "_clerk"]
	body = Guest.come({"look": C.look, "key": C.key, "name": C.name, "role": C.role}, life)
	body.remove_from_group("guests")
	body.add_to_group("townfolk")
	life.held[C.key] = true
	body.position = P.pos
	body.rotation.y = P.yaw
	body.stand_still()
	closing = false
	_t = randf() * 10.0


func _enter(life: TownLife, key: String) -> void:
	body = life.hand_in(key)
	if body == null:
		return
	body.path = Array(life.path(body.global_position, life.to_world(kind + "_clerk"))).map(func(p): return life.to_local(p))
	body.walk = null
	closing = false
	_entering = true


## A step along the path; true once there. Waits while the keeper is in the way, never walking through them.
func _walk(dt: float, keeper: Node3D) -> bool:
	if body.path.size() < 2:
		return true
	if keeper.global_position.distance_to(body.global_position) < 0.9:
		body.pause(dt)
		return false
	var done := body.path_walk(dt)
	body.position.y = body._along(body.walk, body.walk.s).y   # path_walk walks the inn's flat floor; shop floors and the diner's landing aren't at 0
	return done


func _free() -> void:
	_life().held.erase(TownFolk.CLERKS[kind].key)
	body.queue_free()
	body = null
	closing = false


## In the keeper's camera view (the global rule: nobody pops in or out where the keeper is looking).
func _seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(body.global_position + Vector3(0, 1.0, 0))


var _since := randf() * 0.05   ## s since they last moved: less often out of view (TripoSkin.rest)

func _idle(tick: float, keeper: Node3D) -> void:
	_since += tick
	if _since < TripoSkin.rest(body):
		return
	var dt := _since
	_since = 0.0
	_t += dt
	body.torso.rotation.z = sin(_t * 0.9) * 0.025   # a slow sway from foot to foot
	body.torso.rotation.x = sin(_t * 0.45) * 0.015
	var yaw: float = TownPlaces.PLACES[kind + "_clerk"].yaw
	var to: Vector3 = (body.get_parent() as Node3D).to_local(keeper.global_position) - body.position
	if to.length() < LOOK:
		yaw = atan2(to.x, to.z)
	body.rotation.y += body._ang_diff(yaw, body.rotation.y) * minf(1.0, dt * 3.0)
	body.stand(dt)


func _leave(dt: float, keeper: Node3D) -> void:
	if body.path.size() >= 2:
		if not _walk(dt, keeper):
			return
		_life().adopt(TownFolk.CLERKS[kind].key, body)   # out of the door: home on their timetable (town_life.gd)
		body = null
		closing = false
		return
	if not _seen():
		_free()
