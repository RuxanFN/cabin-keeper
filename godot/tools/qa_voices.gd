extends Node
## Dev helper: `godot --path godot -- --inn --qa-voices`, with sound. Hear how people talk: four of them sit in the inn; E at one plays what
## they say when they come, with a word from the keeper. When they are done somebody new has their seat, until everybody recorded
## (assets/sfx/voices/index.json) has been in, and round again. F2 swaps the grandson's voice for the granddaughter's. Uses the scratch save.

const BOOKS := [preload("res://data/guests_data.gd"), preload("res://data/quests_data.gd"), preload("res://data/story_data.gd"), preload("res://data/town_folk.gd")]
const FIRST := ["Hollis", "Opal", "Nick", "Mr. Bergström", "Linnea", "Walt Pruitt", "June Okafor", "Barty", "Rosie Albrecht", "Captain Kern", "Tobin", "Winnie Crane"]
const YOU := ["Come in, sit by the fire. Are you hungry?", "It is a cold night out there. Soup?", "Stay as long as you like!"]

var gs: Guests
var cast := []   ## everybody's data, in the order they come
var _next := 0


func _ready() -> void:
	if Engine.has_meta("qa_voices"):
		queue_free()
		return
	Engine.set_meta("qa_voices", true)
	_go.call_deferred()


func _go() -> void:
	await get_tree().create_timer(1.5).timeout
	gs = get_tree().get_first_node_in_group("guests_mgr")
	for u in ["cot", "bench", "loft"]:
		GameState.g.up[u] = 1
	gs.inn.dress.refresh()
	NightClock.hold = 20.0
	GameState.g["tutDone"] = true
	gs.clear_guests()
	for b: Script in BOOKS:
		for c in b.get_script_constant_map().values():
			_find(c)
	cast.sort_custom(func(a, b): return _rank(a) < _rank(b))
	for seat in 4:
		_sit(seat)
	var me: Node3D = get_tree().get_first_node_in_group("player")
	me.stand(gs.inn.to_global(NightFlow.START_AT))   # indoors, among them
	get_tree().call_group("hud", "note", "Voices: E at somebody to hear them. Then the next person has their seat.")
	print("QA VOICES: ready, %d people" % cast.size())
	if OS.get_environment("QA_OUT") != "":   # look at it unattended: the room, then one talk to its end
		await _look(OS.get_environment("QA_OUT"))


func _look(dir: String) -> void:
	await get_tree().create_timer(3.0).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/voices_room.png")
	var g: Guest = gs.guests[0]
	var who: String = g.data.name
	_talk(g, 0)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/voices_talk.png")
	var t0 := Time.get_ticks_msec()
	while gs.guests.has(g) and Time.get_ticks_msec() - t0 < 25000:
		for down in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_E
			e.keycode = KEY_E
			e.pressed = down
			Input.parse_input_event(e)
			await get_tree().create_timer(0.15).timeout
	print("QA VOICES: %s left %s, seated now %s" % [who, not gs.guests.has(g), gs.guests.map(func(x): return x.data.name)])
	get_tree().quit()


func _rank(d: Dictionary) -> int:
	var i := FIRST.find(d.name)
	return i if i >= 0 else 100 + cast.find(d)


func _find(v) -> void:
	if v is Dictionary:
		if v.has("name") and v.has("hello") and v.has("look") and TalkType.voice(v.name).known and not cast.any(func(d): return d.name == v.name):
			cast.append(v)
		for k in v:
			_find(v[k])
	elif v is Array:
		for x in v:
			_find(x)


func _sit(seat: int) -> void:
	var who: Dictionary = cast[_next % cast.size()]
	_next += 1
	var d := gs.generic_guest()
	d.merge(who.duplicate(true), true)
	d.carry = null
	var g := gs.add_guest(d, seat)
	g.needs = {}
	g.knock_at = INF
	var s: Dictionary = gs.seat(seat)
	g.position = Vector3(s.p.x, 0.02, s.p.z) if absf(s.p.y) < 0.02 else s.p
	g.rotation.y = s.ry
	g.visible = true
	g.state = "sitting"
	g.seated_at = gs.now
	g.pose_sit(true, s.h)
	for u in g.find_children("*", "Usable", true, false) + g.get_children().filter(func(c): return c is Usable):
		for c in u.used.get_connections():
			u.used.disconnect(c.callable)
		u.label = func(): return "E: talk to " + String(d.name)
		u.used.connect(func(_p): _talk(g, seat))


func _talk(g: Guest, seat: int) -> void:
	if g.has_meta("leaving"):   # clicked again on the way out
		return
	var lines: Array = g.data.hello
	if lines[0] is Array:
		lines = lines[0]
	lines = lines.duplicate()
	lines.insert(1, {"you": YOU.pick_random()})
	gs.convo.start(g, lines, func():
		g.set_meta("leaving", true)
		await get_tree().create_timer(0.6).timeout
		g.free_extras()
		gs.story.chat = null   # they may be in the small talk
		gs.story.argue = null
		gs.guests.erase(g)
		g.bubble.queue_free()
		g.queue_free()
		_sit(seat))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_F2:
		GameState.g["keeper"] = "m" if GameState.g.get("keeper", "f") == "f" else "f"
		get_tree().call_group("hud", "note", "You talk as the " + ("grandson" if GameState.g.keeper == "m" else "granddaughter"))
