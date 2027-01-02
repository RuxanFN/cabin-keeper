class_name StoryNights
extends Node3D
## The two nights with a story of their own (Christian, 2026-12-28). A child of the inn, so every position is in the cabin's coordinates.
## Night 3, baking night: Tilly, a long way from home for the first time, wants cookies like her grandmother's. She gives you the tray of dough she carried here and the recipe, you bake,
## and the smell brings in somebody who was only skiing past.
## Night 4, the power cut: the first guest wants a cookie, and as you hand it over the line comes down in the storm. You light the candles with matches and build the fire up; then
## Biscuit is at the window, meowing at a light in the trees. You take Ada's lantern, follow the footprints, and Wren walks home in its light.
## `n.dark` is how far night 4 is (Dark); the task list is `rows` (tutorial.gd), and the night's clock waits from the cut until Wren is by the fire. The lights come back once Wren is asleep.

enum Dark { NO, OUT, WINDOW, LOST, HOME, DONE }

const SILL := Vector3(-2.27, 1.01, 2.87)          ## where Biscuit sits, on the sill of the front window
const LAMP_AT := Vector3(1.48, 0.0, 2.72)        ## Ada's lantern, on the floor by the door
const NEAR_LAMP := 1.0      ## m you take it from
const WREN_AT := Vector3(-2.75, 0.0, 32.0)       ## far down the snowy road, at its edge (the cars have the middle), on the line Biscuit's scene looks along
const TRAIL := [Vector3(2.46, 0, 12.2), Vector3(2.3, 0, 17.0), Vector3(1.6, 0, 22.0), Vector3(0.3, 0, 26.0), Vector3(-1.3, 0, 29.4), WREN_AT]
const DOOR := [Vector3(2.4, 0, 10.4), Vector3(2.32, 0, 6.3), Vector3(2.0, 0, 4.35)]
const CANDLES := [Vector3(-2.6, 0.8, 1.75), Vector3(-1.95, 1.01, 2.84), Vector3(0.95, 1.6, -2.36)]   ## the table (its own candle), the sill, the mantel
const WARM := 55.0        ## the fire is up again
const LANTERN_TOP := -0.29    ## from the fist to the lantern's foot (Guest.attach_carry)
const CLOSE := 5.0        ## m: as far as your lantern lights her way
const SCENE := 9.2        ## s Biscuit's scene lasts
const FADE := 0.6
const GRANDMA := ["(happy) Oh. Oh, that's it. That's her kitchen.", "She always said the trick was to take them out while they still look wrong.", "I'm going to write to her tonight. Here, keep her other recipe. It's too good for a drawer."]

static var inst: StoryNights

var inn: Node3D
var mgr: Guests
var flow: NightFlow
var wren: Guest
var _night := {}            ## the `n` this is set up for
var _candles: Array = []    ## [node, flame, light, lit, rim]
var _lamp: Node3D
var _glow: Spark            ## Wren's light, far off in the trees
var _t := 0.0
var _scene := -1.0          ## s into Biscuit's scene, -1 for none
var _said := 0
var _cam: Camera3D
var _busy := false
var _print_t := 0.0
var _far_t := 0.0
var _dinner := 0.0
var _sweet: Guest           ## night 4: who wants the cookie
var _slept := 0.0           ## s Wren has been asleep
var _smelled := false
var _gold: StandardMaterial3D


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "StoryNights"
	add_to_group("story_nights")   # snowfall.gd


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null
	if _scene >= 0.0:
		_end_scene()


# ---------------------------------------------------------------- who comes, and what the night needs (guests.gd reset_guests)

## Two chairs, for two people have to sit down on each of these nights; and on the third the baking counter, though not yet the recipe.
static func prepare(m: Guests) -> void:
	var g := GameState.g
	var night := int(g.night)
	if night != 3 and night != 4 or m.story.reunion():
		return
	var new := false
	if not GameState.has_up("bench"):
		g.up["bench"] = 1
		g.learned["benchGift"] = night
		new = true
	if not GameState.has_up("cookies"):
		g.up["cookies"] = 1
		new = true
		if night == 3:
			g.learned["baking"] = false
	if new and m.inn and "dress" in m.inn and m.inn.dress:
		m.inn.dress.refresh()


## Night 3's guest. Her hello ends in the recipe.
static func tilly() -> Dictionary:
	return {"key": "tilly", "name": "Tilly", "role": "First winter away from home", "vo": "gf1", "voice": 300, "likes": "soup", "pref": "warm", "trait": "shy",
		"isStory": false, "unique": true, "homesick": true, "catLover": true, "carry": "suitcase",
		"look": {"tripo": "countrygirl", "coat": 0x9A5B4F, "hat": "beanie", "hatColor": 0xE2C28A, "scarf": 0xD9A441, "mitt": 0x9A5B4F, "skin": 0xE8B08A, "hair": 0x6B4226, "hairStyle": "pony", "boots": 0x5A3A26, "pants": 0x3B3A4A, "scale": 0.95},
		"hello": ["Hi. Sorry. I'm fine. I'm only a bit far from home."], "idle": ["*looks at the snow, and then at the oven*", "It smells like somebody lives here. I mean that nicely.", "Do you think she's still up? No. It's past nine."]}


## Night 3's second: they were not going to stop.
static func passer(m: Guests) -> Dictionary:
	var d := m.generic_guest()
	d.role = "Was only skiing past"
	d.sweetTooth = true
	d.hello = ["I was going straight down to the valley. Then the wind turned, and I smelled cookies.", "Is there one left? I followed it for half a mile."]
	return d


## "I don't know how to bake yet": the counter waits for Tilly's recipe on night 3.
static func no_recipe() -> bool:
	return int(GameState.g.get("night", 1)) == 3 and GameState.g.learned.has("baking") and not GameState.g.learned.baking


static func stage() -> int:
	return int(GameState.n.get("dark", Dark.NO))


## Nobody goes to bed with somebody lost outside, and the night waits for them.
static func out_there() -> bool:
	return stage() in [Dark.OUT, Dark.WINDOW, Dark.LOST, Dark.HOME] or LostTrail.out() or StormLost.out()


# ---------------------------------------------------------------- the talk

## Tilly's and lost Wren's first words, in place of the usual talk (guests.gd `talk`, `act`). False when they have none.
func talk(g: Guest) -> bool:
	if StormLost.has(g):
		StormLost.inst.found()
		return true
	if g.state == "lost":
		if stage() == Dark.LOST:
			_found()
		else:
			g.say("Right behind you. Keep the light where I can see it.")
		return true
	if g.data.key != "tilly" or not no_recipe():
		return false
	g.talked = true
	mgr.convo.start(g, [
		"Hi. Sorry. I'm fine.",
		"(sad) It's my first winter away. My grandmother bakes on the first proper snow. Every year. The whole house smells of it.",
		{"ask": [
			["What does she bake?", ["Cookies. Chocolate ones, too big, burnt on one side. (She laughs.) They're perfect."]],
			["You miss her.", ["(sad) I didn't think I would. Not over a cookie."]]]},
		"I mixed her dough this morning, a whole tray of it. And then I was on a train, with a tray of dough and no oven.",
		{"you": "There's an oven right here, and it's warm."},
		"(happy) Really? You'd do that? Here, take the tray. Both hands. And her recipe. Mind the edges, it's older than me.",
		{"do": _learn}])
	return true


func _learn() -> void:
	GameState.g.learned["baking"] = true
	Sfx.play("page_up")
	GameState.save_game()


## Out of Tilly's hands and into yours. You set it on the baking counter yourself (cocoa.gd).
func _take_tray(g: Guest) -> void:
	_busy = true
	var h: Hands = mgr.player().hands
	HandMove.go(h, Cocoa.dough_tray(), HandMove.world(func(): return g.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.82, 0.42))), func(): return h.hand_at() * Cocoa.TRAY_HELD,
		{"at": Vector3(0.19, 0.0, 0.0), "along": Vector3.BACK, "keep": true, "clear": true, "move_t": 0.8, "out_t": 0.35,
		"taken": func(): Sfx.play("pick_metal"),
		"put": func(was: Transform3D):
			_busy = false
			GameState.n["tray"] = "hand"
			h._last_inv = h.inv_items()
			h.hand_over("tray", was)
			mgr.toast("Tilly's cookie dough. Set it by the pantry.")})


func _found() -> void:
	GameState.n.dark = Dark.HOME   # before the talk: a save in the middle must not leave her standing there
	var cat: String = GameState.g.catName
	mgr.convo.start(wren, [
		"(sad) Hello? Is that a light? Please be a light.",
		{"you": "It's all right. The cabin's just behind me."},
		"I had your porch lamp the whole way down the ridge. I was halfway. And then it went out.",
		{"ask": [
			["The storm took the power line.", ["Of course it did. And I walked in a very big circle. I've met my own footprints twice."]],
			["%s saw your lantern." % cat, ["(happy) The cat did? Then the cat gets my sandwich."]]]},
		"I'm Wren. I carry the mail. Mostly I know where I am.",
		"Go on ahead, slowly. I'll walk in your light."],
		func(): mgr.toast("Walk Wren home. Stay close, in lantern light."))


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if GameState.n.is_empty() or not GameState.n.get("planned", false):
		return
	if mgr == null or not is_instance_valid(mgr):
		mgr = get_tree().get_first_node_in_group("guests_mgr") as Guests
		flow = get_tree().get_first_node_in_group("night_flow") as NightFlow
		if mgr == null or flow == null:
			return
	if mgr.seating:
		return
	_t += dt
	if not is_same(_night, GameState.n):
		_new_night()
	if _scene >= 0.0:
		_run_scene(dt)
		return
	if GameState.n.get("over", false):
		return
	match int(GameState.g.night):
		3: _baking()
		4: _dark(dt)


func _new_night() -> void:
	_night = GameState.n
	for c in _candles:
		c[0].queue_free()
	_candles.clear()
	for x in [_lamp, _glow]:
		if is_instance_valid(x):
			x.queue_free()
	_lamp = null
	_glow = null
	wren = null
	_dinner = 0.0
	_slept = 0.0
	_sweet = null
	_smelled = false
	_busy = false
	_table_candle(true)
	var night := int(GameState.g.night)
	if int(GameState.g.learned.get("benchGift", 0)) == night:
		get_tree().create_timer(9.0).timeout.connect(func():
			if is_same(_night, GameState.n):
				mgr.toast("Halvard left a bench. \"For the stew.\" Two seats!"))
		GameState.g.learned["benchGift"] = -1
	if is_power_night():
		_set_out()


## Tonight is the power cut's own night (not a night 4 with other weather: an old save's plan, or the cheats).
static func is_power_night() -> bool:
	return int(GameState.g.night) == 4 and GameState.n.get("event", "") in ["blizzard", "outage"]


## Biscuit's scene at the window is on: no squall may hide the light out there (snowfall.gd).
static func watching() -> bool:
	return inst != null and inst._scene >= 0.0


# ---------------------------------------------------------------- night 3

func _baking() -> void:
	var n := GameState.n
	if not n.has("tray") and GameState.g.learned.get("baking", false) and not mgr.convo.on and not GameState.ui_open and HandMove.running == 0 and not _busy:
		for g: Guest in mgr.guests:
			if g.data.key == "tilly" and g.state in ["sitting", "fed"]:
				_take_tray(g)
	if int(n.get("cookies", 0)) > 0 and not _smelled and not n.get("smelled", false):
		_smelled = true
		n["smelled"] = true
		mgr.toast("The smell drifts all down the road.")
		var free: Array = mgr.available_seats().filter(func(s): return not mgr.guests.any(func(x): return x.seat == s))
		if not free.is_empty():
			var g := mgr.add_guest(passer(mgr), free[0])
			g.set_meta("late", true)   # on foot
			g.knock_at = mgr.now + 16.0
	for g: Guest in mgr.guests:
		if g.data.key == "tilly" and g.cookie and not n.get("grandma", false):
			n["grandma"] = true
			mgr.story.say_to(g, GRANDMA.map(func(s): return String(s).trim_prefix("(happy) ")))
			mgr.hearts(g, 10)
			if not GameState.has_up("sugarcookie"):
				GameState.g.up["sugarcookie"] = 1
				get_tree().create_timer(11.0).timeout.connect(func(): mgr.toast("New recipe: sugar cookies, in old handwriting."))
			GameState.save_game()


# ---------------------------------------------------------------- night 4

## Candles stand about, not needed yet, and Wren is not on the road like the others.
func _set_out() -> void:
	for i in CANDLES.size():
		var hold := Node3D.new()
		add_child(hold)
		var wick := Vector3(0.007, 0.193, 0)
		if i == 0:
			var table := inn.find_child("TableCandle", true, false) as Node3D
			hold.position = to_local(table.global_position) if table else CANDLES[0]
		else:
			hold.position = CANDLES[i]
			var c := Hands.clone_item("Item_candle")
			c.scale = Vector3.ONE * 1.15
			hold.add_child(c)
		var fl := Fx.flames(7, Vector2(0.004, 0.004), 0.06)
		fl.position = wick
		fl.emitting = false
		hold.add_child(fl)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb668")
		l.omni_range = 5.0
		l.omni_attenuation = 1.6
		l.light_energy = 0.0
		l.position = wick + [Vector3(0, 0.12, 0), Vector3(0, 0.16, -0.32), Vector3(0, 0.16, 0.36)][i]   # clear of the wall behind it, or that burns out white
		hold.add_child(l)
		var rim := Hands.clone_item("Item_candle")   # the table's own candle is drawn with the room (static_batch.gd), so the gold edge is a shell of its own
		rim.scale = Vector3.ONE * 1.15
		for mi: MeshInstance3D in rim.find_children("*", "MeshInstance3D", true, false) + ([rim] if rim is MeshInstance3D else []):
			mi.material_override = _rim()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rim.visible = false
		hold.add_child(rim)
		var u := Usable.new()
		u.radius = 1.5
		u.pick_radius = 0.35
		u.pick_height = 0.12
		u.priority = 2
		u.label = _candle_label.bind(i)
		u.used.connect(func(_p): light(i))
		hold.add_child(u)
		_candles.append([hold, fl, l, false, rim])
	_lamp = lamp(self, func(): return stage() == Dark.LOST, take_lamp)
	for g: Guest in mgr.guests:
		if g.data.key == "wren":
			wren = g
			g.knock_at = INF
	var rest: Array = mgr.guests.filter(func(g): return g != wren)
	if stage() == Dark.NO and not rest.is_empty():   # the first of the others does not wait for a turn that Wren no longer takes
		rest[0].knock_at = minf(rest[0].knock_at, mgr.now + 40.0)
		_sweet = rest[0]   # a cookie, and the night turns on it
		if _sweet.state == "none":
			_sweet.needs = {"food": _sweet.needs.food, "sweet": {"t": 900.0, "max": 900.0, "done": false, "failed": false}}
			var ask := "Is it true you bake? I've been thinking about a cookie since the bottom of the hill."
			var hello: Array = _sweet.data.get("hello", [])
			if not ask in hello:   # there already in a loaded night
				_sweet.data.hello = hello + [ask]


func _dark(dt: float) -> void:
	var n := GameState.n
	if not is_power_night() or _candles.is_empty():
		return
	for c in _candles:
		c[2].light_energy = (0.85 + sin(_t * 13.0 + c[0].position.x) * 0.07 + sin(_t * 7.3) * 0.05) * NightSky.I2E * 1.5 if c[3] else 0.0
		c[4].visible = stage() == Dark.OUT and not c[3]   # which ones are still to light
	_rim().albedo_color = Color("E8B96B") * (1.0 + 0.35 * sin(_t * 3.4))
	match stage():
		Dark.NO:
			if not n.has("outage"):
				n.outage = {"at": INF, "out": false, "done": false}   # not by the clock (night_flow.gd): as the cookie is handed over
			if is_instance_valid(_sweet) and _sweet in mgr.guests and _sweet.pending().has("sweet"):
				n["clockHeld"] = float(n.time) > 180.0   # the night waits for the cookie
				return
			_dinner += dt if mgr.guests.any(func(g): return g.state in ["sitting", "fed", "asleep"]) or float(n.time) > 180.0 else 0.0
			if _dinner > 1.6 and mgr.player_inside() and not GameState.ui_open:
				_cut()
		Dark.OUT:
			if lit() == _candles.size() and float(n.fire) >= WARM and mgr.player_inside() and not GameState.ui_open and HandMove.running == 0 and not _busy:
				n.dark = Dark.WINDOW
				_start_scene()
		Dark.LOST, Dark.HOME:
			_wren(dt)
		Dark.DONE:
			if n.outage.out and (not is_instance_valid(wren) or not wren in mgr.guests or wren.state == "asleep"):
				_slept += dt
				if _slept > 4.0:
					flow.power_back("Wren is asleep. The lights hum back on.")


## The buttery-gold edge round a candle that wants lighting: its own shape, a little bigger, seen from inside.
func _rim() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gold.cull_mode = BaseMaterial3D.CULL_FRONT
		_gold.grow = true
		_gold.grow_amount = 0.005
		_gold.albedo_color = Color("E8B96B")
	return _gold


func lit() -> int:
	return _candles.filter(func(c): return c[3]).size()


func _cut() -> void:
	var n := GameState.n
	n.dark = Dark.OUT
	n["clockHeld"] = true
	n.fire = minf(float(n.fire), 34.0)   # the gust that took the line comes down the chimney too
	flow.cut_power()
	_table_candle(false)
	Sfx.play("gust_in", null, 1.2)
	var seated: Array = mgr.guests.filter(func(g): return g.state in ["sitting", "fed"])
	if not seated.is_empty():
		get_tree().create_timer(2.6).timeout.connect(func():
			if is_instance_valid(seated[0]):
				seated[0].say(["Was that supposed to happen?", "Well. It's a good thing soup is warm in the dark."].pick_random()))


func _candle_label(i: int) -> String:
	if stage() == Dark.NO or i >= _candles.size() or _candles[i][3] or _busy or HandMove.running > 0:
		return ""
	return "E: light"


## A match to it, by hand.
func light(i: int) -> void:
	if _candle_label(i) == "":
		return
	_strike(_candles[i][0].position + Vector3(0.007, 0.2, 0.0), func(): _lit(i))


func _lit(i: int) -> void:
	_candles[i][3] = true
	_candles[i][1].emitting = true
	if lit() == _candles.size() and float(GameState.n.fire) < WARM:
		mgr.toast("Better. The fire is all the heat now.")


func _strike(at: Vector3, then: Callable, after := Callable()) -> void:
	_busy = true
	var h: Hands = mgr.player().hands
	var s := MatchStrike.new()
	s.hands = h
	s.to = HandMove.world(func(): return global_transform * Transform3D(Basis.IDENTITY, at))
	s.caught.connect(then)
	s.done.connect(func():
		_busy = false
		if after.is_valid():
			after.call())
	h.view_root().add_child(s)


## The table's own candle always burns: the gust puts it out, and tonight's flame takes its place.
func _table_candle(on: bool) -> void:
	GameState.n["candleOut"] = not on
	var c := inn.find_child("TableCandle", true, false)
	if c:
		for f in c.find_children("*", "Node3D", true, false):
			if String(f.name).begins_with("Decor_flame"):
				f.visible = on


func take_lamp() -> void:
	light_lamp(_lamp, func(): return stage() == Dark.LOST, "Ada's lantern. Follow the footprints from the gate.")


## Ada's lantern on the floor by the door, offered while `wanted` (night 4, and night 7: lost_cat.gd).
static func lamp(under: Node3D, wanted: Callable, take: Callable) -> Node3D:
	var l := Node3D.new()
	l.position = LAMP_AT
	under.add_child(l)
	l.add_child(Hands.clone_item("Item_lantern"))
	l.rotation.y = PI + 0.4   # its bail, as you come to it, lies as you will carry it: neither it nor your hand turns on the way up
	var u := Usable.new()
	u.position = Vector3(0, 0.2, 0)
	u.radius = 1.9
	u.pick_radius = 0.4
	u.priority = 2
	u.label = func(): return "E: light" if wanted.call() and l.visible and not inst._busy and HandMove.running == 0 else ""
	u.used.connect(func(_p): take.call())
	l.add_child(u)
	return l


## A match to it, and then your hand takes it up off the floor by its bail.
func light_lamp(l: Node3D, wanted: Callable, then: String) -> void:
	if not wanted.call() or _busy or not l.visible:
		return
	var knelt := CatHold.kneel(mgr.player())   # down to it: from up there it is out of reach, and small behind your fist
	_up_to(l.global_position)
	_strike(LAMP_AT + Vector3(0, 0.16, 0.0), func():
		if is_instance_valid(l):
			Hands.glow_lantern(l.get_child(0)), func(): _take_up(l, wanted, then, knelt))


## A step up to it, if you stood farther off.
func _up_to(at: Vector3) -> void:
	var pl := mgr.player()
	var to := (pl.global_position - at) * Vector3(1, 0, 1)
	if to.length() > NEAR_LAMP:
		to = at + to.normalized() * NEAR_LAMP
		pl.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(pl, "global_position", Vector3(to.x, pl.global_position.y, to.z), 0.6).set_trans(Tween.TRANS_SINE)


func _take_up(l: Node3D, wanted: Callable, then: String, knelt := false) -> void:
	if knelt and (not is_instance_valid(l) or not wanted.call()):
		mgr.player().crouching = false
	if not is_instance_valid(l) or not wanted.call():
		return
	_busy = true
	var h: Hands = mgr.player().hands
	var lit_one := Hands.clone_item("Item_lantern")
	Hands.glow_lantern(lit_one, 1.2)
	HandMove.go(h, lit_one, HandMove.world(func(): return l.global_transform), func(): return h.hand_at() * Hands.LANTERN_HELD,
		{"at": Vector3(0, Hands.BAIL, 0), "r": 0.0095, "keep": true, "clear": true, "shoulder": Vector3(0.5, 0.1, -0.1), "size": Hands.LANTERN_HELD.basis.y.y, "out_t": 0.4, "move_t": 0.7, "arc": 0.03,
		"taken": func():
			l.visible = false
			Hands.unlight(l)
			Sfx.play("pick_metal"),
		"put": func(was: Transform3D):
			_busy = false
			GameState.n["lantern"] = true
			h._last_inv = h.inv_items()
			h.hand_over("lantern", was)
			if knelt:
				mgr.player().crouching = false
			mgr.toast(then)})


# ---------------------------------------------------------------- Biscuit at the window

func _cat() -> Node3D:
	return get_tree().get_first_node_in_group("cat") as Node3D


func _start_scene() -> void:
	_scene = 0.0
	Film.sharp = true
	_said = 0
	GameState.ui_open = true
	flow._fade_to = 1.0
	_shine()


func _run_scene(dt: float) -> void:
	_scene += dt
	if is_instance_valid(wren) and is_instance_valid(_glow):   # the lantern held up high, waved for whoever sees it
		wren.stand(dt)
		carry_spark(_glow, wren, _t, 1.0, Vector3(sin(_t * 2.6) * 0.16, 0.4, 0))
		(_glow.get_node("Halo") as Node3D).scale = Vector3.ONE * 0.5
	if _scene < FADE:
		return
	var cat := _cat()
	if _cam == null:
		_cam = Camera3D.new()
		add_child(_cam)
		_cam.make_current()
		get_tree().call_group("frost", "reset")   # a blizzard freezes the glass over, and the light has to be seen through it
		flow._hands_visible(false)
		get_tree().call_group("hud", "set_visible", false)
		for g: Guest in mgr.guests:   # whoever is on the bench sits right between you and the sill
			if g.seat == 2 and g != wren:
				g.visible = false
		if cat:
			if cat.carried:
				cat.put_down()
			cat.path = []
			cat.hop = {}
			cat.dyn = {}
			cat.following = false
			cat.act = ""
			cat.pose = "sit"
			cat.spot = "floor"
			cat.timer = 60.0
			cat.position = SILL
			cat.face = -PI / 2.0
			cat.rotation.y = cat.face
		flow._fade_to = 0.0
	var k := clampf((_scene - FADE) / (SCENE - FADE), 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, k)
	_cam.position = Vector3(-2.0, 1.43, 0.9).lerp(Vector3(-2.02, 1.43, 1.9), e)   # the light always between the candle and Biscuit, under the crossbar, and no pine before it
	_cam.fov = lerpf(50.0, 28.0, e)
	_cam.look_at(to_global(Vector3(-2.1, 1.24, 2.9).lerp(Vector3(-2.17, 1.35, 4.0), e)))
	if cat:   # out at the light, then round to you
		cat.look_to = WREN_AT + Vector3(0, 0.8, 0) if _scene < 5.9 else _cam.position
	for c in [[1.0, "meow"], [2.7, "meow"], [4.6, "long"], [6.8, "mrrp"]]:
		if _scene > c[0] + FADE and _said < [1.0, 2.7, 4.6, 6.8].find(c[0]) + 1:
			_said += 1
			if cat:
				cat.meow(c[1])
	if _scene > SCENE - FADE:
		flow._fade_to = 1.0
	if _scene > SCENE:
		_end_scene()
		GameState.n.dark = Dark.LOST
		_lay_trail()
		mgr.toast("Somebody's lost! Take Ada's lantern by the door.")


func _end_scene() -> void:
	Film.sharp = false
	_scene = -1.0
	if is_instance_valid(wren) and wren.state == "lost":
		wren.stand_still()   # the lantern down again
		if is_instance_valid(_glow):
			(_glow.get_node("Halo") as Node3D).scale = Vector3.ONE
	if is_instance_valid(mgr):
		for g: Guest in mgr.guests:
			if g.seat == 2 and g.state in ["sitting", "fed", "asleep"]:
				g.visible = true
	GameState.ui_open = false
	if is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if is_instance_valid(flow):
		flow._fade_to = 0.0
		flow._hands_visible(true)
	if is_inside_tree():
		get_tree().call_group("hud", "set_visible", true)
		var p := get_tree().get_first_node_in_group("player")
		if p:
			p.cam.make_current()
	var cat := _cat() if is_inside_tree() else null
	if cat:
		cat.timer = 20.0


# ---------------------------------------------------------------- Wren in the trees

func _ground(p: Vector3) -> float:
	var w := to_global(p)
	if SnowTrails.inst:
		var y := SnowTrails.inst.ground_at(w.x, w.z)
		if not is_nan(y) and absf(y - global_position.y) < 6.0:
			return to_local(Vector3(w.x, y, w.z)).y
	return 0.0


## Her own light, failing: a small warm spark you can make out from the window.
func _shine() -> void:
	if wren == null:
		return
	if wren.state == "none":
		wren.state = "lost"
		wren.position = WREN_AT + Vector3(0, _ground(WREN_AT), 0)
		wren.rotation.y = atan2(-WREN_AT.x, 4.0 - WREN_AT.z)
		wren.attach_carry()
		wren.visible = true
		wren.stand_still()
	if is_instance_valid(_glow):
		return
	_glow = spark()
	add_child(_glow)
	_bob(0.0)


## A lost walker's lantern with its halo, seen through any weather (storm_lost.gd's too).
static func spark() -> Spark:
	var glow := Spark.new()
	var lantern := Hands.clone_item("Item_lantern")
	Hands.glow_lantern(lantern, 0.6)
	glow.add_child(lantern)
	var l := OmniLight3D.new()
	l.light_color = Color("ffa850")
	l.omni_range = 6.0
	l.omni_attenuation = 1.4
	l.position.y = 0.3
	Hands.lamp_light(l)
	glow.add_child(l)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	halo.mesh = q
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.72, 0.36, 0.9), Color(1.0, 0.55, 0.2, 0.22), Color(1.0, 0.5, 0.15, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = tex
	m.disable_fog = true   # it has to be seen from the window through the storm
	m.render_priority = 5   # after the window glass, which covered it
	halo.material_override = m
	halo.position.y = 0.25
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.add_child(halo)
	return glow


## In her hand, held out a little to look for the way; it gutters. After the body is posed for this frame.
func _bob(_dt: float) -> void:
	if is_instance_valid(_glow) and is_instance_valid(wren) and wren.state == "lost":
		carry_spark(_glow, wren, _t)


## The right hand goes to a spot before them, and the lantern hangs from wherever the hand got to. `raise` is from there, in the cabin's coordinates.
static func carry_spark(glow: Spark, who: Guest, t: float, strong := 1.0, raise := Vector3.ZERO) -> void:
	var at := who.position + Basis(Vector3.UP, who.rotation.y) * Vector3(-0.3, 0, 0.3) * who.scale + Vector3(0, (0.86 + sin(t * 1.7) * 0.012) * who.scale.y, 0) + raise
	who.reach_arm(1, (who.get_parent() as Node3D).to_global(at))
	glow.who = who
	var gut := 0.75 + 0.18 * sin(t * 9.0) + 0.12 * sin(t * 23.0) - (0.45 if fmod(t, 4.3) < 0.18 else 0.0)
	gut *= strong
	(glow.get_child(1) as OmniLight3D).light_energy = 1.7 * gut * NightSky.I2E
	var h := glow.get_node("Halo") as MeshInstance3D
	var eye := glow.get_viewport().get_camera_3d()
	var far := smoothstep(4.0, 11.0, eye.global_position.distance_to(glow.global_position)) if eye else 1.0
	(h.material_override as StandardMaterial3D).albedo_color = Color(1.7, 1.7, 1.7, clampf(gut, 0.0, 1.0) * far)
	h.position = Vector3(0, 0.25, 0) + (glow.to_local(eye.global_position).normalized() * 0.6 * far if eye else Vector3.ZERO)   # in front of the lantern, not behind it


## The lantern in the fist, upright: last of all, once the arm has settled for this frame (TripoSkin eases it at 100).
class Spark extends Node3D:
	var who: Guest

	func _init() -> void:
		process_priority = 110
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _process(_dt: float) -> void:
		if is_instance_valid(who):
			position = (get_parent() as Node3D).to_local((who.elbows[1] as Node3D).to_global(who.hand_offs[1])) + Vector3(0, LANTERN_TOP, 0)
			rotation.y = who.rotation.y


## Her footprints, from the gate she missed to where she stands: pressed into the real snow.
func _lay_trail(trail := TRAIL) -> void:
	_print_t = 40.0
	var prints := inn.get_parent().find_children("*", "NpcPrints", true, false)
	if prints.is_empty():
		return
	var side := 1.0
	for i in trail.size() - 1:
		var a: Vector3 = to_global(trail[i])
		var b: Vector3 = to_global(trail[i + 1])
		var d := b - a
		var across := Vector3(d.z, 0, -d.x).normalized() * 0.11
		for k in int(d.length() / 0.42):
			var p := a + d.normalized() * 0.42 * k + across * side
			prints[0].print_at("boot", p.x, p.z, atan2(d.x, d.z), side)
			side = -side


func _wren(dt: float) -> void:
	if wren == null or not is_instance_valid(wren):   # nobody to look for: the lights are all there is to this night
		_home()
		return
	if wren.state in ["sitting", "fed", "asleep"]:
		_home()
		return
	if not wren.state in ["none", "lost"]:
		return   # on the porch, or coming in
	_shine()
	_lost_wren(dt)
	_bob(dt)


func _lost_wren(dt: float) -> void:
	var far := Vector2(mgr.player_local().x - wren.position.x, mgr.player_local().z - wren.position.z).length()
	if stage() == Dark.LOST:
		wren.stand(dt)
		if fmod(_t, 6.0) < dt:
			wren.face.emote("cold", 3.0)
		_print_t -= dt
		if _print_t < 0.0:   # it is snowing hard: they would be gone before you have your lantern
			_lay_trail()
		return
	if GameState.ui_open:
		wren.stand(dt)
		return
	if wren.path.is_empty() or wren.path[0] != wren.get_meta("from", Vector3.INF):
		var way := TRAIL.duplicate()
		way.reverse()
		way[0] = Vector3(wren.position.x, 0, wren.position.z)
		wren.path = way + DOOR
		wren.set_meta("from", way[0])
		wren.walk = null
		wren.rise = false
	if far > CLOSE and not GameState.ui_open:
		wren.stand(dt)
		_far_t += dt
		if _far_t > 5.0:
			_far_t = 0.0
			wren.say(["Wait! I can't see where I'm putting my feet!", "A bit slower? It's very dark back here."].pick_random())
		return
	_far_t = 3.0
	var there := wren.path_walk(dt, 1.25)
	wren.position.y = Guest.porch_y(wren.position.z, _ground(wren.position))
	if there:
		wren.position.y = 0.07
		wren.rotation.y = PI
		wren.walk = null
		wren.waited = true
		wren.next_knock = 12.0
		wren.state = "knocking"
		wren.needs.cold = {"t": 90.0, "max": 90.0, "done": false, "failed": false}
		mgr.toast("There it is: the door. Let Wren in.")
		if is_instance_valid(_glow):
			_glow.queue_free()
			_glow = null
		if GameState.n.get("doorOpen", false):
			mgr.let_in()


func _home() -> void:
	GameState.n.dark = Dark.DONE
	GameState.n["clockHeld"] = false
	GameState.n["lantern"] = false
	if is_instance_valid(_lamp):
		_lamp.visible = true
	if is_instance_valid(_glow):
		_glow.queue_free()
		_glow = null
	mgr.toast("Everybody's in. You set Ada's lantern down.")
	GameState.save_game()


# ---------------------------------------------------------------- the list on Biscuit's slip (tutorial.gd)

func rows(T) -> Array:
	var n := GameState.n
	var s := stage()
	if not is_power_night() or s == Dark.WINDOW or _candles.is_empty():
		return []
	if s == Dark.NO:
		return TutorialSteps.wish(T, _sweet, "sweet") if is_instance_valid(_sweet) and _sweet.state in ["sitting", "fed"] else []
	var row := TutorialSteps._row
	var past := func(k: int) -> Callable: return func(): return stage() > k
	if s == Dark.OUT:
		return [
			row.call("candles", "it_flame", func(): return "Light the candles %d/3" % lit(), "Who turned it off?", "The ones with a gold edge", func(): return null, func(): return lit() == _candles.size()),
			row.call("fire", "it_wood", "Build up the fire", "Brr! More wood!", "Wood goes in the hearth", func(): return TutorialSteps.HEARTH_AT, func(): return lit() == _candles.size() and float(n.fire) >= WARM)]
	return [
		row.call("lamp", "it_lantern", "Take Ada's lantern", "I saw a light!", "On the floor by the door", func(): return LAMP_AT + Vector3(0, 0.5, 0), func(): return n.get("lantern", false) or stage() > Dark.LOST),
		row.call("find", "it_paw", "Follow the footprints", "Somebody's out there!", "Out of the gate, down the road", func(): return (TRAIL[1] + Vector3(0, 1.0, 0)) if T.outside() and mgr.player_local().z < 11.5 else (WREN_AT + Vector3(0, 2.1, 0) if T.outside() else TutorialSteps.DOOR_AT), past.call(Dark.LOST)),
		row.call("home", "it_house", "Walk Wren home", "Slowly! They're cold", "Stay close to Wren", func(): return Vector3(2.0, 2.2, 3.4), func(): return stage() > Dark.HOME or wren != null and wren.state in ["arriving", "sitting", "fed", "asleep"]),
		row.call("supper", "it_soup", "Give Wren supper", "They're starving!", "A bowl from the pot", func(): return T.guest_at(wren) if is_instance_valid(wren) else null, func(): return stage() == Dark.DONE and (not is_instance_valid(wren) or wren.state in ["fed", "asleep"]))]
