class_name StormLost
extends Node3D
## A blizzard's lost traveler (Kevin, 2026-12-29): one guest never finds the door. Their lantern shows in the trees, their footprints lead there from the porch or
## the gate, and they call out. Take Ada's lantern, find them before they freeze (PATIENCE), and walk them home in its light. Too late, and the mountain patrol
## takes them down to the valley: a guest lost, nobody hurt. The walk, the lantern and the prints are Wren's (story_nights.gd).
## A child of the inn, so every position is in the cabin's coordinates. `n.stormLost` is how far it is (Lost); `n` is never saved.

enum Lost { NO, WAIT, OUT, HOME, DONE }

const PATIENCE := 150.0      ## s they last out there; the clock waits once you have found them
const CLOSE := 5.0           ## m they can follow with your lantern lit
const CLOSE_DARK := 2.2      ## and without it
const CALLS := ["Hello? Is anybody there?", "I can't see the road!", "Over here! Please!", "Hello! I've lost the path!"]

static var inst: StormLost

var inn: Node3D
var mgr: Guests
var who: Guest
var left := PATIENCE
var trail: Array = []        ## from the inn out to them
var _night := {}
var _due := 0.0
var _lamp: Node3D
var _glow: StoryNights.Spark
var _t := 0.0
var _call_in := 0.0
var _print_in := 0.0
var _far_t := 0.0


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "StormLost"


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


static func stage() -> int:
	return int(GameState.n.get("stormLost", Lost.NO))


static func out() -> bool:
	return stage() in [Lost.OUT, Lost.HOME]


static func has(g: Guest) -> bool:
	return out() and inst != null and inst.who == g and g.state == "lost"


func _process(dt: float) -> void:
	var n: Dictionary = GameState.n
	if n.is_empty() or not n.get("planned", false):
		return
	if mgr == null or not is_instance_valid(mgr):
		mgr = get_tree().get_first_node_in_group("guests_mgr") as Guests
		if mgr == null:
			return
	if mgr.seating:
		return
	if not is_same(_night, n):
		_night = n
		who = null
		_clear()
	if n.event != "blizzard" or stage() == Lost.DONE or StoryNights.is_power_night():   # Wren is lost enough for one night
		return
	if stage() != Lost.NO and (not is_instance_valid(who) or not who in mgr.guests):
		_done()
		return
	if n.get("over", false):
		if out():
			_give_up("")
		return
	_t += dt
	match stage():
		Lost.NO:
			if n.open and float(n.time) >= 20.0:
				_pick()
		Lost.WAIT:
			if float(n.time) >= _due and mgr.player_local().length() < 40.0 and not GameState.ui_open:
				start()
		Lost.OUT: _search(dt)
		Lost.HOME: _walk(dt)


## The last of tonight's travelers still on the road who comes alone and has no story to tell, never the only guest; else one more, if there is a seat.
func _pick() -> void:
	GameState.n["stormLost"] = Lost.WAIT
	var plain: Array = mgr.guests.filter(func(g): return g.state == "none" and not g.approach and not g.data.get("isStory", false) \
		and not g.data.has("partner") and not g.data.has("wish") and not g.data.has("group") and is_finite(g.knock_at))
	if mgr.guests.size() > 1 and not plain.is_empty():
		who = plain.back()
	else:
		var free: Array = mgr.available_seats().filter(func(s): return not mgr.guests.any(func(g): return g.seat == s))
		if free.is_empty():
			_done()
			return
		who = mgr.add_guest(mgr.generic_guest(), free[0])
		who.knock_at = 90.0
	_due = clampf(who.knock_at, 60.0, 130.0)
	who.knock_at = INF   # they do not come by themselves
	who.set_meta("late", true)   # on foot


func start(back := randf() < 0.5) -> void:
	GameState.n["stormLost"] = Lost.OUT
	GameState.n["stormBack"] = back   # the back fence's rails come down (LostTrail.fence)
	left = PATIENCE
	trail = LostTrail.TRAIL.slice(0, 10) if back else StoryNights.TRAIL   # both ways are kept clear of trees (forest.gd)
	var at: Vector3 = trail.back()
	who.state = "lost"
	who.position = at + Vector3(0, _ground(at), 0)
	who.rotation.y = atan2(-at.x, 4.0 - at.z)
	who.attach_carry()
	who.visible = true
	who.stand_still()
	_glow = StoryNights.spark()
	_glow.who = who
	add_child(_glow)
	_lamp = StoryNights.lamp(self, func(): return out(), func():
		StoryNights.inst.light_lamp(_lamp, func(): return out(), "Ada's lantern. Follow footprints and listen for a voice."))
	_lamp.visible = not GameState.n.get("lantern", false)
	_call_in = 2.0
	_print_in = 0.0
	mgr.toast("Lost in the storm %s! Take Ada's lantern, fetch them." % ("behind the cabin" if back else "out past the gate"))


func _ground(p: Vector3) -> float:
	return StoryNights.inst._ground(p) if StoryNights.inst else 0.0


func _search(dt: float) -> void:
	who.stand(dt)
	StoryNights.carry_spark(_glow, who, _t, lerpf(0.45, 1.0, left / PATIENCE))   # it burns down with them
	if GameState.ui_open:
		return
	var was := left
	left -= dt
	for m in [[60.0, "The light in the storm is getting weaker."], [25.0, "The storm light is nearly out. Hurry!"]]:
		if was > m[0] and left <= m[0]:
			mgr.toast(m[1])
	if left <= 0.0:
		_give_up("The light's gone. Mountain patrol got %s down safely." % who.data.name)
		return
	_print_in -= dt
	if _print_in <= 0.0 and StoryNights.inst:   # the storm fills them in
		_print_in = 25.0
		StoryNights.inst._lay_trail(trail)
	_call_in -= dt
	if _call_in <= 0.0:
		_call_in = 7.0
		who.face.emote("cold", 3.0)
		if mgr.player_local().distance_to(who.position) < 42.0 and not mgr.player_inside():
			who.say(CALLS.pick_random())


## E on them (guests.gd `talk`, by way of StoryNights).
func found() -> void:
	if stage() != Lost.OUT:
		who.say("Right behind you. Keep the light where I can see it.")
		return
	GameState.n["stormLost"] = Lost.HOME   # before the talk
	GameState.n["clockHeld"] = true
	var way := trail.duplicate()
	way.reverse()
	way[0] = Vector3(who.position.x, 0, who.position.z)
	who.path = way + ([Vector3(2.0, 0, 4.35)] if trail[0].z < 7.0 else StoryNights.DOOR)
	who.walk = null
	who.rise = false
	mgr.convo.start(who, [
		"(sad) Is that a light? Is somebody there?",
		{"you": "I've got you. The cabin is close."},
		"I could see your windows. Then the snow came down, and I couldn't see my own hands.",
		"Go slowly. I'll stay right behind you."],
		func(): mgr.toast("Walk %s home. Stay close, in lantern light." % who.data.name))


func _walk(dt: float) -> void:
	_follow(dt)
	if is_instance_valid(_glow) and who.state == "lost":
		StoryNights.carry_spark(_glow, who, _t)


func _follow(dt: float) -> void:
	var pl := mgr.player_local()
	var far := Vector2(pl.x - who.position.x, pl.z - who.position.z).length()
	if GameState.ui_open or far > (CLOSE if GameState.n.get("lantern", false) else CLOSE_DARK):
		who.stand(dt)
		_far_t += dt
		if _far_t > 5.0 and not GameState.ui_open:
			_far_t = 0.0
			who.say(["Wait! I can't see you!", "Slower! I've lost your light!"].pick_random())
		return
	_far_t = 3.0
	var there := who.path_walk(dt, 1.35)
	var p := who.position
	who.position.y = Guest.porch_y(p.z, _ground(p)) if p.z > 3.6 and p.x < 4.2 else _ground(p)
	if not there:
		return
	who.position.y = 0.07
	who.rotation.y = PI
	who.walk = null
	who.waited = true
	who.next_knock = 12.0
	who.state = "knocking"
	who.needs.cold = {"t": 90.0, "max": 90.0, "done": false, "failed": false}
	mgr.toast("You made it. Get %s in and warm." % who.data.name)
	_done()
	if GameState.n.get("doorOpen", false):
		mgr.let_in()


## Nobody came in time, or the night is over: they are safe, but not your guest.
func _give_up(say: String) -> void:
	if say != "":
		mgr.toast(say)
	mgr.story.forget_unmet(who.data)
	if mgr._marks.has(who):
		mgr._marks[who].queue_free()
		mgr._marks.erase(who)
	mgr.guests.erase(who)
	who.free_extras()
	who.queue_free()
	_done()


func _done() -> void:
	if stage() == Lost.HOME:
		GameState.n["clockHeld"] = false
	if out():
		GameState.n["lantern"] = false
	GameState.n["stormLost"] = Lost.DONE
	_clear()


func _clear() -> void:
	for x in [_lamp, _glow]:
		if is_instance_valid(x):
			x.queue_free()
	_lamp = null
	_glow = null
