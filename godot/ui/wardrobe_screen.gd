class_name WardrobeScreen
extends CanvasLayer
## The wardrobe (2.0), E at the peg rail: a mirror with the keeper in it, and a row each for the coat, the hat, its wool and the mittens.
## Picking anything tries it on in the mirror; the plank at the foot puts it on (Wardrobe.put_on). At home there is only what you own. The clothing
## store opens the same screen as `shop`, with everything, and there the plank also pays for what is new. Built when opened, gone when closed.

const ROWS := [["coat", "Coat"], ["hat", "Hat"], ["wool", "Hat colour"], ["mitts", "Mittens"]]

var shop := false        ## in the store: everything is there, to be bought
var wear := {}            ## what is tried on
var _mirror: KeeperBody
var _words := {}          ## part -> the label with what is picked
var _picks := {}          ## [part, id] -> its button
var _go: MenuBtn
var _turn := 0.35
var _job := -1            ## the other hats' models being made ready, so trying one on does not hang for a second


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.ui_open = true
	Sfx.play("hanger", null, 0.25)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var now: Dictionary = GameState.g.get("wear", {})
	for r in ROWS:
		wear[r[0]] = now.get(r[0], "")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = PixelUi.theme()
	add_child(root)
	root.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var sheet := PixelUi.panel("Wardrobe")
	cc.add_child(sheet)
	var sides := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 10) as HBoxContainer
	sheet.add_child(sides)
	var photo := KeeperPhoto.make(Wardrobe.who(), Vector2(104, 184), Vector3(0, 1.05, 4.75), Vector3(0, 0.93, 0), wear)
	photo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mirror = photo.get_meta("body")
	sides.add_child(photo)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(196, 0), 3) as VBoxContainer
	sides.add_child(col)
	var purse := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 3) as HBoxContainer
	var l := PixelUi.label("Pay once, wear it whenever." if shop else "New clothes are sold in town.", "PxBody")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(l)
	if shop:
		purse.add_child(PixelUi.icon_rect("coin"))
		purse.add_child(PixelUi.label(str(int(GameState.g.coins)), "PxText"))
	col.add_child(purse)
	for r in ROWS:
		col.add_child(_row(r[0], r[1]))
	col.add_child(PixelUi.gap(3))
	_go = MenuBtn.main("Wear it")
	_go.pressed.connect(func():
		if Wardrobe.put_on(wear, get_tree()):
			close())
	col.add_child(_go)
	var back := MenuBtn.quiet("Leave it")
	back.pressed.connect(close)
	col.add_child(back)
	_refresh()
	if DisplayServer.get_name() != "headless":
		var who := Wardrobe.who()
		var looks: Array = Wardrobe.HATS[who].keys().map(func(h): return {"tripo": Wardrobe.model(who, {"hat": h}), "coat": Wardrobe.OWN[who].coat})
		_job = Job.start(func(i: int) -> void: Guest.warm(looks[i]), looks.size(), OS.get_processor_count() - 4)
	_picks[["coat", wear.coat]].call_deferred("grab_focus")


func _exit_tree() -> void:
	_finish()


func _finish() -> void:
	if _job == -1:
		return
	while not Job.done(_job):
		RenderingServer.force_sync()   # the job waits on the main thread's rendering queue (TownLife._exit_tree)
		OS.delay_msec(2)
	Job.finish(_job)
	_job = -1


func close() -> void:
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:   # turning slowly from side to side, as you do
	_turn += dt * 0.5
	_mirror.rotation.y = PI + sin(_turn) * 0.75


func pick(part: String, id: String) -> void:
	wear[part] = id
	Sfx.play("coat_swish", null, 0.27)
	if part == "hat":
		wear["wool"] = ""   # each hat starts in its own wool
		_finish()
	_mirror.redress()
	_refresh()


func _row(part: String, title: String) -> Control:
	var box := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	var head := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
	head.add_child(PixelUi.label(title.to_upper(), "PxHead"))
	_words[part] = PixelUi.label("", "PxBody", HORIZONTAL_ALIGNMENT_RIGHT)
	_words[part].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_words[part])
	box.add_child(head)
	var line := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 2) as HBoxContainer
	box.add_child(line)
	for id in Wardrobe.HATS[Wardrobe.who()] if part == "hat" else [""] + Wardrobe.DYES.keys():
		if not Wardrobe.owned(part, id) and (not shop or part == "hat" and id in Wardrobe.WON):
			continue
		var b := Button.new()
		if part == "hat":
			b.text = String(Wardrobe.HATS[Wardrobe.who()][id]).get_slice(" ", 0).to_upper()
			PixelUi.fit(b, Vector2.ZERO)
		else:
			if id != "" and Wardrobe.DYES[id][1] == Wardrobe.OWN[Wardrobe.who()][part]:   # what it came in
				b.free()
				continue
			b.theme_type_variation = "PxSwatch"
			b.draw.connect(_draw_swatch.bind(b, part, id))
			PixelUi.fit(b, Vector2(20, 20))
		PixelUi.wire(b)
		b.pressed.connect(pick.bind(part, id))
		line.add_child(b)
		_picks[[part, id]] = b
	return box


func _refresh() -> void:
	for part in _words:
		var id: String = wear[part]
		var what: String = Wardrobe.HATS[Wardrobe.who()][id] if part == "hat" else ("As it came" if id == "" else Wardrobe.DYES[id][0])
		_words[part].text = what if Wardrobe.owned(part, id) else "%s · %d coins" % [what, Wardrobe.COST[part]]
	for k in _picks:
		if k[0] == "hat":
			_picks[k].theme_type_variation = "PxTabOn" if wear.hat == k[1] else "PxTab"
		_picks[k].queue_redraw()
	var c := Wardrobe.cost(wear)
	_go.text = "Wear it" if c == 0 else "Buy and wear · %d" % c
	_go.disabled = c > int(GameState.g.coins)


## A folded square of the cloth: its own outline, a lit top edge and a fold; a gold frame round the one picked, a coin on one not yet paid for.
func _draw_swatch(b: Button, part: String, id: String) -> void:
	var p := PixelUi.px()
	var c := Wardrobe.colour(Wardrobe.who(), part, {"hat": wear.hat, part: id})
	var r := func(x: int, y: int, w: int, h: int, col: Color): b.draw_rect(Rect2(x * p, y * p, w * p, h * p), col)
	var on: bool = wear[part] == id
	var lit := on or b.has_focus() or b.is_hovered()
	if lit:
		var g := PixelUi.GOLD if on else PixelUi.INK_SOFT
		r.call(1, 0, 18, 20, g)
		r.call(0, 1, 20, 18, g)
	r.call(3, 2, 14, 16, PixelUi.OUTLINE)
	r.call(2, 3, 16, 14, PixelUi.OUTLINE)
	r.call(3, 3, 14, 14, c)
	r.call(3, 3, 14, 1, c.lightened(0.25))
	r.call(3, 4, 1, 12, c.lightened(0.14))
	r.call(3, 11, 14, 1, c.darkened(0.3))   # the fold
	r.call(3, 12, 14, 1, c.lightened(0.12))
	r.call(3, 16, 14, 1, c.darkened(0.2))
	if not Wardrobe.owned(part, id):
		b.draw_texture(PixelUi.icon("coin_small"), Vector2(11, 11) * p)
