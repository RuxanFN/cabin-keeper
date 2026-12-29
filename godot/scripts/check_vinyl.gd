extends Node
## `--check` for the record shelf (vinyl.gd): the shelf and player are ready from night one; every record can be chosen, taken, slid out, put on
## and heard, but only once the needle is down; the old one comes back; leaning in never leaves the keeper stuck; a song that ends leaves the record on. Called by main.gd.

const FAST := 5.0   ## the moves at the player take some 8 s a record

var _v: Vinyl
var _p: Node3D
var _frames := 0   ## how many the last wait took


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_v = inn.get_node("Vinyl")
	_p = player
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	var was := {"gifts": g.gifts.duplicate(), "platter": g.get("platter"), "sel": n.get("sel"), "free": n.get("handsFree", false), "live": n.get("live", false)}
	n["live"] = true
	var before := Sfx.played.duplicate()
	var fail: String = await _run(g, n)
	if fail == "":
		for cue in ["lp_cover", "lp_flip", "lp_take", "lp_return", "sleeve", "lp_insert", "lp_seat", "lp_spindle", "lp_takeoff",
				"lp_unlock", "lp_lever", "needle", "lp_end", "lp_lift", "lp_park", "lp_power", "lp_brake",
				"hold_bed_lp_motor", "hold_bed_lp_groove"]:
			if int(Sfx.played.get(cue, 0)) <= int(before.get(cue, 0)):
				fail = "missing record player sound: " + cue
				break
	Engine.time_scale = 1.0
	if _v.browsing or _v.deck.open:
		_v._close()
	g.gifts = was.gifts
	if was.platter == null:
		g.erase("platter")
	else:
		g.platter = was.platter
	n.erase("vinyl")
	n["sel"] = was.sel
	n["handsFree"] = was.free
	n["live"] = was.live
	Sfx._quiet = 0.0
	await _wait(func(): return _v._view == 0.0)
	queue_free()
	return "" if fail == "" else "vinyl: " + fail


func _wait(done: Callable, secs := 6.0) -> bool:
	var t := Time.get_ticks_msec()
	_frames = 0
	while not done.call():
		_frames += 1
		if Time.get_ticks_msec() - t > secs * 1000.0 and _frames > 120:   # while the town streams in, 6 s can be 8 frames
			return false
		await get_tree().process_frame
	return true


func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	_v.flip_input(e)


func _run(g: Dictionary, n: Dictionary) -> String:
	var titles: Array = Sfx.RECORDS.keys()
	if _v.sleeves.size() != titles.size() or titles.size() != 22:
		return "%d sleeves for %d songs" % [_v.sleeves.size(), titles.size()]
	var top := Vector3(0, 0.262, 0)   # the middle of a sleeve's top edge
	for i in titles.size() - 1:   # 3 mm between sleeves: neighbours never touch, standing or sliding out (still in the row up to k .38)
		if absf(Vinyl._home(i + 1).origin.x - Vinyl._home(i).origin.x - Vinyl.PITCH) > 0.0001:
			return "sleeve %d is not one pitch from %d" % [i + 1, i]
		for k in [0.0, 0.2, 0.38]:
			var gaps := [(Vinyl._home(i + 1) * top).x - (Vinyl._pose(i, k) * top).x, (Vinyl._pose(i + 1, k) * top).x - (Vinyl._home(i) * top).x]
			if gaps.min() < 0.0174 + 0.0005:
				return "sleeves %d and %d touch at %.2f out (%.1f mm apart at the top)" % [i, i + 1, k, gaps.min() * 1000.0]
	if absf(Vinyl._home(0).origin.x + Vinyl._home(titles.size() - 1).origin.x + 0.008) > 0.0001:
		return "the row is not centred on the shelf"
	if _v.deck._disc == null or _v.deck._arm == null or _v.deck._arm.get_child_count() != 3:
		return "the gramophone lost its disc, its arm or the arm's lift"
	g.gifts = {}
	await get_tree().process_frame
	await get_tree().process_frame
	var gram := _v.get_parent().find_child("Decor_gramophone", true, false) as Node3D
	if not gram or not gram.is_visible_in_tree() or not _v.shelf.is_visible_in_tree() or _v._body.disabled:
		return "the record corner is missing before Teodor visits"
	if _v.shelf_prompt().is_empty() or _v.player_prompt().is_empty():
		return "the record corner cannot be used without gifts"
	n["vinyl"] = ""
	# an old save, and one with a song that is gone
	g.erase("platter")
	if Vinyl.platter() != Vinyl.FIRST:
		return "an old save has %s on the player" % Vinyl.platter()
	g["platter"] = "No such song"
	if Vinyl.platter() != Vinyl.FIRST:
		return "a song that is gone stayed on the player"
	g["platter"] = Vinyl.FIRST
	await get_tree().process_frame
	await get_tree().process_frame
	if not _v.shelf.visible or _v._body.disabled:
		return "no shelf with the player"
	# lean in and straight back out, while the view still moves
	_v.use_shelf(_p)
	if not _v.browsing or not GameState.ui_open:
		return "E at the shelf did not lean in"
	_press("right")
	_press("left")
	for i in 3:
		await get_tree().process_frame
	_press("ui_cancel")
	if not await _wait(func(): return _v._view == 0.0) or GameState.ui_open or not _p.cam.current or Vinyl.in_hand() != "":
		return "leaning back left the keeper stuck"
	# all of them, one after another: browse to it, take it, put it on
	for t in titles:
		if t == Vinyl.platter():
			continue
		var old := Vinyl.platter()
		_v.use_shelf(_p)
		var tries := 0
		while titles[_v.pick] != t:
			_press("right")
			tries += 1
			if tries > titles.size():
				return "%s can't be browsed to" % t
			if titles[_v.pick] == old:
				return "%s is on the player and on the shelf" % old
		if not await _wait(func(): return _v._out[_v.pick] >= 1.0):
			return "%s did not come out" % t
		_press("interact")
		if Vinyl.in_hand() != t or GameState.ui_open:
			return "took %s, not %s" % [Vinyl.in_hand(), t]
		if not await _wait(func(): return _v._view == 0.0 and not _v.sleeves[titles.find(t)].visible):
			return "%s is in the hands and on the shelf" % t
		if not "vinyl" in _p.hands.inv_items() or Hands.item_name("vinyl") != t:
			return "%s is not in the hotbar" % t
		var bad: String = await _put_on(t, old, t == titles[0])
		if bad != "":
			return bad
		_v.use_shelf(_p)   # the old one goes back
		if Vinyl.in_hand() != "" or _v.browsing:
			return "%s did not go back on the shelf" % old
	Engine.time_scale = 1.0
	# the song ends: the record stays, the arm goes home, and the night's own music comes back
	var last := Vinyl.platter()
	Sfx._music.stop()
	Sfx._music.finished.emit()
	if Sfx.record_on() or Vinyl.platter() != last or not _v.player_prompt().begins_with("E: play"):
		return "after the song: %s on, prompt %s" % [Vinyl.platter(), _v.player_prompt()]
	if not await _wait(func(): return _v.deck._swing == 0.0):
		return "the arm did not go back to its rest"
	Sfx._quiet = 0.0
	Sfx.start_music()
	if not Sfx._music.playing or Sfx.record_on():
		return "the night's music did not come back"
	# E plays it again, with the needle alone; something else taking the music over ends the record; E takes it off
	Engine.time_scale = FAST
	_v.use_player(_p)
	if _v.deck.t != 3.0 or Sfx.record_on():
		return "a record that lies there silent does not wait for the needle"
	_deck("interact")
	if not await _wait(func(): return Sfx.record_on()) or Sfx.track_name() != last:
		return "the needle did not play %s again" % last
	await _wait(func(): return _v._view == 0.0)
	Sfx.radio(-1)
	Sfx.radio_off = false
	if Sfx.record_on():
		return "the player plays through the car radio"
	_v.use_player(_p)
	_deck("interact")
	if not await _wait(func(): return Sfx.record_on() and _v._view == 0.0):
		return "the keeper is stuck at the player"
	_v.use_player(_p)
	var off: String = await _take_off(true)
	if off != "":
		return off
	if not await _wait(func(): return _v._view == 0.0 and not _v.deck.open) or Vinyl.in_hand() != last or Vinyl.platter() != "" or Sfx._music.playing or _v.deck._disc.visible:
		return "taking %s off left %s on and %s in hand, music %s" % [last, Vinyl.platter(), Vinyl.in_hand(), Sfx._music.playing]
	# Esc with the record half out of its cover: it is in your hands again, and nothing plays
	_v.use_player(_p)
	await _wait(func(): return _v.deck.t == 1.0)
	_deck("interact")
	await _wait(func(): return _v.deck.t > 1.3)
	_deck("ui_cancel")
	if not await _wait(func(): return _v._view == 0.0) or GameState.ui_open or not _p.cam.current or Vinyl.in_hand() != last or Vinyl.platter() != "" or _v.deck.in_use():
		return "Esc over the player: %s in hand, %s on, open %s" % [Vinyl.in_hand(), Vinyl.platter(), GameState.ui_open]
	_v.use_shelf(_p)
	if _v.player_prompt().begins_with("E: "):
		return "an empty player offers: " + _v.player_prompt()
	return ""


## `t` from your hands onto the player step by step, `old` coming off first: silent until the needle is down, and with `let_go` the
## needle is let go of once on its way.
func _put_on(t: String, old: String, let_go: bool) -> String:
	var d := _v.deck
	Engine.time_scale = FAST
	_v.use_player(_p)
	if not GameState.ui_open or _v.player_prompt() != "" or _v.shelf_prompt() != "":
		return "the player can be used while its record is changed"
	if old != "":
		var off: String = await _take_off(let_go)
		if off != "":
			return off
	if not await _wait(func(): return d.t == 1.0 and d.title == t):
		return "%s did not come up in its cover (t %.2f, goal %.0f, handling %s, %d frames)" % [t, d.t, d.goal, d.title, _frames]
	if Vinyl.platter() != "" or Sfx.record_on():
		return "%s is still on while %s comes out" % [old, t]
	for step in [2.0, 3.0]:
		await get_tree().create_timer(0.3).timeout
		if d.t != step - 1.0:
			return "%s went on without E" % t
		if let_go and step == 3.0:   # by the mouse: a click sets it down
			await _haul(1, 0.0)
		elif let_go:   # a short drag goes back, a long one does it
			await _haul(0, 0.2)
			if not await _wait(func(): return d.t == 1.0) or d.goal != 1.0:
				return "a short drag out of the cover went on to %.2f" % d.t
			await _haul(0, 1.5)
		else:
			_deck("interact")
			_deck("interact", false)
		if not await _wait(func(): return d.t == step):
			return "%s stopped at %.2f on the way to %.0f" % [t, d.t, step]
	if Vinyl.platter() != t or Vinyl.in_hand() != old or Sfx.record_on():
		return "on the platter: %s, in hand %s (want %s, %s), playing %s" % [Vinyl.platter(), Vinyl.in_hand(), t, old, Sfx.record_on()]
	if let_go:
		_deck("interact")
		await _wait(func(): return d.t > 3.5)
		_deck("interact", false)
		if not await _wait(func(): return d.t == 3.0) or Sfx.record_on() or d._swing != 0.0:
			return "the needle let go of did not go back to its rest"
		await _haul(2, 0.3)
		if not await _wait(func(): return d.t == 3.0) or Sfx.record_on():
			return "the needle dropped short of the record did not go back to its rest"
		await _haul(2, 1.5)
	else:
		_deck("interact")
	if not await _wait(func(): return Sfx.record_on()):
		return "%s did not start" % t
	if Sfx.track_name() != t:
		return "put on %s: %s plays" % [t, Sfx.track_name()]
	if not await _wait(func(): return _v._view == 0.0) or GameState.ui_open or not _p.cam.current or d.in_use():
		return "the keeper is stuck at the player"
	return ""


## The record on the player into its cover: set down again once, then dragged off and in, or by E alone.
func _take_off(mouse: bool) -> String:
	var d := _v.deck
	var t := d.title
	var held := Vinyl.in_hand()
	if not await _wait(func(): return d.t == 3.0) or Sfx.record_on():
		return "%s does not wait to be lifted off (t %.2f)" % [t, d.t]
	if not mouse:
		_deck("interact")
		await _wait(func(): return d.t == 2.0)
		_deck("interact")
		return ""
	await _haul(1, 0.0)
	if not await _wait(func(): return d.t == 3.0) or Vinyl.platter() != t or Vinyl.in_hand() != held or d.aside != "":
		return "%s set down again: %s on, %s in hand" % [t, Vinyl.platter(), Vinyl.in_hand()]
	await _haul(1, -1.5)
	if not await _wait(func(): return d.t == 2.0):
		return "%s was not lifted off (t %.2f)" % [t, d.t]
	await _haul(0, -1.5)
	if not await _wait(func(): return d.t < 1.0 or d.title != t):
		return "%s did not go in its cover (t %.2f)" % [t, d.t]
	return ""


## Holds the left button, drags `part` of the way through VinylDeck.DRAWS[`i`] on the screen in ten moves (below 0 is backward) and lets go.
func _haul(i: int, part: float) -> void:
	await _wait(func(): return _v._view == 1.0)
	var by: Vector2 = (_v.deck._seen(VinylDeck.DRAWS[i].y) - _v.deck._seen(VinylDeck.DRAWS[i].x)) * part
	if i == 1:   # straight up off the player
		by = Vector2(0, by.length() * signf(part))
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	_v.deck_input(b)
	for k in 10:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.relative = by / 10.0
		_v.deck_input(m)
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	b = b.duplicate()
	b.pressed = false
	_v.deck_input(b)


func _deck(action: String, down := true) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	_v.deck_input(e)
