extends Node
## `--check` for the record shelf (vinyl.gd): no shelf without the player; every record can be chosen, taken, put on and heard; the
## old one comes back; leaning in never leaves the keeper stuck; a song that ends leaves the record on. Called by main.gd.

var _v: Vinyl
var _p: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_v = inn.get_node("Vinyl")
	_p = player
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	var was := {"gifts": g.gifts.duplicate(), "platter": g.get("platter"), "sel": n.get("sel"), "free": n.get("handsFree", false), "live": n.get("live", false)}
	n["live"] = true
	var fail: String = await _run(g, n)
	if _v.browsing:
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
	_v._show_disc()
	await _wait(func(): return _v._view == 0.0)
	queue_free()
	return "" if fail == "" else "vinyl: " + fail


func _wait(done: Callable, secs := 6.0) -> bool:
	var t := Time.get_ticks_msec()
	while not done.call():
		if Time.get_ticks_msec() - t > secs * 1000.0:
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
	if _v.sleeves.size() != titles.size() or titles.size() != 15:
		return "%d sleeves for %d songs" % [_v.sleeves.size(), titles.size()]
	if _v._disc == null or _v._arm == null or _v._arm.get_child_count() != 2:
		return "the gramophone lost its disc or its arm"
	g.gifts = {}
	await get_tree().process_frame
	await get_tree().process_frame
	if _v.shelf.visible or not _v._body.disabled or _v.shelf_prompt() != "" or _v.player_prompt() != "":
		return "a shelf without the player"
	g.gifts = {"record": true}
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
		_v.use_player()
		if _v.player_prompt() != "" or _v.shelf_prompt() != "":
			return "the player can be used while its record is changed"
		if not await _wait(func(): return Sfx.record_on()):
			return "%s did not start" % t
		if Sfx.track_name() != t or Vinyl.platter() != t or Vinyl.in_hand() != old:
			return "put on %s: %s plays, %s is on, %s is in hand (want %s)" % [t, Sfx.track_name(), Vinyl.platter(), Vinyl.in_hand(), old]
		_v.use_shelf(_p)   # the old one goes back
		if Vinyl.in_hand() != "" or _v.browsing:
			return "%s did not go back on the shelf" % old
	# the song ends: the record stays, the arm goes home, and the night's own music comes back
	var last := Vinyl.platter()
	Sfx._music.stop()
	Sfx._music.finished.emit()
	if Sfx.record_on() or Vinyl.platter() != last or not _v.player_prompt().begins_with("E: play"):
		return "after the song: %s on, prompt %s" % [Vinyl.platter(), _v.player_prompt()]
	if not await _wait(func(): return is_equal_approx(_v._arm_at, Vinyl.PARKED)):
		return "the arm did not go back to its rest"
	Sfx._quiet = 0.0
	Sfx.start_music()
	if not Sfx._music.playing or Sfx.record_on():
		return "the night's music did not come back"
	# E plays it again; something else taking the music over ends the record; E takes it off
	_v.use_player()
	if not await _wait(func(): return Sfx.record_on()) or Sfx.track_name() != last:
		return "E did not play %s again" % last
	Sfx.radio(-1)
	Sfx.radio_off = false
	if Sfx.record_on():
		return "the player plays through the car radio"
	_v.use_player()
	await _wait(func(): return Sfx.record_on())
	_v.use_player()
	if not await _wait(func(): return not _v._busy) or Vinyl.in_hand() != last or Vinyl.platter() != "" or Sfx._music.playing or _v._disc.visible:
		return "taking %s off left %s on and %s in hand" % [last, Vinyl.platter(), Vinyl.in_hand()]
	_v.use_shelf(_p)
	if _v.player_prompt().begins_with("E: "):
		return "an empty player offers: " + _v.player_prompt()
	return ""
