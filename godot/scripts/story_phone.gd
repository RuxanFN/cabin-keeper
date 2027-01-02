class_name StoryPhone
extends Node3D
## The dial phone on the wall by the dining table, and Inspector Moss (Christian, 2027-01-01). Night 5, once a guest has eaten, it rings: he has heard in Maplewood Falls that Ada's
## grandchild keeps the cabin now, he is looking into why Ada went missing, and he wants to see you at the police station. That is the next day's activity: a list of its own,
## the way on the map, and the talk over his counter (shop.gd). Nobody says what became of Ada.
## `g.moss` is how far it is: "", "rang" (you have spoken on the phone), "met". A ring nobody answers comes again the next evening, and a visit not made waits for the next day.
## A child of the inn, so every position is in the cabin's coordinates. The model is blender/build_clay_phone.py's.

const NIGHT := 5
const AT := Vector3(-3.93, 1.47, 1.53)          ## the back of its board, on the left wall by the table, between the window and the visitors' shelf (not by the door: Christian, 2027-01-02)
const HOOK := Vector3(0, 0.128, 0.066)          ## the handset in its cradle, in the phone's own space ...
const CUP := Vector3(-0.098, -0.034, 0)         ## ... where the cord goes into it ...
const PLUG := Vector3(-0.072, -0.138, 0.060)    ## ... and where it comes out of the phone
const CORD := 0.2                               ## m the coil is long as it was made
const EAR := Vector3(0.2, -0.16, 0.06)          ## from your eyes: out of the picture, by your cheek
const AFTER := 3.0                              ## s from the first guest's supper to the ring
const LATE := 0.45                              ## of the night gone: it rings even if nobody has eaten
const RING := 1.8
const PAUSE := 2.6
const SAME_ROOM := 30.0                         ## m: nobody is rung for while they are out on the road
const NEAR_STATION := 14.0

static var inst: StoryPhone

var inn: Node3D
var mgr: Guests
var ringing := false
var _phone: Node3D
var _set: Node3D            ## the handset
var _cord: Node3D
var _dial: Node3D
var _t := 0.0
var _ring_t := 0.0
var _fed := 0.0
var _off := false           ## the handset is out of its cradle
var _hand: HandMove
var _night := {}            ## the `n` of the call or the visit, so that the finished list is shown once more
var _routed := -1           ## the day the way was last put on the map


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "StoryPhone"


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _ready() -> void:
	var lib := (load("res://assets/models/clay_phone.glb") as PackedScene).instantiate()
	_phone = Node3D.new()
	_phone.position = AT
	_phone.rotation.y = PI / 2.0
	add_child(_phone)
	for p: Array in [["Phone_wall", Vector3.ZERO], ["Phone_handset", HOOK], ["Phone_cord", PLUG]]:
		var piece := lib.get_node(p[0]) as Node3D
		piece.owner = null
		lib.remove_child(piece)
		piece.transform = Transform3D(Basis.IDENTITY, p[1])
		_phone.add_child(piece)
	lib.free()
	_set = _phone.get_node("Phone_handset")
	_cord = _phone.get_node("Phone_cord")
	_dial = _phone.find_child("Dial*", true, false)
	_stretch(_set.transform)
	var u := Usable.new()
	u.position = AT
	u.radius = 1.9
	u.pick_radius = 0.4
	u.priority = 3
	u.label = func(): return "E: answer" if ringing and not _off and HandMove.running == 0 else ""
	u.used.connect(func(_p): answer())
	add_child(u)


static func stage() -> String:
	return GameState.g.get("moss", "")


## He expects you: he stays at his desk for it (town_folk.gd), and he is nobody's guest at the cabin before you have met him (guests.gd).
static func expected() -> bool:
	return stage() == "rang"


## Rung tonight? Not on a night with a story of its own.
func _wanted() -> bool:
	var n := GameState.n
	return int(GameState.g.night) >= NIGHT and stage() == "" and n.get("open", false) and not n.get("over", false) and not GameState.tut_active() \
		and not StoryNights.out_there() and not LostCat.is_lost_night() and not mgr.story.reunion()


func _process(dt: float) -> void:
	if GameState.n.is_empty() or not GameState.n.get("planned", false):
		return
	if mgr == null or not is_instance_valid(mgr):
		mgr = get_tree().get_first_node_in_group("guests_mgr") as Guests
		if mgr == null:
			return
	if mgr.seating:
		return
	_t += dt
	_swing(dt)
	if expected() and not GameState.n.get("open", false) and _routed != int(GameState.g.night):
		_routed = int(GameState.g.night)
		_way("Police Station")
	if not _wanted():
		ringing = false
		_fed = 0.0
		return
	if ringing:
		_ring_t += dt
		if _ring_t >= RING + PAUSE:
			_ring_t = 0.0
			_sound()
		return
	if mgr.guests.any(func(g): return g.state in ["fed", "asleep"]) or float(GameState.n.get("time", 0.0)) > GameState.NIGHT_LEN * LATE:
		_fed += dt
	if _fed > AFTER and not mgr.convo.on and mgr.player_local().length() < SAME_ROOM:
		ringing = true
		_ring_t = 0.0
		_sound()


func _sound() -> void:
	Sfx.play("phone_ring", to_global(AT), 0.9)


## While the bells go the handset shivers in its cradle.
func _swing(dt: float) -> void:
	if _off:
		mgr.player().hands.stow = maxf(mgr.player().hands.stow, 1.0 + dt * 5.0)   # the hand that carried the wood has the handset (cooking.gd raises it again)
		if is_instance_valid(_hand):
			var cam := get_viewport().get_camera_3d()
			if cam:
				_stretch(_phone.global_transform.affine_inverse() * cam.get_global_transform_interpolated() * _hand.model.transform)
		return
	var k := 1.0 if ringing and _ring_t < RING else 0.0
	_set.position = HOOK + Vector3(sin(_t * 131.0) * 0.0012, absf(sin(_t * 97.0)) * 0.0022, 0) * k
	_set.rotation.z = sin(_t * 113.0) * 0.012 * k
	_stretch(_set.transform)
	if _dial:
		_dial.rotation.z = move_toward(_dial.rotation.z, 0.0, dt)


## The coil from the phone to wherever the handset is (`x`, in the phone's space).
func _stretch(x: Transform3D) -> void:
	var to := x * CUP - PLUG
	var up := to.normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_cord.transform = Transform3D(Basis(side, up * (to.length() / CORD), side.cross(up)), PLUG)


# ---------------------------------------------------------------- the call

func answer() -> void:
	if not ringing or _off or HandMove.running > 0 or mgr.convo.on:
		return
	ringing = false
	_night = GameState.n
	GameState.g["moss"] = "rang"   # before the talk: a save in the middle must not ring twice
	GameState.save_game()
	GameState.ui_open = true   # you stay by the phone
	_lift(func(): mgr.convo.start_voice("Inspector Moss", "Valley detective", call_script(), _hang_up))


func _lift(then: Callable) -> void:
	_hand = _carry(_on_hook(), func() -> Transform3D: return _ear(), {"keep": true, "out_t": 0.4, "move_t": 0.7, "clear": true,
		"taken": func():
			_off = true
			_set.visible = false
			Sfx.play("pick_metal", to_global(AT)),
		"put": func(_was: Transform3D):
			_stretch(_phone.global_transform.affine_inverse() * get_viewport().get_camera_3d().global_transform * _ear())
			then.call()})


func _hang_up() -> void:
	GameState.ui_open = true
	_hand = _carry(func() -> Transform3D: return _ear(), _on_hook(), {"in_hand": true, "out_t": 0.05, "move_t": 0.7, "clear": true,
		"put": func():
			_off = false
			_set.visible = true
			_set.transform = Transform3D(Basis.IDENTITY, HOOK)
			Sfx.play("pick_metal", to_global(AT)),
		"gone": func():
			GameState.ui_open = false
			mgr.toast("Inspector Moss expects you at the police station tomorrow.")})


func _carry(from: Callable, to: Callable, how: Dictionary) -> HandMove:
	var h: Hands = mgr.player().hands
	return HandMove.go(h, _set.duplicate() as Node3D, from, to, how.merged({"at": Vector3.ZERO, "along": Vector3.RIGHT, "r": 0.012, "back": Vector3.UP}))


func _on_hook() -> Callable:
	return HandMove.world(func(): return _phone.global_transform * Transform3D(Basis.IDENTITY, HOOK))


## By your right ear in the hands' view: the earpiece up, its cups toward you and the hand round its back, so the palm faces you all the way (Christian, 2027-01-01).
func _ear() -> Transform3D:
	var x := Vector3(0.5, 0.86, 0.0).normalized()
	var y := Vector3(0.45, 0.0, -0.9)
	y = (y - x * x.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), EAR)


static func kin() -> String:
	return "grandson" if GameState.g.get("keeper", "f") == "m" else "granddaughter"


static func call_script() -> Array:
	return [
		{"you": "Hello?"},
		"Good evening. Inspector Moss, valley constabulary. I hope you weren't at the stove.",
		"They tell me in Maplewood Falls that Ada's %s keeps the cabin now. Would that be you?" % kin(),
		{"ask": [
			["That's me.", ["Good. I rang this number twice before, and nobody picked up."]],
			["Who told you that?", ["The grocer, the postmaster, and a man who only came in for stamps. It's a small town."]]]},
		"It's about Ada. I am looking into why she went missing.",
		{"ask": [
			["Missing? Are you sure?", ["I'm sure nobody can tell me where she went. That's what I call missing."]],
			["She wrote to me. She left me the cabin.", ["Did she? Then keep that letter somewhere dry."]]]},
		"I'd rather not do this over the telephone. Come and see me at the police station tomorrow. Any hour. I'll be at the desk.",
		{"you": "I'll come down tomorrow."},
		"(happy) Good. Mind the road. And good night, keeper."]


# ---------------------------------------------------------------- the next day, at the station (shop.gd)

## Moss's own talk over his counter, in place of his usual one. False when he has nothing to ask.
static func visit(the_mgr: Guests) -> bool:
	return expected() and the_mgr.convo.start_voice("Inspector Moss", "Valley detective", visit_script(), func():
		GameState.g["moss"] = "met"
		if inst:
			inst._night = GameState.n
			inst._way("Home")
		GameState.save_game())


static func visit_script() -> Array:
	return [
		"There you are. Ada's %s. Come in, it's warmer by the desk." % kin(),
		{"you": "You said she went missing."},
		"Here is what I have. Ada kept that cabin for forty winters. She told one or two people that somebody would come for it. She told nobody where she was going.",
		{"ask": [
			["What do you think happened?", ["I don't, yet. Thinking too early is how you arrest a snowman. I have done that."]],
			["Is she in trouble?", ["(sad) I don't know. And I won't guess, not about somebody's grandmother."]]]},
		"You live there now. You'll notice things I would walk straight past.",
		"If you find something that doesn't fit, a note, a key, anything, come and tell me.",
		{"you": "I will. I want to know too."},
		"(happy) Then there are two of us on the case. That doubles the department. Take a donut."]


## The way there, on the map and by the road. shortcut: DriveMap.route_to comes with the town chat's branch (B2); until both are in, the list's marker alone shows the way.
func _way(place: String) -> void:
	var map := load("res://scripts/drive_map.gd") as GDScript
	if map.get_script_method_list().any(func(m): return m.name == "route_to"):
		map.call("route_to", place)


# ---------------------------------------------------------------- the list on Biscuit's slip (tutorial.gd)

func title() -> String:
	return "The telephone" if GameState.n.get("open", false) else "Inspector Moss"


func rows(T) -> Array:
	var n := GameState.n
	var now: bool = is_same(_night, n)   # finished this very night, or day: shown once more with its stamp
	if n.get("open", false):
		if not (ringing or stage() == "rang" and now):
			return []
		return [TutorialSteps._row("phone", "it_chat", "Answer the phone", "It's ringing!", "On the wall by the table",
			func(): return TutorialSteps.DOOR_AT if T.outside() else AT + Vector3(0.1, 0.42, 0), func(): return stage() != "")]
	if GameState.tut_active() or n.get("over", false) or not (expected() or stage() == "met" and now):
		return []
	return [
		TutorialSteps._row("station", "it_house", "Go to the police station", "He's waiting for you", "In town, past Main Street", func(): return _door(T), func(): return stage() == "met" or _near(T)),
		TutorialSteps._row("moss", "it_chat", "Talk to Inspector Moss", "Ask about Ada", "At the desk inside", func(): return _desk(T), func(): return stage() == "met")]


func _station(place: String) -> Variant:
	var life := get_tree().get_first_node_in_group("townfolk_life") as TownLife
	return life.to_world(place) if life else null


func _near(T) -> bool:
	var at = _station("police_clerk")
	return at != null and T._player() != null and (at as Vector3).distance_to(T._player().global_position) < NEAR_STATION


## Your car, the road by itself, then the station's door.
func _door(T):
	var at = _station("police_door_out")
	return inn.to_local(at) + Vector3(0, 2.4, 0) if at != null and T.in_town(320.0) else T._car_at()


func _desk(T):
	var at = _station("police_clerk")
	return inn.to_local(at) + Vector3(0, 2.0, 0) if at != null else null
