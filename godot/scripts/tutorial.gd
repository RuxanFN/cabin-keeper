class_name Tutorial
extends Node
## The tutorial: Biscuit's slip at the top right (helper_list.gd) and a small arrow over the thing to use. The first night is a story you play, in four
## lists (`g.tutStep`): 0 from the platform to the door, 1 Ada's list, which wakes the inn (wake.gd; in the grocery its own shopping list), 2 the first
## guest, 3 done. Later nights add a lesson only when something new turns up, and a guest's wish is walked through once per kind. The rows are in
## tutorial_steps.gd and watch real game actions. Nothing happens for HELP_T seconds: Biscuit says where, and an arrow at the screen's edge points
## the way; for LEAD_T: the real Biscuit walks there. T does the job in hand for you, holding T the whole night. The guide page is guide_screen.gd.
## Built by mountain_inn.gd (a child of the scene next to Guests). It writes `g.tutStep`, `g.learned`, `g.learnTries`, `g.wishTaught`.

const D := preload("res://data/tutorial_data.gd")
const WISH_KINDS := ["cold", "cocoa", "cat", "sweet", "music"]
const FEATURES := {"notebook": "notebook.gd", "lantern": "lantern.gd"}   ## lessons that wait for a system (see TutorialSteps.NEED)
const HOLD_T := 0.7   ## hold T this long: the whole tutorial
const ALWAYS := ["bed", "warm", "wood"]   ## lessons that never wait for another night; of the rest one a night
const HELP_T := 25.0
const LEAD_T := 70.0

var inn: Node3D
var guests: Guests
var lessons: Array
var view = null                 ## what the slip shows (helper_list.gd): {key, title, rows, cur, say, cat, lost}
var list: Array = []            ## the rows behind it
var main_left := false          ## one of the night's own jobs is still open (night_flow.gd: no bed until then); the lessons do not count
var lesson = null               ## {L, t0}
var wish = null                 ## {g, k, i, steps}
var snooze := {}
var lesson_next := 0.0
var reading_until := 0.0        ## Ada's note is up
var note_use: Usable
var marker: Node3D
var helper: HelperList
var _t := 0.0
var _hold := -1.0
var _skipped := {}              ## rows of the first and last list you did not want to wait for
var _on := ""                   ## the row and words last on show, for the clock on "stuck"
var _since := 0.0
var _helped := 0                ## times helped with this one
var _led := false
var _new := [0, ""]            ## the night and key of the newest lesson


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "Tutorial"


## What the tutorial put in the inn goes with it: Ada's note answers through a lambda on this node, and a Usable left behind with a freed owner
## makes every prompt scan error ("slot >= slot_max") and leaks the marker.
func _exit_tree() -> void:
	for x in [note_use, marker]:
		if is_instance_valid(x):
			x.queue_free()


func _ready() -> void:
	guests = get_parent().get_node("Guests")
	lessons = TutorialSteps.lessons(self)
	helper = HelperList.new()
	add_child(helper)
	marker = Node3D.new()
	marker.visible = false
	inn.add_child(marker)
	_build_note()
	add_to_group("tutorial")
	var args := OS.get_cmdline_user_args()
	if "--tutorial-shots" in args:   # dev helper: close-ups of the card, the arrow and the guide
		var shots: Node = load("res://tools/tutorial_shots.gd").new()
		shots.dir = args[args.find("--tutorial-shots") + 1]
		add_child(shots)
	if not GameState.tut_active():
		get_tree().create_timer(4.5).timeout.connect(func(): _toast("There's a note from Ada on the mantel."))


# ---------------------------------------------------------------- what the steps ask the game

func n() -> Dictionary:
	return GameState.n


func g() -> Dictionary:
	return GameState.g


func _toast(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func outside() -> bool:
	var p := _player()
	if p == null:
		return false
	var q := inn.to_local(p.global_position)
	return Fire.outside_at(q.x, q.z)


## A new game starts at the station in town (arrival.gd): the taxi up to the inn (taxi.gd) while the keeper is far from it, else null.
func taxi() -> Taxi:
	var p := _player()
	if p == null or inn.to_local(p.global_position).length() < 70.0:
		return null
	return get_tree().get_first_node_in_group("taxi")


## Where the station's map stand is, for the marker.
func map_stand() -> Vector3:
	return inn.to_local((get_tree().get_first_node_in_group("station") as Node3D).to_global(Station.MAPS.origin + Vector3.UP * 2.1))


func reading() -> bool:
	return _t < reading_until or convo_on()


func convo_on() -> bool:
	return guests != null and guests.convo.on


func cat_node() -> Node3D:
	return get_tree().get_first_node_in_group("cat")


func cat_name() -> String:
	return str(g().get("catName", "Biscuit"))


func cat_at(dy: float) -> Vector3:
	var c := cat_node()
	return inn.to_local(c.global_position) + Vector3(0, dy, 0) if c else Vector3.ZERO


func cat_carried() -> bool:
	var c := cat_node()
	return c != null and bool(c.carried)


func stirring() -> bool:
	var c := _cooking()
	return c != null and c.stir.active()


func _cooking() -> Cooking:
	for c in inn.get_children():
		if c is Cooking:
			return c
	return null


func any_knocking() -> bool:
	return guests.guests.any(func(x): return x.state == "knocking")


## The first traveler waits until the inn is open, then knocks a few seconds later.
func first_knock() -> void:
	for x in guests.guests:
		if x.state == "none":
			if x.knock_at == INF:
				x.knock_at = guests.now + 4.0
			return


func guest():
	for x in guests.guests:
		if x.state != "none":
			return x
	return guests.guests[0]


func guest_at(x, y := 1.95):
	return inn.to_local(x.global_position) + Vector3(0, y, 0) if x != null and x.is_inside_tree() and x.state != "none" else null


func can_sleep() -> bool:
	var f := get_tree().get_first_node_in_group("night_flow") as NightFlow
	return f != null and f.can_sleep()


## The frostiest window, an animal waiting at the steps, a crate Hob left: where, or null.
func frosty():
	var best = null
	for f in get_tree().get_nodes_in_group("frost"):
		for F in f.panes:
			if float(F.level) > 0.35 and (best == null or F.level > best.level):
				best = F
	return inn.to_local(best.m.global_position) if best else null


func porch_guest():
	var v := get_tree().get_first_node_in_group("visitors") as Visitors
	return inn.to_local(v.porch.v.p.global_position) + Vector3.UP * 1.6 if v and v.porch.v != null and v.porch.v.ph == "wait" else null


## A porta-potty that wants a scrub.
func potty_at():
	if is_instance_valid(Potties.inst):
		for P in Potties.inst.booths:
			if Potties.inst.on(P) and Potties.inst.dirty(P):
				return inn.to_local(P.node.global_position) + Vector3.UP * 2.0
	return null


func crate_at():
	var v := get_tree().get_first_node_in_group("visitors") as Visitors
	return inn.to_local(v.crates[0].global_position) + Vector3.UP * 0.8 if v and not v.crates.is_empty() else null


## The grocery's own shelves, while the town is there.
func cart() -> ShopBasket:
	return get_tree().get_first_node_in_group("shop_basket") as ShopBasket


func shop_at(p: Vector3) -> Vector3:
	return inn.to_local(cart().to_global(p))


## Within `r` metres of the grocery's middle.
func in_town(r := 170.0) -> bool:
	var c := cart()
	return c != null and _player() != null and c.to_global(Vector3(0, 0, -3)).distance_to(_player().global_position) < r


func _car_at():
	var c := get_tree().get_first_node_in_group("player_car") as Node3D
	return inn.to_local(c.global_position) + Vector3.UP * 2.1 if c and not driving() else null


## The truck while she will not start: her hood, or null if she has not been tried yet.
func hood_at():
	var c := get_tree().get_first_node_in_group("player_car") as Node3D
	return inn.to_local(c.to_global(Vector3(0, 1.75, -1.5))) if c and "trip" in c and c.trip.stalled else null


func driving() -> bool:
	var c := get_tree().get_first_node_in_group("player_car")
	return c != null and "driving" in c and bool(c.driving)


## Where to go for the shopping: your car, the road by itself, then the grocery's door.
func to_town():
	return shop_at(Vector3(0, 2.6, 0.4)) if in_town() else _car_at()


func to_home():
	return _car_at()


func near_pond(r: float) -> bool:
	var q := inn.to_local(_player().global_position)
	return Vector2(q.x, q.z).distance_to(Pond.C) < r


func snowed_in() -> float:
	return guests.snowed_in()


func clear_frac() -> float:
	var ps = inn.get_node_or_null("PorchSnow")
	return float(ps.clear_frac) if ps else 1.0


func have(feature: String) -> bool:
	return FEATURES.has(feature) and ResourceLoader.exists("res://scripts/" + FEATURES[feature])


# ---------------------------------------------------------------- Ada's note on the mantel (1.0 interact 'note')

func _build_note() -> void:
	note_use = Usable.new()
	note_use.position = Vector3(-.75, 1.55, -2.4)
	note_use.radius = 2.4
	note_use.pick_radius = 0.7
	note_use.label = func(): return "E: read" if _t >= reading_until else ""
	note_use.used.connect(_read_note)
	inn.add_child(note_use)


## shortcut: the lines go up as notes one after another (the conversation overlay wants a Guest); the story PR gives Ada a voice.
func _read_note(_p) -> void:
	var night := int(g().night)
	var all: Array = D.ADA_NOTES
	var lines: Array = all[all.size() - 1] if night == GameState.FINAL_NIGHT else (all[night - 1] if night < GameState.FINAL_NIGHT else all[[4, 5, 7, 8, 9, 11, 13, 14, 17][night % 9]])
	n().readNote = true
	reading_until = _t + 4.0 * lines.size()
	for i in lines.size():
		get_tree().create_timer(4.0 * i).timeout.connect(func(): _toast("Grandma Ada: " + lines[i]))


# ---------------------------------------------------------------- the loop

var _due := 0.0
var _mark_at = null   ## a place, or what says it: whoever it points at may be walking

func _process(dt: float) -> void:
	_t += dt
	if _hold >= 0.0:
		_hold -= dt
		if _hold < 0.0:
			_hold = -2.0
			skip_all()
	_due -= dt
	if Paced.spare and (_due <= 0.0 or Paced.headless()):   # what to show: ten times a second; where it is on the screen, below, on every frame
		_due = 0.1
		view = null
		marker.visible = false
		var main := _update_first_night() or _update_story() or _update_ice() or _update_wish()
		main_left = main and view != null and not list.all(row_done)
		if not main:
			_update_lessons()
	elif marker.visible and _mark_at != null:
		var at = _call(_mark_at)
		if at != null:
			marker.position = at
	helper.show_view(view, marker, get_viewport().get_camera_3d(), dt, not _visible())


## `rows` go on the slip; the first one not done is the job in hand.
func _show(key: String, title: String, rows: Array, cat := true) -> void:
	list = rows
	var out := []
	var cur := -1
	for i in rows.size():
		var ok := row_done(rows[i])
		if not ok and cur < 0:
			cur = i
		out.append({"icon": rows[i].icon, "text": str(_call(rows[i].text)), "done": ok})
	view = {"key": key, "title": title, "rows": out, "cur": maxi(cur, 0) if cur >= 0 else rows.size() - 1, "say": "", "cat": cat, "lost": false}
	if cur < 0 or helper.stamping():
		_since = _t
		return
	var R: Dictionary = rows[cur]
	view.say = str(_call(R.say))
	var now := "%s/%s/%s" % [key, R.key, view.say]
	if now != _on:
		_on = now
		_since = _t
		_helped = 0
		_led = false
		if cat and helper.showing(key):
			helper.say(view.say)
	var at = _call(R.at)
	_mark_at = R.at
	if at != null:
		marker.visible = true
		marker.position = at
	var stuck := _t - _since
	view.lost = stuck > HELP_T and not driving()
	if cat and stuck > HELP_T * (_helped + 1):
		_helped += 1
		helper.say(str(_call(R.help)))
	if at != null and stuck > LEAD_T and not _led:
		_led = true
		_lead(at)


func row_done(r: Dictionary) -> bool:
	return _skipped.has(r.key) or bool(r.done.call())


## The real Biscuit gets up and walks to it, if you are both indoors.
func _lead(at: Vector3) -> void:
	var c := cat_node() as Cat
	if c == null or c.carried or outside() or Fire.outside_at(at.x, at.z) or absf(at.x) > 4.2 or at.z < -3.0 or Fire.outside_at(c.position.x, c.position.z):
		return
	var q := inn.to_local(_player().global_position)
	var to := Vector3(at.x, 0, at.z)
	to += (Vector3(q.x, 0, q.z) - to).normalized() * 0.7
	c.go_to_point(to, {"pose": "sit", "face_at": q, "timer": 12.0}, 1.2)
	c.meow("mrrp")


func _visible() -> bool:
	var f := get_tree().get_first_node_in_group("night_flow") as NightFlow
	var cab := get_tree().get_first_node_in_group("taxi") as Taxi
	return not GameState.ui_open and not convo_on() and not (cab and cab.talking()) and not (f != null and f.cine) and not bool(GameState.settings.get("hudOff", false)) and bool(GameState.settings.get("helper", true))


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.physical_keycode == KEY_T) or e.echo or GameState.ui_open or Keys._taxi():
		return
	if e.pressed:
		if wish:
			_finish_wish(false, true)
			_toast("Tips hidden.")
		if lesson:
			g().learned[lesson.L.key] = true
			lesson = null
			GameState.save_game()
		if GameState.tut_active():
			_hold = HOLD_T
	elif _hold > 0.0:   # a tap: just this step
		_hold = -1.0
		skip_step()
	else:
		_hold = -1.0


func _call(v):
	return v.call() if v is Callable else v


## 1.0 tutSkip: the whole tutorial, the later lessons and the wish walk-throughs too ("Show me again" brings any back).
func skip_all() -> void:
	var gg := g()
	if Wake.inst:
		Wake.inst.all_for_you()
	gg.tutDone = true
	gg.tutReplay = false
	for L in lessons:
		gg.learned[L.key] = true
	gg.learned["ice"] = true
	lesson = null
	for k in WISH_KINDS:
		gg.wishTaught[k] = true
	gg.wishTutDone = true
	wish = null
	GameState.save_game()
	for x in guests.guests:
		if x.knock_at == INF:
			x.knock_at = guests.now + 25.0
	if float(n().nextDraft) > 9999.0:
		n().nextDraft = float(n().time) + 120.0
	_toast("Tips hidden. You've got this. The pause menu has a guide.")


func skip_step() -> void:
	if not GameState.tut_active() or view == null or helper.stamping():   # the next job isn't on show yet
		return
	for r in list:
		if row_done(r):
			continue
		match r.key:
			"map":
				g().hasMap = true
			"taxi":
				var x := taxi()
				if x and x.state == "wait":
					x._go("board")
			"inside":
				_skipped[r.key] = true
			"basket", "potatoes", "carrots", "flour", "oats", "walt":
				Wake.inst.do_for_you("bought")
			"soup":
				Wake.inst.do_for_you("cooked")
				_skipped[r.key] = GameState.g.tutReplay
			"let_in", "ask", "soup_out":
				_skipped[r.key] = true
			_:
				Wake.inst.do_for_you("open" if r.key == "open" else r.key)
		break
	GameState.save_game()


## The pause menu's "Replay the tutorial": a pot of soup and a guest. It never undoes the inn.
func replay() -> void:
	var gg := g()
	if Wake.on() and not Wake.did("open"):   # you are in the middle of it
		return
	gg.tutDone = false
	gg.tutStep = 2
	gg.tutReplay = true
	gg.wishTutDone = false
	gg.wishTaught = {}
	gg.learned = {}
	gg.learnTries = {}
	_skipped = {}
	wish = null
	lesson = null
	GameState.save_game()


## 1.0 remindLessons(keys): forget those lessons, so their card walks you through it the next time it comes up.
func remind(keys: Array) -> void:
	var gg := g()
	for k in keys:
		if k == "wishes":
			gg.wishTaught = {}
			gg.wishTutDone = false
			continue
		gg.learned.erase(k)
		gg.learnTries.erase(k)
		snooze.erase(k)
		if TutorialSteps.LESSON_FLAGS.has(k):
			gg.learned.erase(TutorialSteps.LESSON_FLAGS[k])
	GameState.save_game()


func _update_first_night() -> bool:
	var gg := g()
	if not GameState.tut_active():
		return false
	match int(gg.tutStep):
		0:
			_show("arrive", "Welcome", TutorialSteps.arrive(self), false)
		1:
			if not Wake.on():
				gg.tutStep = 2
				return true
			var inside := in_town(13.0) and not driving()
			if inside and (not Wake.did("bought") or view_was == "groceries"):
				_show("groceries", "Groceries", TutorialSteps.groceries(self))
				view_was = "" if Wake.did("bought") else "groceries"
				return true
			view_was = ""
			_show("ada", "Ada's list", TutorialSteps.ada(self))
		2:
			if Wake.on() and not Wake.did("open"):   # a save from before: the inn comes first
				gg.tutStep = 1
				return true
			if guests.guests.is_empty():
				return false
			first_knock()
			_show("guest", "First guest", TutorialSteps.guest(self, gg.tutReplay))
		_:
			gg.tutDone = true
			gg.tutReplay = false
			Pantry.open_all()
			get_tree().call_group("cooking", "show_shelves")
			GameState.save_game()
			_toast("Ada would be proud. Sleep once everyone is fed.")
			return false
	if list.all(row_done):   # this list goes up once more, all done, so its last stamp is made; the next follows it
		gg.tutStep = int(gg.tutStep) + 1
		GameState.save_game()
	return true


var view_was := ""


func _seated_with_wish(x, k: String) -> bool:
	return (x.state == "sitting" or x.state == "fed") and not x.lying and x.pending().has(k)


## 1.0 updateWishTut: each kind of wish is walked through once, the first time a guest has it.
func _update_wish() -> bool:
	var gg := g()
	if GameState.tut_active():
		return false
	if wish == null:
		var found = null
		var kind := ""
		for x in guests.guests:
			if x.state in ["sitting", "fed"] and not x.lying:
				for k in x.pending():
					if k != "food" and not gg.wishTaught.get(k, false):
						found = x
						kind = k
						break
			if found:
				break
		if found == null:
			return false
		var ws := TutorialSteps.wish(self, found, kind)
		if ws.is_empty():
			gg.wishTaught[kind] = true
			return false
		wish = {"g": found, "k": kind, "i": 0, "steps": ws}
	var w = wish
	if not is_instance_valid(w.g) or w.g.state == "asleep" or not w.g.needs.has(w.k) or w.g.needs[w.k].failed:
		_finish_wish(false)
		return false
	while w.i < w.steps.size() and w.steps[w.i].done.call():   # one after another: a mug set down again is not un-poured
		w.i += 1
	var i: int = w.i
	_show("wish_" + w.k, TutorialSteps.short(w.g.data.name) + "'s wish", w.steps.map(func(r): return r.merged({"done": func(): return w.steps.find(r) < i}, true)))
	if w.i >= w.steps.size():
		_finish_wish(true)
	return true


## ok: granted, so that kind is taught. skip: T, so every kind counts as taught. Otherwise (the guest fell asleep) it tries
## again with the next guest.
func _finish_wish(ok: bool, skip := false) -> void:
	var gg := g()
	if skip:
		for k in WISH_KINDS:
			gg.wishTaught[k] = true
	elif ok and wish:
		gg.wishTaught[wish.k] = true
	if ok or skip:
		gg.wishTutDone = true
	GameState.save_game()
	wish = null
	if ok:
		_toast("WISH GRANTED! Look at any guest to see their wishes")


func pond() -> Pond:
	return get_tree().get_first_node_in_group("pond") as Pond


## Old Halvard while he is here and awake, else null.
func halvard() -> Guest:
	for x in guests.guests:
		if x.data.key == "fisherman" and x.state in ["sitting", "fed"]:
			return x
	return null


## A story's last list stays until its stamps are down and read.
func _story_read(rows: Array) -> bool:
	return not helper.stamping() and rows.all(row_done) and helper.row_shown() >= rows.size() - 1 and _t - _since > 3.0


## The lists of nights 4 (story_nights.gd) and 7 (lost_cat.gd: no Biscuit on that slip, for it is she who is lost).
func _update_story() -> bool:
	if GameState.tut_active() or StoryNights.inst == null:
		return false
	var lost := LostCat.inst.rows(self) if LostCat.inst else []
	if not lost.is_empty():
		if LostCat.stage() == LostCat.Lost.DONE and (view_was != "kitten" or _story_read(lost)):
			view_was = ""
			return false
		view_was = "kitten"
		_show("kitten", "Where is %s?" % cat_name(), lost, false)
		return true
	var rows := StoryNights.inst.rows(self)
	if rows.is_empty():
		return _update_phone() or _update_fence()
	var s := StoryNights.stage()
	var dark := s == StoryNights.Dark.OUT
	if s == StoryNights.Dark.NO:
		view_was = ""
		_show("cookie", "A cookie, please", rows)
		return true
	if StoryNights.stage() == StoryNights.Dark.DONE and (view_was != "lost" or _story_read(rows)):
		view_was = ""
		return false
	view_was = "" if dark else "lost"
	_show("dark" if dark else "lost", "Lights out" if dark else "A light in the trees", rows)
	return true


## The inspector's call, and the way to him the next day (story_phone.gd).
func _update_phone() -> bool:
	var rows := StoryPhone.inst.rows(self) if StoryPhone.inst else []
	if rows.is_empty():
		return false
	if rows.all(row_done) and (view_was != "moss" or _story_read(rows)):
		view_was = ""
		return false
	view_was = "moss"
	_show("moss", StoryPhone.inst.title(), rows)
	return true


## The fence Biscuit got out through, the morning after (fence_mend.gd).
func _update_fence() -> bool:
	var rows := FenceMend.inst.rows(self) if FenceMend.inst else []
	if rows.is_empty():
		return false
	if rows.all(row_done) and (view_was != "fence" or _story_read(rows)):
		view_was = ""
		return false
	view_was = "fence"
	_show("fence", "A hole in the fence", rows)
	return true


func _ice_on() -> bool:
	return not GameState.tut_active() and g().get("icePick", "") != "" and not g().learned.get("ice", false) and pond() != null


## Empty while the fishing is done and he is not here: the stew and the pick wait for him.
func _ice_rows() -> Array:
	var rows := TutorialSteps.ice(self)
	return [] if halvard() == null and rows.slice(0, 5).all(row_done) and not rows.all(row_done) else rows


## Is one of the night's own jobs open (night_flow.gd: no bed until then)? Asked of the jobs themselves: `main_left` is only what is on the slip,
## and a small lesson up there hid the job under it, so the bed let you go.
func open_job() -> bool:
	if main_left or GameState.tut_active():
		return main_left
	var jobs := [_ice_rows() if _ice_on() else []]
	if LostCat.inst and LostCat.stage() != LostCat.Lost.DONE:
		jobs.append(LostCat.inst.rows(self))
	if StoryNights.inst and StoryNights.stage() != StoryNights.Dark.DONE:
		jobs.append(StoryNights.inst.rows(self))
	if StoryPhone.inst and StoryPhone.inst.ringing:
		jobs.append(StoryPhone.inst.rows(self))
	return jobs.any(func(rows): return not rows.all(row_done))


## The ice-fishing list: from the pick in your hands until he has it back. It makes way for a lesson already up and for the ones that never
## wait, and rests while only the pick is left to give and he is not here for it.
func _update_ice() -> bool:
	var gg := g()
	if lesson != null or not _ice_on():
		return false
	if lessons.any(func(L): return L.key in ALWAYS and not gg.learned.get(L.key, false) and _t >= float(snooze.get(L.key, 0.0)) and L.when.call()):
		return false
	var rows := _ice_rows()
	if rows.is_empty():
		return false
	_show("ice", "Ice fishing", rows)
	if list.all(row_done):   # shown once more, all done, for its last stamp
		gg.learned["ice"] = true
		GameState.save_game()
	return true


## 1.0 updateLessons: each waits until it matters, shows once, and is ticked off by doing it, or quietly after `max` seconds
## (it tries again four minutes later, and gives up after three tries).
func _update_lessons() -> bool:
	var gg := g()
	if GameState.tut_active():
		return false
	if lesson == null:
		if _t < lesson_next:
			return false
		var found = null
		for L in lessons:
			if gg.learned.get(L.key, false) or _t < float(snooze.get(L.key, 0.0)):
				continue
			if _new[0] == int(gg.night) and L.key != _new[1] and not L.key in ALWAYS:
				continue
			var need: String = TutorialSteps.NEED.get(L.key, "")
			if need != "" and not have(need):
				continue   # its system is not ported yet
			if L.when.call():
				found = L
				break
		if found == null:
			return false
		lesson = {"L": found, "t0": _t}
		if not found.key in ALWAYS:
			_new = [int(gg.night), found.key]
	var L: Dictionary = lesson.L
	if L.done.call():
		_show("new_" + L.key, "New", [L])
		gg.learned[L.key] = true
		GameState.save_game()
		lesson = null
		lesson_next = _t + 20.0
		return true
	if _t - float(lesson.t0) > float(L.max):   # never done: try again later, and give up after three tries
		gg.learnTries[L.key] = int(gg.learnTries.get(L.key, 0)) + 1
		if int(gg.learnTries[L.key]) >= 3:
			gg.learned[L.key] = true
		else:
			snooze[L.key] = _t + 240.0
		GameState.save_game()
		lesson = null
		lesson_next = _t + 20.0
		return false
	_show("new_" + L.key, "New", [L])
	return true
