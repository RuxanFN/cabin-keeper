class_name TownClerk
extends Node
## A shop's clerk (town life PR 2; TownFolk.CLERKS). shop.gd and gas_station.gd each add one. While the shop is open and
## the keeper comes within SPAWN m, a Guest body stands at `<kind>_clerk` (data/town_places.gd), swaying a little and
## turning to the keeper within LOOK m; past FREE m (and out of view) it goes. At closing the clerk walks out to
## `<kind>_door_out` (an "island" clerk, the post office's, can't: they go once out of view) and hands the body to
## TownLife (`adopt`), which walks them home on their timetable (TownFolk.everyone). They pause while the keeper stands in
## their way. While this node has the body, TownLife leaves that clerk alone (`held`).

const SPAWN := 30.0
const FREE := 40.0
const LOOK := 4.0

var kind := ""
var body: Guest = null
var closing := false    ## walking out (or waiting to go) after closing time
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


func _physics_process(dt: float) -> void:
	var life := _life()
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	if life == null or keeper == null:
		return
	var spot := life.to_world(kind + "_clerk")
	var open := TownPlaces.is_open(kind, NightClock.sky_hour())
	if body == null:
		if open and keeper.global_position.distance_to(spot) < SPAWN:
			_spawn(life)
		return
	var d := keeper.global_position.distance_to(body.global_position)
	if d > FREE and not _seen():
		_free()
		return
	if not open and not closing:
		closing = true
		if not TownPlaces.PLACES[kind + "_clerk"].get("island", false):
			body.path = Array(life.path(body.global_position, life.to_world(kind + "_door_out"))).map(func(p): return life.to_local(p))
			body.walk = null
			body.add_to_group("walkers")   # the locked door opens for them from inside (DoorSwing), and their breath shows outdoors
	if closing:
		_leave(dt, keeper)
	else:
		_idle(dt, keeper)


func _spawn(life: TownLife) -> void:
	var C: Dictionary = TownFolk.CLERKS[kind]
	var P: Dictionary = TownPlaces.PLACES[kind + "_clerk"]
	body = Guest.new()
	body.data = {"look": C.look, "key": C.key, "name": C.name, "role": C.role}
	life.add_child(body)
	body.build()
	body.prune()
	body.remove_from_group("guests")
	body.add_to_group("townfolk")
	life.held[C.key] = true
	body.position = P.pos
	body.rotation.y = P.yaw
	body.stand_still()
	closing = false
	_t = randf() * 10.0


func _free() -> void:
	_life().held.erase(TownFolk.CLERKS[kind].key)
	body.queue_free()
	body = null
	closing = false


## In the keeper's camera view (the global rule: nobody pops in or out where the keeper is looking).
func _seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(body.global_position + Vector3(0, 1.0, 0))


func _idle(dt: float, keeper: Node3D) -> void:
	_t += dt
	body.torso.rotation.z = sin(_t * 0.9) * 0.025   # a slow sway from foot to foot
	body.torso.rotation.x = sin(_t * 0.45) * 0.015
	var yaw: float = TownPlaces.PLACES[kind + "_clerk"].yaw
	var to: Vector3 = (body.get_parent() as Node3D).to_local(keeper.global_position) - body.position
	if to.length() < LOOK:
		yaw = atan2(to.x, to.z)
	body.rotation.y += body._ang_diff(yaw, body.rotation.y) * minf(1.0, dt * 3.0)


func _leave(dt: float, keeper: Node3D) -> void:
	if body.path.size() >= 2:
		if keeper.global_position.distance_to(body.global_position) < 0.9:
			return   # the keeper is in the way (still inside at closing): wait, never walk through them
		var done := body.path_walk(dt)
		body.position.y = body._along(body.walk, body.walk.s).y   # path_walk walks the inn's flat floor; shop floors and the diner's landing aren't at 0
		if not done:
			return
		_life().adopt(TownFolk.CLERKS[kind].key, body)   # out of the door: home on their timetable (town_life.gd)
		body = null
		closing = false
		return
	if not _seen():
		_free()
