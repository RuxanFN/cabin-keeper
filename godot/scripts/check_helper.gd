extends Node
## The first night's list (helper_list.gd) on its own: a finished job is stamped and Biscuit moves down, two at once are quick, the slip folds
## and Tab opens it, a new list waits for the old one's stamps, and it stays on the screen at every text size.
## With `dir` set it also saves the animation as pictures (tools/helper_strip.tscn).

const DT := 1.0 / 30.0
var dir := ""
var _i := 0
var h: HelperList


func view(done: Array, cur: int, key := "a", say := "") -> Dictionary:
	var rows := []
	var names := [["it_paw", "Say hello"], ["it_flame", "Light the fire"], ["it_broom", "Sweep up"], ["it_keys", "Take the car keys"], ["it_basket", "Buy groceries"], ["it_pantry", "Fill the pantry"], ["it_soup", "Cook soup"], ["it_house", "Open the inn"]]
	for i in names.size():
		rows.append({"icon": names[i][0], "text": names[i][1], "done": i in done})
	return {"key": key, "title": "Ada's list", "rows": rows, "cur": cur, "say": say, "cat": true}


func go(v, secs: float) -> void:
	for i in roundi(secs / DT):
		h.show_view(v, null, null, DT)
		if dir != "":
			await RenderingServer.frame_post_draw
			if _i % 3 == 0:
				get_viewport().get_texture().get_image().save_png(dir.path_join("f%03d.png" % (_i / 3)))
			_i += 1


func run(host: Node) -> String:
	host.add_child(self)
	var win := get_window().size
	if win.x < 640:
		get_window().size = Vector2i(1280, 720)   # a headless run's window is 64x64
	h = HelperList.new()
	host.add_child(h)
	var why := await _run()
	get_window().size = win
	h.queue_free()
	queue_free()
	return why


func _run() -> String:
	await go(view([], 0, "a", "Hi, I'm Biscuit!"), 2.6)
	if h.stamping() or h.row_shown() != 0.0 or not h.shown():
		return "helper: the list did not come in at its first job"
	await go(view([0], 1, "a", "Brr! Matches?"), 0.1)
	if not h.stamping():
		return "helper: a finished job is not stamped"
	await go(view([0], 1, "a", "Brr! Matches?"), 2.2)
	if h.stamping() or not is_equal_approx(h.row_shown(), 1.0):
		return "helper: after the stamp Biscuit is at row %.2f" % h.row_shown()
	await go(view([0, 1, 2], 3), 3.0)
	if h.stamping() or not is_equal_approx(h.row_shown(), 3.0):
		return "helper: two jobs at once are not stamped in 3 s (row %.2f)" % h.row_shown()
	await go(view([0, 1], 2), 0.6)   # one undone (put back on its shelf): its row is open again
	if h._done[2] != 0.0 or not is_equal_approx(h.row_shown(), 2.0):
		return "helper: an undone job stays stamped"
	await go(view([0, 1, 2], 3), 3.0)
	await go(view([0, 1, 2], 3), HelperList.FOLD + 0.5)
	if not h.folded:
		return "helper: the slip did not fold"
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.pressed = true
	h._input(e)
	await go(view([0, 1, 2], 3), 0.5)
	if h.folded:
		return "helper: Tab did not open the slip"
	await go(view([0, 1, 2, 3], 3), 0.1)   # done, and the next list is already there: this one is stamped first
	await go(view([], 0, "b"), 0.5)
	if h._v.key != "a":
		return "helper: a new list cut the stamp short"
	await go(view([], 0, "b"), 3.5)
	if h._v == null or h._v.key != "b" or h.row_shown() != 0.0:
		return "helper: the next list did not follow"
	await go(view([], 0, "c"), 0.4)   # its only job is done and the next list is there while it still slides in
	await go(view([], 0, "c"), 0.2)
	await go(view([0], 0, "c"), 0.04)
	await go(view([], 0, "b"), 4.5)
	if h._v == null or h._v.key != "b" or h.stamping():
		return "helper: a list finished while it slid in is stuck on the screen"
	var keep = GameState.settings.get("text", 1)
	for t in [0, 1, 2]:
		GameState.settings["text"] = t
		PixelUi.refresh()
		await go(view([], 0, "b"), 0.1)
		var r := Rect2(h._slip.position, h._slip.size)
		if not Rect2(Vector2.ZERO, h._root.size).encloses(r):
			return "helper: the slip is off the screen at text %d (%s in %s)" % [t, r, h._root.size]
	GameState.settings["text"] = keep
	PixelUi.refresh()
	await go(null, 0.6)
	return "helper: the list did not leave" if h.shown() else ""
