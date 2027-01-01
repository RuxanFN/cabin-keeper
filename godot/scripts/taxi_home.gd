class_name TaxiHome
extends Taxi
## The taxi home from town (Kevin, 2027-01-01): once the keeper has driven from town to the cabin themselves, T beside their truck calls it. It drives
## up its way through town (`taxi` in data/town_lanes.json) to the point nearest them, they pay and climb in, and the rest is the first night's ride
## (taxi.gd, taxi_view.gd): what is left of the film, with the clock running on by HOURS, then the lay-by. The truck is back in its bay by then.
## Only by day: with the sign on Open guests may stand in the lay-by, and the fire does not burn through a skipped hour.

const COST := TaxiCall.COST
const HOURS := 1.0
const NEAR := 60.0        ## m from its way through town it can be called
const LEAD_IN := 75.0     ## m before where it stops it comes into view
const GIVE_UP := 90.0     ## m the keeper may walk off before it drives on
const STUCK := 7.0        ## s it stands behind something before that will do as the place to get in
const PAST := 14.0        ## m after a stop line that are crossing

var pick := 0.0           ## m along its way where it stops for the keeper
var _h0 := 0.0
var _film := 0.0          ## s of the film gone, of _film_s
var _film_s := 1.0
var _clock := Clock.new()


## The hour, big, over the film.
class Clock extends Control:
	var _said := ""

	func _process(_dt: float) -> void:
		PixelHud.fill(self)
		var now := NightClock.clock_text()
		if now != _said:
			_said = now
			queue_redraw()

	func _draw() -> void:
		var wide := float(PixelUi.width(_said) * 2)
		PixelHud.big(self, Vector2(roundf((size.x / PixelUi.px() - wide) / 2.0), 24), _said)


func _ready() -> void:
	super()
	hello = "The cabin, is it? Hop in. My brother will bring your truck up."
	bye = "Here we are. Your truck is in its usual spot. Mind the ice!"
	use.label = func(): return "E: ride home  (%d coins)" % COST if state == "wait" else ""
	_clock.visible = false
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 46
	layer.add_child(_clock)
	add_child(layer)
	pick = _pick(to_local(keeper.global_position))
	var from := maxf(WAITS, pick - LEAD_IN)
	_start("taxi", from)
	while car.stop < ways.taxi.stops.size() and float(ways.taxi.stops[car.stop].s) - NOSE < from:
		car.stop += 1
	car.order = 9999   # the last to set off: the town's own cars go first
	car.fade = 0.0
	_clear_round(12.0)
	_place(car)
	car.node.reset_physics_interpolation()
	_go("come")
	_say("Taxi here! I am on my way, watch for me on the street.")


## The point of its way nearest `p`, but never in a crossing.
func _pick(p: Vector3) -> float:
	var w: Dictionary = ways.taxi
	var s := clampf(_nearest(w, p) * step_m, WAITS, (w.pts.size() - 1) * step_m - 14.0)
	for st in w.stops:
		if s > float(st.s) - NOSE and s < float(st.s) + PAST:
			s = float(st.s) - NOSE - 1.0
	return s


static func _nearest(w: Dictionary, p: Vector3) -> int:
	var best := 0
	for i in w.pts.size():
		if _flat(w.pts[i], p) < _flat(w.pts[best], p):
			best = i
	return best


func _clear_round(r: float) -> void:
	for t in get_tree().get_nodes_in_group("road_traffic"):
		if t is TownTraffic and t != self:
			for o in t.live():
				if _flat(o.node.position, at(ways.taxi, car.s)) < r:
					t._put_away(o)


func _stop_ahead(c: Dictionary, w: Dictionary, dt: float) -> float:
	var d := super(c, w, dt)
	return minf(d, pick - c.s) if state == "come" else d


# ---------------------------------------------------------------- the ride

func _go(to: String) -> void:
	match to:
		"board":
			if int(GameState.g.coins) < COST:
				_say("It is %d coins up to the cabin, friend." % COST)
				return
			GameState.g.coins -= COST
			first = 0
			var on := _nearest(ways.tour, at(ways.taxi, pick)) * step_m   # the film goes the long way: from where that passes them
			while first < TaxiView.SHOTS.size() - 2 and TaxiView.SHOTS[first].s < on:
				first += 1
			_film_s = TaxiView.OFF_S
			for i in range(first, TaxiView.SHOTS.size()):
				_film_s += TaxiView.SHOTS[i].secs
		"off":
			_h0 = NightClock.sky_hour()
			_film = 0.0
			_clock.visible = true
		"leave":
			car.fare = false
	super(to)
	if to == "black":
		_arrived()
	elif to == "drop":
		GameState.save_game()


## In the dark: the hour is the later one, and the truck stands in its bay.
func _arrived() -> void:
	_clock.visible = false
	if _film > 0.0:
		NightClock.hold = -1.0
	else:
		_h0 = NightClock.sky_hour()   # Esc before it drove off
	NightClock.set_hour(_later())
	var inn := world.get_parent()
	world.car._put(Transform3D(Basis(Vector3.UP, PI), inn.BAY))


func _later() -> float:
	return clampf(_h0 + HOURS, _h0, maxf(_h0, 20.0))


func step(dt: float) -> void:
	match state:
		"come":
			car.fade = minf(1.0, car.fade + dt / 1.2)
			_drive(car, dt)
			if car.v < 0.1 and (absf(pick - car.s) < 1.0 or car.wait > STUCK or car.why == "keeper" and car.wait > 0.5 and _from_keeper() < 12.0):   # they wait at the kerb
				pick = car.s
				_go("wait")
				_toot(car)
		"wait":
			if _from_keeper() > GIVE_UP or world.car.driving:
				_go("leave")
			_t += dt
			_talk(dt)
			return   # not the first night's: it goes when the keeper is at the inn
		"leave":
			_drive(car, dt)
		"off", "tour":
			_film += dt
			NightClock.hold = lerpf(_h0, _later(), smoothstep(0.0, 1.0, _film / _film_s))
	super(dt)


func _exit_tree() -> void:
	super()
	if state in ["off", "tour"]:
		NightClock.hold = -1.0


# ---------------------------------------------------------------- the check

## Called from beside the truck, it comes, stops in reach of the street by the keeper, takes the fare and an hour, and leaves both keeper and truck at the cabin.
static func check_home(world_: World, p: CharacterBody3D) -> String:
	var tree := world_.get_tree()
	var truck: VehicleBody3D = world_.car
	var g0: Dictionary = GameState.g.duplicate()
	var n0: Dictionary = GameState.n.duplicate()
	var truck_at := truck.global_transform
	var p_at := p.global_transform
	GameState.g.merge({"droveHome": true, "coins": COST + 4, "tutDone": true}, true)
	GameState.n.merge({"open": false, "day": 15.0, "time": 0.0}, true)
	truck.global_position = world_.town.to_global(Vector3(112, 0.6, -22.0))
	p.global_position = world_.town.to_global(Vector3(112, 0.3, -20.6))
	var bad := await _ride_home(world_, p, truck, tree)
	for t in tree.get_nodes_in_group("taxi"):
		t.view.stop()
		t.queue_free()
	NightClock.hold = -1.0
	GameState.g = g0
	GameState.n = n0
	truck.global_transform = truck_at
	p.global_transform = p_at
	return "" if bad == "" else "the taxi home: " + bad


static func _ride_home(world_: World, p: CharacterBody3D, truck: VehicleBody3D, tree: SceneTree) -> String:
	GameState.g.droveHome = false
	if TaxiCall.offer(truck) != "":
		return "it is offered before the keeper has driven home once"
	var there := truck.global_transform
	truck.trip.on_get_in()
	truck.global_position = world_.get_parent().BAY
	truck.trip.on_get_out()
	truck.global_transform = there
	if not GameState.g.droveHome:
		return "driving from town to the cabin does not count"
	GameState.n.open = true
	if TaxiCall.offer(truck) != "":
		return "it is offered with the cabin open"
	GameState.n.open = false
	if TaxiCall.offer(truck) == "":
		return "it is not offered by the truck in town"
	GameState.g.coins = COST - 1
	await TaxiCall.call_from(truck)
	if tree.get_first_node_in_group("taxi"):
		return "it comes for a keeper who cannot pay"
	GameState.g.coins = COST + 4
	await TaxiCall.call_from(truck)
	var x := tree.get_first_node_in_group("taxi") as TaxiHome
	if x == null:
		return "it was not called"
	x.manual = true
	x.clock = 0.0
	if x._from_keeper() < 40.0:
		return "it appears %.0f m from the keeper" % x._from_keeper()
	var dt := 1.0 / 60.0
	for _k in 60 * 60:
		if x.state != "come":
			break
		x.clock += dt
		x.step(dt)
	if x.state != "wait" or x._from_keeper() > 12.0 or x.car.fade < 1.0:
		return "after a minute it is '%s', %.0f m from the keeper (waiting for '%s')" % [x.state, x._from_keeper(), x.car.why]
	p.global_position = x.car.node.global_transform * Vector3(1.9, 0.2, 1.5)
	x.use.interact(p)
	if int(GameState.g.coins) != 4:
		return "it took %d coins" % (COST + 4 - int(GameState.g.coins))
	var was := 15.0
	var shots := {}
	for _k in 60 * 60:
		if x.state not in ["board", "off", "tour", "black", "in"]:
			break
		x.step(dt)
		x.view._process(dt)
		if NightClock.sky_hour() < was - 0.001:
			return "the clock runs back in '%s'" % x.state
		was = NightClock.sky_hour()
		if x.state == "tour":
			shots[x.view.shot] = true
	if x.state != "drop" or shots.size() < 2:
		return "it never got to the cabin (%s, shots %s)" % [x.state, shots.keys()]
	if absf(NightClock.sky_hour() - 15.0 - HOURS) > 0.05 or NightClock.hold >= 0.0:
		return "it is %s after the ride" % NightClock.clock_text()
	for _k in 60 * 6:
		x.step(dt)
	var home: Vector3 = world_.get_parent().BAY
	if _flat(truck.global_position, home) > 1.0 or p.seated or _flat(p.global_position, home) > 45.0:
		return "the truck is at %s and the keeper at %s" % [truck.global_position, p.global_position]
	return ""
